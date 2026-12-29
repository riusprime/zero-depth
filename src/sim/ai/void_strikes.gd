class_name VoidStrikes
extends RefCounted
## The native attack clock invokes lock once at windup and strike on contact. The attack centres
## live in the actor's existing lock fields, so a save during a windup keeps exactly the same tells.

const K := ActorStore.Kind
const CLEARANCE_M := 0.02
const FIST_M := 0.34


static func lock(w: World, i: int, t: EnemyTable) -> void:
	var a := w.actors
	var goal := w.player_pos()
	var delta := goal - a.pos(i)
	var aim := Kin.angle_of(delta)
	a.lock_len[i] = 0.0
	if a.kinds[i] == K.VOID_STALKER:
		goal = _landing(w, a.pos(i), aim, Kin.length(delta), a.radius[i], a.radius[0])
	else:
		# One fist threatens the old player position. Space the other far enough to leave a
		# clear lane between them. Switch sides at cover, never squash the escape lane.
		var side := 1024 if a.ids[i] % 2 == 0 else -1024
		for offset: int in [side, -side, side * 3 / 2, -side * 3 / 2, 2048, 0]:
			var angle := (aim + offset) & 4095
			var second := goal + Kin.dir(angle) * t.root_spread_m
			if EnemyAi.clear_run(w, goal, angle, t.root_spread_m, FIST_M) < t.root_spread_m:
				continue
			if w.solids.blocks(goal, second, FIST_M):
				continue
			a.lock_a[i] = angle
			a.lock_len[i] = t.root_spread_m
			break
	a.lock_x[i] = goal.x
	a.lock_y[i] = goal.y


## A stride stops just short of touching. A nearby player may therefore be hit without the
## stalker moving. Sweep against cover and solid interactables only when the attack locks.
static func _landing(
	w: World, start: Vector2, aim: int, distance: float, body: float, hero: float
) -> Vector2:
	var reach := maxf(0.0, distance - body - hero)
	var stride := EnemyAi.clear_run(w, start, aim, reach, body)
	if w.solids.blocks(start, start + Kin.dir(aim) * stride, body):
		var minimum := 0.0
		for step in 9:
			var mid := (minimum + stride) * 0.5
			if w.solids.blocks(start, start + Kin.dir(aim) * mid, body):
				stride = mid
			else:
				minimum = mid
		stride = minimum
	return start + Kin.dir(aim) * maxf(0.0, stride - CLEARANCE_M)


static func centers(a: ActorStore, i: int) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(a.lock_x[i], a.lock_y[i])])
	if a.kinds[i] == K.VOID_KNIGHT and a.lock_len[i] > 0.0:
		out.append(out[0] + Kin.dir(a.lock_a[i]) * a.lock_len[i])
	return out


static func warning(w: World, i: int, progress: int) -> Dictionary:
	var a := w.actors
	var radius := w.enemy_table(a.kinds[i]).strike_radius_m
	var out := {"ground": true, "radius": radius, "progress": progress}
	if a.kinds[i] == K.VOID_STALKER:
		out.merge({"shape": &"disc", "center": Vector2(a.lock_x[i], a.lock_y[i])})
	else:
		out.merge({"shape": &"discs", "centers": centers(a, i)})
	return out


static func strike(w: World, i: int, t: EnemyTable, p: Vector2, pr: float) -> void:
	var a := w.actors
	if a.state_t[i] != 0:
		return
	var targets := centers(a, i)
	if a.kinds[i] == K.VOID_STALKER:
		# A knockback or closing door during windup may have broken the original path.
		var start := a.pos(i)
		var goal := targets[0]
		for k in w.walls_along(start, goal, a.radius[i]):
			if Collide.sweep_vs_obb(start, goal, a.radius[i], w.walls[k]) >= 0.0:
				return
		if w.solids.blocks(start, goal, a.radius[i]):
			return
		a.set_pos(i, goal)
	for center in targets:
		if AttackShapes.disc_touches(center, t.strike_radius_m, p, pr):
			EnemyAi.hit_player(w, i, t.damage, SimEvent.TAG_AREA, center)
			return  # Both fists are one cast. A single hero can only take one hit.


