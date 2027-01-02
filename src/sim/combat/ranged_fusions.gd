class_name RangedFusions
extends RefCounted
## Forged attacks share the ordinary caster's root, then move on the combat clock.
## Paths, targets and hit sets live in ForgeState so mid-flight saves resume exactly.
## Only the main lane makes a follow-up. Neither a repeat nor its children can loop.

const R := FusionRecipes.Recipe
const KINDS := [
	&"orrery",
	&"crownfall",
	&"starcrusher",
	&"prism_bloom",
	&"afterimage",
	&"relay_sigil",
	&"murmuration",
	&"comet_nest",
	&"twin_reap",
	&"riptide",
	&"fault_star",
	&"fireflies",
]


static func ours(recipe: int) -> bool:
	return recipe >= R.ORRERY and recipe <= R.FIREFLIES


static func _mark(
	w: World, recipe: int, from: Vector2, to: Vector2, span: int, dmg: int, radius: float
) -> Dictionary:
	return w.forge.add(recipe, KINDS[recipe - R.ORRERY], from, to, span, maxi(1, dmg), radius)


## Both ingredients count. The first four overlevels increase damage, then fall off.
static func _damage(w: World, slot: int, base: int, percent: int) -> int:
	var extra := maxi(0, w.fusions[slot + Fusions.SECONDARY_LEVEL] - 1)
	var rank := w.fusions[slot + Fusions.UPGRADES]
	var gain := 100 + mini(10, extra) * 7 + mini(4, rank) * 16 + maxi(0, rank - 4) * 4
	return maxi(1, (base * percent * gain + 5000) / 10000)


## Prefer targets near the sight line. A wall always wins, even for an airborne visual.
static func _target(w: World, origin: Vector2, dir: Vector2, reach: float) -> Vector2:
	var best := INF
	var point := FusionStrike.clip(w, origin, origin + dir * reach)
	for i in w.aoe_candidates(origin, reach):
		if not FusionStrike.eligible(w, i):
			continue
		var p := w.actors.pos(i)
		var diff := p - origin
		var d := Kin.length(diff)
		if d > reach or d < 0.02 or diff.dot(dir) < -0.05:
			continue
		var score := d + absf(diff.cross(dir)) * 1.65
		if score < best and w.sees(origin, p):
			best = score
			point = p
	return point


## While multiple wisps or a rapid build are firing, collect damage into the next
## attack already winding up. The shared windup never resets under continuous fire.
static func _charging(w: World, recipe: int, wait: int, dmg: int) -> bool:
	for k in range(w.forge.marks.size() - 1, -1, -1):
		var m := w.forge.marks[k]
		if m.recipe == recipe and m.kind == KINDS[recipe - R.ORRERY]:
			if int(m.span) - int(m.left) >= wait:
				return false
			m.dmg += dmg
			return true
	return false


