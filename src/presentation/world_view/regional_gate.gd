extends RefCounted
## Separate jambs keep the carved piers unscaled for variable-width openings.
## The two faces of the moving leaf share a single recessed seal socket.
const Forge := preload("res://src/presentation/world_view/device_forge.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BRASS := Color("#b37e41")
const IRON := Color("#393644")
const PALE := Color("#e3b067")
const OAK := Color("#604129")
const LEAF := Color("#8dab42")
const STONE := Color("#bc8457")
const TEAL := Color("#227a76")
const SPEC := {
	"width": 2.8,
	"slab_h": 2.60,
	"faces": Vector2(-0.2, 0.2),
	"seal_front": Vector3(-0.262, 1.32, 0.31),
	"seal_back": Vector3(0.262, 1.32, 0.31)
}


static func build(biome: StringName) -> Dictionary:
	var slab := Forge.new()
	var lintel := Forge.new()
	var parts := {}
	var tint := InteractionLooks.color(biome, "wood")
	for i in 10:
		var col := tint.lightened(0.05 * float(i % 3)).darkened(0.2)
		slab.block(Vector3(0, 1.3, 0.28 * (i - 4.5)), Vector3(0.26, 2.6, 0.28), col)
	for s: float in [-1, 1]:
		var post := Forge.new()
		match biome:
			&"wispwood":
				_wood(post, lintel, slab, s)
			&"belfry":
				_clock(post, lintel, slab, s)
			&"hanging_market":
				_arcade(post, lintel, slab, s)
		parts[&"jamb_n" if s < 0 else &"jamb_p"] = _part(post)
		slab.disc(Vector3(s * 0.205, 1.32, 0), 0.49, 0.105, BRASS, X, 0.58)
		slab.disc(Vector3(s * 0.236, 1.32, 0), 0.421, 0.06, IRON, X, 0.42)
		for y in [0.21, 2.39]:
			slab.block(Vector3(s * 0.15, y, 0), Vector3(0.09, 0.16, 2.79), IRON)
			for z in [-1.23, -0.83, 0.83, 1.23]:
				slab.disc(Vector3(s * 0.205, y, z), 0.057, 0.061, BRASS, X, 0.5)
	parts[&"slab"] = _part(slab)
	parts[&"lintel"] = _part(lintel)
	return {"parts": parts, "spec": SPEC}


static func _part(f: Forge) -> Dictionary:
	return {"mesh": f.finish(), "pivot": Vector3.ZERO, "material": null}


static func _wood(p: Forge, l: Forge, d: Forge, s: float) -> void:
	var base := Z * s * 0.39
	p.lathe(base, [[0, 0.47], [0.65, 0.33], [1.83, 0.29], [2.65, 0.42]], OAK, Y, 9)
	for i in 5:
		var u := X.rotated(Y, i * TAU / 5)
		var a := base + u * 0.47
		var b := base + u.rotated(Y, s * 0.44) * 0.236 + Y * 1.1
		var c := base + u.rotated(Y, s * 1.52) * 0.284 + Y * 2.16
		var e := base + u.rotated(Y, s * 2.08) * 0.37 + Y * 2.74
		var bark := OAK.lightened(0.042 * i)
		p.pole(a, b, 0.199, bark, 0.126)
		p.pole(b, c, 0.129, bark, 0.082)
		p.pole(c, e, 0.105, bark, 0.15)
		p.oval(c + u * 0.09, 0.55, 0.118, LEAF, (Y + u).normalized())
	for y in [0.73, 2.31]:
		p.disc(base + Y * float(y), 0.405, 0.092, BRASS, Y, 0.55)
	l.pole(Vector3(0, 2.68, s * 2.16), Vector3(0, 2.99, 0), 0.32, OAK, 0.265)
	l.pole(Vector3(0, 2.71, s * 1.3), Vector3(0, 3.54, s * 2.19), 0.208, OAK, 0.034)
	for side: float in [-1, 1]:
		var a := Vector3(0.357 * side, 2.35, s * 1.78)
		var b := Vector3(0.26 * side, 2.8, s * 1.09)
		var c := Vector3(0.23 * side, 3.03, 0)
		l.pole(a, b, 0.14, OAK.lightened(0.09), 0.126)
		l.pole(b, c, 0.128, OAK.lightened(0.09), 0.044)
		for k in 6:
			var u := Vector3(side * 0.37, 0.74 if k % 2 else 1, s * (0.6 if k % 2 else -0.5))
			var at := Vector3(side * 0.215, 3.17 - 0.09 * sin(k), s * (0.38 + k * 0.308))
			l.oval(at, 0.63, 0.164, LEAF.darkened(0.14 * (k % 3)), u.normalized())
		var center := Vector3(0.168 * side, 1.32, 0)
		for top: float in [-1, 1]:
			var elbow := center + Vector3(0, top * 0.52, s * 0.71)
			d.pole(center, elbow, 0.094, BRASS, 0.058)
			d.pole(elbow, center + Vector3(0, top * 0.68, s * 1.27), 0.06, BRASS, 0.018)
	if s > 0:
		l.oval(Y * 3.28, 0.81, 0.29, Color("#b4df5e"), Y, 0.32)


static func _clock(p: Forge, l: Forge, d: Forge, s: float) -> void:
	var base := Z * s * 0.41
	p.block(base + Y * 1.3, Vector3(0.76, 2.6, 0.77), IRON)
	for i in 3:
		p.block(base + Y * (1.3 * i), Vector3(0.96, 0.18, 0.86), IRON.lightened(0.1))
		p.disc(base + Y * (1.3 * i + 0.12), 0.441, 0.064, BRASS, Y, 0.57)
	for side: float in [-1, 1]:
		for i in 3:
			var at := base + Vector3(0.373 * side, 1.3, (i - 1) * 0.188)
			p.disc(at, 0.082, 2.18, BRASS.darkened(i * 0.14), Y, 0.48)
		p.gear(base + Vector3(0.453 * side, 1.32, 0), 0.34, BRASS, X, 8)
		for j in 3:
			var z := s * (0.454 + j * 0.37)
			d.block(Vector3(side * 0.149, 1.3, z), Vector3(0.08, 2.46, 0.088), BRASS)
		l.gear(Vector3(side * 0.401, 2.89, s * 0.854), 0.299, PALE, X, 9)
	l.block(Vector3(0, 2.845, s * 1.08), Vector3(0.762, 0.52, 2.16), IRON)
	l.block(Vector3(0, 3.139, s * 1.102), Vector3(0.901, 0.11, 2.21), BRASS)
	l.gear(Vector3(s * 0.398, 2.865, 0), 0.461, BRASS, X, 14)
	l.disc(Vector3(s * 0.488, 2.865, 0), 0.128, 0.058, PALE, X, 0.21, 0.46)


static func _arcade(p: Forge, l: Forge, d: Forge, s: float) -> void:
	var base := Z * s * 0.42
	for i in 6:
		p.block(
			base + Y * (i * 0.432 + 0.216),
			Vector3(0.79, 0.429, 0.765),
			STONE.darkened(0.078 * (i % 3))
		)
	for y in [0.14, 0.59, 2.07, 2.51]:
		p.block(base + Y * float(y), Vector3(0.853, 0.14, 0.83), TEAL)
	l.block(Vector3(0, 2.815, s * 1.1), Vector3(0.815, 0.49, 2.2), STONE)
	l.block(Vector3(0, 3.111, s * 1.128), Vector3(1.002, 0.16, 2.26), TEAL)
	for side: float in [-1, 1]:
		for i in 3:
			var at := base + Vector3(side * 0.41, 0.859 + i * 0.465, 0)
			p.block(at, Vector3(0.071, 0.307, 0.307), TEAL, Basis(X, PI / 4))
			p.disc(at + X * (side * 0.048), 0.065, 0.07, PALE, X, 0.39)
		for i in 6:
			var at := Vector3(side * 0.407, 2.841, s * (0.179 + 0.36 * i))
			l.block(at, Vector3(0.057, 0.224, 0.224), TEAL, Basis(X, PI / 4))
			l.disc(at + X * (side * 0.05), 0.049, 0.063, PALE, X, 0.38)
		for i in 2:
			var at := Vector3(side * 0.161, 0.823 + i * 1.0, s * 0.893)
			d.block(at, Vector3(0.07, 0.696, 0.696), TEAL, Basis(X, PI / 4))
			d.block(at + X * (side * 0.04), Vector3(0.065, 0.44, 0.44), BRASS, Basis(X, PI / 4))
			d.disc(at + X * (side * 0.08), 0.121, 0.081, IRON, X)
		var at := Vector3(side * 0.43, 2.74, s * 1.805)
		l.pole(at, at - Y * 0.368, 0.024, BRASS)
		l.oval(at - Y * 0.43, 0.394, 0.126, PALE, Y, 0.64)
