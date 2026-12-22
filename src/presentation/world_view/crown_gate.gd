extends RefCounted
## Model and UVs share one measured elevation. Distances across the facade
## use the reference's pixels. Depth is in metres, with -X facing the court.
const ART := preload("res://assets/textures/kit/crown_gate.png")
const STONE := preload("res://assets/textures/kit/stone_hollow_crown.png")
const FINISH := preload("crown_gate.gdshader")
const SIZE := Vector2(1536, 1024)
const SCALE := 0.00565
const CENTER := Vector2(768, 713)
var _tool := SurfaceTool.new()


func build() -> MeshInstance3D:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A solid door sits behind the ironwork and bridges the keystone joints.
	_slab(
		[
			Vector2(365, 994),
			Vector2(365, 613),
			Vector2(514, 347),
			Vector2(768, 268),
			Vector2(1022, 347),
			Vector2(1171, 613),
			Vector2(1171, 994)
		],
		0.114,
		0.56,
		0.0,
		0.0
	)
	_bars()
	_arch()
	for side: int in [-1, 1]:
		_jamb(side)
		_horn(side)
	_key()
	_tool.index()
	var out := MeshInstance3D.new()
	out.name = "CrownGate"
	out.mesh = _tool.commit()
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter("facade", ART)
	mat.set_shader_parameter("basalt", STONE)
	out.material_override = mat
	return out


func _at(p: Vector2, d: float) -> Vector3:
	return Vector3(d, (1000.0 - p.y) * SCALE, (p.x - 768.0) * SCALE)


func _face(a: Vector3, b: Vector3, c: Vector3, out: Vector3, side: float, metal: float) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.00000000001:
		return
	var flip := n.dot(out) < 0.0
	n = n.normalized() * (-1.0 if flip else 1.0)
	_tool.set_normal(n)
	_tool.set_color(Color(side, metal, 0.0))
	for v: Vector3 in [a, b if flip else c, c if flip else b]:
		_tool.set_uv(Vector2(768.0 + v.z / SCALE, 1000.0 - v.y / SCALE) / SIZE)
		_tool.set_uv2(Vector2(v.x, v.z * 0.88 + v.y) / 1.93)
		_tool.add_vertex(v)


## Build closed beveled blocks. The inset follows the cut face. Return
## surfaces use their own stone coordinates so texture never streaks.
func _slab(
	p: PackedVector2Array, front: float, back: float, bevel: float, metal: float = 0.0
) -> void:
	var center := Vector2.ZERO
	for v in p:
		center += v
	center /= p.size()
	var top := PackedVector2Array()
	for v in p:
		top.append(v.move_toward(center, bevel))
	var indices := Geometry2D.triangulate_polygon(top)
	for j in range(0, indices.size(), 3):
		var k := indices[j]
		var l := indices[j + 1]
		var m := indices[j + 2]
		_face(_at(top[k], front), _at(top[l], front), _at(top[m], front), Vector3.LEFT, 0, metal)
		_face(_at(p[k], back), _at(p[l], back), _at(p[m], back), Vector3.RIGHT, 1, metal)
	var mid := front + bevel * SCALE
	var clockwise := Geometry2D.is_polygon_clockwise(p)
	for i in p.size():
		var j := (i + 1) % p.size()
		var a := _at(p[i], mid)
		var b := _at(p[j], mid)
		var c := _at(p[j], back)
		var d := _at(p[i], back)
		var normal := (b - a).cross(Vector3.RIGHT) * (-1.0 if clockwise else 1.0)
		_face(a, b, c, normal, 1, metal)
		_face(c, d, a, normal, 1, metal)
		if bevel > 0.0:
			var u := _at(top[i], front)
			var v := _at(top[j], front)
			_face(a, u, v, Vector3.LEFT, 0, metal)
			_face(a, v, b, Vector3.LEFT, 0, metal)