static func cast(w: World, spec: AttackSpec, ctx: AttackContext) -> void:
	if w.fusions.is_empty() or ctx.secondary or ctx.depth != 0 or ctx.back:
		return
	if (ctx.repeat and not ctx.wisp) or ctx.step >= 0 or spec != Modifiers.bolt(w):
		return
	var start := ctx.origin
	var dir := Kin.dir(ctx.angle)
	var meta := ctx.wand
	var reach := float(meta.get("reach", 1.0))
	var at := -1
	if spec.form == AttackSpec.Form.RING:
		at = Fusions.active(w, R.ORRERY)
		if at >= 0:
			var end := FusionStrike.clip(w, start, start + dir * 4.8)
			var m := _mark(w, R.ORRERY, start, end, 45, _damage(w, at, ctx.damage, 86), 0.52)
			m.n = ctx.angle
			if not meta.is_empty():
				for root: int in w.wand_fields.get("travel", {}):
					var ring: Dictionary = w.wand_fields.travel[root]
					if ring.cycle == meta.cycle and ring.primary:
						m.target = root
						m.a = ring.ring_pos
						m.b = m.a
						m.span = ceili(ring.extent * 3.0) + 1
						m.left = m.span
						break
			return
		at = Fusions.active(w, R.CROWNFALL)
		if at >= 0:
			var p := _target(w, start, dir, 7.5 * reach)
			var crown := _mark(w, R.CROWNFALL, p, p, 36, _damage(w, at, ctx.damage, 140), 2.45)
			if not meta.is_empty():
				crown.wand = meta.duplicate()
				crown.wand.amount = crown.dmg
				crown.wand.pulses = []
				for row in KeeperVolley.schedule(
					maxi(1, spec.period_ticks), meta.beats, 8 - meta.burst
				):
					crown.wand.pulses.append(Vector2i(17 + row.delay, row.weight))
				crown.span += int(crown.wand.pulses[-1].x) - 17
				crown.left = crown.span
				crown.radius *= meta.size
	elif spec.seekers > 0:
		at = Fusions.active(w, R.MURMURATION)
		if at >= 0:
			_pair(w, at, start, _target(w, start, dir, 10.0 * reach), ctx.damage, false, meta)
			return
		at = Fusions.active(w, R.COMET_NEST)
		if at >= 0:
			var dmg := _damage(w, at, ctx.damage, 124)
			if not _charging(w, R.COMET_NEST, 15, dmg):
				var m := _mark(w, R.COMET_NEST, start, start + dir, 46, dmg, 1.68)
				m.n = ctx.angle
				if not meta.is_empty():
					m.wand = meta.duplicate()
					m.radius *= meta.size
	elif spec.glaive > 0:
		at = Fusions.active(w, R.TWIN_REAP)
		if at >= 0:
			_pair(
				w,
				at,
				start,
				FusionStrike.clip(w, start, start + dir * 7.2 * reach),
				ctx.damage,
				true,
				meta
			)
	elif spec.wisps > 0 and ctx.wisp:
		at = Fusions.active(w, R.FIREFLIES)
		if at >= 0:
			var dmg := _damage(w, at, ctx.damage, 75)
			if not _charging(w, R.FIREFLIES, 5, dmg):
				var m := _mark(w, R.FIREFLIES, start, _target(w, start, dir, 9.0), 26, dmg, 0.56)
				m.n = ctx.angle


## Each wing sweeps a separate lane. Both meet at the chosen target. The two
## glaives then return to the point of release, hitting once more on the way home.
static func _pair(
	w: World, at: int, start: Vector2, end: Vector2, dmg: int, returning: bool, meta := {}
) -> void:
	var hit := _damage(w, at, dmg, 42 if returning else 59)
	var admitted := 2 if meta.is_empty() else KeeperVolley.spend(w, meta, 2)
	for j in admitted:
		var signum := 2 * j - 1
		var m := _mark(w, w.fusions[at], start, end, 46 if returning else 27, hit, 0.47)
		m.n = signum
		m.points = PackedVector2Array([start, start])
		if not meta.is_empty():
			m.wand = meta.duplicate()
			m.wand.t = 0.0
			m.wand.delay = 0 if returning or not meta.burst else j * (8 - int(meta.burst))
			m.span = 90
			m.left = m.span
			m.radius *= meta.size


## The actual tracked central Void, Wave and Lance give us the contact position,
## including a moving wall or a turn, instead of guessing it from nominal range.
static func slot(w: World, spec: AttackSpec) -> int:
	if spec.void_mm > 0:
		return Fusions.active(w, R.STARCRUSHER)
	if spec.wave_mm > 0:
		return Fusions.active(w, R.RIPTIDE)
	if spec.lance > 0:
		return Fusions.active(w, R.FAULT_STAR)
	return -1


static func track(w: World, pi: int, slot_index: int) -> void:
	var p := w.projectiles
	var meta := KeeperVolley.lane(w, pi)
	var start := Vector2(p.pos_x[pi], p.pos_y[pi])
	var dir := Vector2(p.vel_x[pi], p.vel_y[pi])
	var id := w.fusions[slot_index]
	var share := 90 if id == R.RIPTIDE else (68 if id == R.STARCRUSHER else 48)
	var m := w.forge.add(
		id, &"flight", start, start, 1800, _damage(w, slot_index, p.damage[pi], share), p.radius[pi]
	)
	m.target = p.ids[pi]
	if not meta.is_empty() and id != R.RIPTIDE:
		m.dmg = _damage(w, slot_index, meta.base, share)
	m.n = Kin.angle_of(dir)
	if id == R.RIPTIDE:
		m.radius = maxf(0.65, WaveShots.half_of(w, pi) * 0.83)


