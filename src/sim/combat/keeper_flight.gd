class_name KeeperFlight
extends RefCounted
## Outbound projectiles use the native sweep. Rewind consumes a bounded
## polyline in reverse, sweeping each segment even on a multi-turn tick.

const MAX_POINTS := 512
const EPS := 0.00001


static func can_home(w: World, i: int) -> bool:
	var meta := KeeperVolley.lane(w, i)
	return (
		meta.is_empty()
		or (not meta.returning and (not meta.shotgun or meta.progress >= 0.25))
		or (meta.disc and meta.returning)
	)


static func spawn(w: World, i: int, meta: Dictionary) -> void:
	var p := w.projectiles
	w.wand_lanes[p.ids[i]] = meta
	p.moves = true
	if meta.child or (meta.echo and meta.velocity <= EPS):
		KeeperPatterns.child_spawn(w, i, meta)
	p.speed[i] = meta.speed * meta.velocity
	meta.lap += p.orbit_t[i]
	meta.orbit_ticks = meta.lap
	var spec := Attacks.projectile_spec(w, i)
	if meta.lap > 0 and spec != null and spec.seekers > 0:
		meta.orbit_ticks = SeekerMods.lap_ticks(w, SeekerMods.mask(spec))
	meta.home = p.home[i]
	meta.hold = p.mine_t[i]
	meta.native_life = p.life[i] - meta.lap - meta.hold
	if meta.disc:
		p.life0[i] = meta.native_life
	if meta.timed and meta.rewind > 0 and not meta.native_return and not meta.mine:
		# Time-limited fields retain their aura lifetime including the return.
		meta.out_ticks = maxi(1, int(meta.native_life) * 2 / 3)
		meta.end_tick = w.tick + p.life[i]


static func _remember(meta: Dictionary, at: Vector2) -> void:
	if not meta.rewind or meta.disc or meta.native_return:
		return
	var path: Array = meta.path
	if path[-1] == at:
		return
	if path.size() >= MAX_POINTS:
		# Keep both endpoints. Typical flights need fewer than 200 points.
		var reduced := [path[0]]
		for j in range(2, path.size(), 2):
			reduced.append(path[j])
		meta.path = reduced
		path = reduced
	path.append(at)


static func _progress(meta: Dictionary, distance: float) -> float:
	var start: float = meta.get("start_progress", 0.0)
	return lerpf(start, 1.0, clampf(distance / maxf(EPS, meta.meters), 0.0, 1.0))


static func contact(w: World, i: int, meta: Dictionary, at: Vector2) -> void:
	if meta.returning:
		return
	var p := w.projectiles
	var distance: float = meta.distance + Kin.length(at - meta.last_pos)
	KeeperVolley.ramp(meta, _progress(meta, distance))
	p.damage[i] = KeeperVolley.estimate(meta)
	meta.direction = Kin.angle_of(Vector2(p.vel_x[i], p.vel_y[i]))


