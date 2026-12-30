class_name LiveRail
extends RefCounted
## A lane is one rail, even when Homing bent it into many legs. Check the last volleys
## first, discharge each rail just once, then lay the new lanes simultaneously.

const RECIPE := FusionRecipes.Recipe.LIVE_RAIL
const LIFE := 120
const LINK := 0.18
const RADIUS := 2.25
const PULSE := 15
const RATE := 600


## A stock Laser takes 180 ticks to recover. Trade the same fraction of each shot's damage
## for recovery, so even an unboosted Laser can play the two-second crossing game.
static func tune(w: World, s: AttackSpec) -> void:
	if Laser.held(s) and Fusions.active(w, RECIPE) >= 0:
		s.period_ticks = maxi(1, s.period_ticks * RATE / 1000)
		s.beam_permille = maxi(1, s.beam_permille * RATE / 1000)


static func cast(w: World, s: AttackSpec, beams: Array[Dictionary], full: int) -> void:
	var at := Fusions.active(w, RECIPE)
	if at < 0 or full <= 0:
		return
	var paths := _paths(beams)
	var count := 2 + w.fusions[at + Fusions.UPGRADES]
	var contacts: Array[Dictionary] = []
	var shared := {}
	for m in w.forge.marks:
		if m.kind != &"rail" or not _touches(m.points, paths):
			continue
		m.kind = &"rail_pulse"
		m.left = PULSE
		m.span = PULSE
		for contact in _targets(w, m, count):
			contacts.append(contact)
			shared[contact.i] = int(shared.get(contact.i, 0)) + 1
	for c in contacts:
		var share := Laser.contact_share(s, shared[c.i])
		var amount := maxi(1, int(c.dmg) * share / 1000)
		w.forge.add(RECIPE, &"rail_arc", c.p, w.actors.pos(c.i), PULSE, 0, 0.08)
		FusionStrike.hit(w, RECIPE, c.p, c.i, amount)
	# More Lightning levels amplify the stored current in addition to the retained element.
	var power := 330 + 45 * (w.fusions[at + Fusions.SECONDARY_LEVEL] - 1)
	for points: PackedVector2Array in paths.values():
		if points.size() > 1:
			var end := points[points.size() - 1]
			var dmg := maxi(1, full * power / 1000)
			var rail := w.forge.add(RECIPE, &"rail", points[0], end, LIFE, dmg, RADIUS)
			rail.points = points


static func _paths(beams: Array[Dictionary]) -> Dictionary:
	var paths := {}
	for b in beams:
		if b.kind != LaserMods.K_MAIN:
			continue
		var lane := int(b.lane)
		if not paths.has(lane):
			paths[lane] = PackedVector2Array([b.from])
		var points: PackedVector2Array = paths[lane]
		var count := points.size()
		if Kin.length(b.to - points[count - 1]) < 0.005:
			continue
		# Coalesce genuinely straight pieces, keeping turns, bounces and bent Homing shots.
		if count >= 2:
			var q := FusionStrike.closest(points[count - 2], b.to, points[count - 1])
			if Kin.length(q - points[count - 1]) < 0.006:
				points[count - 1] = b.to
				continue
		points.append(b.to)
	return paths


static func _touches(rail: PackedVector2Array, paths: Dictionary) -> bool:
	for k in range(1, rail.size()):
		var a := rail[k - 1]
		var b := rail[k]
		var bounds := Rect2(a, Vector2.ZERO).expand(b).grow(LINK)
		for path: PackedVector2Array in paths.values():
			for j in range(1, path.size()):
				var c := path[j - 1]
				var d := path[j]
				if not bounds.intersects(Rect2(c, Vector2.ZERO).expand(d), true):
					continue
				# Opposing shots touching only at their shared muzzle do not cross a rail.
				if k == 1 and j == 1 and Kin.length(a - c) <= LINK and (b - a).dot(d - c) <= 0.0:
					continue
				if FusionStrike.crosses(a, b, c, d):
					return true
				if (
					Kin.length(a - FusionStrike.closest(c, d, a)) <= LINK
					or Kin.length(b - FusionStrike.closest(c, d, b)) <= LINK
					or Kin.length(c - FusionStrike.closest(a, b, c)) <= LINK
					or Kin.length(d - FusionStrike.closest(a, b, d)) <= LINK
				):
					return true
	return false


## Distance to the nearest visible part of the conductor, with actor order breaking ties.
static func _targets(w: World, m: Dictionary, count: int) -> Array[Dictionary]:
	var best: Array[Dictionary] = []
	var points: PackedVector2Array = m.points
	var bounds := Rect2(points[0], Vector2.ZERO)
	for p in points:
		bounds = bounds.expand(p)
	var center := bounds.get_center()
	for i in w.aoe_candidates(center, Kin.length(bounds.size) * 0.5 + m.radius):
		if not FusionStrike.eligible(w, i):
			continue
		var p := w.actors.pos(i)
		var dist := float(m.radius) + w.actors.radius[i]
		var from := Vector2.ZERO
		var found := false
		for j in range(1, points.size()):
			var q := FusionStrike.closest(points[j - 1], points[j], p)
			var d := Kin.length(p - q)
			if d <= dist and w.sees(q, p):
				dist = d
				from = q
				found = true
		if found:
			var k := best.size()
			while k > 0 and best[k - 1].d > dist:
				k -= 1
			if k < count:
				best.insert(k, {"i": i, "p": from, "d": dist, "dmg": m.dmg})
				if best.size() > count:
					best.pop_back()
	return best
