class_name AbyssSafety
extends RefCounted
## Before a commit, find a walk-only path through the actual proposal. This runs
## only on attack selection and again when a ray fixes its aim. Never count on
## a dash, i-frames, a missed shot, a disappearing well or an unearned speed buff.

const M := AbyssState.Move
const STEP := 6
const FOLLOW := 4096
const DIRECTIONS := [-1, FOLLOW, 1024, 3072, 0, 2048, 512, 3584, 1536, 2560]

var obstacles: Array[Obb] = []
var velocities := PackedVector2Array()
var attack: BossAttackTable
var well: BossAttackTable
var limit := 0
var life := 0
var inner := 0.0
var outer := 0.0
var radius := 0.0
var speed := 0.0
var stick := 1.0


static func path(w: World, z: AbyssState) -> PackedVector2Array:
	var test := AbyssSafety.new()
	test._setup(w, z)
	for direction: int in DIRECTIONS:
		var result := test._walk(w, z, direction)
		if not result.is_empty():
			return result
	return PackedVector2Array()


func _setup(w: World, z: AbyssState) -> void:
	attack = z.data(w).attacks[z.attack]
	well = z.data(w).attacks[M.WELLS]
	radius = w.player.radius_m
	inner = z.data(w).radius_m + radius
	outer = z.arena_radius - radius
	var pace := ItemProcs.move_speed(w) * Curses.move_factor(w) * Heat.move_factor(w)
	pace *= Laser.move_factor(w) * BossHazard.move_factor(w)
	# Forecast with the actual stat. A fast build can use a shorter stick to
	# follow the same conservative path as an unupgraded hero.
	speed = pace
	stick = minf(1.0, w.player.move_speed / maxf(0.001, pace))
	var half := Vector2.ONE * z.arena_radius
	for j in w.walls_near(Rect2(z.center - half, 2.0 * half)):
		if Collide.circle_vs_obb(z.center, z.arena_radius, w.walls[j]) != Vector2.ZERO:
			obstacles.append(w.walls[j])
	for j in w.solids.size():
		if w.solids.placed[j] == 0:
			continue
		var box := w.solids.obb(j)
		if Collide.circle_vs_obb(z.center, z.arena_radius, box) != Vector2.ZERO:
			obstacles.append(box)
	if z.attack == M.WELLS:
		limit = well.windup_ticks + 135  # Must finish clear of any remaining pull.
	elif z.attack == M.RAY:
		limit = attack.lock_ticks + attack.active_ticks
	else:
		life = ceili(attack.length_m / attack.speed)
		limit = z.launch_at[-1] - z.clock + life + STEP
		for heading in z.launch_angles:
			velocities.append(Kin.dir(heading) * attack.speed)


## A spiral can be walked by matching its angular speed. Generate ordinary
## stick values so the witness can be replayed with real controller precision.
func walk_input(z: AbyssState, p: Vector2, direction: int) -> Vector2i:
	if direction == -1:
		return Vector2i.ZERO
	var ratio := stick
	var turn := direction
	if direction == FOLLOW:
		var radians := attack.spread * TAU / (4096.0 * attack.gap_ticks)
		ratio = minf(stick, radians * Kin.length(p - z.center) / maxf(0.001, speed))
		turn = 1024
	var angle := (Kin.angle_of(p - z.center) + turn) & 4095
	return Vector2i((Kin.dir(angle) * (ratio * SimTick.MOVE_MAX)).round())


func _walk(w: World, z: AbyssState, direction: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	if direction == FOLLOW and z.attack != M.SPIRAL:
		return points
	var p := z.walker(w)
	var velocity := w.vel
	points.append(p)
	for tick in range(0, limit, STEP):
		var start := p
		var target := Vector2(walk_input(z, p, direction)) / float(SimTick.MOVE_MAX)
		target *= speed / maxf(1.0, Kin.length(target))
		var pace := Kin.length(target)
		var end := mini(tick + STEP, limit)
		for t in range(tick, end):
			var k := (
				w.player.accel_permille if pace > Kin.length(velocity) else w.player.decel_permille
			)
			velocity += (target - velocity) * (k / 1000.0)
			p += velocity + AbyssAttacks.pull(w, z, p, t)
			var delta := p - z.center
			var distance := Kin.length(delta)
			if distance <= 0.001:
				return PackedVector2Array()
			if distance < inner or distance > outer:
				p = z.center + delta * (clampf(distance, inner, outer) / distance)
		if not _safe(z, start, p, tick, end):
			return PackedVector2Array()
		points.append(p)
	for j in z.well_pos.size():
		if z.clock + limit >= z.well_born[j] + well.windup_ticks + well.active_ticks:
			continue
		if Kin.length(z.well_pos[j] - p) < well.radius_m + radius:
			return PackedVector2Array()
	return points


func _safe(z: AbyssState, p: Vector2, q: Vector2, tick: int, end: int) -> bool:
	for box in obstacles:
		if Collide.sweep_vs_obb(p, q, radius, box) >= 0.0:
			return false
	for j in z.well_pos.size():
		var age := z.clock - z.well_born[j]
		if age + end < well.windup_ticks or age + tick >= well.windup_ticks + well.active_ticks:
			continue
		if Collide.sweep_vs_circle(p, q, radius, z.well_pos[j], well.inner_radius_m) >= 0.0:
			return false
	if z.attack == M.RAY:
		return _ray_clear(z, p, q, tick, end)
	if z.launch_at.is_empty() or z.clock + end < z.first_launch:
		return true
	for j in z.launch_at.size():
		var age := z.clock - z.launch_at[j]
		if age + end < 0:
			break  # Launch rows are in time order.
		if age + tick > life:
			continue
		var a := p - z.launch_pos[j] - velocities[j] * maxi(0, age + tick)
		var b := q - z.launch_pos[j] - velocities[j] * mini(life, age + end)
		if Collide.sweep_vs_circle(a, b, radius + 0.06, Vector2.ZERO, attack.radius_m) >= 0.0:
			return false
	return true


func _ray_clear(z: AbyssState, p: Vector2, q: Vector2, tick: int, end: int) -> bool:
	if end < attack.lock_ticks:
		return true
	var first := maxi(0, tick - attack.lock_ticks)
	var last := mini(attack.active_ticks - 1, end - attack.lock_ticks)
	var duration := maxi(1, attack.active_ticks - 1)
	var angle := (z.heading + z.sweep * (first + last) / (duration * 2)) & 4095
	# Angular margin covers every intermediate beam edge in this time slice.
	var arc := absf(z.sweep) * (last - first) * 0.5 / duration + 1.0
	var pad := (attack.length_m * arc * TAU / 4096.0) + 0.04
	var lane := AttackShapes.lane(z.center, angle, attack.length_m, attack.half_width_m)
	return Collide.sweep_vs_obb(p, q, radius + pad, lane) < 0.0