static func steer(w: World, i: int, meta: Dictionary) -> bool:
	var p := w.projectiles
	var at := Vector2(p.pos_x[i], p.pos_y[i])
	if meta.returning:
		if meta.disc:
			return ProjectileMoves.steer(w, i)
		return true
	if meta.get("armed", false):
		# Once planted, the native Mine timer is authoritative. Never reset
		# the remaining life to the flight minimum while it is stationary.
		return true
	var age: int = w.tick - meta.born
	if meta.velocity <= EPS:
		KeeperVolley.ramp(meta, _progress(meta, float(age) / maxi(1, meta.native_life)))
		p.radius[i] = meta.radius * meta.size
		return true
	if age <= meta.lap:
		meta.orbiting = true
		if meta.expansion:
			KeeperVolley.ramp(meta, 0.25 * age / maxi(1, meta.lap))
			p.radius[i] = meta.radius * meta.size
		var native_hold := ProjectileMoves.steer(w, i)
		if meta.accelerator and age <= meta.orbit_ticks:
			# Preserve the lap duration and release heading. Integrate the
			# speed ramp over one turn, keeping the native orbit radius.
			var chord := Vector2(p.vel_x[i], p.vel_y[i])
			var radius := Kin.length(at + chord - w.player_pos())
			var t := float(age) / maxi(1, meta.orbit_ticks)
			var peak: float = [1.0, 1.75, 2.25, 3.0][meta.accelerator]
			var phase := t * (1.5 + (peak - 0.75) * t) / (peak + 0.75)
			var angle := int(meta.direction) + roundi(phase * SimTick.ANGLE_UNITS)
			chord = w.player_pos() + Kin.dir(angle) * radius - at
			p.vel_x[i] = chord.x
			p.vel_y[i] = chord.y
		return native_hold
	if meta.get("orbiting", false):
		meta.orbiting = false
		meta.last_pos = at
		meta.path = [at]
		if meta.expansion:
			meta.start_progress = 0.25
	meta.distance += Kin.length(at - meta.last_pos)
	meta.last_pos = at
	_remember(meta, at)
	var progress := _progress(meta, meta.distance)
	if meta.timed:
		progress = minf(
			1.0, float(age - meta.lap - 1) / maxi(1, meta.get("out_ticks", meta.native_life))
		)
	KeeperVolley.ramp(meta, progress)
	p.radius[i] = meta.radius * meta.size
	p.damage[i] = KeeperVolley.estimate(meta)
	p.home[i] = 0 if meta.shotgun and progress < 0.25 else int(meta.home)
	var speed: float = meta.velocity * meta.speed
	p.speed[i] = speed
	var left := maxf(0.0, meta.meters - meta.distance)
	if meta.disc:
		var halfway := p.life0[i] / 2
		p.life[i] = halfway if left <= EPS else maxi(halfway + 1, p.life[i])
		if left <= EPS:
			p.speed[i] = speed * meta.reverse / 1000.0
	elif meta.hold > 0 and left <= EPS:
		if not meta.get("armed", false):
			p.life[i] = meta.hold
			meta.armed = true
	elif not meta.timed:
		p.life[i] = maxi(p.life[i], meta.hold + 2)
	var held := ProjectileMoves.steer(w, i)
	if meta.disc and p.ret[i] == 2:
		meta.returning = true
		meta.hits.clear()
		p.damage[i] = KeeperVolley.estimate(meta)
		return held
	if meta.disc and held:
		return true
	var v := Vector2(p.vel_x[i], p.vel_y[i])
	if meta.get("swirl", 0) and v != Vector2.ZERO:
		var step := GunForms._swing(meta.swirl, age) - GunForms._swing(meta.swirl, age - 1)
		v = Kin.dir(Kin.angle_of(v) + step) * speed
	var length := Kin.length(v)
	if length <= EPS:
		if not meta.get("armed", false):
			meta.armed = true
			meta.mine = true
			meta.erase("out_ticks")
			meta.erase("end_tick")
			KeeperVolley.ramp(meta, 1.0)
			p.radius[i] = meta.radius * meta.size
		return true
	if meta.timed:
		var duration: int = meta.get("out_ticks", meta.native_life)
		var remaining: int = duration - (age - meta.lap - 1)
		if remaining <= 1:
			p.life[i] = 1
		# Normalise the speed integral to this field's unchanged aura clock.
		var mean := 1.0
		if meta.accelerator:
			var peak: float = [1.0, 1.75, 2.25, 3.0][meta.accelerator]
			mean = peak - 0.5 * (peak - 0.75) / meta.accel_rate
		speed = minf(speed * meta.reach / mean, left)
		if remaining <= 1 and not meta.has("out_ticks"):
			speed = left
	else:
		if left <= speed + EPS and not meta.disc:
			p.life[i] = meta.hold + 1
			KeeperVolley.ramp(meta, 1.0)
			p.radius[i] = meta.radius * meta.size
		speed = minf(speed, left)
	v *= speed / length
	p.vel_x[i] = v.x
	p.vel_y[i] = v.y
	return held


## Native piercing pushes a shot past the far side of the enemy. Limit
## that displacement too, or a hit against a wall could skip the wall.
static func clip_pierce(w: World, i: int, meta: Dictionary, from: Vector2) -> bool:
	var p := w.projectiles
	var to := Vector2(p.pos_x[i], p.pos_y[i])
	var delta := to - from
	var left := maxf(0.0, meta.meters - meta.distance)
	var limit := left / maxf(EPS, Kin.length(delta))
	var spec := Attacks.projectile_spec(w, i)
	if spec == null or spec.lance == 0 or not LanceMods.crosses_walls(spec):
		for wall in w.walls_along(from, to, p.radius[i]):
			var hit := Collide.sweep_vs_obb(from, to, p.radius[i], w.walls[wall])
			if hit >= 0.0:
				limit = minf(limit, hit)
	if limit > 1.0:
		return false
	var at := from + delta * limit
	p.pos_x[i] = at.x
	p.pos_y[i] = at.y
	if meta.disc:
		p.life[i] = p.life0[i] / 2
		return false
	if turn(w, i, at):
		return false
	ProjectileContacts.range_end(w, i, at)
	return true


