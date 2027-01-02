class_name ProximityLoops
extends RefCounted
## The sounds things make as the hero comes near: a ground item's glimmer, a chest or altar's hum, a cracked wall's
## rumble, an enemy's growl. Each is a looping cue (AudioCueDefinition.loop) that gets louder as the hero closes in
## and is silent past the cue's max_dist. Loudness is (1 - d / max_dist)^2; at most MAX_TOTAL loops sound at once and
## MAX_PER_CATEGORY of a kind. The time-limited door guide takes precedence, then the nearest sources play
## (ties by id). Each loop is panned where its source stands. It reads the sim through the reader.

const CAT_ITEM := &"item"
const CAT_CHEST := &"chest"
const CAT_CRACK := &"crack"
const CAT_ENEMY := &"enemy"
const CAT_GATE := &"gate"
const CAT_ABYSS := &"abyss"
const CAT_TIMED_DOOR := &"timed_door"
## The guide is audible from either switch, even when they are two rooms away.
const TIMED_SWITCH_RANGE_SHARE := 0.6
const CATEGORIES: Array[StringName] = [
	CAT_ITEM, CAT_CHEST, CAT_CRACK, CAT_ENEMY, CAT_GATE, CAT_ABYSS, CAT_TIMED_DOOR
]
## The cue each category plays.
const CUE_OF := {
	CAT_ITEM: &"prox_item",
	CAT_CHEST: &"prox_chest",
	CAT_CRACK: &"prox_crack",
	CAT_ENEMY: &"prox_enemy",
	CAT_GATE: &"prox_crossing",
	CAT_ABYSS: &"prox_abyss",
	CAT_TIMED_DOOR: &"prox_timed_door",
}
## Loops sounding together, and of one category (starting values: a crowd of growls must not bury the room).
const MAX_TOTAL := 5
const MAX_PER_CATEGORY := 2
## The distance a cue with no max_dist of its own is heard from, in metres (starting value).
const DEFAULT_MAX_DIST := 12.0
## A loop below this linear gain is stopped.
const SILENT_GAIN := 0.002
## How fast a loop's gain moves toward its target (linear gain per second): a fast walk never pops a loop in.
const GAIN_RATE := 3.0

## While true every loop fades to silent whatever its target (the game is paused: the sim sends no new targets).
var quiet := false

var _bank: AudioStreamBank
var _cues := {}
## "category/slot" -> its player and gain.
var _slots := {}
var _timed_open_tick := -1
var _timed_entered := false


## Makes the players under `parent` for the categories whose cue exists in `cues`.
func build(parent: Node, cues: Dictionary, bank: AudioStreamBank) -> void:
	_bank = bank
	_cues = cues
	for cat in CATEGORIES:
		var cue: AudioCueDefinition = cues.get(CUE_OF[cat])
		if cue == null:
			continue
		var slots := mini(cue.max_voices, MAX_PER_CATEGORY)
		for k in slots:
			var p := AudioStreamPlayer3D.new()
			p.name = "Prox_%s_%d" % [cat, k]
			p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
			p.attenuation_filter_cutoff_hz = 20500.0
			p.panning_strength = 0.7
			p.bus = AudioDirector.BUS_NAMES[cue.bus]
			parent.add_child(p)
			_slots[_key(cat, k)] = {"player": p, "target": 0.0, "gain": 0.0, "cue": cue}


## The linear gain at distance `d` for a loop heard from `max_dist`: 1 at the source, 0 at the edge.
static func gain_at(d: float, max_dist: float) -> float:
	if max_dist <= 0.0 or d >= max_dist:
		return 0.0
	var f := 1.0 - maxf(d, 0.0) / max_dist
	return f * f


## Which loops sound, from `emitters` (each [category, id, sim position]) heard at `from`: an array of
## [category, slot, id, position, gain] for the loops chosen. `max_dists` is category -> metres.
static func plan(from: Vector2, emitters: Array, max_dists: Dictionary) -> Array:
	var near: Array = []
	for e: Array in emitters:
		var m: float = max_dists.get(e[0], DEFAULT_MAX_DIST)
		var d := from.distance_to(e[2])
		if d < m and (e[0] != CAT_TIMED_DOOR or gain_at(d, m) > SILENT_GAIN):
			near.append([d, e[1], e[0], e[2], m])
	near.sort_custom(_nearer)
	var count := {}
	var out: Array = []
	for n: Array in near:
		if out.size() >= MAX_TOTAL:
			break
		var used: int = count.get(n[2], 0)
		if used >= MAX_PER_CATEGORY:
			continue
		count[n[2]] = used + 1
		out.append([n[2], used, n[1], n[3], gain_at(n[0], n[4])])
	return out


static func _nearer(a: Array, b: Array) -> bool:
	if (a[2] == CAT_TIMED_DOOR) != (b[2] == CAT_TIMED_DOOR):
		return a[2] == CAT_TIMED_DOOR
	if not is_equal_approx(a[0], b[0]):
		return a[0] < b[0]
	if a[1] != b[1]:
		return a[1] < b[1]
	return String(a[2]) < String(b[2])


