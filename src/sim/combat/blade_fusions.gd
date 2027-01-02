class_name BladeFusions
extends RefCounted
## Physical Blade recipes share the shrine's saved mark records. Only a primary
## swing starts one. Delayed hits use FusionStrike so they cannot trigger a new swing.

const R := FusionRecipes.Recipe
const NAMES: Array[StringName] = [
	&"iron_wake",
	&"counterweight",
	&"scissor_blades",
	&"blade_halo",
	&"undertow",
	&"outer_edge",
	&"harpoon",
	&"piston",
	&"backswing",
	&"fault_fan",
	&"crosscut",
	&"blade_stitch",
]
## Damage per contact, as a percentage of one primary hit. Two blades, three
## fan teeth and two piston strokes have smaller individual shares.
const SHARE := [76, 128, 42, 34, 78, 105, 88, 42, 94, 37, 51, 65]
const HALO_TICKS := 44
const HOOK_REEL := 11


static func swing(w: World, ctx: AttackContext) -> void:
	for at in range(0, w.fusions.size(), Fusions.STRIDE):
		var recipe := w.fusions[at]
		if recipe < R.IRON_WAKE or recipe > R.BLADE_STITCH or Fusions.active(w, recipe) != at:
			continue
		var i := recipe - R.IRON_WAKE
		var level := w.fusions[at + Fusions.SECONDARY_LEVEL] - 1
		var scale := 100 + 12 * level + 15 * w.fusions[at + Fusions.UPGRADES]
		var damage := maxi(1, (ctx.damage * int(SHARE[i]) * scale + 5000) / 10000)
		_cast(w, recipe, NAMES[i], ctx.origin, ctx.angle, damage)


static func _cast(
	w: World, recipe: int, kind: StringName, a: Vector2, angle: int, dmg: int
) -> void:
	var dir := Kin.dir(angle)
	var side := dir.orthogonal()
	match recipe:
		R.IRON_WAKE:
			_travel(w, recipe, kind, a, a + dir * 4.8, 0.26, dmg, Stats.area(w, 0.88))
		R.COUNTERWEIGHT:
			var center := FusionStrike.clip(w, a, a + dir * 2.45)
			w.forge.add(recipe, kind, center, a, 26, dmg, Stats.area(w, 1.48))
		R.SCISSOR_BLADES:
			for signum: int in [-1, 1]:
				var start := FusionStrike.clip(w, a, a + side * (signum * 1.20))
				var end := a + dir * 4.0 - side * (signum * 1.20)
				_travel(w, recipe, kind, start, end, 0.28, dmg, Stats.area(w, 0.49))
		R.BLADE_HALO:
			for signum: int in [-1, 1]:
				var heading := angle + signum * 1024
				var tip := FusionStrike.clip(w, a, a + Kin.dir(heading) * 1.94)
				var m := w.forge.add(recipe, kind, a, tip, HALO_TICKS, dmg, Stats.area(w, 0.40))
				m.target = heading
				m.n = signum
		R.UNDERTOW:
			var r := Stats.area(w, 3.25)
			var inner := Stats.area(w, 2.08)
			var m := w.forge.add(recipe, kind, a, a, 19, dmg, inner)
			m.points = PackedVector2Array([a + Vector2.RIGHT * r])
			for i in w.aoe_candidates(a, r):
				if not FusionStrike.eligible(w, i):
					continue
				var p := w.actors.pos(i)
				if Kin.length(p - a) <= r + w.actors.radius[i] and w.sees(a, p):
					_pull(w, i, a, r - inner + 0.30)
		R.OUTER_EDGE:
			w.forge.add(recipe, kind, a, a, 14, dmg, Stats.area(w, 3.55))
		R.HARPOON:
			_travel(w, recipe, kind, a, a + dir * 5.2, 0.48, dmg, Stats.area(w, 0.31))
		R.PISTON:
			var end := FusionStrike.clip(w, a, a + dir * 4.35)
			w.forge.add(recipe, kind, a, end, 23, dmg, Stats.area(w, 0.38))
		R.BACKSWING:
			w.forge.add(recipe, kind, a, a - dir, 16, dmg, Stats.area(w, 2.62))
		R.FAULT_FAN:
			for offset in range(-430, 431, 430):
				var end := a + Kin.dir(angle + offset) * 4.2
				_travel(w, recipe, kind, a, end, 0.24, dmg, Stats.area(w, 0.43))
		R.CROSSCUT:
			var center := FusionStrike.clip(w, a, a + dir * 2.0)
			for signum: int in [-1, 1]:
				var arm := (dir + side * signum) * 1.16
				var start := FusionStrike.clip(w, center, center - arm)
				var end := FusionStrike.clip(w, center, center + arm)
				var m := w.forge.add(recipe, kind, start, end, 20, dmg, Stats.area(w, 0.44))
				m.n = 5 if signum < 0 else 10
		R.BLADE_STITCH:
			var pin := FusionStrike.clip(w, a, a + dir * 2.45)
			for m in w.forge.marks:
				if m.recipe == recipe and m.n == 0 and m.left > 0:
					m.b = FusionStrike.clip(w, m.a, pin)
					m.n = 1
					m.span = 12
					m.left = 12
					FusionStrike.strip(w, m, m.a, m.b)
			w.forge.add(recipe, kind, pin, a, 120, dmg, Stats.area(w, 0.65))


