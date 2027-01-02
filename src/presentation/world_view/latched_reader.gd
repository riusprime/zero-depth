class_name LatchedReader
extends WorldReader
## The world views' reader. The views sync once a rendered frame
## (SimDriver.frame_ticked), and a frame that falls behind runs several ticks. What the sim shows for one tick only,
## and keeps in no log, is noted here on every tick (`note`, from WorldViewRoot.note_tick on SimDriver.ticked) and
## shown to the next sync (`settle`), so a view sees it once, as it did when it synced every tick:
## - shot_fired: a Gun shot in any tick since the last sync (the sim's is true for the shot's own tick only).
## - actor_state: an actor that was STATE_ACTIVE in a tick since the last sync reads STATE_ACTIVE once (most enemy
##   strikes are active one tick: the avatars' strike motions, the tracers and the boss attack cues key on it).
## Views with the same event cursor share a read-only slice until the next sync. Everything else reads
## the latest tick. Presentation only (EI-07): it reads the World through WorldReader and decides nothing.
## telegraph(i) is read by several views in one sync (the telegraphs, the enemy models' windups, the
## elites, the lobs, the bosses' cues): each actor's is worked out once per tick and handed to them all, until the
## next tick, note or settle (a Playground edit syncs through settle). Callers only read it.
## v0.10.5 W3-Q7 (owner playtest, 2026-11-05: the fireball bolt "appears at some spots and flickers", "lags or
## sticks"): the shot views draw a shot between its place at the last sync and its place now, by the frame's fraction
## of the latest tick. A frame that ran two ticks or more put it up to a tick or more behind (a Gun bolt ~0.3 m), then
## the next frame caught up: it stuttered whenever the game ran under 60 fps. Each tick's shot places are noted, and
## projectile_pos_before(id) gives the place at the tick before the latest for such a frame, so the shot is drawn
## between the last two ticks as on a one-tick frame.
## The same for the actors (the hero, the enemies, the elites, the bosses), whose nodes Godot's physics
## interpolation moved from where the last sync put them: each tick's actor places are noted, and actor_pos_before(i)
## gives actor i's place at the tick before the latest for such a frame (ActorViews starts the interpolation there).

## Which form draws each projectile (projectile_is_bomb, _dart, …) is asked by most shot views for every shot in one
## sync, and each answer looks the shot's spec up by name: each projectile's answers are kept, as bits, until the
## world may have changed (_kind_known).
const KIND_BOMB := 1
const KIND_PELLET := 2
const KIND_DISC := 4
const KIND_DART := 8
const KIND_VOID := 16
const KIND_WAVE := 32
const KIND_WISP := 64
## Includes special shots and shards. Used by overlays that read every friendly spec.
const ALL_PLAYER := 128
## Off only for the frame probe's before/after (--ab=no_kind_memo): every call asks the sim.
static var keep_kinds := true

## IDs hidden only after a completed Heart volley. Old and newly fired shots may share a slot.
var swallowed := {}
var _shots := 0
var _shot_heading := 0
var _shot_origin := Vector2.ZERO
var _active := {}
## What this sync shows (set by `settle`).
var _shot := false
var _struck := {}
var _tg := {}
var _tg_tick := -1
## The shots (id, place) at the latest tick and the one before, the ticks noted since the last sync,
## whether this sync's frame ran two or more, and the earlier tick's places by id (made at its first ask).
var _last_ids := PackedInt32Array()
var _last_xs := PackedFloat32Array()
var _last_ys := PackedFloat32Array()
var _was_ids := PackedInt32Array()
var _was_xs := PackedFloat32Array()
var _was_ys := PackedFloat32Array()
var _ticks := 0
var _multi := false
var _was := {}
var _was_made := false
## The actors (id, place) at the latest tick and the one before, and the earlier tick's places by id.
var _a_last_ids := PackedInt32Array()
var _a_last_xs := PackedFloat32Array()
var _a_last_ys := PackedFloat32Array()
var _a_was_ids := PackedInt32Array()
var _a_was_xs := PackedFloat32Array()
var _a_was_ys := PackedFloat32Array()
var _a_was := {}
var _a_was_made := false
var _event_end := -1
var _event_slices := {}
var _routes := {}
var _route_tick := -1
var _route_count := -1
var _kind_tick := -1
var _kind_asked := PackedInt32Array()
var _kind_is := PackedInt32Array()


func _init(r: WorldReader) -> void:
	super(r._w)


