extends RefCounted
## The straight approach walls share the arena's stone material and occlusion
## pass. Recessed mortar closes the joints even when viewed from above.
const BED := Color("#211D2F")
const BASALT := Color("#392F47")
const SLATE := Color("#48425C")
const ASH := Color("#665F77")
const WORN := Color("#827683")
const UP := Vector3.UP
var _tool := SurfaceTool.new()
var _turn := Basis.IDENTITY
var _rng := RandomNumberGenerator.new()
var _uv := Vector2.ZERO


func wall(length: float, along_x: bool) -> ArrayMesh:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_turn = Basis(UP, PI * 0.5) if along_x else Basis.IDENTITY
	_rng.seed = roundi(length * 1000.0) + 6331
	_bed(length * 0.5)
	var heights := [-0.75, -0.398, 0.018, 0.418, 0.816]
	for row in 4:
		var low: float = heights[row]
		var high: float = heights[row + 1]
		var span: float = [1.73, 1.24, 1.54, 1.49][row]
		var n := maxi(1, roundi(length / span))
		var step := length / n
		var z := -length * 0.5
		for i in n:
			var end := (i + 1) * step - length * 0.5
			if i + 1 < n:
				end += step * _rng.randf_range(-0.19, 0.19)
			var terminal := i == 0 or i == n - 1
			var width := 0.588 if row in [0, 3] or terminal else 0.528
			width += _rng.randf_range(-0.013, 0.012)
			var tint := BASALT.lerp(SLATE, _rng.randf())
			if row == 3:
				tint = SLATE.lerp(ASH, _rng.randf_range(0.10, 0.79))
				if terminal:
					width = 0.6
			_stone(Vector2(z, end), Vector2(low, high), width, tint, row == 3)
			z = end
	_tool.index()
	return _tool.commit()


func _bed(d: float) -> void:
	var ring := [
		Vector3(-0.45, -0.75, -d),
		Vector3(-0.45, -0.75, d),
		Vector3(0.45, -0.75, d),
		Vector3(0.45, -0.75, -d)
	]
	var height := UP * 1.284
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		var out := (a + b) * Vector3(1, 0, 1)
		_quad(a, b, b + height, a + height, out, BED)
	_quad(ring[0], ring[1], ring[2], ring[3], -UP, BED)
	_quad(ring[0] + height, ring[1] + height, ring[2] + height, ring[3] + height, UP, BED)


## Break the corners to unequal depths. Long edges sometimes lose a flake
## below the coping, leaving a broad, sloping catch for the grazing light.
func _stone(z: Vector2, y: Vector2, w: float, tint: Color, coping: bool) -> void:
	_uv = Vector2(_rng.randf(), _rng.randf())
	var d := (z.y - z.x) * 0.5 - 0.007
	var center := Vector3(0, y.y - _rng.randf_range(0.001, 0.018), (z.x + z.y) * 0.5)
	var top := 0.083 if coping else 0.047
	var foot := y.x + 0.003
	var path := PackedVector2Array()
	for sign_x: float in [-1.0, 1.0]:
		var a := minf(d * 0.24, _rng.randf_range(0.04, top * 2.4))
		var b := minf(d * 0.25, _rng.randf_range(0.04, top * 2.4))
		path.append(Vector2((w - a) * sign_x, d * sign_x))
		path.append(Vector2(w * sign_x, (d - a) * sign_x))
		if coping:
			var spot := d * _rng.randf_range(-0.27, 0.27)
			var cut := _rng.randf_range(0.013, 0.077)
			path.append(Vector2(w * sign_x, (spot + d * 0.31) * sign_x))
			path.append(Vector2((w - cut) * sign_x, spot * sign_x))
			path.append(Vector2(w * sign_x, (spot - d * 0.24) * sign_x))
		path.append(Vector2(w * sign_x, (b - d) * sign_x))
		path.append(Vector2((w - b) * sign_x, -d * sign_x))
	var base := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var cap := PackedVector3Array()
	for k in path.size():
		var p := path[k]
		var wear := _rng.randf_range(0.54, 1.33)
		var point := Vector3(p.x, 0, p.y)
		base.append(point + Vector3(0, foot, center.z))
		shoulder.append(center + point - UP * top * wear)
		var inset := point * Vector3(1.0 / w, 0, 1.0 / d) * top * wear
		var drop := 0.0
		if coping and k % 7 == 3 and absf(p.x) < w - 0.028:
			drop = top * wear * _rng.randf_range(0.33, 0.73)
		cap.append(center + point - inset - UP * drop)
	for i in path.size():
		var j := (i + 1) % path.size()
		var out := (base[j] - base[i]).cross(UP).normalized()
		var side := tint.darkened(_rng.randf_range(0.10, 0.24))
		var bevel := tint.lerp(WORN, _rng.randf_range(0.08, 0.54))
		# The landing's outer face receives no direct sun. A lighter, weathered
		# cut keeps the courses visible between the coping and the bronze studs.
		if absf((_turn * out).x) > 0.5:
			side = side.lerp(Color("#aca0c6"), 0.54 if coping else 0.43)
			bevel = bevel.lerp(Color("#d8bed4"), 0.44)
		_quad(base[i], base[j], shoulder[j], shoulder[i], out, side)
		_quad(shoulder[i], shoulder[j], cap[j], cap[i], out + UP, bevel)
		_crown(cap[i], cap[j], center, tint)
		_tri(base[j], base[i], Vector3(0, foot, center.z), -UP, side.darkened(0.31))


## Keep the unbroken table planar. A spall only changes the normals along
## the affected edge instead of carrying a crease across the whole stone.
func _crown(a: Vector3, b: Vector3, center: Vector3, tint: Color) -> void:
	if a.y == center.y and b.y == center.y:
		_tri(a, b, center, UP, tint)
		return
	var edge := a if a.y < center.y else b
	var flank := b if a.y < center.y else a
	var cut := edge.lerp(center, 0.22 + 2.7 * (center.y - edge.y))
	cut.y = center.y
	_tri(edge, flank, cut, UP, tint.darkened(0.12))
	_tri(flank, center, cut, UP, tint)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, axis: Vector3, dye: Color) -> void:
	_tri(a, b, c, axis, dye)
	_tri(a, c, d, axis, dye)


func _tri(a: Vector3, b: Vector3, c: Vector3, axis: Vector3, dye: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var back := normal.dot(axis) < 0.0
	_tool.set_normal(_turn * (-normal if back else normal))
	_tool.set_color(dye)
	for p: Vector3 in [a, b if back else c, c if back else b]:
		var uv := Vector2(p.x, p.z)
		if axis.y == 0:
			uv = Vector2(p.z if absf(axis.x) > absf(axis.z) else p.x, -p.y)
		_tool.set_uv(uv * 0.238 + _uv)
		_tool.add_vertex(_turn * p)
