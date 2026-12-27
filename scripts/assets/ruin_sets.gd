extends RefCounted
## Prebuilt alternatives to the two repeating concrete meshes and crate stack.
## Dimensions are relative to the existing cover. Each arrangement is one draw.
const SceneryTool := preload("scenery_builder.gd")
const WALL := Color(0.31, 0.323, 0.351)
const LIGHT := Color(0.48, 0.475, 0.433)
const ASH := Color(0.228, 0.242, 0.278)
const CHAR := Color(0.054, 0.062, 0.083)
const BRICK := Color(0.375, 0.197, 0.129)
const IRON := Color(0.108, 0.128, 0.142)
const RUST := Color(0.267, 0.109, 0.051)
const COPPER := Color(0.51, 0.231, 0.088)
const PAINT := Color(0.721, 0.328, 0.052)
const JADE := Color(0.043, 0.210, 0.217)
const TIMBER := Color(0.375, 0.214, 0.114)
const ROPE := Color(0.629, 0.496, 0.291)
const CHIP := Vector4(0.044, 0.106, 0.019, 0.072)
const CUT := Vector4(0.022, 0.021, 0.124, 0.047)


static func library() -> Dictionary:
	return {
		&"slab_concrete": [_works, _masonry, _cistern, _stairs, _gate, _broken],
		&"slab_wide": [_lintel, _barrier, _culvert],
		&"crate_stack": [_freight, _drums, _tarp, _long_cases],
		&"wall_pillar": [_plinth, _fluted, _guard],
	}


static func _pad(s: SceneryTool) -> void:
	s.block(Vector3(0, 0.06, 0), Vector3(1, 0.12, 1), ASH, 0.016, CHIP)
	s.block(Vector3(0, 0.136, 0), Vector3(0.935, 0.042, 0.963), WALL, 0.007, CUT)


static func _fallen(s: SceneryTool, center: Vector3, factor: float) -> void:
	for d: Vector4 in [
		Vector4(0.0, 0.0, 0.192, 0.6),
		Vector4(-0.15, -0.009, 0.113, -0.32),
		Vector4(0.085, 0.135, 0.083, 1.1),
		Vector4(-0.101, 0.109, 0.062, -0.9),
	]:
		var sz := Vector3(d.z, d.z * 0.68, d.z * 0.87) * factor
		s.block(
			center + Vector3(d.x * factor, sz.y * 0.5, d.y * factor),
			sz,
			LIGHT if d.x > 0 else ASH,
			0.009,
			CHIP * 0.4,
			d.w
		)


static func _rods(s: SceneryTool, at: Vector3) -> void:
	for d in [-1, 0, 1]:
		var start := at + Vector3(d * 0.087, 0.0, 0.0)
		var top := start + Vector3(0.024, 0.116 + 0.026 * d, 0.022)
		s.pipe(start, top, 0.009, IRON, 5)
		s.pipe(top, top + Vector3(0.038, 0.031, 0.029 * d), 0.009, RUST, 5)


static func _ladder(s: SceneryTool, at: Vector3) -> void:
	for sign_x: float in [-1.0, 1.0]:
		s.block(at + Vector3(sign_x * 0.125, 0, 0), Vector3(0.025, 0.81, 0.029), RUST, 0.004)
	for j in 7:
		var mid := at + Vector3(0, -0.322 + j * 0.105, 0.002)
		s.bar(mid - Vector3(0.12, 0, 0), mid + Vector3(0.12, 0, 0), 0.018, 0.016, COPPER)