## Every tick, after the world stepped. The places are kept as the sim's columns (copied whole, not read an actor
## at a time); the earlier tick's places by id are built only when a sync asks for them.
func note() -> void:
	_tg.clear()
	_kind_drop()
	if super.shot_fired():
		_shots += 1
		_shot_heading = super.aim_angle()
		_shot_origin = super.player_pos()
	for i in indices_in_state(STATE_ACTIVE):
		_active[super.actor_id(i)] = true
	_ticks += 1
	_was_ids = _last_ids
	_was_xs = _last_xs
	_was_ys = _last_ys
	_last_ids = projectile_ids()
	_last_xs = projectile_xs()
	_last_ys = projectile_ys()
	_a_was_ids = _a_last_ids
	_a_was_xs = _a_last_xs
	_a_was_ys = _a_last_ys
	_a_last_ids = actor_ids()
	_a_last_xs = actor_xs()
	_a_last_ys = actor_ys()


## At the start of each sync: the one-tick facts of the ticks noted since the last sync. A sync with no tick noted
## (a test, the Playground's edit, the first sync) reads the latest tick only.
func settle() -> void:
	_tg.clear()
	_kind_drop()
	_shot = _shots > 0
	_shots = 0
	_struck = _active
	_active = {}
	_multi = _ticks >= 2
	_ticks = 0
	_was_made = false
	_a_was_made = false


## Shot `id`'s place at the tick before the latest when this sync's frame ran two ticks or more (the
## shot views draw it from there); null on a one-tick frame (the last sync's place is that tick's) or for a shot that
## was not flying then.
func projectile_pos_before(id: int) -> Variant:
	if not _multi:
		return null
	if not _was_made:
		_was_made = true
		_was.clear()
		for k in _was_ids.size():
			_was[_was_ids[k]] = Vector2(_was_xs[k], _was_ys[k])
	return _was.get(id)


## A pooled projectile can take a different slot when a neighbour disappears.
## Seed interpolation after placement, preserving the mesh's offset from the shot.
static func seed_shot(
	node: Node3D, reader: LatchedReader, id: int, pos: Vector2, fresh: bool
) -> void:
	if not node.is_physics_interpolated_and_enabled():
		return
	var before: Variant = reader.projectile_pos_before(id) if reader != null else null
	if before != null and before != pos:
		var target := node.global_position
		node.global_position = target + SimPlane.to_3d(Vector2(before) - pos, 0.0)
		node.reset_physics_interpolation()
		node.global_position = target
	elif fresh:
		node.reset_physics_interpolation()


func has_previous_tick() -> bool:
	return _multi


## Actor i's place at the tick before the latest when this sync's frame ran two ticks or more (its
## node's interpolation starts there); null on a one-tick frame or for an actor that was not there then.
func actor_pos_before(i: int) -> Variant:
	if not _multi:
		return null
	if not _a_was_made:
		_a_was_made = true
		_a_was.clear()
		for k in _a_was_ids.size():
			_a_was[_a_was_ids[k]] = Vector2(_a_was_xs[k], _a_was_ys[k])
	return _a_was.get(super.actor_id(i))


func shot_fired() -> bool:
	return _shot or super.shot_fired()


## A render frame can include a firing tick followed by a turn. Keep the muzzle
## and hand flash with the volley that actually left the weapon.
static func shot_heading(reader: WorldReader) -> int:
	if reader is LatchedReader and reader._shot:
		return reader._shot_heading
	return reader.aim_angle()


static func shot_origin(reader: WorldReader) -> Vector2:
	if reader is LatchedReader and reader._shot:
		return reader._shot_origin
	return reader.player_pos()


func actor_state(i: int) -> int:
	var s := super.actor_state(i)
	if _struck.is_empty() or s == STATE_ACTIVE:
		return s
	return STATE_ACTIVE if _struck.has(super.actor_id(i)) else s


func telegraph(i: int) -> Dictionary:
	var t := tick()
	if t != _tg_tick:
		_tg.clear()
		_tg_tick = t
	var tg: Variant = _tg.get(i)
	if tg == null:
		tg = super.telegraph(i)
		_tg[i] = tg
	return tg


func projectile_is_bomb(i: int) -> bool:
	var k := _kind_known(i, KIND_BOMB)
	return k == 1 if k >= 0 else _kind_note(i, KIND_BOMB, super.projectile_is_bomb(i))


func projectile_is_pellet(i: int) -> bool:
	var k := _kind_known(i, KIND_PELLET)
	return k == 1 if k >= 0 else _kind_note(i, KIND_PELLET, super.projectile_is_pellet(i))


func projectile_is_disc(i: int) -> bool:
	var k := _kind_known(i, KIND_DISC)
	return k == 1 if k >= 0 else _kind_note(i, KIND_DISC, super.projectile_is_disc(i))


func projectile_is_dart(i: int) -> bool:
	var k := _kind_known(i, KIND_DART)
	return k == 1 if k >= 0 else _kind_note(i, KIND_DART, super.projectile_is_dart(i))


