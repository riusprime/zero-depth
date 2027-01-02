class_name RoomDevices
extends RefCounted
## One-shot combat props. Entry state is zero while ready, then elapsed
## simulation frames + 1 and finally -1. Pauses never advance a windup.
const MAX_ROOMS := 3
const ROOT_DELAY := 48
const PIN_TICKS := 120
const BELL_DELAY := 30
const WAVE_TICKS := 30
const WAVE_M := 9.0
const DRUM_SPEED := 0.20
const DRUM_RADIUS := 0.55
const DRUM_DAMAGE := 38
const K := Interactables.Kind
const THEMES := {&"wispwood": K.ROOTS, &"belfry": K.BELL, &"hanging_market": K.CARGO}


static func setup(w: World, biome: StringName) -> void:
	var f := w.floor_layout
	var r := w.interactables
	if not THEMES.has(biome) or not r.devices.is_empty() or f == null or w.approach != null:
		return
	var avoid := Secrets.avoid_spots(w)
	avoid.append_array(f.item_spots)
	avoid.append_array(r.pos)
	if w.breakables != null:
		avoid.append_array(w.breakables.pos)
	var kind: int = THEMES[biome]
	# Give the signature room first choice of a usable lane. Then the entrance
	# and the contained combat rooms take the remaining opportunities.
	var near := f.neighbours(f.start_room)
	var rooms := near.slice(0, 1)
	if f.landmark_room >= 0 and f.landmark_room != f.start_room:
		rooms.insert(0, f.landmark_room)
	rooms.append_array(f.arena_rooms)
	rooms.append_array(f.lockdown_rooms)
	for i in f.room_count():
		rooms.append(i)
	var seen := {}
	for room in rooms:
		if seen.has(room) or room >= f.spawn_points.size():
			continue
		seen[room] = true
		if (
			room
			in [
				f.start_room,
				f.boss_room,
				f.boss_host_room,
				f.shop_room,
				f.portal_room,
				f.curse_room,
				f.rune_room,
				f.rune_host,
				f.timed_room,
				f.timed_host,
				f.crack_room,
				f.crack_host,
				f.purple_room,
				f.heart_room
			]
		):
			continue
		if (f.purpose_of(room) != &"" and room != f.landmark_room) or room in f.timed_switch_rooms:
			continue
		var site := _site(w, room, avoid, kind)
		if site.is_empty():
			continue
		place(w, kind, room, site[0], site[1])
		if r.devices.size() == MAX_ROOMS:
			return


## A clear, reachable spot against existing masonry with a useful lane
## facing in. No generated map, spawn list or RNG stream is changed.
static func _site(w: World, room: int, avoid: PackedVector2Array, kind: int) -> PackedVector2Array:
	var f := w.floor_layout
	var area := f.rooms[room].grow(-1.1)
	var doors := f.door_approaches(room)
	var best := -1.0
	var result := PackedVector2Array()
	for p in f.spawn_points[room]:
		if not area.has_point(p) or not _clear(p, doors, 2.4) or not _clear(p, avoid, 2.5):
			continue
		var aim := area.get_center() - p
		var dist := Kin.length(aim)
		if dist < 2.3:
			continue
		var dir := Kin.dir(Kin.angle_of(aim))
		var goal := _stop(w, p, p + dir * 8.0, DRUM_RADIUS)
		var reach := Kin.length(goal - p)
		if reach < (4.5 if kind == K.CARGO else 2.5):
			continue
		var edge := _stop(w, p, p - dir * 2.1, 0.45)
		var gap := Kin.length(edge - p)
		if gap < 0.25:
			continue
		var score := reach - 1.65 * gap
		if score > best:
			result = PackedVector2Array([p, goal])
			best = score
	return result


static func _clear(p: Vector2, spots: PackedVector2Array, gap: float) -> bool:
	for q in spots:
		if (q - p).length_squared() < gap * gap:
			return false
	return true


static func _stop(w: World, a: Vector2, b: Vector2, radius: float) -> Vector2:
	var fraction := 1.0
	for k in w.walls_along(a, b, radius):
		var hit := Collide.sweep_vs_obb(a, b, radius, w.walls[k])
		if hit >= 0.0:
			fraction = minf(fraction, maxf(0.0, hit - 0.002))
	return a.lerp(b, fraction)


