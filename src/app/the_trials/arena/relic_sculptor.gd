extends RefCounted
## Low-poly castings. The reliquaries use a shared stone base, but each treasure
## has its own solid silhouette, facet colours, inset metal and luminous cuts.
enum { STONE, SLATE, BRONZE, GILT, IVORY, ENAMEL, GLASS, FLARE }
const TONES := [
	Color("#221e36"),
	Color("#5e5979"),
	Color("#ad6540"),
	Color("#ffd299"),
	Color("#dedbfc"),
	Color("#674968"),
	Color("#bcb7cc"),
	Color("#fffafa")
]
const LIGHT := [0.0, 0.0, 0.04, 0.09, 0.08, 0.05, 0.38, 1.15]
var _mesh := SurfaceTool.new()


func _init() -> void:
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish() -> ArrayMesh:
	_mesh.index()
	return _mesh.commit()


func _face(a: Vector3, b: Vector3, c: Vector3, kind: int, out := Vector3.BACK) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.00000001:
		return
	var back := n.dot(out) < 0.0
	_mesh.set_color((TONES[kind] as Color).srgb_to_linear())
	_mesh.set_normal((-n if back else n).normalized())
	_mesh.set_uv(Vector2(1.0 if kind >= ENAMEL else 0.0, LIGHT[kind]))
	_mesh.add_vertex(a)
	_mesh.add_vertex(b if back else c)
	_mesh.add_vertex(c if back else b)


func pedestal() -> ArrayMesh:
	# Radius, elevation and surface of the next course. A recessed crystal pool
	# casts light up through the brass crown and onto the hovering relic.
	var section := [
		[0.95, 0.005, STONE],
		[0.95, 0.085, SLATE],
		[0.89, 0.15, BRONZE],
		[0.80, 0.15, STONE],
		[0.77, 0.23, GILT],
		[0.78, 0.255, SLATE],
		[0.78, 0.31, BRONZE],
		[0.74, 0.35, STONE],
		[0.59, 0.35, GILT],
		[0.56, 0.37, ENAMEL],
		[0.51, 0.29, GLASS],
		[0.20, 0.22, FLARE],
		[0, 0.21, 0]
	]
	for i in 24:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 24)
		for j in range(section.size() - 1):
			var p: Array = section[j]
			var q: Array = section[j + 1]
			var l: Vector3 = a * p[0] + Vector3.UP * p[1]
			var r: Vector3 = b * p[0] + Vector3.UP * p[1]
			var u: Vector3 = a * q[0] + Vector3.UP * q[1]
			var v: Vector3 = b * q[0] + Vector3.UP * q[1]
			var n: Vector3 = (a + b) * (q[1] - p[1]) + Vector3.UP * (p[0] - q[0])
			_face(l, r, u, p[2], n)
			_face(u, r, v, p[2], n)
		if i % 3 == 0:
			var side := a.cross(Vector3.UP)
			var at := a * 0.68 + Vector3.UP * 0.31
			var apex := at + a * 0.071 + Vector3.UP * 0.37
			for k: int in [-1, 1]:
				var foot := at + side * k * 0.108
				_face(at + a * 0.13, foot, apex, GILT if k > 0 else BRONZE, a)
				_face(at - a * 0.14, foot, apex, SLATE, -a)
				_face(at + a * 0.144, at + a * 0.108 + side * k * 0.064, apex, GLASS, a)
	return _finish()


## Cast a faceted solid from the profile in the local XY plane. Front and back
## meet at the edge, so even the thinnest blades still catch the light as they turn.
func _cut(outline: Array, hub: Vector2, height: float, tone: int, depth := 0.0) -> void:
	var top := Vector3(hub.x, hub.y, depth + height)
	var bottom := Vector3(hub.x, hub.y, depth - height)
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		var p := Vector3(a.x, a.y, depth)
		var q := Vector3(b.x, b.y, depth)
		_face(p, q, top, tone)
		_face(p, q, bottom, tone, Vector3.FORWARD)


func _kite(tip: Vector2, foot: Vector2, width: float, tone: int, depth := 0.0) -> void:
	var mid := tip.lerp(foot, 0.53)
	var side := (tip - foot).orthogonal().normalized() * width
	_cut([tip, mid - side, foot, mid + side], mid, width * 0.81, tone, depth)


func _arc(at: Vector2, r: float, width: float, kind: int, z: float, a := 0.0, b := TAU) -> void:
	var count := maxi(5, ceili((b - a) * 5.2))
	for i in count:
		var left := Vector2.from_angle(lerpf(a, b, float(i) / count))
		var right := Vector2.from_angle(lerpf(a, b, float(i + 1) / count))
		var from := Vector3(at.x, at.y, z)
		var d := Vector3(left.x, left.y, 0)
		var e := Vector3(right.x, right.y, 0)
		var l := from + d * r + Vector3.BACK * width
		var m := from + e * r + Vector3.BACK * width
		for s: int in [-1, 1]:
			var p := from + d * (r + s * width)
			var q := from + e * (r + s * width)
			_face(p, q, l, kind)
			_face(l, q, m, kind)