## A braced service box with a recessed fan grille and worn ochre paint.
static func _works(s: SceneryTool) -> void:
	_pad(s)
	s.block(Vector3(0, 0.485, 0), Vector3(0.838, 0.674, 0.835), WALL, 0.021, CUT)
	for x: float in [-0.345, 0.345]:
		s.block(Vector3(x, 0.51, 0.0), Vector3(0.148, 0.735, 0.939), ASH, 0.013, CHIP * 0.33)
		s.block(Vector3(x, 0.64, 0.001), Vector3(0.156, 0.085, 0.951), PAINT, 0.008)
	for sign_z: float in [-1.0, 1.0]:
		s.block(Vector3(0, 0.48, 0.421 * sign_z), Vector3(0.49, 0.43, 0.032), CHAR, 0.007)
		for j in 6:
			var p := Vector3(0, 0.314 + 0.065 * j, sign_z * 0.452)
			s.bar(p - Vector3(0.243, 0, 0), p + Vector3(0.243, 0, 0), 0.047, 0.027, IRON)
	s.block(Vector3(-0.01, 0.867, 0), Vector3(0.962, 0.11, 0.95), LIGHT, 0.021, CHIP)
	s.block(Vector3(-0.208, 0.961, -0.044), Vector3(0.44, 0.09, 0.71), WALL, 0.013, CUT)
	s.block(Vector3(0.199, 0.938, 0.047), Vector3(0.33, 0.05, 0.81), ASH, 0.008, CHIP)
	_fallen(s, Vector3(0.235, 0.966, -0.094), 0.63)
	# Exposed vertical utility line on the outer face.
	for k: float in [-0.11, 0.0]:
		s.pipe(Vector3(0.449, 0.165, k), Vector3(0.449, 0.819, k), 0.028, COPPER)
		for y: float in [0.25, 0.72]:
			s.pipe(Vector3(0.449, y, k), Vector3(0.449, y + 0.036, k), 0.034, IRON)


## Split brick courses around the remains of a concrete buttress.
static func _masonry(s: SceneryTool) -> void:
	_pad(s)
	s.block(Vector3(-0.298, 0.546, -0.012), Vector3(0.343, 0.787, 0.887), WALL, 0.019, CHIP)
	s.block(Vector3(-0.298, 0.93, 0), Vector3(0.395, 0.117, 0.94), LIGHT, 0.014, CUT)
	for j in 4:
		var y := 0.232 + j * 0.16
		var m := 0.242 if j % 2 else 0.032
		var tail := 0.459 - 0.071 * maxi(0, j - 1)
		s.block(
			Vector3((m - 0.123) * 0.5, y, 0.002),
			Vector3(m + 0.119, 0.152, 0.86),
			ASH if j % 2 else WALL,
			0.009,
			CHIP * 0.45
		)
		s.block(
			Vector3((m + tail) * 0.5, y, -0.006),
			Vector3(tail - m - 0.007, 0.154, 0.856),
			WALL if j % 2 else LIGHT,
			0.011,
			CUT * 0.6
		)
	for j in 3:
		s.block(
			Vector3(0.031 + 0.117 * j, 0.808, 0.134 - 0.145 * j),
			Vector3(0.24, 0.117, 0.144),
			BRICK if j % 2 else ASH,
			0.01,
			CHIP * 0.4,
			-0.34 + j * 0.19
		)
	_rods(s, Vector3(-0.006, 0.756, -0.23))
	_fallen(s, Vector3(0.168, 0.78, 0.282), 0.91)
	_ladder(s, Vector3(-0.286, 0.567, 0.475))
	# Mortar joints and two exposed anchors continue around the return.
	for y: float in [0.319, 0.632]:
		s.block(Vector3(-0.469, y, 0.018), Vector3(0.008, 0.012, 0.71), ASH, 0.001)
		for z: float in [-0.237, 0.252]:
			s.pipe(Vector3(-0.461, y + 0.065, z), Vector3(-0.482, y + 0.065, z), 0.018, IRON, 6)


