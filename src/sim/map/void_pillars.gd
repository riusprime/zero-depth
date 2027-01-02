class_name VoidPillars
extends RefCounted
## Reserve rooms before optional fights, shrines, puzzles and rewards.
## Room IDs and centres regenerate from the seed. BossFlow owns active progress.

const COUNT := 3
const RADIUS := 2.45
const CHARGE_TICKS := 150
const PAN_TICKS := 118
const HALF := 0.46


static func door_ticks(flow: BossFlow) -> int:
	return BossFlow.DOOR_OPEN_TICKS if flow.pillar_ticks.is_empty() else PAN_TICKS


static func reserve(f: FloorLayout) -> void:
	var rng := RngStream.derive(f.seed_value, "map:void_pillars")
	var pool := Events._shuffled(rng, ArenaRooms.candidates(f))
	# The old Overrun rule only protects a path to the boss. A multi-door
	# Overrun can still cut off a whole side branch. Leave that fight optional.
	var shut := PackedInt32Array([f.boss_room, f.overrun_room])
	var reached := LockdownRooms.reached(f, shut)
	# Keep the arrival hall, shop, exit and boss host intact. Prefer different
	# branches so the route through the three chambers belongs to the player.
	for spread in [true, false]:
		for room in pool:
			if reached[room] == 0 or f.pillar_rooms.has(room):
				continue
			if spread and _adjacent(f, room):
				continue
			f.pillar_rooms.append(room)
			if f.pillar_rooms.size() == COUNT:
				break
		if f.pillar_rooms.size() == COUNT:
			break
	if f.pillar_rooms.size() != COUNT:
		# A modded micro-floor must never leave a permanently locked gate.
		f.pillar_rooms.clear()
		return
	for room in f.pillar_rooms:
		CurseRoom.clear_interior(f, room, &"void_pillar")
		var rect := f.rooms[room]
		var at := rect.get_center()
		# Preserve the number of item spots, including the epic end reward,
		# but keep both the charge circle and every entrance clear.
		var side := 1.0
		for i in f.item_rooms.size():
			if f.item_rooms[i] == room:
				f.item_spots[i] = at + (rect.size * 0.5 - Vector2.ONE * 1.35) * side
				side = -side
		var points := PackedVector2Array()
		for q in f.spawn_points[room]:
			if Kin.length(q - at) > RADIUS + 1.0:
				points.append(q)
		f.spawn_points[room] = points


static func _adjacent(f: FloorLayout, room: int) -> bool:
	for other in f.neighbours(room):
		if f.pillar_rooms.has(other):
			return true
	return false


static func advance(w: World) -> void:
	var b := w.boss_flow
	var f := w.floor_layout
	for i in f.pillar_rooms.size():
		if b.pillar_ticks[i] >= CHARGE_TICKS:
			continue
		var at := f.rooms[f.pillar_rooms[i]].get_center()
		if Kin.length(w.player_pos() - at) > RADIUS:
			continue
		b.pillar_ticks[i] += 1
		if b.pillar_ticks[i] == CHARGE_TICKS:
			b.pillar_lit_tick = w.tick
			if b.pillar_ticks.count(CHARGE_TICKS) == COUNT:
				b.door = BossFlow.Door.OPENING
				b.door_press_tick = w.tick
				CatchUp.read_boss(w)
				# Hold combat for the entire shot. Calm transit uses a HUD cue.
				b.pillar_pan = (
					b.enter_ticks != BossFlow.ENTER_TICKS_CALM
					and w.enemies_near(w.player_pos(), 15.0).is_empty()
					and w.projectiles.size() == 0
				)
		return