static func place(w: World, kind: int, room: int, pos: Vector2, goal: Vector2) -> void:
	var r := w.interactables
	var slot := r.add(kind, pos, 1.95, room)
	w.solids.add_square(Solids.Kind.ROOM_DEVICE, room, pos, 0.42)
	if kind == K.ROOTS:
		goal = pos.move_toward(goal, 2.6)
	r.devices.append(
		{"slot": slot, "goal": goal, "targets": PackedInt32Array(), "pins": PackedVector2Array()}
	)


## After steering, before wall resolution and the projectile sweep.
static func advance(w: World) -> void:
	var r := w.interactables
	for site in r.devices:
		var i: int = site.slot
		if r.state[i] <= 0:
			continue
		var age := r.state[i] - 1
		var done := true
		if w.boss_id < 0:
			match r.kind[i]:
				K.ROOTS:
					done = _roots(w, site, age)
				K.BELL:
					done = _bell(w, i, age)
				K.CARGO:
					done = _cargo(w, site, age)
		r.state[i] = -1 if done else r.state[i] + 1
		if done:
			site.targets.clear()
			site.pins.clear()


static func _eligible(w: World, j: int, slot: int) -> bool:
	var a := w.actors
	return (
		a.teams[j] == ActorStore.TEAM_ENEMY
		and a.dead[j] == 0
		and a.invuln[j] == 0
		and not BossAi.is_boss_kind(a.kinds[j])
		and w.floor_layout.room_of(a.pos(j)) == w.interactables.ref[slot]
	)


## Keep feet still without inflicting freeze or suspending an attack.
static func _roots(w: World, site: Dictionary, age: int) -> bool:
	if age >= ROOT_DELAY + PIN_TICKS:
		return true
	var a := w.actors
	var center: Vector2 = site.goal
	if age == ROOT_DELAY:
		for j in range(1, a.size()):
			if not _eligible(w, j, site.slot) or EliteAi.is_elite_kind(a.kinds[j]):
				continue
			if (a.pos(j) - center).length_squared() <= 9.0 and w.sees(center, a.pos(j)):
				site.targets.append(a.ids[j])
				site.pins.append(a.pos(j))
	for k in site.targets.size():
		var j := a.index_of(site.targets[k])
		if j > 0 and a.dead[j] == 0:
			a.set_pos(j, site.pins[k])
	return false


static func _bell(w: World, i: int, age: int) -> bool:
	if age < BELL_DELAY:
		return false
	if age >= BELL_DELAY + WAVE_TICKS:
		return true
	var center := w.interactables.pos[i]
	var room := w.interactables.ref[i]
	var inside := WAVE_M * (age - BELL_DELAY) / WAVE_TICKS
	var outside := inside + WAVE_M / WAVE_TICKS
	var shots := w.projectiles
	var gone := PackedInt32Array()
	for j in shots.size():
		if shots.team[j] != ActorStore.TEAM_ENEMY:
			continue
		var p := Vector2(shots.pos_x[j], shots.pos_y[j])
		if w.floor_layout.room_of(p) != room:
			continue
		var d := Kin.length(p - center)
		var next := Kin.length(p + Vector2(shots.vel_x[j], shots.vel_y[j]) - center)
		if minf(d - inside, next - outside) <= shots.radius[j]:
			if maxf(d - inside, next - outside) >= -shots.radius[j]:
				gone.append(j)
	if not gone.is_empty():
		shots.remove_sorted(gone)
	return false


static func _cargo(w: World, site: Dictionary, age: int) -> bool:
	var from := w.interactables.pos[site.slot]
	var goal: Vector2 = site.goal
	var p := from.move_toward(goal, age * DRUM_SPEED)
	var step := p.move_toward(goal, DRUM_SPEED)
	var end := _stop(w, p, step, DRUM_RADIUS)
	var a := w.actors
	var lateral := (goal - from).normalized().orthogonal()
	for j in range(1, a.size()):
		if not _eligible(w, j, site.slot) or a.ids[j] in site.targets:
			continue
		var q := a.pos(j)
		var t := Collide.sweep_vs_circle(p, end, DRUM_RADIUS, q, a.radius[j])
		if t < 0:
			continue
		var hit := p.lerp(end, t)
		if not w.sees(hit, q):
			continue
		site.targets.append(a.ids[j])
		var sign_side := 1.0 if (q - hit).dot(lateral) >= 0.0 else -1.0
		var push := _stop(w, q, q + lateral * sign_side * 1.45, a.radius[j])
		var anchored := ElitePatterns.braced(a, j)
		Damage.hit(w, j, DRUM_DAMAGE, 0, 0, w.take_root(), 0, hit, q, &"cargo_drum")
		if not anchored:
			a.set_pos(j, push)
	return end != step or end == goal