func _star(sides: int, radius: float, inner: float, tone: int, z: float) -> void:
	var pts := []
	for i in sides * 2:
		var angle := PI * 0.5 + i * PI / sides
		pts.append(Vector2.from_angle(angle) * (radius if i % 2 == 0 else inner))
	_cut(pts, Vector2.ZERO, inner * 0.75, tone, z)


func treasure(id: StringName) -> ArrayMesh:
	match id:
		&"thorn_guard":
			_thorns()
		&"pilgrims_thread":
			_fire()
		&"storm_quill":
			_quill()
		&"first_light":
			_star(12, 0.78, 0.33, GILT, 0.0)
			_arc(Vector2.ZERO, 0.34, 0.045, BRONZE, 0.13)
			_star(8, 0.31, 0.29, FLARE, 0.16)
		&"dusk_mirror":
			_star(10, 0.59, 0.57, ENAMEL, -0.31)
			_arc(Vector2.ZERO, 0.62, 0.055, GILT, 0.03)
			_arc(Vector2(0.06, 0.065), 0.28, 0.095, GLASS, 0.18, 1.82, 5.47)
			_star(4, 0.15, 0.055, FLARE, 0.22)
			_kite(Vector2(0, -0.52), Vector2(0, -0.85), 0.11, GILT, 0.12)
		&"ruby_heart":
			_heart()
		&"glass_star":
			_star(6, 0.85, 0.35, IVORY, 0.0)
			_star(6, 0.62, 0.24, GLASS, 0.11)
			_star(6, 0.30, 0.12, FLARE, 0.27)
		&"storm_dial":
			_arc(Vector2.ZERO, 0.61, 0.067, GILT, 0.0)
			_arc(Vector2.ZERO, 0.48, 0.026, GLASS, 0.04)
			_kite(Vector2(0.22, 0.72), Vector2(-0.22, -0.72), 0.17, GLASS, 0.08)
			_kite(Vector2(0.18, 0.57), Vector2(-0.10, -0.31), 0.067, FLARE, 0.20)
			_star(6, 0.14, 0.12, GILT, 0.28)
		&"void_boots":
			_boot()
		&"iron_vow":
			_blade()
		&"spark_engine":
			_star(9, 0.78, 0.51, BRONZE, -0.18)
			_arc(Vector2.ZERO, 0.41, 0.067, GILT, 0.18)
			_star(9, 0.34, 0.30, STONE, 0.12)
			_star(5, 0.32, 0.15, FLARE, 0.34)
		&"choir_bell":
			_bell()
		_:
			_star(4, 0.69, 0.29, GLASS, 0.0)
	return _finish()


func _thorns() -> void:
	for s: int in [-1, 1]:
		# A deeply ridged shield embraced by thorny branches.
		_kite(Vector2(0.69 * s, 0.31), Vector2(0.14 * s, -0.67), 0.114, GLASS)
		_kite(Vector2(0.77 * s, -0.11), Vector2(0.31 * s, -0.50), 0.078, GILT)
		_kite(Vector2(0.53 * s, 0.74), Vector2(0.58 * s, 0.09), 0.065, FLARE)
	var pts := [
		Vector2(0, 0.59),
		Vector2(0.50, 0.34),
		Vector2(0.41, -0.22),
		Vector2(0, -0.75),
		Vector2(-0.41, -0.22),
		Vector2(-0.50, 0.34)
	]
	_cut(pts, Vector2.ZERO, 0.28, GILT)
	for i in pts.size():
		pts[i] *= 0.84
	_cut(pts, Vector2.ZERO, 0.24, ENAMEL, 0.09)
	_kite(Vector2(0, 0.46), Vector2(0, -0.57), 0.26, GLASS, 0.24)
	_kite(Vector2(0, 0.34), Vector2(0, -0.35), 0.105, FLARE, 0.43)


func _fire() -> void:
	var outer := [
		Vector2(-0.48, 0.04),
		Vector2(-0.28, -0.03),
		Vector2(-0.28, 0.30),
		Vector2(0.11, 0.84),
		Vector2(0.14, 0.33),
		Vector2(0.32, 0.06),
		Vector2(0.44, 0.35),
		Vector2(0.54, -0.16),
		Vector2(0.37, -0.56),
		Vector2(0, -0.76),
		Vector2(-0.42, -0.51)
	]
	_cut(outer, Vector2(0, -0.24), 0.29, GLASS)
	_cut(
		[
			Vector2(-0.31, -0.32),
			Vector2(0.08, 0.46),
			Vector2(0.14, -0.08),
			Vector2(0.33, -0.21),
			Vector2(0.16, -0.52),
			Vector2(-0.02, -0.63)
		],
		Vector2(0, -0.21),
		0.17,
		FLARE,
		0.23
	)
	# The Pilgrim's gold thread passes in front of the ember and behind it.
	for i in 42:
		var a := _strand(i)
		var b := _strand(i + 1)
		var rim := Vector3.UP * 0.052
		_face(a, b, a + rim, GILT)
		_face(a + rim, b, b + rim, BRONZE)
	_kite(Vector2(-0.49, 0.76), Vector2(-0.53, 0.24), 0.075, GLASS, 0.07)
	_kite(Vector2(0.59, 0.67), Vector2(0.49, 0.43), 0.06, FLARE, 0.10)


