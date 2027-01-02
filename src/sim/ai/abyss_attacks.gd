class_name AbyssAttacks
extends RefCounted
## A proposal has fixed positions and tick offsets. The reader, walk check and
## launch all consume these rows. There is no random target or correction at fire.

const S := AbyssState.Mode
const M := AbyssState.Move
const MUZZLE_OFFSET := 0.55
const MAX_PULL := 0.30


static func hostiles(w: World, z: AbyssState) -> bool:
	return w.projectiles.team.has(ActorStore.TEAM_ENEMY) or w.pending_projectiles_of(z.actor_id) > 0


static func propose(w: World, z: AbyssState, slot: int) -> void:
	var a := z.data(w).attacks[slot]
	z.attack = slot
	z.heading = Kin.angle_of(w.player_pos() - z.center)
	z.clear_launches()
	z.sweep = 0
	match slot:
		M.WELLS:
			_wells(w, z)
		M.RAY:
			var width := z.phase * a.spread
			if z.phase > 0 and w.loop > 1:
				width += a.spread / 3
			z.sweep = width if z.series % 2 == 0 else -width
		M.PULSE:
			_pulse(w, z, a)
		M.BARRAGE:
			_barrage(w, z, a)
		M.SPIRAL:
			_spiral(w, z, a)


static func _add(z: AbyssState, at: Vector2, angle: int, tick: int) -> void:
	if z.first_launch < 0:
		z.first_launch = tick
	z.launch_pos.append(at)
	z.launch_angles.append(angle & 4095)
	z.launch_at.append(tick)


## Leave three walking gaps of two omitted positions each, even at melee range.
static func _pulse(w: World, z: AbyssState, a: BossAttackTable) -> void:
	var n := mini(18, a.count + z.phase * 2)
	var slots := n + 6
	var muzzle := z.data(w).radius_m + MUZZLE_OFFSET
	var waves := mini(3, 1 + z.phase + int(w.loop >= 3))
	for k in waves:
		var tick := z.clock + a.windup_ticks + k * a.gap_ticks
		var aim := z.heading + (k - 1) * 2048 / slots
		for j in slots:
			if j < 2 or (j >= slots / 3 and j < slots / 3 + 2):
				continue
			if j >= slots * 2 / 3 and j < slots * 2 / 3 + 2:
				continue
			var angle := (aim + j * 4096 / slots) & 4095
			_add(z, z.center + Kin.dir(angle) * muzzle, angle, tick)


static func _barrage(w: World, z: AbyssState, a: BossAttackTable) -> void:
	var groups := mini(4, 1 + z.phase + int(w.loop >= 2))
	var inner := z.data(w).radius_m + 0.95
	var hand := 1 if z.series % 2 == 0 else -1
	var side := Kin.dir((z.heading + 1024) & 4095)
	for k in groups:
		var tick := z.clock + a.windup_ticks + k * a.gap_ticks
		for j in a.count:
			var orbit := (z.heading + hand * (850 + 340 * j)) & 4095
			var start := z.center + Kin.dir(orbit) * (inner + 0.4 * j)
			var mark := w.player_pos() + side * ((j - 1) * 1.65)
			_add(z, start, Kin.angle_of(mark - start), tick)
		hand = -hand


static func _spiral(w: World, z: AbyssState, a: BossAttackTable) -> void:
	var muzzle := z.data(w).radius_m + MUZZLE_OFFSET
	var groups := 5 + z.phase + mini(2, w.loop - 1)
	for k in groups:
		var tick := z.clock + a.windup_ticks + k * a.gap_ticks
		for j in a.count:
			var angle := (z.heading + 400 + j * 4096 / a.count + k * a.spread) & 4095
			_add(z, z.center + Kin.dir(angle) * muzzle, angle, tick)


## Keep an open inner route to the melee target and an outer walking lane.
static func _wells(w: World, z: AbyssState) -> void:
	var radius := clampf(
		Kin.length(w.player_pos() - z.center), z.data(w).radius_m + 3.25, z.arena_radius - 3.2
	)
	for j in 1 + z.phase:
		var turn := 0 if j == 0 else (1060 if j == 1 else -1060)
		var heading := (z.heading + turn) & 4095
		z.well_pos.append(z.center + Kin.dir(heading) * radius)
		z.well_born.append(z.clock)


static func expire(w: World, z: AbyssState) -> void:
	if z.well_pos.is_empty():
		return
	var a := z.data(w).attacks[M.WELLS]
	for j in range(z.well_pos.size() - 1, -1, -1):
		var age := z.clock - z.well_born[j]
		if age >= a.windup_ticks + a.active_ticks:
			z.well_pos.remove_at(j)
			z.well_born.remove_at(j)
		elif age == a.windup_ticks:
			z.cue(w, &"abyss_well", z.well_pos[j])


