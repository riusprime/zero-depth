class_name FurnaceChoir
extends RefCounted
## Redirect the wisps into one held round. Release goes back through PlayerKit's normal firing
## path exactly once for heat, root skills, elemental contacts and attack chains.

const RECIPE := FusionRecipes.Recipe.FURNACE_CHOIR


static func slot(w: World) -> int:
	if w.fusions.is_empty():
		return -1
	var at := Fusions.active(w, RECIPE)
	return at if at >= 0 and Wisps.active(w) else -1


static func held(w: World) -> Dictionary:
	for m in w.forge.marks:
		if m.kind == &"choir":
			return m
	return {}


static func feeding(w: World) -> bool:
	if w.fusions.is_empty():
		return false
	for m in w.forge.marks:
		# A wisp whose ordinary shot falls exactly on the release beat fed the orb too.
		if m.kind == &"choir" or (m.kind == &"choir_release" and m.left == m.span):
			return true
	return false


## Number of ticks between contributions. An extra wisp or real attack speed shortens the
## interval. The period is sampled when a stage starts so adding a speed buff can't skip one.
static func gap(w: World, spec: AttackSpec) -> int:
	var count := maxi(1, WispMods.count(w, spec))
	var period := ItemEffects.shot_period_milli_of(w, spec)
	var base := maxi(1, w.player.shot_period_ticks) * 1000
	return maxi(3, (maxi(1, spec.wisp_ticks) * period + count * base / 2) / (count * base))


static func _radius(stage: int) -> float:
	return 0.21 + 0.087 * stage


static func _held_radius(w: World, stage: int) -> float:
	var rank := KeeperWandCards.rank(w, &"gun_expansion")
	if rank <= 0:
		return _radius(stage)
	return KeeperVolley.starting_size(rank, _radius(stage), Modifiers.bolt(w).form_radius_m)


static func _muzzle(w: World, radius: float) -> Vector2:
	var here := w.player_pos()
	var point := here + Kin.dir(w.aim_angle) * (w.player.radius_m + radius + Attacks.MUZZLE_GAP_M)
	return FusionStrike.clip(w, here, point, radius * 0.84)


## Returns a damage multiplier for a release this tick. No charge is spent by a blocked shot.
static func advance(w: World, at: int, can_attack: bool) -> int:
	var m := held(w)
	var shoot := PlayerKit.shooting(w)
	if not m.is_empty():
		m.a = _muzzle(w, m.radius)
		m.b = m.a
	if not can_attack or w.swing_t > 0 or w.shot_cd > 0:
		return 0
	var spec := Modifiers.bolt(w)
	if m.is_empty():
		if not shoot:
			return 0
		var point := _muzzle(w, _held_radius(w, 0))
		m = w.forge.add(RECIPE, &"choir", point, point, 600, 0, _held_radius(w, 0))
		m.hits = PackedInt32Array([0, 3 + w.fusions[at + Fusions.UPGRADES], gap(w, spec)])
	if shoot:
		m.hits[0] += 1
		var feed_time := mini(8, int(m.hits[2]))
		if m.hits[0] == maxi(1, int(m.hits[2]) - feed_time):
			var count := maxi(1, WispMods.count(w, spec))
			var from := Wisps.pos(w, int(m.n) % count, count)
			var to := _muzzle(w, _held_radius(w, m.n))
			w.forge.add(RECIPE, &"offering", from, to, feed_time, 0, 0.18)
		if m.hits[0] >= m.hits[2]:
			m.n += 1
			m.hits[0] = 0
			m.hits[2] = gap(w, spec)
		m.radius = _held_radius(w, m.n)
		m.a = _muzzle(w, m.radius)
		m.b = m.a
		m.left = 600
		if m.n < m.hits[1]:
			return 0
	m.kind = &"choir_release"
	m.span = 2
	m.left = 2
	var level := maxi(0, w.fusions[at + Fusions.SECONDARY_LEVEL] - 1)
	var feed := WispMods.share(w, spec, 1820 + 140 * level)
	return 1000 + int(m.n) * feed


static func adjust(w: World, ctx: AttackContext, spec: AttackSpec) -> void:
	for m in w.forge.marks:
		if m.kind != &"choir_release":
			continue
		ctx.size_permille = maxi(1, roundi(_radius(m.n) * 1000.0 / maxf(0.01, spec.radius_m)))
		ctx.muzzle_m = Kin.length(m.a - w.player_pos())
		return


static func launch(w: World, pi: int, m: Dictionary) -> void:
	var p := w.projectiles
	var stages := 0
	for release in w.forge.marks:
		if release.kind == &"choir_release":
			stages = release.n
			break
	m.kind = &"ember_ball"
	m.n = stages
	# Keep the original range. Only the flight slows, never the existing Mine wait.
	var slow := 610 - mini(190, 32 * stages)
	p.vel_x[pi] *= float(slow) / 1000.0
	p.vel_y[pi] *= float(slow) / 1000.0
	p.speed[pi] = Kin.length(Vector2(p.vel_x[pi], p.vel_y[pi]))
	var flight := maxi(1, p.life[pi] - p.mine_t[pi])
	var extra := (flight * 1000 + slow - 1) / slow - flight
	p.life[pi] += extra
	p.life0[pi] += extra


static func burst(w: World, m: Dictionary, point: Vector2) -> void:
	var damage := maxi(1, int(m.dmg) * (230 + int(m.n) * 35) / 1000)
	var radius := Stats.area(w, 0.84 + float(m.radius) * 1.65)
	var blast := w.forge.add(RECIPE, &"choir_burst", point, point, 21, damage, radius)
	FusionStrike.strip(w, blast, point, point)