func _strand(i: int) -> Vector3:
	var t := float(i) / 42.0
	var angle := t * TAU * 1.65 + PI
	var r := 0.61 - 0.15 * t
	return Vector3(cos(angle) * r, -0.63 + 1.12 * t, sin(angle) * r)


func _quill() -> void:
	for i in 3:
		var x := 0.19 * i
		_kite(Vector2(-0.60, 0.49 - x), Vector2(-0.11, -0.04 - x), 0.083, IVORY)
		_kite(Vector2(0.65, 0.64 - x), Vector2(0.10, 0.16 - x), 0.091, GLASS)
	_cut(
		[
			Vector2(0.34, 0.82),
			Vector2(0.03, 0.13),
			Vector2(0.35, 0.12),
			Vector2(-0.34, -0.83),
			Vector2(-0.05, -0.12),
			Vector2(-0.35, -0.10)
		],
		Vector2.ZERO,
		0.21,
		FLARE,
		0.17
	)
	_kite(Vector2(0.34, 0.82), Vector2(-0.22, 0), 0.057, GLASS, 0.22)


func _heart() -> void:
	var edge := [
		Vector2(0, 0.37),
		Vector2(0.31, 0.62),
		Vector2(0.58, 0.52),
		Vector2(0.73, 0.17),
		Vector2(0.47, -0.32),
		Vector2(0, -0.74)
	]
	for i in range(4, 0, -1):
		edge.append(Vector2(-edge[i].x, edge[i].y))
	_cut(edge, Vector2.ZERO, 0.37, GLASS)
	_kite(Vector2(0, 0.33), Vector2(0, -0.48), 0.18, FLARE, 0.31)
	for s: int in [-1, 1]:
		_kite(Vector2(s * 0.50, 0.46), Vector2(s * 0.20, 0.25), 0.056, GILT, 0.24)


func _boot() -> void:
	_cut(
		[
			Vector2(-0.39, 0.54),
			Vector2(0.22, 0.51),
			Vector2(0.12, -0.18),
			Vector2(0.65, -0.38),
			Vector2(0.67, -0.62),
			Vector2(-0.45, -0.64)
		],
		Vector2(-0.07, -0.30),
		0.25,
		ENAMEL
	)
	_kite(Vector2(-0.47, 0.47), Vector2(0.31, 0.47), 0.104, GILT, 0.10)
	_kite(Vector2(-0.52, -0.56), Vector2(0.76, -0.53), 0.094, IVORY, 0.17)
	for i in 3:
		_kite(Vector2(-0.76, 0.72 - i * 0.23), Vector2(-0.10, -0.03 - i * 0.11), 0.094, GLASS, 0.26)


func _blade() -> void:
	_arc(Vector2.ZERO, 0.57, 0.061, GLASS, -0.11)
	_kite(Vector2(0, 0.88), Vector2(0, -0.37), 0.22, IVORY)
	_kite(Vector2(0, 0.65), Vector2(0, -0.24), 0.046, FLARE, 0.17)
	_kite(Vector2(-0.57, -0.26), Vector2(0.57, -0.26), 0.11, GILT, 0.14)
	_kite(Vector2(0, -0.18), Vector2(0, -0.79), 0.11, BRONZE, 0.07)
	_kite(Vector2(0, -0.51), Vector2(0, -0.83), 0.11, GILT, 0.08)


func _bell() -> void:
	var pts := [
		Vector2(0, 0.58),
		Vector2(0.28, 0.46),
		Vector2(0.39, 0.28),
		Vector2(0.44, -0.14),
		Vector2(0.67, -0.39),
		Vector2(0, -0.45)
	]
	for i in range(4, 0, -1):
		pts.append(Vector2(-pts[i].x, pts[i].y))
	_cut(pts, Vector2.ZERO, 0.36, GILT)
	_arc(Vector2(0, 0.60), 0.16, 0.054, BRONZE, 0.0)
	_kite(Vector2(-0.65, -0.39), Vector2(0.65, -0.39), 0.11, GLASS, 0.12)
	_kite(Vector2(0, -0.33), Vector2(0, -0.76), 0.15, FLARE, 0.0)
	_kite(Vector2(0, 0.34), Vector2(0, -0.25), 0.13, GLASS, 0.32)
	for a: float in [0.0, PI]:
		_arc(Vector2.ZERO, 0.72, 0.026, FLARE, 0.0, a - 0.26, a + 0.46)