## A capped water tank, two steel bands, feed pipe and battered service pier.
static func _cistern(s: SceneryTool) -> void:
	_pad(s)
	s.block(Vector3(-0.315, 0.516, 0), Vector3(0.295, 0.737, 0.868), WALL, 0.023, CHIP)
	s.block(Vector3(-0.318, 0.875, -0.041), Vector3(0.347, 0.119, 0.822), ASH, 0.019, CUT)
	var tank := Vector3(0.118, 0, 0.016)
	s.pipe(tank + Vector3.UP * 0.17, tank + Vector3.UP * 0.846, 0.326, JADE, 12)
	for y: float in [0.165, 0.317, 0.682, 0.823]:
		s.pipe(
			tank + Vector3.UP * y,
			tank + Vector3.UP * (y + 0.044),
			0.338,
			IRON if y < 0.7 else RUST,
			12
		)
	s.pipe(
		tank + Vector3.UP * 0.86,
		tank + Vector3.UP * 0.953,
		0.326,
		Color(0.121, 0.261, 0.237),
		12,
		0.54
	)
	s.pipe(tank + Vector3.UP * 0.944, tank + Vector3.UP, 0.102, IRON, 10)
	s.pipe(Vector3(0.154, 0.146, 0.391), Vector3(0.154, 0.763, 0.391), 0.036, COPPER)
	s.pipe(Vector3(0.154, 0.745, 0.391), Vector3(0.154, 0.745, 0.296), 0.039, RUST)
	_fallen(s, Vector3(-0.31, 0.927, -0.163), 0.64)
	# Recessed inspection grille and a corroded outlet on the long side.
	s.block(Vector3(-0.466, 0.477, -0.086), Vector3(0.023, 0.279, 0.451), ASH, 0.005)
	s.block(Vector3(-0.481, 0.477, -0.086), Vector3(0.016, 0.246, 0.409), CHAR, 0.003)
	for j in 4:
		var y := 0.391 + 0.055 * j
		s.bar(Vector3(-0.492, y, -0.279), Vector3(-0.492, y, 0.112), 0.022, 0.029, IRON)
	s.pipe(Vector3(-0.473, 0.164, 0.231), Vector3(-0.473, 0.822, 0.231), 0.025, RUST)
	for y: float in [0.245, 0.691]:
		s.pipe(Vector3(-0.473, y, 0.231), Vector3(-0.473, y + 0.024, 0.231), 0.034, COPPER)
	s.block(Vector3(-0.462, 0.729, -0.136), Vector3(0.012, 0.041, 0.308), COPPER, 0.003)


## Half of a stair landing. Broken edges end against a solid retaining wall.
static func _stairs(s: SceneryTool) -> void:
	_pad(s)
	s.block(Vector3(-0.305, 0.517, 0), Vector3(0.311, 0.74, 0.942), WALL, 0.026, CUT)
	s.block(Vector3(-0.302, 0.934, 0.071), Vector3(0.324, 0.13, 0.80), LIGHT, 0.011, CHIP)
	s.block(Vector3(0.13, 0.334, 0), Vector3(0.61, 0.375, 0.825), ASH, 0.019, CUT)
	for j in 5:
		var y := 0.523 + j * 0.077
		s.block(
			Vector3(0.134, (y + 0.461) * 0.5, 0.353 - j * 0.172),
			Vector3(0.59, y - 0.426, 0.168),
			WALL if j % 2 else LIGHT,
			0.008,
			CHIP * 0.48
		)
	s.block(Vector3(0.068, 0.861, -0.307), Vector3(0.49, 0.085, 0.313), ASH, 0.009, CUT)
	_fallen(s, Vector3(0.105, 0.555, 0.322), 0.57)
	_rods(s, Vector3(0.015, 0.842, -0.367))
	s.pipe(Vector3(-0.308, 0.15, 0.48), Vector3(-0.308, 0.802, 0.48), 0.024, RUST)


static func _gate(s: SceneryTool) -> void:
	_pad(s)
	s.block(Vector3(0, 0.48, -0.04), Vector3(0.75, 0.664, 0.694), ASH, 0.012, CUT)
	for x: float in [-0.355, 0.355]:
		s.block(Vector3(x, 0.51, 0.0), Vector3(0.218, 0.71, 0.898), WALL, 0.018, CHIP)
		s.block(Vector3(x, 0.199, 0), Vector3(0.249, 0.121, 0.983), BRICK, 0.013)
		s.block(Vector3(x, 0.776, 0), Vector3(0.252, 0.096, 0.956), LIGHT, 0.014)
	for j in 4:
		s.block(
			Vector3(-0.177 + 0.118 * j, 0.465, 0.353),
			Vector3(0.092, 0.593, 0.114),
			JADE if j < 3 else IRON,
			0.009
		)
	for y: float in [0.25, 0.622]:
		s.block(Vector3(0, y, 0.411), Vector3(0.54, 0.043, 0.056), RUST, 0.005)
	s.block(Vector3(0, 0.874, 0), Vector3(0.984, 0.148, 0.918), WALL, 0.018, CHIP)
	s.block(Vector3(0, 0.933, 0.028), Vector3(0.231, 0.141, 0.902), LIGHT, 0.013, CUT)
	_fallen(s, Vector3(0.275, 0.947, 0.11), 0.61)


