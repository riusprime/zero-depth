class_name AudioVoicePool
extends RefCounted
## The players the director's one-shot sounds play on, made once and reused: a sound takes a free player of its
## kind (screen-wide, or panned where it happens), sets its stream, volume, pitch, bus and place and plays; no node
## is made or freed per sound. A player is free once its sound has ended. When every player of the kind is busy, the
## sound takes the one whose sound ends soonest (the least of a sound is cut). SfxMixer's per-cue limits stay the
## rule for what may play; the pool only decides where.

## Players of each kind, at most (starting values): the sum of every cue's voice limit is far more than ever sounds
## together, and an idle player still costs a node.
const MAX_ACTIVE := 10
const MAX_FLAT := MAX_ACTIVE
const MAX_PANNED := MAX_ACTIVE
## A voice is held this much past its sound's length (a pitched-down tail).
const TAIL_S := 0.05

var _flat: Array[AudioStreamPlayer] = []
var _panned: Array[AudioStreamPlayer3D] = []
## When each player's sound ends (director clock, seconds), parallel to the arrays above.
var _flat_end: PackedFloat64Array = []
var _panned_end: PackedFloat64Array = []
## Every live voice retains its dry level. Never add a change to an already attenuated level.
var _dry_db := PackedFloat32Array()
var _source := PackedInt64Array()
var _reader: WorldReader


## Makes the players under `parent`: as many of each kind as the cues could sound at once (`cues`: cue id ->
## AudioCueDefinition), capped at MAX_FLAT / MAX_PANNED.
func build(parent: Node, cues: Dictionary) -> void:
	var caps := capacity(cues)
	for k in caps.x:
		var p := AudioStreamPlayer.new()
		p.name = "Voice%d" % k
		parent.add_child(p)
		_flat.append(p)
	for k in caps.y:
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "Voice3D%d" % k
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		p3.attenuation_filter_cutoff_hz = 20500.0
		p3.panning_strength = 1.15
		parent.add_child(p3)
		_panned.append(p3)
	_flat_end.resize(_flat.size())
	_flat_end.fill(0.0)
	_panned_end.resize(_panned.size())
	_panned_end.fill(0.0)
	_dry_db.resize(_panned.size())
	_source.resize(_panned.size())


## End the previous room's positional tails before actor IDs can be reused.
func attach(reader: WorldReader) -> void:
	for i in _panned.size():
		if _panned_end[i] > 0.0:
			_panned[i].stop()
			_panned_end[i] = 0.0
	_reader = reader


func update(now: float) -> void:
	if _reader == null:
		return
	for i in _panned_end.size():
		if _panned_end[i] > now and _source[i] != SfxMixer.BOSS:
			_follow(i)


func _follow(i: int) -> void:
	var p := _panned[i]
	var at := SimPlane.to_sim(p.position)
	if _source[i] > 0:
		var actor := _reader.actor_index(_source[i])
		if actor < 0 or _reader.actor_dead(actor):
			p.stop()
			_panned_end[i] = 0.0
			return
		at = _reader.actor_pos(actor)
		p.position = SimPlane.to_3d(at, 0.5)
		if not SfxMixer.same_room(_reader, at):
			p.volume_db = -100.0
			return
	var gain := SfxMixer.world_gain(_reader.player_pos().distance_to(at))
	p.volume_db = _dry_db[i] + linear_to_db(gain) if gain > 0.0 else -100.0


## (screen-wide, panned) player counts for `cues`: each voice key's limit summed over the cues that can sound
## that way (only world sounds pan), capped.
static func capacity(cues: Dictionary) -> Vector2i:
	var flat := {}
	var panned := {}
	for id: StringName in cues:
		var c: AudioCueDefinition = cues[id]
		if c.kind == &"ambience" or c.loop:
			continue
		var key := c.voice_key()
		flat[key] = maxi(int(flat.get(key, 0)), c.max_voices)
		if c.bus == &"sfx":
			panned[key] = maxi(int(panned.get(key, 0)), c.max_voices)
	var nf := 0
	for key: StringName in flat:
		nf += int(flat[key])
	var np := 0
	for key: StringName in panned:
		np += int(panned[key])
	return Vector2i(mini(nf, MAX_FLAT), mini(np, MAX_PANNED))


## Plays `stream` now (`now` the director clock) for `seconds`: panned at 3D `at` when `panned`, else
## screen-wide. Returns false when the pool has no player of that kind (not built).
func start(
	stream: AudioStream,
	volume_db: float,
	pitch: float,
	bus: StringName,
	panned: bool,
	at: Vector3,
	now: float,
	seconds: float,
	source := SfxMixer.LOCAL,
	offset_s := 0.0
) -> bool:
	var ends := _panned_end if panned else _flat_end
	var k := _pick(ends, now)
	if k < 0:
		return false
	var p: Node = _panned[k] if panned else _flat[k]
	p.set(&"stream", stream)
	p.set(&"volume_db", volume_db)
	p.set(&"pitch_scale", pitch)
	p.set(&"bus", bus)
	if panned:
		(p as AudioStreamPlayer3D).position = at
		_panned_end[k] = now + seconds + TAIL_S
		_dry_db[k] = volume_db
		_source[k] = source
		if _reader != null and source != SfxMixer.BOSS:
			_follow(k)
	else:
		_flat_end[k] = now + seconds + TAIL_S
	p.call(&"play", offset_s)
	return true


## How many players are sounding at `now` (tests).
func busy(now: float) -> int:
	var n := 0
	for t in _flat_end:
		n += 1 if t > now else 0
	for t in _panned_end:
		n += 1 if t > now else 0
	return n


## Reclaim the shortest remaining tail for a held loop or an important warning.
func make_room(now: float, held: int) -> void:
	while busy(now) + held >= MAX_ACTIVE:
		var best := INF
		var idx := -1
		var spatial := false
		for i in _flat_end.size():
			if _flat_end[i] > now and _flat_end[i] < best:
				best = _flat_end[i]
				idx = i
		for i in _panned_end.size():
			if _panned_end[i] > now and _panned_end[i] < best:
				best = _panned_end[i]
				idx = i
				spatial = true
		if idx < 0:
			return
		if spatial:
			_panned[idx].stop()
			_panned_end[idx] = 0.0
		else:
			_flat[idx].stop()
			_flat_end[idx] = 0.0


func size() -> int:
	return _flat.size() + _panned.size()


## A free player's index, else the one ending soonest; -1 when there are none.
static func _pick(ends: PackedFloat64Array, now: float) -> int:
	var best := -1
	for k in ends.size():
		if ends[k] <= now:
			return k
		if best < 0 or ends[k] < ends[best]:
			best = k
	return best