static func _travel(
	w: World,
	recipe: int,
	kind: StringName,
	a: Vector2,
	end: Vector2,
	speed: float,
	damage: int,
	radius: float
) -> void:
	var b := FusionStrike.clip(w, a, end)
	var ticks := maxi(1, ceili(Kin.length(b - a) / speed))
	w.forge.add(recipe, kind, a, b, ticks, damage, radius)


static func advance(w: World, m: Dictionary) -> void:
	var age := int(m.span) - int(m.left)
	var a: Vector2 = m.a
	var b: Vector2 = m.b
	match int(m.recipe):
		R.IRON_WAKE, R.SCISSOR_BLADES, R.FAULT_FAN:
			FusionStrike.glide(w, m)
		R.COUNTERWEIGHT:
			if m.n == 0:
				m.b = w.player_pos()
				if m.left <= 9 or Kin.length(m.b - a) >= 3.65:
					m.n = 1
					m.left = 9
					FusionStrike.strip(w, m, a, a)
		R.BLADE_HALO:
			var center := w.player_pos()
			var direction := Kin.dir(int(m.target) + int(m.n) * age * 4096 / HALO_TICKS)
			var next := FusionStrike.clip(w, center, center + direction * 1.94)
			m.a = center
			m.b = next
			# A dash must not turn a short orbit into a room-wide cutting line.
			if Kin.length(next - b) > 1.4 or not w.sees(b, next):
				b = next
			FusionStrike.strip(w, m, b, next, m.hits)
		R.UNDERTOW:
			if age == 11:
				FusionStrike.strip(w, m, a, a)
		R.OUTER_EDGE:
			_rim(w, m, age)
		R.HARPOON:
			_hook(w, m, age)
		R.PISTON:
			if age == 6 or age == 14:
				var tip := a.lerp(b, 0.76 if age == 6 else 1.0)
				FusionStrike.strip(w, m, a, FusionStrike.clip(w, a, tip))
		R.BACKSWING:
			if age == 6:
				_rear(w, m)
		R.CROSSCUT:
			if age == int(m.n):
				FusionStrike.strip(w, m, a, FusionStrike.clip(w, a, b))
		R.BLADE_STITCH:
			if m.n == 0 and age == 3:
				FusionStrike.strip(w, m, a, a)


## Use the same collision-aware displacement as the Blade's other attacks. Bosses
## resist displacement and elites move half as far. Never pull through the player.
static func _pull(w: World, i: int, center: Vector2, max_m: float) -> void:
	var p := w.actors.pos(i)
	var gap := Kin.length(p - center) - w.player.radius_m - w.actors.radius[i] - 0.28
	if gap > 0.0:
		BladeForms.hit_push(w, i, p + (p - center), minf(gap, max_m))


static func _rim(w: World, m: Dictionary, age: int) -> void:
	var center: Vector2 = m.a
	var radius := float(m.radius) * (0.50 + 0.50 * float(age) / int(m.span))
	for i in w.aoe_candidates(center, radius + 0.17):
		if not FusionStrike.eligible(w, i) or m.hits.has(w.actors.ids[i]):
			continue
		var p := w.actors.pos(i)
		if absf(Kin.length(p - center) - radius) <= w.actors.radius[i] + 0.17 and w.sees(center, p):
			m.hits.append(w.actors.ids[i])
			FusionStrike.hit(w, m.recipe, center, i, m.dmg, SimEvent.TAG_AREA)


static func _rear(w: World, m: Dictionary) -> void:
	var center: Vector2 = m.a
	var back: Vector2 = m.b - center
	for i in w.aoe_candidates(center, m.radius):
		if not FusionStrike.eligible(w, i):
			continue
		var p := w.actors.pos(i)
		if (p - center).dot(back) < 0.0 or Kin.length(p - center) > m.radius + w.actors.radius[i]:
			continue
		if w.sees(center, p):
			FusionStrike.hit(w, m.recipe, center, i, m.dmg, SimEvent.TAG_AREA)


static func _hook(w: World, m: Dictionary, age: int) -> void:
	if m.target >= 0:
		var actor := w.actors.index_of(m.target)
		if actor > 0:
			m.b = w.actors.pos(actor)
		m.a = w.player_pos()
		return
	var a: Vector2 = m.a
	var p := a.lerp(m.b, float(age) / int(m.span))
	var start := a.lerp(m.b, float(age - 1) / int(m.span))
	var end := FusionStrike.clip(w, start, p)
	var best := INF
	var target := -1
	for i in w.aoe_candidates(end, float(m.radius) + 0.5):
		if not FusionStrike.eligible(w, i):
			continue
		var point := w.actors.pos(i)
		var t := Collide.sweep_vs_circle(start, end, m.radius, point, w.actors.radius[i])
		if t >= 0.0 and t < best and w.sees(start, point):
			best = t
			target = i
	if target >= 0:
		m.target = w.actors.ids[target]
		m.b = w.actors.pos(target)
		m.span = HOOK_REEL
		m.left = HOOK_REEL
		FusionStrike.hit(w, m.recipe, a, target, m.dmg)
		_pull(w, target, w.player_pos(), 2.6)
	elif end != p:
		m.left = 0