static func _broken(s: SceneryTool) -> void:
	_pad(s)
	for j in 3:
		var edge := -0.46 + 0.307 * j
		s.block(
			Vector3(edge + 0.151, 0.394, -0.012),
			Vector3(0.299, 0.49, 0.903),
			WALL if j != 1 else ASH,
			0.015,
			CHIP
		)
		s.block(Vector3(edge + 0.151, 0.68, -0.054), Vector3(0.30, 0.103, 0.918), LIGHT, 0.014, CUT)
	for k in 2:
		s.block(
			Vector3(-0.235, 0.771 + 0.123 * k, -0.29), Vector3(0.41, 0.115, 0.26), BRICK, 0.008, CUT
		)
		s.block(
			Vector3(0.183, 0.771 + 0.11 * k, -0.281), Vector3(0.417, 0.098, 0.275), ASH, 0.011, CHIP
		)
	_rods(s, Vector3(0.224, 0.808, -0.272))
	_fallen(s, Vector3(-0.029, 0.726, 0.204), 1.25)
	s.block(Vector3(-0.274, 0.794, 0.205), Vector3(0.279, 0.144, 0.267), WALL, 0.017, CUT, -0.26)
	s.block(Vector3(-0.337, 0.373, 0.452), Vector3(0.142, 0.258, 0.046), RUST, 0.006)
	s.block(Vector3(-0.337, 0.37, 0.481), Vector3(0.109, 0.056, 0.018), PAINT, 0.002)


static func _lintel(s: SceneryTool) -> void:
	for x: float in [-0.62, 0.62]:
		s.block(Vector3(x, 0.07, 0.0), Vector3(0.39, 0.14, 0.60), ASH, 0.015, CHIP)
		s.block(Vector3(x, 0.39, 0.0), Vector3(0.29, 0.55, 0.46), WALL, 0.016, CUT)
		s.block(Vector3(x, 0.644, 0.0), Vector3(0.348, 0.11, 0.54), LIGHT, 0.019, CHIP)
	s.block(Vector3(0, 0.296, 0), Vector3(1.02, 0.584, 0.38), ASH, 0.019, CUT)
	s.block(Vector3(-0.177, 0.724, 0.019), Vector3(1.282, 0.156, 0.535), WALL, 0.031, CHIP)
	s.block(Vector3(0.002, 0.511, 0), Vector3(1.047, 0.072, 0.51), BRICK, 0.011, CUT)
	_rods(s, Vector3(0.334, 0.754, 0.02))
	_fallen(s, Vector3(-0.564, 0.799, 0.037), 0.81)


static func _barrier(s: SceneryTool) -> void:
	s.block(Vector3(0, 0.081, 0.0), Vector3(1.79, 0.162, 0.683), ASH, 0.021, CUT)
	for i in 3:
		var x := 0.553 * (i - 1)
		s.block(Vector3(x, 0.41, 0), Vector3(0.54, 0.57, 0.49), WALL, 0.019, CHIP)
		s.block(Vector3(x, 0.626, 0), Vector3(0.542, 0.077, 0.505), PAINT, 0.006, CHIP)
		s.block(Vector3(x, 0.725, 0), Vector3(0.533, 0.098, 0.483), LIGHT, 0.011, CUT)
		for j: float in [-1.0, 1.0]:
			var p := Vector3(x, 0, j * 0.252)
			s.bar(
				p + Vector3(-0.171, 0.226, 0),
				p + Vector3(0.168, 0.54, 0),
				0.083,
				0.024,
				RUST,
				Vector3.FORWARD
			)
	_rods(s, Vector3(-0.574, 0.744, 0.041))
	_fallen(s, Vector3(0.524, 0.764, 0.012), 0.82)