## Every well uses a radial falloff. The sum is capped once, including overlap.
static func pull(w: World, z: AbyssState, p: Vector2, ahead := 0) -> Vector2:
	if z.traversing():
		return AbyssAnchors.attraction_at(w, z, p, ahead)
	if (z.well_pos.is_empty() and not z.defending()) or z.pull_break > ahead:
		return Vector2.ZERO
	var a := z.data(w).attacks[M.WELLS]
	var total := Vector2.ZERO
	for j in z.well_pos.size():
		var age := z.clock + ahead - z.well_born[j]
		if age < a.windup_ticks or age >= a.windup_ticks + a.active_ticks:
			continue
		var delta := z.well_pos[j] - p
		var r := Kin.length(delta)
		if r > 0.001 and r < a.radius_m:
			var strength := 1.0
			if z.defending():
				var active := age - a.windup_ticks
				strength = minf(1.0, minf(active / 24.0, (a.active_ticks - active) / 36.0))
			total += delta * ((1.0 - r / a.radius_m) * strength / r)
	if z.defending():
		var toward := z.center - p
		var distance := Kin.length(toward)
		if distance > 0.001:
			total += toward * (AbyssWaves.force(z, ahead) * 0.64 / distance)
	var cap := MAX_PULL * w.player.move_speed
	return total * (cap / maxf(1.0, Kin.length(total)))


static func lane(z: AbyssState, a: BossAttackTable) -> Obb:
	return AttackShapes.lane(z.center, z.ray_angle(), a.length_m, a.half_width_m)


static func resolve(w: World, i: int, z: AbyssState) -> void:
	if z.state == S.CONSUME:
		if z.traversing() and z.first_launch == z.clock:
			_fire(w, i, z)
			z.cue(w, &"abyss_fire", z.center, M.PULSE)
			z.clear_launches()
			z.attack = M.CONSUMPTION
		AbyssAnchors.advance(w, i, z)
		return
	if z.state == S.FIRE:
		if z.attack == M.RAY:
			_ray(w, i, z)
		elif z.next_launch < z.launch_at.size():
			_fire(w, i, z)
	if not z.well_pos.is_empty() and z.clock >= z.next_well_hit and not w.player_dead():
		var a := z.data(w).attacks[M.WELLS]
		for k in z.well_pos.size():
			if z.clock - z.well_born[k] < a.windup_ticks:
				continue
			var pos := z.well_pos[k]
			if AttackShapes.disc_touches(pos, a.inner_radius_m, w.player_pos(), w.player.radius_m):
				z.next_well_hit = z.clock + a.burn_ticks
				_hit(w, i, z, M.WELLS, pos)
				break


static func _ray(w: World, i: int, z: AbyssState) -> void:
	var a := z.data(w).attacks[M.RAY]
	var beam := lane(z, a)
	var well := z.data(w).attacks[M.WELLS]
	for k in range(z.well_pos.size() - 1, -1, -1):
		if Collide.circle_vs_obb(z.well_pos[k], well.inner_radius_m, beam) != Vector2.ZERO:
			z.well_pos.remove_at(k)
			z.well_born.remove_at(k)
	if z.clock < z.next_ray_hit:
		return
	if Collide.circle_vs_obb(w.player_pos(), w.player.radius_m, beam) != Vector2.ZERO:
		z.next_ray_hit = z.clock + a.burn_ticks
		_hit(w, i, z, M.RAY, z.center)


static func _hit(w: World, i: int, z: AbyssState, slot: int, at: Vector2) -> void:
	var a := z.data(w).attacks[slot]
	Damage.hit(
		w,
		0,
		BossAi.powered(w, i, a.damage),
		z.actor_id,
		z.actor_id,
		w.take_root(),
		SimEvent.TAG_AREA,
		at,
		w.player_pos()
	)
	if w.player_dead():
		w.killer_attack = slot


static func _fire(w: World, i: int, z: AbyssState) -> void:
	var a := z.data(w).attacks[z.attack]
	var life := ceili(a.length_m / a.speed)
	var amount := BossAi.powered(w, i, a.damage)
	while z.next_launch < z.launch_at.size() and z.launch_at[z.next_launch] <= z.clock:
		var k := z.next_launch
		z.next_launch += 1
		var p := z.launch_pos[k]
		# A hero already beside a muzzle always gets the gap. No point-blank spawn.
		if Kin.length(w.player_pos() - p) <= w.player.radius_m + a.radius_m + 0.28:
			continue
		if w.projectiles.size() + w.pending_projectiles() >= BulletPatterns.MAX_ALIVE:
			continue
		if w.pending_projectiles() >= BulletPatterns.MAX_SHOTS_PER_TICK:
			continue
		w.queue_projectile(
			z.actor_id,
			ActorStore.TEAM_ENEMY,
			p,
			Kin.dir(z.launch_angles[k]) * a.speed,
			amount,
			a.radius_m,
			life,
			SimEvent.TAG_PROJECTILE
		)
		w.set_pending_look(AbyssState.LOOKS[z.attack])
		w.set_pending_cause(z.attack)