func _bars() -> void:
	_slab(
		[Vector2(369, 512), Vector2(1167, 512), Vector2(1167, 582), Vector2(369, 582)],
		-0.085,
		0.18,
		7.0,
		0.74
	)
	for k in 5:
		var x: float = [465, 599, 768, 940, 1072][k]
		var y: float = [478, 412, 387, 412, 478][k]
		var w := 35.0 if k == 2 else 29.0
		_slab(
			[
				Vector2(x - w, y),
				Vector2(x + w, y),
				Vector2(x + w, 894),
				Vector2(x, 988),
				Vector2(x - w, 894)
			],
			-0.22,
			0.125,
			7.0,
			0.68
		)
		_slab(
			[
				Vector2(x - w - 5, 510),
				Vector2(x + w + 5, 510),
				Vector2(x + w + 5, 583),
				Vector2(x - w - 5, 583)
			],
			-0.26,
			-0.068,
			5.0,
			0.7
		)
		var stud := Vector2(x, 544)
		_slab(
			[
				stud + Vector2(-16, -16),
				stud + Vector2(16, -16),
				stud + Vector2(16, 16),
				stud + Vector2(-16, 16)
			],
			-0.335,
			-0.246,
			11.0,
			0.93
		)


func _arch() -> void:
	# Two courses and the bronze intrados follow one elliptical spring line.
	for band in 3:
		var inner: Vector2 = [Vector2(381, 337), Vector2(402, 362), Vector2(487, 473)][band]
		var outer: Vector2 = [Vector2(410, 367), Vector2(518, 505), Vector2(574, 580)][band]
		var front: float = [-0.32, -0.40, -0.15][band]
		var count := 15
		for i in count:
			var cut := PackedVector2Array()
			for j in 4:
				var a := PI * (i + (j + 0.018) / 3.036) / count
				cut.append(
					(
						CENTER
						+ Vector2(-cos(a), -sin(a)) * (outer + Vector2.ONE * (5.0 * sin(i * 3.41)))
					)
				)
			for j in range(3, -1, -1):
				var a := PI * (i + (j + 0.018) / 3.036) / count
				cut.append(CENTER + Vector2(-cos(a), -sin(a)) * inner)
			_slab(
				cut,
				front - 0.018 * (i % 2),
				0.88 if band == 2 else 0.58,
				4.0 if band == 0 else 8.0,
				0.72 if band == 0 else 0.0
			)


func _jamb(side: int) -> void:
	# Extents measured from the centreline. Both stone jambs share one cut.
	for row in [
		[370, 706, 878, 1000, -0.445],
		[378, 665, 726, 881, -0.361],
		[379, 667, 640, 724, -0.347],
		[480, 654, 433, 660, -0.23],
		[468, 693, 503, 601, -0.44],
		[492, 647, 393, 516, -0.42],
		[388, 480, 665, 926, -0.415],
		[480, 614, 568, 909, -0.53],
		[461, 638, 877, 998, -0.66],
		[469, 624, 848, 899, -0.60],
		[460, 632, 509, 591, -0.65],
		[480, 616, 490, 523, -0.67]
	]:
		var a: float = 768 + side * row[0]
		var b: float = 768 + side * row[1]
		var y: float = row[2]
		var h: float = row[3]
		_slab(
			[Vector2(a, y), Vector2(b, y), Vector2(b, h), Vector2(a, h)],
			row[4],
			0.90,
			11.0,
			0.58 if y == 490 else 0.05
		)


func _horn(side: int) -> void:
	var points := PackedVector2Array()
	for q: Vector2 in [
		Vector2(385, 326),
		Vector2(363, 246),
		Vector2(294, 174),
		Vector2(306, 242),
		Vector2(241, 218),
		Vector2(167, 197),
		Vector2(156, 148),
		Vector2(113, 81),
		Vector2(86, 186),
		Vector2(51, 253),
		Vector2(132, 224),
		Vector2(207, 239),
		Vector2(303, 280)
	]:
		points.append(Vector2(768 + side * q.x, q.y))
	_slab(points, -0.575, -0.075, 4, 0.76)


func _key() -> void:
	_slab(
		[
			Vector2(681, 238),
			Vector2(768, 65),
			Vector2(855, 238),
			Vector2(819, 408),
			Vector2(717, 408)
		],
		-0.59,
		0.45,
		12
	)
	_slab(
		[Vector2(686, 171), Vector2(768, 9), Vector2(852, 171), Vector2(768, 376)],
		-0.706,
		-0.422,
		12,
		0.90
	)
	var peak := _at(Vector2(768, 187), -0.88)
	var jewel := [Vector2(768, 79), Vector2(811, 180), Vector2(768, 288), Vector2(725, 180)]
	for k in 4:
		_face(_at(jewel[k], -0.713), _at(jewel[(k + 1) % 4], -0.713), peak, Vector3.LEFT, 0, 0.2)