static func turn(w: World, i: int, at: Vector2, actor := -1) -> bool:
	var meta := KeeperVolley.lane(w, i)
	if meta.is_empty() or meta.returning or meta.disc or not meta.rewind or meta.native_return:
		return false
	if actor >= 0 and meta.mine:
		return false
	var p := w.projectiles
	if not meta.get("armed", false):
		contact(w, i, meta, at)
		if meta.has("out_ticks") and p.life[i] <= 0:
			KeeperVolley.ramp(meta, 1.0)
	p.radius[i] = meta.radius * meta.size
	_remember(meta, at)
	if meta.path.size() < 2:
		if actor < 0:
			return false
		# A target overlapping the muzzle still occupies the first return
		# sample. Keep the two coincident endpoints for that one sweep.
		meta.path.append(at)
	WandAllowance.turn(w, i, at)
	if meta.field and meta.children:
		var spec := Attacks.projectile_spec(w, i)
		if spec.wave_mm:
			WaveMods.on_end(w, spec, i, at)
		elif spec.void_mm:
			KeeperPatterns.branch(w, i, spec, at)
	meta.returning = true
	meta.hits.clear()
	if actor > 0:
		# The impact pushes this body one step before the first return sweep.
		# Compensate only its own bolt push, never a dash or a vent slide.
		var id := w.actors.ids[actor]
		var k := w.blade.k_ids.find(id)
		meta.turn_actor = id
		if k >= 0 and not (w.blade.k_left[k] & BladeState.VENT_SLIDE):
			var push := maxf(w.player.bolt_push_m, w.player.bolt_crit_push_m)
			meta.turn_pad = minf(push / BladeForms.table(w).knock_ticks, w.blade.k_step[k])
	meta.speed *= meta.reverse / 1000.0
	p.pos_x[i] = at.x
	p.pos_y[i] = at.y
	p.bounces[i] = 0
	p.home[i] = 0
	p.mine_t[i] = 0
	p.damage[i] = KeeperVolley.estimate(meta)
	p.speed[i] = meta.velocity * meta.speed
	p.life[i] = maxi(1, ceili(meta.meters / maxf(EPS, p.speed[i])) + 2)
	if meta.has("end_tick"):
		p.life[i] = maxi(1, meta.end_tick - w.tick)
	var dir: Vector2 = meta.path[-2] - at
	dir *= p.speed[i] / maxf(EPS, Kin.length(dir))
	p.vel_x[i] = dir.x
	p.vel_y[i] = dir.y
	if meta.field:
		var s := w.mx
		for k in s.void_shot.size():
			if s.void_shot[k] == p.ids[i] and WaveShots.is_wave_projectile(w, i):
				s.void_next[k] = w.tick
	return true


static func retrace(w: World, i: int, meta: Dictionary) -> bool:
	var p := w.projectiles
	var path: Array = meta.path
	var budget := float(p.speed[i])
	var at := Vector2(p.pos_x[i], p.pos_y[i])
	if meta.has("end_tick"):
		budget = maxf(budget, meta.distance / maxi(1, p.life[i]))
	var blocked := false
	var terminal := int(meta.get("turn_actor", -1))
	var pad := float(meta.get("turn_pad", 0.0))
	if terminal >= 0:
		meta.erase("turn_actor")
		meta.erase("turn_pad")
	while budget > EPS and path.size() > 1:
		var next: Vector2 = path[-2]
		var d := Kin.length(next - at)
		var step := minf(budget, d)
		var to := next if d <= EPS else at + (next - at) * (step / d)
		var t := 1.0
		for wall in w.walls_along(at, to, p.radius[i]):
			var hit := Collide.sweep_vs_obb(at, to, p.radius[i], w.walls[wall])
			if hit >= 0.0 and hit < t:
				if hit == 0.0 and Collide.sweep_vs_obb(to, to, p.radius[i], w.walls[wall]) < 0.0:
					continue
				t = hit
				blocked = true
		to = at.lerp(to, t)
		var v := to - at
		p.vel_x[i] = v.x
		p.vel_y[i] = v.y
		if not meta.field:
			for actor in w.enemies_near(at, step + p.radius[i] + EPS + pad):
				var id := w.actors.ids[actor]
				if meta.hits.has(id):
					continue
				var hit := Collide.sweep_vs_circle(
					at, to, p.radius[i] + EPS, w.actors.pos(actor), w.actors.radius[actor]
				)
				if id == terminal:
					if not w.sees(at, w.actors.pos(actor)):
						continue
					if hit < 0.0:
						hit = Collide.sweep_vs_circle(
							at,
							at,
							p.radius[i] + EPS + pad,
							w.actors.pos(actor),
							w.actors.radius[actor]
						)
				if hit >= 0.0:
					meta.hits[id] = true
					if ProjectileContacts.apply(w, i, at, v, hit, actor, -1):
						return true
		terminal = -1
		pad = 0.0
		at = to
		p.pos_x[i] = at.x
		p.pos_y[i] = at.y
		budget -= step
		meta.distance = maxf(0.0, meta.distance - step)
		if blocked:
			break
		if step >= d:
			path.pop_back()
	p.life[i] -= 1
	if blocked or (path.size() <= 1 and not meta.has("end_tick")) or p.life[i] <= 0:
		ProjectileContacts.range_end(w, i, at)
		return true
	return false