static func flight_step(w: World, m: Dictionary, here: Vector2) -> void:
	# The native sweep can publish the final position before the end hook.
	# Keep the last clear point even on that frame, including after a bounce.
	m.b = FusionStrike.clip(w, m.b, here, 0.12)
	if m.recipe == R.STARCRUSHER:
		var pi := w.projectiles.ids.bsearch(m.target)
		var meta := KeeperVolley.lane(w, pi)
		if meta.is_empty():
			if (int(m.span) - int(m.left)) % 30 == 0:
				_mark(w, R.STARCRUSHER, here, here, 18, m.dmg, 1.9)
		elif not meta.returning:
			var total := maxi(0, int(w.projectiles.life0[pi]) / 30)
			var index := int(m.points.size())
			if index < total and meta.progress * (total + 1) >= index + 1:
				m.points.append(here)
				if WandAllowance.trail(meta, index):
					_mark(w, R.STARCRUSHER, here, here, 18, m.dmg, 1.9 * minf(1.5, meta.size))


static func finish(w: World, m: Dictionary, at: Vector2, meta := {}) -> void:
	# An end hook may report the *contact* on the far edge of a thin wall.
	# Start the follow-up in the last open part of the actual swept segment.
	at = FusionStrike.clip(w, m.b, at, 0.12)
	match int(m.recipe):
		R.STARCRUSHER:
			if meta.is_empty() or (WandAllowance.lead(meta) and meta.born == meta.last):
				_mark(
					w, R.STARCRUSHER, at, at, 22, m.dmg * 2, 2.65 * minf(1.5, meta.get("size", 1.0))
				)
		R.RIPTIDE:
			var ticks := maxi(4, ceili(Kin.length(at - m.a) / 0.32))
			if not meta.is_empty():
				ticks = maxi(1, ceili(ticks * 1000.0 / meta.reverse))
				m.radius = maxf(
					m.radius, WaveShots.half_of(w, w.projectiles.ids.bsearch(m.target)) * 0.83
				)
				m.dmg += roundi(meta.base * meta.share * meta.rewind / 1000000000.0)
			_mark(w, R.RIPTIDE, at, m.a, ticks, m.dmg, m.radius)
		R.FAULT_STAR:
			var m0 := _mark(w, R.FAULT_STAR, at, at, 22, m.dmg, 0.38)
			var fit := 6 if meta.is_empty() else KeeperVolley.spend(w, meta, 6)
			for j in fit:
				var dir := Kin.dir((int(m.n) + j * 4096 / fit) & 4095)
				m0.points.append(FusionStrike.clip(w, at, at + dir * 3.2))


static func beam(w: World, beams: Array[Dictionary], dmg: int, meta := {}) -> void:
	var prism := Fusions.active(w, R.PRISM_BLOOM)
	var at := prism if prism >= 0 else Fusions.active(w, R.AFTERIMAGE)
	if at < 0 or dmg <= 0:
		return
	var replay := {}
	for b in beams:
		if b.kind != LaserMods.K_MAIN:
			continue
		var dir: Vector2 = b.to - b.from
		if Kin.length(dir) < 0.05:
			continue
		if prism >= 0:
			if b.hits.is_empty():
				continue
			if not WandAllowance.once(w, meta, "bloom"):
				return
			var p: Vector2 = b.at[0]
			var m := _mark(w, R.PRISM_BLOOM, p, p, 13, _damage(w, at, dmg, 82), 0.32)
			var rays := 3
			if not meta.is_empty():
				rays = KeeperVolley.spend(w, meta, 3)
				m.radius *= b.wmul / 1000.0
			for j in rays:
				var angle := 0 if rays == 1 else -510 + 1020 * j / (rays - 1)
				var heading := Kin.dir((Kin.angle_of(dir) + angle) & 4095)
				m.points.append(FusionStrike.clip(w, p, p + heading * 4.8))
		else:
			# One delayed replay of the actual wall-clipped main segment.
			var power := _damage(w, at, dmg, 94)
			if not meta.is_empty():
				var delay := maxi(0, meta.last - w.tick)
				var amount := roundi((power + dmg * meta.rewind / 1000.0) * meta.share / 1000000.0)
				if replay.is_empty():
					replay = _mark(
						w, R.AFTERIMAGE, b.to, b.from, 30 + delay, amount, 0.42 * b.wmul / 1000.0
					)
					replay.n = delay
					replay.points.append(b.from)
					replay.wand = {"widths": PackedFloat32Array()}
				replay.a = b.to
				replay.points.append(b.to)
				replay.wand.widths.append(0.42 * b.wmul / 1000.0)
				continue
			_mark(w, R.AFTERIMAGE, b.to, b.from, 30, power, 0.42)
		break


