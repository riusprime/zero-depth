class_name FusionArsenal
extends RefCounted
## Embedded flying blades and charged darts. Attach by stable actor id, not a row that moves
## on a kill. A derived impact never starts another grinder, flock or weapon release.

const R := FusionRecipes.Recipe
const MILL_TIME := 120
const GRIND_TICKS := 12
const FEATHER_TIME := 245
const BOLT_GAP := 5
const JUMP_M := 7.8
const BASE_FEATHERS := 3
const FEATHER_LIMIT := 32


## A chilled boss is eligible while immune to a hard freeze. Check both sides of the actual
## hit so the blade which freezes a body, or shatters an existing freeze, can still lodge.
static func icy(w: World, i: int) -> bool:
	if i <= 0 or w.fusions.is_empty():
		return false
	var a := w.actors
	return (
		a.frozen_t[i] > 0
		or (
			a.frost_stacks[i] > 0
			and (Engines.freeze_immune(w, i) or BossAi.is_boss_kind(a.kinds[i]))
		)
	)


## True only when a Blade Storm projectile became lodged and must leave the store.
static func contact(w: World, pi: int, i: int, got: int, frozen: bool) -> bool:
	var p := w.projectiles
	if got <= 0 or not FusionStrike.eligible(w, i) or p.owner[pi] != w.actors.ids[0]:
		return false
	if p.spec_key[pi] == "" or p.second_of(pi) & ProjectileStore.REPEAT:
		return false
	var spec := Attacks.projectile_spec(w, pi)
	if spec == null:
		return false
	if spec.seekers > 0:
		_dart(w, pi, i)
		return false
	if spec.effect_id != &"blade_storm" or spec.depth != 1 or not (frozen or icy(w, i)):
		return false
	var at := Fusions.active(w, R.ICE_MILL)
	if at < 0:
		return false
	var aid := w.actors.ids[i]
	var damage := maxi(1, p.damage[pi])
	var here := w.actors.pos(i)
	var radius := 0.39 + 0.1 * w.fusions[at + Fusions.UPGRADES]
	for m in w.forge.marks:
		if m.kind == &"mill" and m.target == aid:
			m.n += 1
			m.dmg += damage
			m.left = MILL_TIME
			return true
	var mill := w.forge.add(R.ICE_MILL, &"mill", here, here, MILL_TIME, damage, radius)
	mill.target = aid
	mill.n = 1
	return true


static func grind(w: World, m: Dictionary) -> void:
	var i := w.actors.index_of(m.target)
	if not FusionStrike.eligible(w, i):
		# The blade remains available at the last known position for a short recall.
		m.left = mini(m.left, 44)
		return
	m.a = w.actors.pos(i)
	m.b = m.a
	if (MILL_TIME - int(m.left)) % GRIND_TICKS != 0 or not icy(w, i):
		return
	var damage := maxi(1, int(m.dmg) * 295 / 1000)
	FusionStrike.hit(w, R.ICE_MILL, m.a, i, damage)
	w.forge.add(R.ICE_MILL, &"ice_sparks", m.a, m.a, 9, 0, m.radius)


static func recall(w: World, to: Vector2) -> void:
	for m in w.forge.marks:
		if m.kind != &"mill":
			continue
		m.kind = &"mill_lift"
		m.b = FusionStrike.clip(w, m.a, to)
		m.span = 4
		m.left = 4


static func lift(w: World, m: Dictionary) -> void:
	if m.left <= 0:
		var blade := FusionStrike.launch(w, m, &"mill_return", m.a, m.b, 0.32)
		blade.n = m.n