## After a tick: picks the loops from what the sim shows.
func update(reader: WorldReader) -> void:
	if _slots.is_empty():
		return
	var from := reader.player_pos()
	var emitters: Array = []
	var maxes := _max_dists()
	var enemy_reach: float = maxes.get(CAT_ENEMY, DEFAULT_MAX_DIST)
	var reach2 := enemy_reach * enemy_reach
	for i in reader.pickup_count():
		emitters.append([CAT_ITEM, reader.pickup_id(i), reader.pickup_pos(i)])
	for i in reader.reward_count():
		emitters.append([CAT_CHEST, reader.reward_id(i), reader.reward_pos(i)])
	if reader.has_cracked_wall() and not reader.crack_broken():
		emitters.append([CAT_CRACK, 0, reader.crack_door_center()])
	if maxes.has(CAT_TIMED_DOOR) and _guide_to_timed_door(reader, from):
		var door := reader.timed_door_center()
		var reach: float = maxes[CAT_TIMED_DOOR]
		for i in reader.timed_switch_count():
			var button := reader.interactable_pos(reader.timed_switch_entry(i))
			reach = maxf(reach, door.distance_to(button) / TIMED_SWITCH_RANGE_SHARE)
		maxes[CAT_TIMED_DOOR] = reach
		emitters.append([CAT_TIMED_DOOR, 0, door])
	# Each portal grows independently. Proximity never changes the route.
	if not reader.ascension_floor() and reader.route_taken() < 0:
		if reader.portal_form_progress(WorldReader.ROUTE_NORMAL) >= 0.87:
			emitters.append([CAT_GATE, 0, reader.portal_pos()])
		if reader.portal_form_progress(WorldReader.ROUTE_DEEP) >= 0.21:
			emitters.append([CAT_ABYSS, 0, reader.deep_portal_pos()])
	var ids := reader.actor_ids_column()
	var teams := reader.actor_teams_column()
	var dead := reader.actor_dead_column()
	var xs := reader.actor_pos_x_column()
	var ys := reader.actor_pos_y_column()
	for i in ids.size():
		if teams[i] != WorldReader.TEAM_ENEMY or dead[i] == 1:
			continue
		var at := Vector2(xs[i], ys[i])
		if from.distance_squared_to(at) < reach2:
			emitters.append([CAT_ENEMY, ids[i], at])
	for s: Dictionary in _slots.values():
		s["target"] = 0.0
	for c: Array in plan(from, emitters, maxes):
		var s: Dictionary = _slots.get(_key(c[0], c[1]))
		if s == null:
			continue
		s["target"] = c[4]
		(s["player"] as AudioStreamPlayer3D).position = SimPlane.to_3d(c[3], SimPlane.CORE_HEIGHT)


## Guide the player to a door opened by its two switches for this attempt.
## Crossing into the room consumes the guide even if the countdown is still running.
func _guide_to_timed_door(reader: WorldReader, from: Vector2) -> bool:
	if reader.timed_door_state() != WorldReader.TIMED_OPEN or AudioEvents.switch_mask(reader) != 3:
		return false
	if reader.timed_open_tick() != _timed_open_tick:
		_timed_open_tick = reader.timed_open_tick()
		_timed_entered = false
	if reader.floor_room_of(from) == reader.timed_room():
		_timed_entered = true
	return not _timed_entered


## Every frame: moves each loop's gain toward its target and starts or stops its player.
func advance(delta: float) -> void:
	for key: String in _slots:
		var s: Dictionary = _slots[key]
		var goal: float = 0.0 if quiet else s["target"]
		var g := move_toward(s["gain"], goal, GAIN_RATE * delta)
		s["gain"] = g
		var p: AudioStreamPlayer3D = s["player"]
		if g <= SILENT_GAIN:
			if p.playing:
				p.stop()
			continue
		var cue: AudioCueDefinition = s.cue
		p.volume_db = cue.volume_db + linear_to_db(g)
		if not p.playing and p.is_inside_tree():
			p.stream = _bank.looped_stream(cue.id, cue)
			if p.stream != null:
				p.play()


## All loops off at once (a floor is left).
func silence() -> void:
	_timed_open_tick = -1
	_timed_entered = false
	for s: Dictionary in _slots.values():
		s["target"] = 0.0
		s["gain"] = 0.0
		(s["player"] as AudioStreamPlayer3D).stop()


## The gain loop `slot` of `category` has now (0 when silent): tests read what is heard.
func gain_of(category: StringName, slot: int) -> float:
	var s: Dictionary = _slots.get(_key(category, slot), {})
	return float(s.get("gain", 0.0))


## How many loops of `category` are audible now.
func audible(category: StringName) -> int:
	var n := 0
	for k in MAX_PER_CATEGORY:
		n += 1 if gain_of(category, k) > SILENT_GAIN else 0
	return n


func _max_dists() -> Dictionary:
	var out := {}
	for cat in CATEGORIES:
		var cue: AudioCueDefinition = _cues.get(CUE_OF[cat])
		if cue != null:
			out[cat] = cue.max_dist
	return out


static func _key(category: StringName, slot: int) -> String:
	return "%s/%d" % [category, slot]