static func _culvert(s: SceneryTool) -> void:
	s.block(Vector3(0, 0.069, 0), Vector3(1.788, 0.138, 0.642), IRON, 0.023, CUT)
	s.block(Vector3(0, 0.31, 0), Vector3(1.636, 0.372, 0.552), WALL, 0.019, CHIP)
	for z: float in [-0.132, 0.132]:
		s.pipe(
			Vector3(-0.848, 0.63, z), Vector3(0.848, 0.63, z), 0.129, RUST if z < 0 else COPPER, 10
		)
		for x: float in [-0.727, -0.294, 0.253, 0.689]:
			s.pipe(Vector3(x, 0.63, z), Vector3(x + 0.062, 0.63, z), 0.146, IRON, 10)
	for x: float in [-0.551, 0.541]:
		s.block(Vector3(x, 0.386, 0), Vector3(0.14, 0.749, 0.625), ASH, 0.019, CUT)
		s.block(Vector3(x, 0.776, 0), Vector3(0.168, 0.078, 0.648), LIGHT, 0.009, CUT)


## Freight at rest. The crates carry no glow, icon or interactable lid.
static func _case(s: SceneryTool, at: Vector3, size: Vector3, paint: Color, stripe: Color) -> void:
	s.block(at, size, paint, 0.015)
	for sign_x: float in [-1.0, 1.0]:
		var pin := at + Vector3(sign_x * size.x * 0.381, 0, 0)
		s.block(pin, Vector3(0.039, size.y + 0.016, size.z + 0.023), stripe, 0.005)
	for sign_y: float in [-1.0, 1.0]:
		var p := at + Vector3(0, sign_y * size.y * 0.415, 0)
		s.block(p, Vector3(size.x + 0.021, 0.035, size.z + 0.014), TIMBER, 0.003)


static func _pallet(s: SceneryTool) -> void:
	for x in 3:
		s.block(Vector3(0.389 * (x - 1), 0.041, 0), Vector3(0.109, 0.082, 0.94), RUST, 0.009)
	for z in 4:
		s.block(
			Vector3(0, 0.109, 0.235 * (z - 1.5)),
			Vector3(0.98, 0.057, 0.217),
			TIMBER if z % 2 else ROPE,
			0.006
		)


static func _freight(s: SceneryTool) -> void:
	_pallet(s)
	_case(s, Vector3(-0.23, 0.362, 0), Vector3(0.43, 0.43, 0.831), TIMBER, IRON)
	_case(s, Vector3(0.23, 0.362, 0), Vector3(0.42, 0.43, 0.831), BRICK, RUST)
	_case(s, Vector3(0.128, 0.77, -0.105), Vector3(0.565, 0.342, 0.598), TIMBER, ROPE)
	s.bar(
		Vector3(-0.339, 0.236, 0.436),
		Vector3(-0.097, 0.501, 0.436),
		0.042,
		0.019,
		ROPE,
		Vector3.FORWARD
	)


static func _drums(s: SceneryTool) -> void:
	_pallet(s)
	_case(s, Vector3(-0.231, 0.469, 0), Vector3(0.409, 0.638, 0.835), TIMBER, IRON)
	for sign_z: float in [-1.0, 1.0]:
		var p := Vector3(0.207, 0, 0.212 * sign_z)
		s.pipe(
			p + Vector3.UP * 0.137, p + Vector3.UP * 0.707, 0.205, JADE if sign_z > 0 else RUST, 10
		)
		for h: float in [0.147, 0.296, 0.544, 0.686]:
			s.pipe(p + Vector3.UP * h, p + Vector3.UP * (h + 0.027), 0.217, IRON, 10)
		s.pipe(p + Vector3(-0.07, 0.699, 0), p + Vector3(-0.07, 0.731, 0), 0.034, CHAR)
	s.block(Vector3(-0.225, 0.827, -0.128), Vector3(0.312, 0.078, 0.318), COPPER, 0.009, CHIP, 0.2)