## A volley is the set of dart ids that left the muzzle together. Late contacts from a wide
## fan or a piercing dart can never immediately spend the marks their own volley planted.
static func volley(w: World, pi: int, at: int) -> void:
	var p := w.projectiles
	var meta := KeeperVolley.lane(w, pi)
	var born := int(meta.get("start", w.tick))
	for m in w.forge.marks:
		if m.kind == &"flock" and m.n == born:
			m.hits.append(p.ids[pi])
			if not meta.is_empty():
				m.left = maxi(m.left, p.life[pi] * 2 + 3)
			return
	var t := maxi(1, p.life[pi]) + 3
	var gain := w.fusions[at + Fusions.UPGRADES]
	var charge := w.fusions[at + Fusions.SECONDARY_LEVEL] - 1
	var power := 1000 + 100 * charge
	var flock := w.forge.add(R.STORM_ROOST, &"flock", Vector2.ZERO, Vector2.ZERO, t, power, 0.0)
	flock.n = born
	if not meta.is_empty():
		flock.left = t * 2
		flock.span = t * 2
	flock.target = BASE_FEATHERS + gain
	flock.hits.append(p.ids[pi])


static func _dart(w: World, pi: int, i: int) -> void:
	var p := w.projectiles
	var flock: Dictionary = {}
	var owner := w.actors.ids[i]
	var mature: Dictionary = {}
	var held := 0
	var count := 0
	for m in w.forge.marks:
		if m.kind == &"flock" and m.hits.has(p.ids[pi]):
			flock = m
		elif m.kind == &"feather":
			count += 1
			if m.target == owner:
				held += 1
				if mature.is_empty() or m.n < mature.n:
					mature = m
	if flock.is_empty():
		return
	if not mature.is_empty() and mature.n < flock.n:
		_chain(w, mature, flock.target, flock.n)
		held = 0
	# Prioritize different bodies. Multiple feathers on an isolated boss are intentionally legal.
	if held > 0 and not BossAi.is_boss_kind(w.actors.kinds[i]) and w.bosses.index_of(owner) < 0:
		return
	if count >= FEATHER_LIMIT or held >= int(flock.target):
		return
	var meta := KeeperVolley.lane(w, pi)
	if not meta.is_empty():
		var pool := KeeperVolley.pool(w, meta)
		if meta.returning or int(pool.get("feathers", 0)) >= flock.target:
			return
		pool.feathers = int(pool.get("feathers", 0)) + 1
	var spot := w.actors.pos(i)
	var damage := maxi(1, int(meta.get("base", p.damage[pi])) * int(flock.dmg) / 1000)
	var feather := w.forge.add(R.STORM_ROOST, &"feather", spot, spot, FEATHER_TIME, damage, 0.3)
	feather.target = owner
	feather.n = flock.n
	feather.hits = PackedInt32Array([held, int(flock.target)])


## First call a vertical strike to the hit mark. Then reserve a chain now, so no later dart
## in this same sweep can recruit a feather a second time.
static func _chain(w: World, first: Dictionary, count: int, cast_tick: int) -> void:
	var current := first
	var prev: Vector2 = first.a
	for k in count:
		current.b = prev
		current.kind = &"feather_call"
		current.span = 1 + k * BOLT_GAP
		current.left = current.span
		current.n = k
		prev = current.a
		var distance := JUMP_M + 0.01
		var next: Dictionary = {}
		for m in w.forge.marks:
			if m.kind != &"feather" or m.n >= cast_tick:
				continue
			var d := Kin.length(m.a - prev)
			if d >= distance or not w.sees(prev, m.a):
				continue
			if not FusionStrike.eligible(w, w.actors.index_of(m.target)):
				continue
			next = m
			distance = d
		if next.is_empty():
			return
		current = next


static func feather(w: World, m: Dictionary) -> void:
	var i := w.actors.index_of(m.target)
	if not FusionStrike.eligible(w, i):
		m.left = 0
		return
	m.a = w.actors.pos(i)
	if m.kind == &"feather":
		m.b = m.a
		return
	if m.left > 0:
		return
	if m.n != 0 and not w.sees(m.b, m.a):
		return
	var source: Vector2 = m.a if m.n == 0 else m.b
	FusionStrike.hit(w, R.STORM_ROOST, source, i, m.dmg)
	var bolt := w.forge.add(R.STORM_ROOST, &"fork", source, m.a, 12, 0, 0.36)
	bolt.n = m.n