func projectile_is_void(i: int) -> bool:
	var k := _kind_known(i, KIND_VOID)
	return k == 1 if k >= 0 else _kind_note(i, KIND_VOID, super.projectile_is_void(i))


func projectile_is_wave(i: int) -> bool:
	var k := _kind_known(i, KIND_WAVE)
	return k == 1 if k >= 0 else _kind_note(i, KIND_WAVE, super.projectile_is_wave(i))


func projectile_is_wisp(i: int) -> bool:
	var k := _kind_known(i, KIND_WISP)
	return k == 1 if k >= 0 else _kind_note(i, KIND_WISP, super.projectile_is_wisp(i))


## 1 or 0 when projectile i's answer to `bit` is known for the world as it is now, -1 when it must be asked. The
## answers are dropped whenever the world may have changed: a new tick, a note or a settle.
func _kind_known(i: int, bit: int) -> int:
	if not keep_kinds:
		return -1
	if _w.tick != _kind_tick or _kind_asked.size() != _w.projectiles.size():
		_kind_tick = _w.tick
		_kind_asked.resize(_w.projectiles.size())
		_kind_asked.fill(0)
		_kind_is.resize(_w.projectiles.size())
		_kind_is.fill(0)
	if (_kind_asked[i] & bit) == 0:
		return -1
	return 1 if (_kind_is[i] & bit) != 0 else 0


func _kind_note(i: int, bit: int, yes: bool) -> bool:
	if not keep_kinds:
		return yes
	_kind_asked[i] |= bit
	if yes:
		_kind_is[i] |= bit
	return yes


func _kind_drop() -> void:
	_kind_tick = -1
	_route_tick = -1
	_event_slices.clear()


## A new event between syncs also invalidates the slices, including same-tick edits.
func events_since(after_seq: int) -> Array[SimEvent]:
	var end := last_event_seq()
	if end != _event_end:
		_event_end = end
		_event_slices.clear()
	if not _event_slices.has(after_seq):
		var events := super.events_since(after_seq)
		events.make_read_only()
		_event_slices[after_seq] = events
	return _event_slices[after_seq]


## Ordered indices for a specialized view, or zero for the common bolt layer.
## Only spec-derived flags are shared. Shrapnel and Wisp repeat tags belong to individual shots.
static func shots(reader: WorldReader, kind: int) -> PackedInt32Array:
	var latched := reader as LatchedReader
	if latched == null or not keep_kinds:
		var result := PackedInt32Array()
		for i in reader.projectile_count():
			if reader.projectile_team(i) != 0:
				continue
			if latched != null and latched.swallowed.has(reader.projectile_id(i)):
				continue
			if kind == ALL_PLAYER:
				result.append(i)
				continue
			var bits := _flags(reader, i)
			if (kind == 0 and bits == 0 and not reader.projectile_is_shard(i)) or bits & kind:
				result.append(i)
		return result
	if latched._route_tick != latched._w.tick or latched._route_count != reader.projectile_count():
		latched._route_shots()
	return latched._routes[kind]


static func _flags(reader: WorldReader, i: int) -> int:
	var bits := KIND_BOMB if reader.projectile_is_bomb(i) else 0
	if reader.projectile_is_pellet(i):
		bits |= KIND_PELLET
	if reader.projectile_is_disc(i):
		bits |= KIND_DISC
	if reader.projectile_is_dart(i):
		bits |= KIND_DART
	if reader.projectile_is_void(i):
		bits |= KIND_VOID
	if reader.projectile_is_wave(i):
		bits |= KIND_WAVE
	return bits


func _route_shots() -> void:
	_route_tick = _w.tick
	_route_count = projectile_count()
	var kinds := [KIND_BOMB, KIND_DISC, KIND_DART, KIND_PELLET]
	for kind: int in kinds:
		_routes[kind] = PackedInt32Array()
	_routes[0] = PackedInt32Array()
	_routes[ALL_PLAYER] = PackedInt32Array()
	var by_spec := {}
	var teams := projectile_team_column()
	var exclude := not swallowed.is_empty()
	for i in _route_count:
		if teams[i] != 0:
			continue
		if exclude and swallowed.has(projectile_id(i)):
			continue
		_routes[ALL_PLAYER].append(i)
		var key := projectile_spec_key(i)
		var bits: int = by_spec.get(key, -1)
		if bits < 0:
			bits = _flags(self, i)
			by_spec[key] = bits
		if bits == 0:
			if not projectile_is_shard(i):
				_routes[0].append(i)
		else:
			for kind: int in kinds:
				if bits & kind:
					_routes[kind].append(i)
