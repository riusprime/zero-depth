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