static func _tarp(s: SceneryTool) -> void:
	_pallet(s)
	_case(s, Vector3(0, 0.333, 0.205), Vector3(0.866, 0.36, 0.436), TIMBER, RUST)
	_case(s, Vector3(0, 0.333, -0.244), Vector3(0.851, 0.361, 0.384), ASH, IRON)
	s.block(Vector3(-0.083, 0.632, -0.057), Vector3(0.714, 0.223, 0.721), JADE, 0.042, CUT)
	s.block(
		Vector3(-0.178, 0.788, 0.026),
		Vector3(0.505, 0.163, 0.496),
		Color(0.12, 0.267, 0.241),
		0.05,
		CHIP
	)
	for x: float in [-0.31, -0.019]:
		var last := Vector3(x, 0.087, -0.469)
		for yz: Vector2 in [
			Vector2(0.699, -0.421),
			Vector2(0.875, -0.207),
			Vector2(0.875, 0.248),
			Vector2(0.56, 0.46),
			Vector2(0.118, 0.457)
		]:
			var next := Vector3(x, yz.x, yz.y)
			s.bar(
				last,
				next,
				0.028,
				0.013,
				ROPE,
				Vector3.UP if absf(next.z - last.z) > 0.025 else Vector3.FORWARD
			)
			last = next


static func _long_cases(s: SceneryTool) -> void:
	_pallet(s)
	for i in 2:
		_case(
			s,
			Vector3(0, 0.287 + 0.307 * i, 0.018),
			Vector3(0.889, 0.284, 0.775),
			ASH if i == 0 else TIMBER,
			IRON
		)
	for j in 4:
		var end := Vector3(0.435, 0.814, 0.171 * (j - 1.5))
		s.pipe(end - Vector3(0.861, 0, 0), end, 0.078, BRICK if j % 2 else COPPER, 8)
		s.pipe(end, end + Vector3(0.008, 0, 0), 0.054, CHAR, 8)
	for x: float in [-0.225, 0.217]:
		s.block(Vector3(x, 0.812, 0), Vector3(0.049, 0.173, 0.694), IRON, 0.006)


static func _plinth(s: SceneryTool) -> void:
	s.block(Vector3(0, 0.11, 0), Vector3(0.82, 0.22, 0.82), ASH, 0.025, CUT)
	s.block(Vector3(0, 0.685, 0), Vector3(0.692, 0.952, 0.678), WALL, 0.038, CHIP)
	s.block(Vector3(0, 1.146, 0), Vector3(0.823, 0.131, 0.78), LIGHT, 0.017, CUT)
	s.block(Vector3(-0.042, 1.267, -0.031), Vector3(0.673, 0.123, 0.665), WALL, 0.019, CHIP)
	_rods(s, Vector3(-0.132, 1.274, -0.059))
	_fallen(s, Vector3(0.094, 1.322, 0.068), 0.87)


static func _fluted(s: SceneryTool) -> void:
	s.block(Vector3(0, 0.15, 0), Vector3(0.842, 0.3, 0.821), WALL, 0.03, CHIP)
	s.pipe(Vector3.UP * 0.281, Vector3.UP * 1.3, 0.327, ASH, 9, 0.893)
	for y: float in [0.28, 0.44, 1.13, 1.284]:
		s.pipe(Vector3.UP * y, Vector3.UP * (y + 0.076), 0.381, LIGHT if y < 0.5 else WALL, 9)
	_fallen(s, Vector3(0.07, 1.349, -0.01), 0.92)


static func _guard(s: SceneryTool) -> void:
	s.block(Vector3(0, 0.138, 0), Vector3(0.732, 0.276, 0.726), ASH, 0.022, CUT)
	s.block(Vector3(0, 0.768, 0), Vector3(0.596, 1.014, 0.597), WALL, 0.024, CHIP)
	for y: float in [0.922, 1.074]:
		s.block(Vector3(0, y, 0), Vector3(0.617, 0.087, 0.632), PAINT, 0.011, CHIP)
	s.block(Vector3(-0.025, 1.291, 0.019), Vector3(0.571, 0.104, 0.532), LIGHT, 0.008, CUT)
	s.pipe(Vector3(-0.249, 0.237, 0.313), Vector3(-0.249, 1.28, 0.313), 0.042, RUST)