static func relay(w: World, ctx: AttackContext, start: Vector2, dmg: int, radius: float) -> void:
	if ctx.secondary or ctx.repeat or ctx.depth > 0:
		return
	var at := Fusions.active(w, R.RELAY_SIGIL)
	if at < 0:
		return
	var meta := ctx.wand
	if not meta.is_empty():
		if w.tick != meta.last or not WandAllowance.lead(meta):
			return
		var grown := meta.duplicate()
		KeeperVolley.ramp(grown, 1.0)
		radius *= grown.size
	var dir := Kin.dir(meta.get("angle", ctx.angle))
	var from := start
	for k in 2:
		var p := FusionStrike.clip(w, from, from + dir * maxf(1.4, radius * 0.92))
		var m := _mark(
			w, R.RELAY_SIGIL, from, p, 25 + k * 11, _damage(w, at, dmg, 66), radius * 0.74
		)
		m.n = 11 + k * 11
		from = p


## Same mark format as the other fusions. No extra timers, effects table or RNG.
static func advance(w: World, m: Dictionary) -> void:
	var age := int(m.span) - int(m.left)
	var a: Vector2 = m.a
	var b: Vector2 = m.b
	match int(m.recipe):
		R.ORRERY:
			var center := a.lerp(b, float(age) / m.span)
			if m.target >= 0:
				var ring: Dictionary = w.wand_fields.get("travel", {}).get(m.target, {})
				if ring.is_empty():
					m.left = 0
					return
				center = ring.ring_pos
				m.a = center
				m.b = center
				m.radius = 0.52 * ring.size
			var reach := 1.75 * minf(1.0, age / 7.0)
			var ends := PackedVector2Array()
			for j in 2:
				var dir := Kin.dir((int(m.n) + age * 182 + j * 2048) & 4095)
				var tip := FusionStrike.clip(w, center, center + dir * reach)
				var prev: Vector2 = m.points[j] if j < m.points.size() else center
				FusionStrike.strip(w, m, prev, FusionStrike.clip(w, prev, tip), m.hits)
				ends.append(tip)
			m.points = ends
			if age == 23 or (m.target >= 0 and age % 23 == 0):
				m.hits = PackedInt32Array()
		R.CROWNFALL:
			if m.has("wand"):
				_crown(w, m, age)
			elif age == 17:
				_pulse(w, m, a)
		R.STARCRUSHER:
			if m.left == 6:
				_pulse(w, m, a)
		R.FAULT_STAR, R.PRISM_BLOOM:
			if age == (6 if m.recipe == R.FAULT_STAR else 2):
				for tip: Vector2 in m.points:
					FusionStrike.strip(w, m, a, FusionStrike.clip(w, a, tip), m.hits)
		R.AFTERIMAGE:
			if age == 17 + m.n:
				if m.has("wand"):
					for j in range(m.points.size() - 1, 0, -1):
						var from: Vector2 = m.points[j]
						var end := FusionStrike.clip(w, from, m.points[j - 1])
						m.radius = m.wand.widths[j - 1]
						FusionStrike.strip(w, m, from, end, m.hits)
						if end != m.points[j - 1]:
							break
				else:
					FusionStrike.strip(w, m, a, FusionStrike.clip(w, a, b), m.hits)
		R.RELAY_SIGIL:
			if age == m.n and w.sees(a, b):
				_pulse(w, m, b)
		R.MURMURATION, R.TWIN_REAP:
			_curve(w, m, age)
		R.COMET_NEST:
			if m.has("wand") and age <= 30:
				KeeperVolley.ramp(m.wand, age / 30.0)
				m.radius = 1.68 * m.wand.size
			if age < 15:
				m.a = w.player_pos()
				m.b = m.a + Kin.dir(m.n)
			elif age == 15:
				m.b = _target(w, a, Kin.dir(m.n), 10.5 * float(m.get("wand", {}).get("reach", 1.0)))
			elif age == 34 and w.sees(a, b):
				_pulse(w, m, b)
		R.RIPTIDE:
			FusionStrike.glide(w, m)
		R.FIREFLIES:
			if age == 14 and w.sees(a, b):
				FusionStrike.strip(w, m, a, b, m.hits)
				var next := _target(w, b, Kin.dir(int(m.n)), 4.0)
				m.points = PackedVector2Array([next])
			if age == 22 and not m.points.is_empty():
				FusionStrike.strip(w, m, b, FusionStrike.clip(w, b, m.points[0]), m.hits)


