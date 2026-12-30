class_name FusionStrike
extends RefCounted
## Geometry and hit delivery shared by forged attacks. No trigger recursion or target
## through a wall. Secondary strikes are player-owned, so an attributed kill still counts.


static func eligible(w: World, i: int) -> bool:
	var a := w.actors
	return i > 0 and a.teams[i] == ActorStore.TEAM_ENEMY and a.dead[i] == 0 and a.hp[i] > 0


static func hit(w: World, recipe: int, from: Vector2, i: int, dmg: int, tags := 0) -> void:
	if dmg <= 0 or not eligible(w, i):
		return
	var pid := w.actors.ids[0]
	var before := w.last_hit_crit
	Damage.hit(
		w,
		i,
		dmg,
		pid,
		pid,
		w.take_root(),
		SimEvent.TAG_ABILITY | tags,
		from,
		w.actors.pos(i),
		FusionRecipes.id(recipe),
		0
	)
	w.last_hit_crit = before


static func clip(w: World, a: Vector2, b: Vector2, radius := 0.06) -> Vector2:
	var t := w.wall_entry(a, b, radius)
	return b if t < 0.0 else a + (b - a) * maxf(0.0, t - 0.001)


static func closest(a: Vector2, b: Vector2, p: Vector2) -> Vector2:
	var d := b - a
	var s := d.dot(d)
	return a if s <= 0.000001 else a + d * clampf((p - a).dot(d) / s, 0.0, 1.0)


## Intersection strictly inside the segments. Shared origins on consecutive swings are not
## crossings. The rail test separately handles parallel paths that physically touch.
static func crosses(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var ab := b - a
	var cd := d - c
	var n := ab.cross(cd)
	if absf(n) < 0.00001:
		return false
	var t := (c - a).cross(cd) / n
	var u := (c - a).cross(ab) / n
	return t > 0.001 and t < 0.999 and u > 0.001 and u < 0.999


## One hit per target on an open segment. Moving waves can supply the IDs hit on earlier ticks.
static func strip(
	w: World, m: Dictionary, a: Vector2, b: Vector2, exclude := PackedInt32Array()
) -> void:
	# A moving arena barrier can close between a telegraph and its strike.
	if a != b and m.kind == &"eruption":
		b = clip(w, a, b)
	var r := float(m.radius)
	for i in w.aoe_candidates((a + b) * 0.5, Kin.length(b - a) * 0.5 + r):
		if not eligible(w, i) or exclude.has(w.actors.ids[i]):
			continue
		var p := w.actors.pos(i)
		var q := closest(a, b, p)
		if Kin.length(q - p) <= r + w.actors.radius[i] and w.sees(q, p):
			exclude.append(w.actors.ids[i])
			hit(w, m.recipe, a, i, m.dmg, SimEvent.TAG_AREA)


## A traveling contact tests the complete path between sim frames. A multi-frame overlap can
## never deal its damage twice to the same actor, including when another actor dies and shifts rows.
static func launch(
	w: World, source: Dictionary, kind: StringName, from: Vector2, to: Vector2, speed: float
) -> Dictionary:
	var ticks := maxi(1, ceili(Kin.length(to - from) / speed))
	return w.forge.add(source.recipe, kind, from, to, ticks, source.dmg, source.radius)


static func glide(w: World, m: Dictionary) -> void:
	var age := float(m.span - m.left)
	var a: Vector2 = m.a
	var prev := a.lerp(m.b, (age - 1.0) / float(m.span))
	var next := a.lerp(m.b, age / float(m.span))
	var entry := w.wall_entry(prev, next, 0.045)
	if entry >= 0.0:
		next = prev.lerp(next, maxf(0.0, entry - 0.001))
		m.left = 0
	strip(w, m, prev, next, m.hits)
