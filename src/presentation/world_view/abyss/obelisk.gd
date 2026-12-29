extends RefCounted
## Split basalt monolith. Four instances share the masonry and pose atlas.
## Each opens along a glowing seam and settles into a short, spent pedestal.
const Stone := preload("heart_stone.gd")
const PropRig := preload("../prop_vat.gd")
const KEY := "abyss_obelisk"
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const TIP := 2.64
const CORE := 1.48
const BOUNDS := AABB(Vector3(-2, -3, -2), Vector3(4, 7, 4))
const SIDE := 0.428


static func build(model: PropRig) -> void:
	var present := model.control(25)
	var open := model.control(49)
	var struck := model.control(41)
	var spin := model.control(96, true)
	var foot := Stone.new()
	foot.block(Y * 0.084, Vector3(1.47, 0.168, 1.47), 0.083, 0.021, Stone.BASALT, Stone.LIP)
	foot.block(Y * 0.266, Vector3(1.12, 0.203, 1.12), 0.078, 0.026, Stone.STONE, Stone.MICA)
	for i in 4:
		var step := (X if i < 2 else Z) * (-1.0 if i % 2 == 0 else 1.0)
		foot.slab(step * 0.619 + Y * 0.215, Vector3(0.20, 0.114, 0.20))
	model.piece(foot)
	var root := model.pivot("Rise", present, _rise)
	for side: int in [-1, 1]:
		var split := model.pivot("Unseal", open, _unseal.bind(side), root)
		var rock := model.pivot("Collapse", struck, _collapse.bind(side), split)
		var plate := Stone.new()
		var relief := Stone.new()
		var tip := Stone.new()
		_leaf(plate, side)
		_carve(relief, side)
		_crown(tip, side)
		model.piece(plate, rock)
		model.piece(relief, rock, Color("#BE59FF"))
		model.piece(tip, rock, Color("#F176FF"))
	var exposed := model.pivot("Present", open, _expose, root)
	var gone := model.pivot("Release", struck, _release, exposed)
	var jewel := model.pivot("Crystal", spin, _spin, gone)
	var gold := Stone.new()
	gold.seed_crystal(Vector3.ZERO, 0.346, 1.018, Stone.AMBER)
	model.piece(gold, jewel, Color("#FFB325"))


static func _slice(y: float, z: float, side: int) -> Array:
	var row := []
	for p: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1)]:
		row.append(Vector3(side * (0.008 + p.x * z), y, z * p.y))
	return row


static func _leaf(plate: Stone, side: int) -> void:
	var levels := [
		_slice(0.34, SIDE, side),
		_slice(0.386, SIDE, side),
		_slice(2.235, 0.301, side),
		_slice(2.26, 0.286, side)
	]
	plate.shell(levels, [Stone.MICA, Stone.BASALT, Stone.LIP], Stone.STONE)
	plate.slab(Vector3(0.213 * side, 0.475, 0.0), Vector3(0.448, 0.081, 0.917))
	for sign_z: int in [-1, 1]:
		var from := Vector3(side * 0.393, 0.513, sign_z * 0.413)
		var to := Vector3(side * 0.284, 2.229, sign_z * 0.289)
		plate.taper(from, to, 0.032, 0.021, Stone.MICA)


static func _crown(tip: Stone, side: int) -> void:
	tip.shell([_slice(2.26, 0.286, side), _slice(TIP, 0.010, side)], [Stone.MICA, Stone.LIP])


## Raised facets form the two sides of each broken glyph. Every half moves
## with the stone that bears it. Carved forms remain legible on a calm frame.
static func _carve(mark: Stone, side: int) -> void:
	var glyphs := [
		[Vector2(0.015, 0.74), Vector2(0.124, 0.906), Vector2(0.015, 1.062)],
		[Vector2(0.157, 1.159), Vector2(0.015, 1.209), Vector2(0.134, 1.379)],
		[Vector2(0.134, 1.379), Vector2(0.029, 1.50)],
		[
			Vector2(0.014, 1.627),
			Vector2(0.102, 1.696),
			Vector2(0.134, 1.884),
			Vector2(0.014, 2.053)
		],
	]
	for face in 3:
		var turn := Basis(Y, [0.0, PI, side * PI * 0.5][face])
		for j in glyphs.size():
			var points: Array = glyphs[j]
			var last: Vector3
			for i in points.size():
				var p: Vector2 = points[i]
				var depth := 0.035 + SIDE - 0.0687 * (p.y - 0.386)
				var x := p.x * side if face < 2 else (p.x - 0.061)
				var v := turn * Vector3(x, p.y, depth)
				if i > 0:
					mark.taper(last, v, 0.017, 0.023, Stone.LAVENDER, 0.81)
				last = v


static func _rise(values: Array) -> Transform3D:
	var u := clampf(float(values[0]), 0.0, 1.0)
	return Transform3D(Basis.IDENTITY, -Y * (1.0 - u) * 2.44)


static func _unseal(values: Array, side: int) -> Transform3D:
	var u := smoothstep(0.0, 1.0, float(values[0]))
	var tilt := (
		Basis(Z, -side * u * 0.139)
		* Basis.from_scale(Vector3(0.71, 0.59, 0.85).lerp(Vector3.ONE, 1.0 - u))
	)
	return Transform3D(tilt, Vector3(side * 0.409 * u, 0.029 * u, 0.0))


static func _collapse(values: Array, side: int) -> Transform3D:
	var u := smoothstep(0.0, 1.0, float(values[0]))
	var turn := Basis(X, -0.22 * side * u) * Basis(Z, -0.28 * side * u)
	turn *= Basis.from_scale(Vector3.ONE.lerp(Vector3(0.83, 0.21, 0.92), u))
	return Transform3D(turn, -Y * (0.092 * u))


static func _expose(values: Array) -> Transform3D:
	var u := smoothstep(0.0, 0.66, float(values[0]))
	return Transform3D(Basis.from_scale(Vector3.ONE * (0.006 + u * 0.994)), Y * CORE)


static func _release(values: Array) -> Transform3D:
	var size := lerpf(1.0, 0.001, clampf(float(values[0]) * 40.0, 0.0, 1.0))
	return Transform3D(Basis.from_scale(Vector3.ONE * size), -Y * 1.29 * (1.0 - size))


static func _spin(values: Array) -> Transform3D:
	var theta := TAU * float(values[0])
	return Transform3D(Basis(Y, theta), Y * sin(theta * 2.0) * 0.078)
