class_name ForgottenRoom
extends RefCounted
## A Void visit replaces the shop independently of its odd-floor cadence.
## A previous save keeps the exact layout it was standing in, even after re-saving.


static func eligible(run: RunState) -> bool:
	return (
		run != null
		and run.is_void()
		and not run.final_fight
		and run.challenge_id == &""
		and run.run_floor() >= run.forgotten_from
		and run.run_floor() >= run.exploration_from
		and run.floor_index in [2, 3, 4]
	)


## Stage the gathering close to the threshold, including in long halls.
## A rare through-room uses the nearest doorway when the player enters.
static func focus(f: FloorLayout, room: int, from: Vector2) -> Vector2:
	var rect := f.rooms[room]
	var nearest := 1.0e20
	var point := rect.get_center()
	for d in ArenaRooms.doors_of(f, room):
		var dist := Kin.length(f.door_centers[d] - from)
		if dist >= nearest:
			continue
		nearest = dist
		var inward := Kin.dir(f.door_angles[d]) * (1 if f.door_rooms[d].y == room else -1)
		var start := f.door_centers[d] + inward * (f.door_depths[d] * 0.5 + 0.6)
		var delta := rect.get_center() - start
		point = start + Kin.dir(Kin.angle_of(delta)) * clampf(Kin.length(delta), 3.5, 5.25)
	var safe := rect.grow(-2.2)
	return point.clamp(safe.position, safe.end)


static func reserve(f: FloorLayout) -> void:
	f.forgotten_floor = true
	if f.pillar_rooms.size() != VoidPillars.COUNT:
		return
	var rng := RngStream.derive(f.seed_value, "map:forgotten")
	var candidates := Events._shuffled(rng, ArenaRooms.candidates(f))
	var best := -1
	var rank := -1
	for room in candidates:
		var size := f.rooms[room].size
		if room == f.landmark_room or minf(size.x, size.y) < 6.0:
			continue
		if not accessible(f, room, PackedInt32Array([f.overrun_room])):
			continue
		# Prefer a compact dead end with enough room for both combatants.
		# The shuffled order breaks ties without touching map, combat or loot RNG.
		var score := 4 if f.neighbours(room).size() == 1 else 0
		if minf(size.x, size.y) >= 8.0:
			score += 2
		if maxf(size.x, size.y) <= 23.0:
			score += 1
		if score > rank:
			best = room
			rank = score
	if best < 0:
		return
	f.forgotten_room = best
	CurseRoom.clear_interior(f, best, &"forgotten")
	f.spawn_points[best] = PackedVector2Array()
	for i in range(f.item_rooms.size() - 1, -1, -1):
		if f.item_rooms[i] == best:
			f.item_rooms.remove_at(i)
			f.item_spots.remove_at(i)


## Both walks matter. The chamber itself must be approachable without a fight,
## and declining it must leave the entire charge route open.
static func accessible(f: FloorLayout, room: int, blocked: PackedInt32Array) -> bool:
	if room < 0 or LockdownRooms.reached(f, blocked)[room] == 0:
		return false
	var shut := blocked.duplicate()
	shut.append(room)
	var reach := LockdownRooms.reached(f, shut)
	for pillar in f.pillar_rooms:
		if reach[pillar] == 0:
			return false
	return reach[f.boss_host_room] == 1 and reach[f.boss_room] == 1
