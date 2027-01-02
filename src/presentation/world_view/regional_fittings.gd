extends RefCounted
## Repeated collars, threshold ornaments and breakables share a mesh across the floor.
const Forge := preload("res://src/presentation/world_view/device_forge.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BRONZE := Color("#b37d43")
const IRON := Color("#403b44")
const GOLD := Color("#e8b05e")
const OAK := Color("#744730")
const LEAF := Color("#86aa47")
const TEAL := Color("#2f8c87")
const CREAM := Color("#ffd996")
const EMBER := Color("#fb702b")
static var _parts := {}


static func _add(parent: Node3D, key: String, label: String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = _parts[key]
	mesh.name = label
	parent.add_child(mesh)
	return mesh


static func accent(parent: Node3D, biome: StringName, r: float) -> void:
	var key := "%s_base_%s" % [biome, r]
	if not _parts.has(key):
		var f := Forge.new()
		match biome:
			&"wispwood":
				for i in 5:
					var v := X.rotated(Y, i * TAU / 5)
					var a := v * (r - 0.18) + Y * 0.35
					var b := v * (r + 0.035) + Y * 0.11
					var c := v.rotated(Y, 0.65) * (r + 0.15) + Y * 0.016
					f.pole(a, b, 0.092, OAK, 0.065)
					f.pole(b, c, 0.067, OAK, 0.024)
					f.oval(b + Y * 0.092, 0.342, 0.072, LEAF, (Y + v).normalized())
					f.oval(b + Y * 0.048, 0.257, 0.068, LEAF.darkened(0.25), (c - b).normalized())
			&"belfry":
				for i in 8:
					var v := X.rotated(Y, i * TAU / 8)
					var at := v * r + Y * 0.076
					f.block(at, Vector3(0.24, 0.15, 0.21), IRON, Basis(Y, i * TAU / 8), 0.38)
					f.disc(at + Y * 0.069, 0.082, 0.08, BRONZE, Y, 0.53)
			&"hanging_market":
				var count := maxi(8, int(r * 12.0) * 2)
				for i in count:
					var a := TAU * i / count
					var v := X.rotated(Y, a)
					var span := r * TAU / count * 0.87
					var dye := TEAL if i % 2 else CREAM
					f.block(v * r + Y * 0.033, Vector3(0.17, 0.065, span), dye, Basis(Y, a))
		_parts[key] = f.finish()
	_add(parent, key, "Threshold")


static func collar(parent: Node3D, biome: StringName, pillar: bool) -> void:
	var key := "%s_collar_%s" % [biome, pillar]
	if not _parts.has(key):
		var f := Forge.new()
		var r := 0.525 if pillar else 0.331
		for h: float in [0.09, 1.396 if pillar else 0.77]:
			var center := Y * h
			match biome:
				&"wispwood":
					for i in 6:
						var a := X.rotated(Y, TAU * i / 6.0)
						var b := a.rotated(Y, TAU / 6.0)
						var arm := (a + b).normalized()
						f.pole(center + a * r, center + b * r, 0.043, OAK)
						f.oval(
							center + arm * (r - 0.02),
							0.31,
							0.058,
							LEAF,
							(b - a + Y * 0.42).normalized()
						)
				&"belfry":
					f.disc(center, r, 0.103, IRON, Y, 0.43)
					f.disc(center, r + 0.007, 0.055, BRONZE, Y, 0.52)
					for i in 10:
						var a := X.rotated(Y, TAU * i / 10.0)
						f.disc(center + a * r, 0.036, 0.046, GOLD, a, 0.48)
				&"hanging_market":
					f.disc(center, r, 0.112, TEAL)
					for i in 8:
						var a := TAU * i / 8.0
						var turn := Basis(Y, a) * Basis(X, PI / 4)
						f.block(
							center + X.rotated(Y, a) * r, Vector3(0.048, 0.091, 0.091), CREAM, turn
						)
		_parts[key] = f.finish()
	_add(parent, key, "Collars")


static func container(parent: Node3D, biome: StringName, kind: int) -> Node3D:
	var key := "%s_vessel_%s" % [biome, kind]
	var explosive := kind == WorldReader.BREAKABLE_EXPLOSIVE
	if not _parts.has(key):
		var f := Forge.new()
		var colors := InteractionLooks.look(biome)
		match kind:
			WorldReader.BREAKABLE_CRATE:
				_case(f, biome, colors.wood)
			WorldReader.BREAKABLE_URN:
				_jar(f, biome, colors.clay)
			_:
				_keg(f, biome, colors, explosive)
		_parts[key] = f.finish()
		if explosive:
			var cap := Forge.new()
			cap.disc(Y * 0.935, 0.306, 0.082, IRON, Y, 0.26)
			cap.disc(Y * 0.979, 0.236, 0.031, colors.keg)
			cap.disc(Vector3(0.103, 1.032, 0), 0.069, 0.12, GOLD, Y, 0.36)
			cap.oval(Vector3(0.103, 1.125, 0), 0.169, 0.035, EMBER, Y, 1.9)
			_parts[key + "_lid"] = cap.finish()
	_add(parent, key, "Model")
	return _add(parent, key + "_lid", "Lid") if explosive else null


static func _case(f: Forge, biome: StringName, wood: Color) -> void:
	var band := {&"wispwood": GOLD, &"belfry": IRON, &"hanging_market": TEAL}
	for i in 4:
		var col := wood.lightened((i % 2) * 0.064)
		f.block(Y * (0.092 + i * 0.178), Vector3(0.699, 0.177, 0.68), col)
	for s: float in [-1, 1]:
		var z := Z * s * 0.218
		f.block(z + Y * 0.713, Vector3(0.79, 0.047, 0.087), band[biome])
		for side: float in [-1, 1]:
			var at := z + X * side * 0.357 + Y * 0.36
			f.block(at, Vector3(0.071, 0.715, 0.09), band[biome])
			f.disc(at + Y * 0.245, 0.032, 0.12, BRONZE, X, 0.45)
		match biome:
			&"wispwood":
				f.pole(z + X * 0.39 + Y * 0.11, -z + X * 0.39 + Y * 0.63, 0.025, OAK)
				f.oval(z + Y * 0.754, 0.37, 0.056, LEAF, (X + Z * 0.31).normalized())
			&"belfry":
				f.block(
					Y * 0.36 + Z * s * 0.347, Vector3(0.8, 0.088, 0.071), BRONZE, Basis(Z, 0.73)
				)
			_:
				f.block(
					Y * 0.36 + Z * s * 0.354, Vector3(0.24, 0.24, 0.035), CREAM, Basis(Z, PI / 4)
				)


static func _jar(f: Forge, biome: StringName, clay: Color) -> void:
	var shape := [
		[0, 0.156], [0.089, 0.203], [0.401, 0.319], [0.57, 0.283], [0.685, 0.132], [0.79, 0.164]
	]
	var glaze := CREAM if biome == &"hanging_market" else GOLD
	if biome == &"belfry":
		shape = [[0, 0.219], [0.113, 0.274], [0.591, 0.286], [0.71, 0.133], [0.79, 0.151]]
	elif biome == &"wispwood":
		shape = [[0, 0.126], [0.28, 0.303], [0.55, 0.284], [0.75, 0.172], [0.79, 0.173]]
	f.lathe(Vector3.ZERO, shape, clay)
	f.disc(Y * 0.562, 0.293, 0.043, glaze)
	f.disc(Y * 0.788, 0.184, 0.064, glaze)
	f.disc(Y * 0.822, 0.127, 0.005, clay.darkened(0.76))
	if biome == &"wispwood":
		for i in 5:
			var a := X.rotated(Y, TAU * i / 5)
			f.oval(a * 0.248 + Y * 0.618, 0.321, 0.072, LEAF, (Y + a * 0.47).normalized())
	else:
		for s: float in [-1, 1]:
			var p := X * s * 0.36 + Y * 0.584
			f.pole(X * s * 0.19 + Y * 0.701, p, 0.036, clay)
			f.pole(X * s * 0.231 + Y * 0.343, p, 0.038, clay)


static func _keg(f: Forge, biome: StringName, colors: Dictionary, explosive: bool) -> void:
	var dye: Color = colors.keg if explosive else colors.wood
	var band: Color = colors.keg_band if explosive else colors.metal
	f.lathe(Vector3.ZERO, [[0, 0.28], [0.406, 0.346], [0.898, 0.284]], dye)
	for h in [0.12, 0.733]:
		f.disc(Y * float(h), 0.326, 0.073, IRON, Y, 0.45)
	f.disc(Y * 0.46, 0.354, 0.111, band, Y, 0.29)
	if explosive:
		for i in 6:
			var a := TAU * i / 6
			f.block(
				X.rotated(Y, a) * 0.353 + Y * 0.46,
				Vector3(0.046, 0.13, 0.13),
				IRON,
				Basis(Y, a) * Basis(X, PI / 4)
			)
	elif biome == &"belfry":
		f.disc(Y * 0.891, 0.301, 0.061, BRONZE, Y, 0.45)
		f.disc(Y * 0.927, 0.127, 0.044, IRON, Y, 0.43)
	else:
		f.disc(Y * 0.874, 0.301, 0.052, band)
		f.disc(Y * 0.902, 0.238, 0.014, dye.darkened(0.23))


## A grille hangs on both sides of the stock bars. The narrow same-shape
## version rides a timed gate, leaving the central seal and mural legible.
static func rails(
	parent: Node3D, biome: StringName, width: float, depth: float, height: float, grille := false
) -> void:
	var key := "%s_rails_%s" % [biome, grille]
	if not _parts.has(key):
		var f := Forge.new()
		for s: float in [-1, 1]:
			var rail := X * s
			match biome:
				&"wispwood":
					for side: float in [-1, 1]:
						var p := rail + Z * side * 1.202
						for j in 4:
							var tip := p + Y * 0.613 + Z * side * (0.133 if j % 2 else -0.133)
							f.pole(p, tip, 0.071, OAK, 0.106)
							f.pole(p.lerp(tip, 0.55), tip - Z * side * 0.229, 0.069, OAK, 0.006)
							f.oval(tip, 0.272, 0.079, LEAF, (Y + side * Z).normalized())
							p = tip
				&"belfry":
					for side: float in [-1, 1]:
						for j in 7:
							var p := rail + Z * side * 1.174 + Y * (0.218 + j * 0.35)
							f.block(p, Vector3(0.083, 0.332, 0.162 if j % 2 else 0.081), BRONZE)
							if j % 2:
								f.block(p + X * s * 0.046, Vector3(0.035, 0.198, 0.078), IRON)
					if not grille:
						f.gear(rail + Z * s * 1.178 + Y * 1.265, 0.272, BRONZE, X, 8)
				_:
					for side: float in [-1, 1]:
						var edge := rail + Z * side * 1.283
						f.block(edge + Y * 1.243, Vector3(0.114, 2.411, 0.152), TEAL)
						for i in 9:
							f.block(
								edge + Y * (0.149 + 0.269 * i) + X * s * 0.062,
								Vector3(0.034, 0.118, 0.118),
								CREAM,
								Basis(X, PI / 4)
							)
					if grille:
						for j in 5:
							f.block(
								rail + Y * (j * 0.496 + 0.266), Vector3(0.074, 0.109, 2.572), OAK
							)
		_parts[key] = f.finish()
	_add(parent, key, "Rails").scale = Vector3(depth, height / 2.5, width / 3.0)


## One removable mesh contains the stream and surface. The empty basin
## remains readable when a player returns to a spent fountain.
static func fountain(parent: Node3D, biome: StringName) -> MeshInstance3D:
	var bowl := Forge.new()
	var water := Forge.new()
	var source := InteractionLooks.color(biome, "water")
	var stone := Color("#61705d") if biome == &"wispwood" else Color("#67504a")
	if biome == &"hanging_market":
		stone = Color("#b17c54")
	bowl.lathe(
		Vector3.ZERO,
		[[0, 0.752], [0.153, 0.818], [0.231, 0.669], [0.538, 0.764], [0.603, 0.779]],
		stone,
		Y,
		12
	)
	bowl.disc(Y * 0.617, 0.684, 0.026, stone.darkened(0.45))
	var lip := TEAL if biome == &"hanging_market" else BRONZE
	for j in 12:
		var a := TAU * j / 12
		var point := X.rotated(Y, a)
		var dye := lip if j % 2 or biome == &"belfry" else stone.lightened(0.25)
		bowl.block(point * 0.724 + Y * 0.653, Vector3(0.149, 0.158, 0.389), dye, Basis(Y, a))
		if biome == &"wispwood":
			bowl.pole(point * 0.891, point * 0.722 + Y * 0.691, 0.139, OAK, 0.061)
			bowl.oval(point * 0.749 + Y * 0.744, 0.445, 0.082, LEAF, (Y + point).normalized())
		elif biome == &"hanging_market":
			# Inset the tiles in the sloped faces between the bowl's corners.
			var face := Basis(Y, a + PI / 12)
			bowl.block(
				face.x * 0.704 + Y * 0.423,
				Vector3(0.060, 0.198, 0.198),
				TEAL,
				face * Basis(Z, -0.29) * Basis(X, PI / 4)
			)
		else:
			bowl.disc(point * 0.737 + Y * 0.447, 0.065, 0.083, BRONZE, point, 0.58)
	bowl.disc(-Z * 0.499 + Y * 0.991, 0.151, 0.757, stone)
	bowl.disc(-Z * 0.499 + Y * 1.36, 0.191, 0.087, lip)
	bowl.pole(-Z * 0.49 + Y * 1.233, -Z * 0.085 + Y * 1.167, 0.111, lip, 0.073)
	bowl.put(parent, "Basin")
	water.disc(Y * 0.655, 0.669, 0.032, source, Y, 0.16, 0.27)
	water.pole(-Z * 0.076 + Y * 1.169, Y * 0.995, 0.062, source, 0.051)
	water.pole(Y * 0.997, Y * 0.682, 0.055, source, 0.052)
	water.disc(Y * 0.682, 0.179, 0.019, source.lightened(0.27), Y, 0.12, 0.37)
	return water.put(parent, "Water")


static func hazard(parent: Node3D, biome: StringName) -> void:
	var f := Forge.new()
	match biome:
		&"void":
			var stone := Color("#392158")
			f.lathe(
				Y * 0.04, [[0, 0.15], [0.32, 0.66], [0.95, 0.5], [1.32, 0.08]], stone, Y, 5, 0.43
			)
			f.disc(Y * 0.45, 0.62, 0.058, EMBER, Y, 0.3, 0.9)
			for k in 6:
				var p := X.rotated(Y, TAU * float(k) / 6.0)
				var axis := (Y + p * 0.46).normalized()
				f.lathe(p * 0.63, [[0, 0.20], [0.27, 0.13], [0.56, 0.015]], stone, axis, 4)
				f.oval(p * 0.7 + Y * 0.12, 0.22, 0.041, EMBER, axis, 0.88)
		&"wispwood":
			for i in 7:
				var a := X.rotated(Y, TAU * i / 7)
				var root := a * 0.525
				var elbow := root + a * 0.132 + Y * (0.39 + 0.1 * (i % 3))
				f.pole(root, elbow, 0.14, OAK, 0.105)
				var end := elbow - a * 0.212 + Y * 0.338
				f.pole(elbow, end, 0.108, OAK, 0.057)
				f.pole(end, end - a * 0.198 + Y * 0.112, 0.058, EMBER, 0.002)
			f.oval(Y * 0.529, 1.33, 0.212, EMBER, Y, 0.65)
		&"belfry":
			f.lathe(
				Vector3.ZERO,
				[[0, 0.66], [0.14, 0.682], [0.355, 0.47], [1.11, 0.413], [1.32, 0.17]],
				IRON,
				Y,
				10,
				0.42
			)
			f.disc(Y * 0.133, 0.692, 0.09, EMBER, Y, 0.4, 0.45)
			f.disc(Y * 1.059, 0.474, 0.141, BRONZE, Y, 0.52)
			f.disc(Y * 1.348, 0.168, 0.29, IRON, Y, 0.32)
		_:
			_case(f, &"hanging_market", OAK)
			f.disc(Y * 0.791, 0.132, 0.081, EMBER, Y, 0.21, 0.69)
	var part := f.put(parent, "Impact")
	if biome == &"hanging_market":
		part.scale = Vector3.ONE * 1.52