static func _crown(w: World, m: Dictionary, age: int) -> void:
	var meta: Dictionary = m.wand
	var t := minf(1.0, age / 17.0)
	if meta.accelerator:
		m.descent = 17.0 * lerpf(t, t * t, 0.25 * meta.accelerator) if age <= 17 else float(age)
	KeeperVolley.ramp(meta, age / 14.0)
	m.radius = 2.45 * meta.size
	for pulse: Vector2i in meta.pulses:
		if age == pulse.x:
			m.hits = PackedInt32Array()
			m.dmg = maxi(1, roundi(float(meta.amount) * pulse.y / meta.beats))
			_pulse(w, m, m.a)
	var inward := age - int(meta.pulses[-1].x)
	if not meta.rewind or inward <= 0 or inward > 8:
		return
	if inward == 1:
		m.hits = PackedInt32Array()
		m.dmg = roundi(meta.amount * meta.rewind / 1000.0)
	var outer := float(m.radius) * (9 - inward) / 8.0
	var inner := float(m.radius) * (8 - inward) / 8.0
	for i in w.aoe_candidates(m.a, outer):
		if not FusionStrike.eligible(w, i) or m.hits.has(w.actors.ids[i]):
			continue
		var point := w.actors.pos(i)
		var distance := Kin.length(point - m.a)
		if distance + w.actors.radius[i] < inner or distance - w.actors.radius[i] > outer:
			continue
		if w.sees(m.a, point):
			m.hits.append(w.actors.ids[i])
			FusionStrike.hit(w, m.recipe, point + (point - m.a), i, m.dmg, SimEvent.TAG_AREA)


static func _curve(w: World, m: Dictionary, age: int) -> void:
	var returns: bool = m.recipe == R.TWIN_REAP
	var a: Vector2 = m.a
	var b: Vector2 = m.b
	var span := int(m.span) / 2 if returns else int(m.span)
	var step := age if age <= span else 2 * span - age
	var t := float(step) / span
	if m.has("wand"):
		var meta: Dictionary = m.wand
		if age <= meta.delay:
			return
		var steps := 23.0 if returns else 27.0
		if meta.returning:
			meta.t = maxf(0.0, meta.t - meta.speed * meta.reverse / (1000.0 * steps))
			if meta.t <= 0.0:
				m.left = 0
		else:
			meta.t = minf(1.0, meta.t + meta.speed / steps)
			KeeperVolley.ramp(meta, meta.t)
			m.radius = 0.47 * meta.size
		t = meta.t
		age = span + 2 if meta.returning and returns else 0
	var off := Kin.dir((Kin.angle_of(b - a) + 1024) & 4095)
	var arc := 4.0 * t * (1.0 - t) * (1.9 if returns else 1.34)
	var to := a.lerp(b, t) + off * (arc * int(m.n) * (-1 if age > span else 1))
	var prev: Vector2 = m.points[1]
	var p := FusionStrike.clip(w, prev, to)
	if age == span + 1:
		m.hits = PackedInt32Array()
	FusionStrike.strip(w, m, prev, p, m.hits)
	m.points = PackedVector2Array([prev, p])
	if m.has("wand") and t >= 1.0 and not m.wand.returning:
		if returns or m.wand.rewind:
			m.wand.returning = true
			m.hits = PackedInt32Array()
			m.dmg = roundi(m.dmg * ((1.0 if returns else 0.0) + m.wand.rewind / 1000.0))
		else:
			m.left = 0
	if p != to:
		m.left = 0


static func _pulse(w: World, m: Dictionary, point: Vector2) -> void:
	FusionStrike.strip(w, m, point, point, m.hits)