## Three attacks that commit to a point as soon as the tell starts. Use
## the normal lock columns so they resume on the same lane after Continue.
static func lock_crossing(w: World, i: int, t: EnemyTable) -> void:
	var a := w.actors
	var origin := a.pos(i)
	a.lock_x[i] = origin.x
	a.lock_y[i] = origin.y
	if a.kinds[i] == K.VOID_RAY:
		# The native charge already clips to walls. Shorten it at a shop or
		# other solid as well. A fixed heading makes a sidestep sufficient.
		var end := _landing(w, origin, a.lock_a[i], a.lock_len[i] + a.radius[i], a.radius[i], 0.0)
		a.lock_len[i] = Kin.length(end - origin)
	elif a.kinds[i] == K.VOID_WEAVER:
		var target := w.player_pos() - origin
		a.lock_a[i] = Kin.angle_of(target)
		a.lock_len[i] = Kin.length(target)
		a.pick[i] = 0
		for k in 2:
			if _open(w, origin, _socket(a, i, t, k), t.bolt_radius_m):
				a.pick[i] |= 1 << k


static func _open(w: World, start: Vector2, dest: Vector2, r: float) -> bool:
	return w.wall_entry(start, dest, r) < 0.0 and not w.solids.blocks(start, dest, r)


## The Ray's native step is shorter than its radius. Stop if a new obstacle
## closes the lane. The native contact pass still owns the single hit.
static func dive_step(w: World, i: int) -> void:
	var a := w.actors
	var old := Vector2(a.lock_x[i], a.lock_y[i])
	var next := a.pos(i)
	if not _open(w, old, next, a.radius[i]):
		a.set_pos(i, old)
		a.lock_len[i] = 0.0
		return
	a.lock_x[i] = next.x
	a.lock_y[i] = next.y


static func _socket(a: ActorStore, i: int, t: EnemyTable, k: int) -> Vector2:
	var side := (a.lock_a[i] + (1024 if k == 1 else -1024)) & 4095
	return Vector2(a.lock_x[i], a.lock_y[i]) + Kin.dir(side) * t.root_spread_m


## Both the warning and the shot use this same origin and quantized heading.
## A shutter can cancel a bow, but opening one can never add an untold shot.
static func _weave(w: World, i: int, t: EnemyTable) -> Array[Obb]:
	var a := w.actors
	var origin := Vector2(a.lock_x[i], a.lock_y[i])
	var aim := origin + Kin.dir(a.lock_a[i]) * a.lock_len[i]
	var lanes: Array[Obb] = []
	for k in 2:
		if (a.pick[i] & (1 << k)) == 0:
			continue
		var from := _socket(a, i, t, k)
		var r := t.bolt_radius_m
		if not _open(w, origin, from, r):
			continue
		var angle := Kin.angle_of(aim - from)
		var length := EnemyAi.clear_run(w, from, angle, t.bolt_life_ticks * t.bolt_speed, r)
		if length > r:
			lanes.append(AttackShapes.lane(from, angle, length, r))
	return lanes


static func crossing(w: World, i: int, progress: int) -> Dictionary:
	var a := w.actors
	var t := w.enemy_table(a.kinds[i])
	var out := {"ground": true, "progress": progress}
	if a.kinds[i] == K.VOID_BLOOM:
		(
			out
			. merge(
				{
					"shape": &"ring",
					"center": Vector2(a.lock_x[i], a.lock_y[i]),
					"inner": t.strike_radius_m,
					"outer": t.slam_radius_m,
				}
			)
		)
	else:
		out.merge({"shape": &"lanes", "obbs": _weave(w, i, t)})
	return out


static func release(w: World, i: int, t: EnemyTable, p: Vector2, pr: float) -> void:
	var a := w.actors
	if a.state_t[i] != 0:
		return
	if a.kinds[i] == K.VOID_BLOOM:
		var center := Vector2(a.lock_x[i], a.lock_y[i])
		if AttackShapes.ring_touches(center, t.strike_radius_m, t.slam_radius_m, p, pr):
			EnemyAi.hit_player(w, i, t.damage, SimEvent.TAG_AREA, center)
		return
	for lane in _weave(w, i, t):
		w.queue_projectile(
			a.ids[i],
			ActorStore.TEAM_ENEMY,
			lane.center - lane.axis_u * lane.half.x,
			lane.axis_u * t.bolt_speed,
			EnemyAi.powered(w, i, t.damage),
			t.bolt_radius_m,
			t.bolt_life_ticks,
			SimEvent.TAG_PROJECTILE
		)
