class_name FusionFlight
extends RefCounted
## Only the player's purchased form starts a forged flight. Hook children, Echo, Backfire and
## passive repeats never create a second chain. Twin and fan lanes share the volley's damage.

const R := FusionRecipes.Recipe
const RECALL_DELAY := 22
const MINE_TIME := 360
const MINE_LINK := 4
const MINE_LIMIT := 64


static func slot(w: World, spec: AttackSpec, ctx: AttackContext) -> int:
	if w.fusions.is_empty() or ctx.secondary or ctx.depth != 0 or ctx.repeat or ctx.back:
		return -1
	var special := RangedFusions.slot(w, spec)
	if special >= 0:
		return special
	if spec.seekers > 0:
		return Fusions.active(w, R.STORM_ROOST)
	if spec.wisps > 0:
		return Fusions.active(w, R.FURNACE_CHOIR)
	if spec.glaive > 0:
		var moon := Fusions.active(w, R.HARVEST_MOON)
		return moon if moon >= 0 else Fusions.active(w, R.SUNWHEEL)
	if spec.void_mm > 0:
		return Fusions.active(w, R.EVENT_HORIZON)
	if spec.wave_mm > 0:
		var ice := Fusions.active(w, R.CALVING_TIDE)
		return ice if ice >= 0 else Fusions.active(w, R.BRIAR_TIDE)
	if spec.lance > 0 and ctx.lance_full:
		return Fusions.active(w, R.RETURN_STROKE)
	return -1


static func spawn(w: World, pi: int, at: int) -> void:
	var p := w.projectiles
	var meta := KeeperVolley.lane(w, pi)
	var recipe := w.fusions[at]
	if not meta.is_empty() and recipe in [R.FAULT_STAR, R.RETURN_STROKE]:
		if not meta.primary or meta.last != w.tick:
			return
	if RangedFusions.ours(w.fusions[at]):
		RangedFusions.track(w, pi, at)
		return
	if w.fusions[at] == R.STORM_ROOST:
		FusionArsenal.volley(w, pi, at)
		return
	var origin := Vector2(p.pos_x[pi], p.pos_y[pi])
	var m := w.forge.add(w.fusions[at], &"flight", origin, origin, 1800, p.damage[pi], p.radius[pi])
	if not meta.is_empty():
		m.dmg = meta.base
	m.target = p.ids[pi]
	if m.recipe == R.FURNACE_CHOIR:
		FurnaceChoir.launch(w, pi, m)
		if not meta.is_empty():
			var pool := KeeperVolley.pool(w, meta)
			if not pool.has("fed"):
				pool.fed = m.n
			m.n = pool.fed
			meta.velocity *= (610 - mini(190, 32 * m.n)) / 1000.0
			if meta.shotgun and not meta.primary:
				meta.radius *= 0.62
				p.radius[pi] = meta.radius * meta.size
	if m.recipe == R.EVENT_HORIZON:
		m.kind = &"well"
	m.hits = PackedInt32Array(
		[w.fusions[at + Fusions.SECONDARY_LEVEL], w.fusions[at + Fusions.UPGRADES]]
	)
	if m.recipe in [R.CALVING_TIDE, R.BRIAR_TIDE]:
		m.points = PackedVector2Array([Vector2.ZERO])
	if m.recipe == R.HARVEST_MOON:
		# Distances, not ticks. Orbit's lap doesn't plant the whole belt at the muzzle.
		m.radius = p.speed[pi] * maxi(1, p.life0[pi] / 2)
		if not meta.is_empty():
			m.radius = meta.meters
		m.points = PackedVector2Array([Vector2.ZERO])


## Advance only tracks of actual, still-live projectiles. This also handles a cap, room transition
## or protection effect removing a projectile without firing its end hooks.
static func step(w: World, m: Dictionary) -> void:
	var pi := w.projectiles.ids.bsearch(m.target)
	if pi >= w.projectiles.size() or w.projectiles.ids[pi] != m.target:
		m.left = 0
		return
	var here := Vector2(w.projectiles.pos_x[pi], w.projectiles.pos_y[pi])
	if RangedFusions.ours(m.recipe):
		RangedFusions.flight_step(w, m, here)
		return
	match int(m.recipe):
		R.HARVEST_MOON:
			_glaive(w, m, pi, here)
		R.BRIAR_TIDE:
			FusionWeave.sow(w, m, pi, here)
		R.CALVING_TIDE:
			FusionFields.tide(w, m, pi, here)
		R.FURNACE_CHOIR:
			m.b = m.a
		R.EVENT_HORIZON:
			FusionFields.swallow(w, m, pi, here)
	m.a = here


