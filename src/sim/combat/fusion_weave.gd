class_name FusionWeave
extends RefCounted
## Elemental forges. The original form still carries the element and its normal procs.
## Each bonus attack has its own hit budget, paid by a real cast or a caught disc.

const R := FusionRecipes.Recipe
const ORBIT_TIME := 40
const ORBIT_RANGE := 1.68
const BRIAR_GAP := 1.85
const STORM_TIME := 84
const LEAVE_M := 1.3


## A wall can end a returning disc. Only catching it gives the player a burning orbit.
static func revolve(w: World, m: Dictionary, pi: int, at: Vector2) -> void:
	var p := w.projectiles
	var home := w.player_pos()
	var catch_m := w.player.radius_m + p.radius[pi] + p.speed[pi]
	if not Glaive.coming_back(w, pi) or Kin.length(home - at) > catch_m or not w.sees(at, home):
		return
	var meta := KeeperVolley.lane(w, pi)
	if not WandAllowance.lead(meta) or not WandAllowance.once(w, meta, "sunwheel"):
		return
	var angle := Kin.angle_of(m.a - home)
	var radius := 0.53 + 0.08 * int(m.hits[1])
	var dmg := maxi(1, int(m.dmg) * (610 + 35 * int(m.hits[0])) / 1000)
	var wheel := w.forge.add(R.SUNWHEEL, &"sunwheel", at, at, ORBIT_TIME, dmg, radius)
	wheel.n = angle


static func orbit(w: World, m: Dictionary) -> void:
	var age := ORBIT_TIME - int(m.left)
	var radius := ORBIT_RANGE * minf(1.0, float(mini(age, m.left)) / 5.0)
	var home := w.player_pos()
	var aim := home + Kin.dir(int(m.n) + 4096 * age / ORBIT_TIME) * radius
	var tip := FusionStrike.clip(w, home, aim)
	# A dash can cross a wall. Never sweep damage through its far side.
	m.b = m.a if w.sees(m.a, tip) else tip
	m.a = tip
	FusionStrike.strip(w, m, m.b, tip, m.hits)


## Each wave leaves transverse buds. Kiting through the wake brings pursuers into the
## second hit. Distance along the path keeps the spacing stable on slower or curving waves.
static func sow(w: World, m: Dictionary, pi: int, here: Vector2) -> void:
	var path: Vector2 = m.points[0]
	path.x += Kin.length(m.a - here)
	m.points[0] = path
	if path.x < BRIAR_GAP * (int(m.n) + 0.44):
		return
	var dir := WaveMods.heading(w, pi)
	if dir == Vector2.ZERO:
		return
	m.n += 1
	if not WandAllowance.trail(KeeperVolley.lane(w, pi), int(m.n) - 1):
		return
	var wing := Vector2(-dir.y, dir.x) * (WaveShots.half_of(w, pi) + 0.15 * int(m.hits[1]))
	var a := FusionStrike.clip(w, here, here - wing)
	var b := FusionStrike.clip(w, here, here + wing)
	var dmg := maxi(1, int(m.dmg) * (480 + 35 * int(m.hits[0])) / 1000)
	var bud := w.forge.add(R.BRIAR_TIDE, &"briar_bud", a, b, 24, dmg, 0.58)
	bud.points = PackedVector2Array([here])


static func flower(w: World, m: Dictionary) -> void:
	if m.left > 0:
		return
	m.a = FusionStrike.clip(w, m.points[0], m.a)
	m.b = FusionStrike.clip(w, m.points[0], m.b)
	m.kind = &"briar_bloom"
	m.left = 18
	m.span = 18
	FusionStrike.strip(w, m, m.a, m.b)


## Repeated spins bank damage in a single stationary storm. No timer extension, so a player
## who never moves can still collect the discharge. Leaving early makes it a retreat attack.
static func charge(w: World, ctx: AttackContext, at: int) -> void:
	var center := ctx.origin
	var level := w.fusions[at + Fusions.SECONDARY_LEVEL]
	var dmg := maxi(1, ctx.damage * (450 + 35 * level) / 1000)
	for m in w.forge.marks:
		if m.kind == &"thunderhead" and Kin.length(center - m.a) < LEAVE_M:
			m.dmg += dmg
			m.n += 1
			return
	var radius := Stats.area(w, 2.45 + w.fusions[at + Fusions.UPGRADES] * 0.18)
	w.forge.add(R.THUNDERHEAD, &"thunderhead", center, center, STORM_TIME, dmg, radius)


static func discharge(w: World, m: Dictionary) -> void:
	if m.left > 0 and Kin.length(w.player_pos() - m.a) < LEAVE_M:
		return
	m.kind = &"thunderbolt"
	m.left = 16
	m.span = 16
	FusionStrike.strip(w, m, m.a, m.a)


## A thrust projects one piercing tip past normal melee range. The first contact, wall or
## end of travel breaks the ice. All splinters remember the original victim.
static func thrust(w: World, ctx: AttackContext, at: int) -> void:
	var aim := Kin.dir(ctx.angle)
	var end := FusionStrike.clip(w, ctx.origin, ctx.origin + aim * 5.4)
	var d := Kin.length(end - ctx.origin)
	if d < 0.24:
		return
	var start := ctx.origin + aim * minf(0.75, d * 0.5)
	var level := w.fusions[at + Fusions.SECONDARY_LEVEL]
	var dmg := maxi(1, ctx.damage * (410 + 35 * level) / 1000)
	var ticks := maxi(1, ceili(Kin.length(end - start) / 0.39))
	var radius := 0.19 + w.fusions[at + Fusions.UPGRADES] * 0.04
	w.forge.add(R.GLASS_LANCE, &"glass_lance", start, end, ticks, dmg, radius)


static func shatter(w: World, m: Dictionary) -> void:
	var t := float(m.span - m.left) / int(m.span)
	var start: Vector2 = m.a
	var prev := start.lerp(m.b, t - 1.0 / int(m.span))
	var point := start.lerp(m.b, t)
	var tip := FusionStrike.clip(w, prev, point)
	FusionStrike.strip(w, m, prev, tip, m.hits)
	if m.left > 0 and m.hits.is_empty() and tip == point:
		return
	var angle := Kin.angle_of(m.b - start)
	m.left = 0
	w.forge.add(R.GLASS_LANCE, &"ice_sparks", tip, tip, 12, 0, m.radius)
	for k in range(-2, 3):
		var dir := Kin.dir(angle + k * 219)
		var end := FusionStrike.clip(w, tip, tip + dir * 3.4)
		if Kin.length(end - tip) < 0.1:
			continue
		var splinter := FusionStrike.launch(w, m, &"splinter", tip, end, 0.29)
		splinter.hits = m.hits.duplicate()
		splinter.dmg = maxi(1, int(m.dmg) * 55 / 100)
