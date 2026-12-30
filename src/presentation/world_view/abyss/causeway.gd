extends RefCounted
## Remains of the same processional road on either side of the collapse.
## The bridge and the plinth share rock and joint order. Buttresses part
## with the obelisk, while broken stair flights drift out of step below.
const Stone := preload("heart_stone.gd")
const PropRig := preload("../prop_vat.gd")
const KEY := "abyss_causeway"
const BOUNDS := AABB(Vector3(-3, -3, -3), Vector3(6, 6, 7))
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const ASH := Color("#321C48")
const SHALE := Color("#241038")
const VEIN := Color("#B850FF")


static func build(model: PropRig, plinth := false) -> void:
	var cradle := model.control(48)
	var swing := model.control(60)
	var pier := model.pivot("Arcade", cradle, _float)
	var lip := model.pivot("Corbel", swing, _splay, pier)
	var base := Stone.new()
	var ridge := Stone.new()
	var loose := Stone.new()
	var mica := Stone.new()
	if plinth:
		_foot(base, ridge, loose, mica)
	else:
		_broken_span(base, ridge, loose, mica)
	model.piece(base, pier)
	model.piece(ridge, pier, VEIN)
	model.piece(loose, lip)
	model.piece(mica, lip, Color("#E94FE6"))


static func _broken_span(base: Stone, ridge: Stone, loose: Stone, mica: Stone) -> void:
	base.flint(Vector3(0, -0.27, -0.06), Vector3(1.71, 0.79, 0.96), 31, Stone.BASALT)
	base.flint(Vector3(-0.49, -0.39, 0.02), Vector3(0.39, 0.93, 0.37), 9, SHALE)
	base.block(Y * 0.083, Vector3(1.39, 0.18, 0.76), 0.071, 0.017, ASH, Stone.MICA)
	for row in 2:
		for j in 4:
			var p := Vector3((j - 1.5) * 0.34, 0.18, -0.18 + row * 0.36)
			var pitch := Basis(Z, -0.076 if j == 3 else 0.0)
			base.slab(p, Vector3(0.33, 0.061, 0.35), pitch, Stone.BASALT)
	base.arch(Y * 0.21 - Z * 0.16, 2)
	base.slab(Vector3(-0.491, 0.29, 0.26), Vector3(0.25, 0.16, 0.18))
	ridge.slab(Vector3(0, 0.071, 0.383), Vector3(1.17, 0.009, 0.012))
	ridge.slab(Vector3(-0.70, 0.071, 0), Vector3(0.016, 0.011, 0.57))
	ridge.seed_crystal(Vector3(-0.39, -0.53, 0.16), 0.047, 0.38, Stone.LIP)
	loose.stair(Vector3(0.694, 0.158, 0.154), 6, 1.0, 1.03)
	loose.flint(Vector3(0.99, -0.17, 0.23), Vector3(0.43, 0.31, 0.49), 17, ASH)
	mica.seed_crystal(Vector3(0.93, -0.28, 0.32), 0.041, 0.33, Stone.PINK)


static func _foot(base: Stone, ridge: Stone, loose: Stone, mica: Stone) -> void:
	# Player and dash sweeps cross the inset treads. Keep them below the
	# contact glyph and confine upright pieces to the back of the socket.
	var tier := Vector3(2.13, 0.19, 2.22)
	base.block(Y * -0.066, tier, 0.27, 0.036, SHALE, Stone.STONE)
	base.block(Y * -0.038, Vector3(1.78, 0.18, 1.78), 0.11, 0.024, ASH, Stone.MICA)
	for j in 3:
		var step := Vector3(1.62 - j * 0.21, 0.098, 0.29)
		var stage := Vector3(0, -0.019 - j * 0.008, -1.181 - j * 0.291)
		base.block(stage, step, 0.046, 0.017, SHALE, Stone.STONE)
		var band := Vector3(step.x - 0.31, 0.012, 0.024)
		ridge.slab(stage - Z * 0.102 + Y * 0.046, band)
	for side: int in [-1, 1]:
		var root := Vector3(side * 0.871, 0, 0.89)
		var trim := Vector3(side * 1.059, 0.025, -0.191)
		ridge.slab(trim, Vector3(0.037, 0.021, 1.31))
		loose.block(root, Vector3(0.38, 0.39, 0.58), 0.083, 0.037, SHALE, Stone.STONE)
		loose.flint(root + Vector3(side * 0.126, 0.04, 0.185), Vector3(0.43, 0.39, 0.36), side, ASH)
		mica.seed_crystal(root + Vector3(0.041, 0.33, 0.13), 0.074, 0.42, Stone.PINK)
		mica.seed_crystal(root + Vector3(-0.091, 0.264, 0.079), 0.064, 0.29, Stone.LIP)


static func _float(values: Array) -> Transform3D:
	var u := float(values[0])
	var tilt := Basis(X, -0.11 * u) * Basis(Z, 0.089 * u)
	return Transform3D(tilt, Y * (0.126 * u))


static func _splay(values: Array) -> Transform3D:
	var u := float(values[0])
	var tilt := Basis(X, -0.16 * u) * Basis(Z, -0.147 * u)
	return Transform3D(tilt, (X * 0.089 - Y * 0.206 + Z * 0.079) * u)