## The actual clipped endpoint after a bounce or a last pierce, never the projected range.
static func finish(w: World, pi: int, at: Vector2) -> void:
	var p := w.projectiles
	var meta := KeeperVolley.lane(w, pi)
	for m in w.forge.marks:
		if (
			m.left <= 0
			or m.target != p.ids[pi]
			or m.kind not in [&"flight", &"well", &"ember_ball"]
		):
			continue
		if not meta.is_empty() and m.recipe in [R.FAULT_STAR, R.RETURN_STROKE]:
			if meta.shotgun and meta.lanes % 2 == 0:
				var launch: Vector2 = meta.path[0]
				var center := launch + Kin.dir(meta.angle) * Kin.length(at - launch)
				at = FusionStrike.clip(w, launch, center, p.radius[pi])
				m.b = at
			m.radius = p.radius[pi]
		if RangedFusions.ours(m.recipe):
			RangedFusions.finish(w, m, at, meta)
			m.left = 0
			return
		match int(m.recipe):
			R.HARVEST_MOON:
				_glaive(w, m, pi, at)
			R.SUNWHEEL:
				FusionWeave.revolve(w, m, pi, at)
			R.FURNACE_CHOIR:
				if not meta.is_empty():
					m.dmg = p.damage[pi]
					m.radius = p.radius[pi]
				FurnaceChoir.burst(w, m, at)
			R.EVENT_HORIZON:
				FusionFields.collapse(w, m, at, meta)
			R.RETURN_STROKE:
				var share := 630 + 60 * maxi(0, int(m.hits[0]) - 1)
				var damage := maxi(1, m.dmg * share / 1000)
				var half: float = 0.42 + m.radius * 0.6 + m.hits[1] * 0.1
				if not meta.is_empty():
					damage += roundi(meta.base * meta.rewind / 1000.0)
				var spike := w.forge.add(
					R.RETURN_STROKE, &"spike", at, w.player_pos(), RECALL_DELAY, damage, half
				)
				if not meta.is_empty():
					spike.n = meta.reverse
		m.left = 0
		return


static func recall(w: World, m: Dictionary) -> void:
	m.b = w.player_pos()
	if m.left > 0:
		return
	var end := FusionStrike.clip(w, m.a, m.b)
	FusionStrike.launch(w, m, &"crest", m.a, end, 0.36 * (m.n / 1000.0 if m.n else 1.0))


static func _glaive(w: World, m: Dictionary, pi: int, here: Vector2) -> void:
	var p := w.projectiles
	if p.ret[pi] == 2:
		_sweep_mines(w, m.a, here, p.radius[pi])
		return
	if p.life[pi] > p.life0[pi] or m.radius < 0.1:
		return
	var count := 2 + int(m.hits[1])
	var delta := Kin.length(here - m.a)
	var prev := float(m.points[0].x)
	var distance := prev + delta
	m.points[0] = Vector2(distance, 0)
	while m.n < count and delta > 0.00001:
		var step := float(m.radius) * (int(m.n) + 0.6) / (count + 0.2)
		if distance < step:
			break
		var point := (m.a as Vector2).lerp(here, clampf((step - prev) / delta, 0, 1))
		m.n += 1
		if WandAllowance.trail(KeeperVolley.lane(w, pi), int(m.n) - 1):
			_plant(w, m, point, here - m.a)


static func _plant(w: World, m: Dictionary, at: Vector2, axis: Vector2) -> void:
	var bonus := maxi(0, int(m.hits[0]) - 1)
	var damage := maxi(1, int(m.dmg) * (520 + bonus * 85) / 1000)
	var dir := Kin.dir(Kin.angle_of(axis))
	var sway := Vector2(-dir.y, dir.x) * (0.23 if int(m.n) % 2 == 0 else -0.23)
	var center := FusionStrike.clip(w, at, at + sway)
	var count := 0
	var oldest: Dictionary = {}
	for old in w.forge.marks:
		if old.kind != &"moon":
			continue
		if Kin.length(old.a - center) < 0.23 and w.sees(old.a, center):
			old.dmg += damage
			old.left = MINE_TIME
			return
		if oldest.is_empty():
			oldest = old
		count += 1
	if count >= MINE_LIMIT:
		_ignite(oldest, oldest.a)
	var radius := Stats.area(w, 1.33 + bonus * 0.09)
	w.forge.add(R.HARVEST_MOON, &"moon", center, center, MINE_TIME, damage, radius)


static func _sweep_mines(w: World, a: Vector2, b: Vector2, r: float) -> void:
	for mine in w.forge.marks:
		if mine.kind != &"moon":
			continue
		var q := FusionStrike.closest(a, b, mine.a)
		if Kin.length(q - mine.a) <= r + 0.38 and w.sees(q, mine.a):
			_ignite(mine, q)


static func _ignite(m: Dictionary, from: Vector2) -> void:
	m.kind = &"moon_link"
	m.span = MINE_LINK
	m.left = MINE_LINK
	m.b = from


static func armed(w: World, m: Dictionary) -> void:
	# Leave the returning disc first refusal, then wait for an enemy footstep.
	if m.left > MINE_TIME - 54 or (int(m.left) & 3) != 0:
		return
	for i in w.aoe_candidates(m.a, 0.52):
		if not FusionStrike.eligible(w, i):
			continue
		var p := w.actors.pos(i)
		if Kin.length(m.a - p) <= 0.52 + w.actors.radius[i] and w.sees(m.a, p):
			_ignite(m, m.a)
			return


static func explode(w: World, m: Dictionary) -> void:
	if m.left > 0:
		return
	m.kind = &"moon_burst"
	m.span = 21
	m.left = 21
	m.b = m.a
	FusionStrike.strip(w, m, m.a, m.a)
	for other in w.forge.marks:
		if other.kind != &"moon":
			continue
		if Kin.length(other.a - m.a) <= 3.75 and w.sees(m.a, other.a):
			_ignite(other, m.a)
