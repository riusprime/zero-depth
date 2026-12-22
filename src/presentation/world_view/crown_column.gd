extends "crown_masonry.gd"
## A turned basalt shaft with a three-pronged capital. Local -X faces the
## combat floor. Only the separate garnet moves, about its own centre.
const JEWEL_HEIGHT := 4.27


func _octant(index: int, r: float, y: float) -> Vector3:
	var rad := TAU * (index - 0.5) / 8.0
	return Vector3(cos(rad) * r, y, sin(rad) * r)


func _course(
	y: float, height: float, bottom: float, top: float, dye: Color, bevel: float = 0.035
) -> void:
	for i in 8:
		var a := _octant(i, bottom, y)
		var b := _octant(i + 1, bottom, y)
		var c := _octant(i + 1, top, y + height - bevel)
		var d := _octant(i, top, y + height - bevel)
		var e := _octant(i, top - bevel, y + height)
		var f := _octant(i + 1, top - bevel, y + height)
		var normal := _octant(i + 1, 1, 0) + _octant(i, 1, 0)
		_face([a, b, c, d], dye.darkened(0.10 * (i % 2)), normal)
		_face([d, c, f, e], dye.lightened(0.2), normal + UP)
		_face([e, f, UP * (y + height)], dye, UP)
		_face([a, b, UP * y], INK, -UP)


## Each claw is bent in three places. The brass follows the inside edge.
func _claw(side: int) -> void:
	var spans := [
		Vector3(0.32, 3.48, 0.21),
		Vector3(0.62, 3.81, 0.17),
		Vector3(0.635, 4.20, 0.116),
		Vector3(0.335, 4.66, 0.003)
	]
	var prev := []
	for i in spans.size():
		var p: Vector3 = spans[i]
		var mid := Vector3(0, p.y, side * p.x)
		var z := Vector3.BACK * p.z * side
		var x := Vector3.RIGHT * p.z
		var ring := [mid - z - x, mid - z + x, mid + z + x, mid + z - x, mid - x * 1.34]
		if i > 0:
			for j in ring.size():
				var n := (j + 1) % ring.size()
				var out: Vector3 = [-z, x, z, z - x, -z - x][j]
				_face(
					[prev[j], prev[n], ring[n], ring[j]],
					[LIGHT, PATINA, SHALE, EDGE, BRASS][j],
					out
				)
		prev = ring


func _star(at: Vector3, size: float) -> void:
	for i in 8:
		var a := UP.rotated(Vector3.RIGHT, i * PI / 4.0) * (1.0 if i % 2 == 0 else 0.38)
		var b := UP.rotated(Vector3.RIGHT, (i + 1) * PI / 4.0) * (1.0 if i % 2 == 1 else 0.38)
		var ridge := at + Vector3.LEFT * 0.036
		_face(
			[at + a * size, at + b * size, ridge + b * size * 0.63, ridge + a * size * 0.63],
			LIGHT if i % 2 else BRASS,
			Vector3.LEFT
		)
		_face(
			[ridge + a * size * 0.63, ridge + b * size * 0.63, at + Vector3.LEFT * 0.013],
			GARNET,
			Vector3.LEFT
		)


func shaft() -> ArrayMesh:
	_block(Vector3(0, 0.146, 0), Vector3(1.84, 0.30, 1.84), SHALE, 0.054)
	_block(Vector3(0, 0.373, 0), Vector3(1.59, 0.17, 1.59), EDGE)
	_course(0.45, 0.25, 0.805, 0.765, SHALE)
	_course(0.69, 0.075, 0.74, 0.74, BRASS, 0.012)
	_course(0.755, 0.19, 0.68, 0.615, PLUM)
	for j in 3:
		_course(0.936 + j * 0.705, 0.705, 0.58 - 0.048 * j, 0.532 - 0.048 * j, SHALE)
	_course(3.043, 0.067, 0.482, 0.483, BRASS, 0.012)
	_course(3.105, 0.19, 0.435, 0.551, INK)
	_course(3.28, 0.151, 0.576, 0.591, EDGE)
	_course(3.424, 0.17, 0.493, 0.573, PLUM)
	_course(3.588, 0.129, 0.595, 0.631, BRASS, 0.024)
	for k in 4:
		_turn = Basis(UP, k * PI / 2.0)
		_block(Vector3(-0.49, 1.88, 0), Vector3(0.165, 2.01, 0.37), INK)
		for s: int in [-1, 1]:
			_block(Vector3(-0.54, 1.88, 0.19 * s), Vector3(0.183, 2.10, 0.093), EDGE, 0.028)
			_block(Vector3(-0.581, 1.88, 0.128 * s), Vector3(0.055, 1.97, 0.042), BRASS, 0.013)
			_block(Vector3(-0.453, 3.269, 0.202 * s), Vector3(0.120, 0.346, 0.091), BRASS, 0.026)
		_jewel(Vector3(-0.702, 0.647, 0), 0.253, 0.146, 0.074, LIGHT, -1)
		_jewel(Vector3(-0.775, 0.647, 0), 0.137, 0.071, 0.062, GARNET, -1)
		_jewel(Vector3(-0.575, 2.767, 0), 0.244, 0.158, 0.068, BRASS, -1)
		_jewel(Vector3(-0.642, 2.767, 0), 0.161, 0.088, 0.053, ROSE, -1)
		_star(Vector3(-0.6, 2.325, 0), 0.184)
	_turn = Basis.IDENTITY
	for s: int in [-1, 1]:
		_claw(s)
	_jewel(Vector3(0.369, 4.165, 0), 0.826, 0.255, 0.122, BRASS, 1)
	_jewel(Vector3(0.369, 4.165, 0), 0.826, 0.255, 0.111, LIGHT, -1)
	_jewel(Vector3(0.257, 4.165, 0), 0.680, 0.158, 0.066, INK, -1)
	_star(Vector3(-0.618, 3.737, 0), 0.295)
	return _finish()


func garnet() -> ArrayMesh:
	for j in 8:
		var a := _octant(j, 0.323, 0.0)
		var b := _octant(j + 1, 0.323, 0.0)
		var c := _octant(j + 1, 0.148, 0.232)
		var d := _octant(j, 0.148, 0.232)
		var normal := a + b
		_face([UP * 0.56, c, d], ROSE if j % 2 else Color("#FF947B"), normal)
		_face([d, c, b, a], Color("#F43F44") if j % 2 else Color("#BE113B"), normal)
		_face([a, b, -UP * 0.56], Color("#BA122C") if j % 2 else Color("#6B142F"), normal)
	var mesh := _finish()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.23
	m.metallic = 0.36
	m.emission_enabled = true
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission = Color.WHITE
	m.emission_energy_multiplier = 2.45
	mesh.surface_set_material(0, m)
	return mesh
