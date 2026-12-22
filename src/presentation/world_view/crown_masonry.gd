extends RefCounted
## Cut each bay once. The assembled mesh stays a single occluder per sim wall.
## Local +X faces out of the coliseum, +Z runs along the parapet.
const INK := Color("#272038")
const SHALE := Color("#483D59")
const EDGE := Color("#796985")
const PLUM := Color("#513B53")
const BRASS := Color("#AC7950")
const LIGHT := Color("#D6AA73")
const PATINA := Color("#684449")
const GARNET := Color("#A32242")
const ROSE := Color("#F23B54")
const UP := Vector3.UP
var _tool := SurfaceTool.new()
var _turn := Basis.IDENTITY
var _radius := 0.0


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish() -> ArrayMesh:
	_tool.index()
	return _tool.commit()


func _face(points: Array, dye: Color, out: Vector3) -> void:
	var a: Vector3 = points[0]
	var normal: Vector3 = (points[1] - a).cross(points[2] - a).normalized()
	var back := normal.dot(out) < 0
	if back:
		normal = -normal
	var u := Vector3.RIGHT if absf(normal.y) > 0.88 else UP.cross(normal).normalized()
	var v := normal.cross(u)
	_tool.set_color(dye)
	_tool.set_normal(_turn * normal)
	for i in range(1, points.size() - 1):
		for p: Vector3 in [
			a, points[i] if back else points[i + 1], points[i + 1] if back else points[i]
		]:
			_tool.set_uv(Vector2(p.dot(u), p.dot(v)) * 0.54)
			_tool.add_vertex(_turn * p)


func _point(x: float, y: float, z: float) -> Vector3:
	# Mitre the ends to the circle instead of crossing two coplanar caps.
	if _radius > 0.0:
		z *= 1.0 + x / _radius
	return Vector3(x, y, z)


func _ring(at: Vector3, w: float, d: float) -> Array:
	return [
		_point(at.x - w, at.y, at.z - d),
		_point(at.x - w, at.y, at.z + d),
		_point(at.x + w, at.y, at.z + d),
		_point(at.x + w, at.y, at.z - d),
	]


## Bevels are real, so flames catch the bevel rather than lighting a flat decal.
func _block(at: Vector3, size: Vector3, dye: Color, b := 0.04) -> void:
	var half := size * 0.5
	var top := at + UP * half.y
	var low := _ring(at - UP * half.y, half.x, half.z)
	var rim := _ring(top - UP * b, half.x, half.z)
	var cap := _ring(top, half.x - b, half.z - b)
	for i in 4:
		var j := (i + 1) % 4
		var axis: Vector3 = [Vector3.LEFT, Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD][i]
		_face([low[i], low[j], rim[j], rim[i]], dye.darkened(0.13), axis)
		if b > 0:
			_face([rim[i], rim[j], cap[j], cap[i]], dye.lightened(0.145), axis + UP)
	_face(cap, dye, UP)
	_face(low, dye.darkened(0.30), Vector3.DOWN)


func _jewel(
	center: Vector3, height: float, width: float, depth: float, tint: Color, side: int
) -> void:
	var v := Vector3.BACK * width
	var h := UP * height
	var points := [center + v, center + h, center - v, center - h]
	var axis := Vector3.RIGHT * side
	for i in 4:
		_face(
			[points[i], points[(i + 1) % 4], center + axis * depth],
			tint if i < 2 else tint.darkened(0.25),
			axis
		)


func wall(length: float, along_x: bool, radius: float) -> ArrayMesh:
	if along_x:
		_turn = Basis(UP, PI * 0.5)
	else:
		_radius = radius
		length = 2.0 * radius * tan(PI / 32.0) if radius > 0 else length
	var bays := maxi(1, roundi(length / 3.05))
	var span := length / bays
	_block(Vector3(0, -0.048, 0), Vector3(0.91, 1.37, length), INK)
	for k in bays:
		var z := (k + 0.5) * span - length * 0.5
		_block(Vector3(0, -0.597, z), Vector3(1.192, 0.31, span - 0.007), SHALE, 0.052)
		# Stagger the stone joint on alternating courses.
		for j in 3:
			var pieces := 3 if j == 1 else 2
			var pitch := span / pieces
			for i in pieces:
				var p := z + (i + 0.5) * pitch - span * 0.5
				var tint := SHALE.lerp(PLUM, 0.45 + 0.38 * cos(i + 13 * k + j * 3))
				_block(
					Vector3(0, -0.289 + j * 0.307, p),
					Vector3(1.02, 0.304, pitch - 0.012),
					tint,
					0.026
				)
		_block(Vector3(0, 0.501, z), Vector3(1.14, 0.074, span - 0.008), PATINA, 0.012)
		_block(Vector3(0, 0.56, z), Vector3(1.17, 0.052, span - 0.008), BRASS, 0.009)
		for j in 2:
			var p := z + (j - 0.5) * span * 0.5
			_block(
				Vector3(0, 0.6935, p),
				Vector3(1.23, 0.225, span * 0.5 - 0.012),
				EDGE.darkened(0.19),
				0.047
			)
		for side: int in [-1, 1]:
			var at := Vector3(side * 0.548, 0.011, z)
			_block(at, Vector3(0.093, 0.86, 0.42), INK, 0.032)
			_jewel(at + Vector3.RIGHT * side * 0.052, 0.399, 0.233, 0.028, BRASS, side)
			_jewel(at + Vector3.RIGHT * side * 0.085, 0.274, 0.145, 0.064, GARNET, side)
			_block(
				Vector3(side * 0.426, 0.811, z), Vector3(0.037, 0.019, span - 0.022), PATINA, 0.006
			)
	return _finish()


## A buttress runs up the outer stairs of the theatre and turns into
## a short pier for the crest. Each bay shares this cut via MultiMesh.
func buttress(depth: float, rise: float, tiers: int) -> ArrayMesh:
	for j in tiers:
		var x := depth * (j + 0.5)
		var y := (j + 1) * rise
		var a := Vector3(x, y, 0)
		_block(a - UP * 0.64, Vector3(depth + 0.01, 1.58, 0.70), INK, 0.065)
		_block(a + UP * 0.21, Vector3(depth, 0.139, 0.83), SHALE, 0.045)
		for side: int in [-1, 1]:
			_block(
				a + Vector3(0, 0.285, side * 0.29),
				Vector3(depth - 0.06, 0.025, 0.045),
				BRASS,
				0.009
			)
			_block(
				a + Vector3(-depth * 0.5 + 0.037, -0.31, side * 0.30),
				Vector3(0.17, 0.96, 0.13),
				PATINA,
				0.02
			)
		_jewel(a + Vector3.LEFT * (depth * 0.5 + 0.02) - UP * 0.28, 0.36, 0.18, 0.064, BRASS, -1)
		_jewel(a + Vector3.LEFT * (depth * 0.5 + 0.086) - UP * 0.28, 0.226, 0.103, 0.08, GARNET, -1)
	var end := Vector3(depth * tiers - 0.67, rise * tiers, 0)
	_block(end + UP * 0.37, Vector3(1.25, 0.28, 1.23), SHALE, 0.058)
	_block(end + UP * 0.56, Vector3(1.02, 0.18, 1.02), BRASS, 0.03)
	_block(end + UP * 0.82, Vector3(0.92, 0.49, 0.92), INK, 0.07)
	_block(end + UP * 1.07, Vector3(1.10, 0.18, 1.10), EDGE, 0.038)
	return _finish()


## Both cut ends use the same stepped return. A narrow edge of each course
## projects past the face and catches the light from the last brazier.
func return_wall(depth: float, rise: float, tiers: int, wall_h: float) -> ArrayMesh:
	for j in tiers:
		var x := depth * (j + 0.5)
		var h := wall_h + (j + 1) * rise
		var rows := j + 3
		var block_h := (h + 0.25) / rows
		for i in rows:
			var y := (i + 0.5) * block_h - 0.5
			_block(
				Vector3(x, y, 0),
				Vector3(depth - 0.012, block_h, 0.31),
				SHALE if i % 2 else PLUM,
				0.032
			)
		_block(Vector3(x, h - 0.17, 0), Vector3(depth, 0.16, 0.39), PATINA, 0.022)
		_block(Vector3(x, h - 0.035, 0), Vector3(depth, 0.13, 0.44), EDGE, 0.04)
		for edge: int in [-1, 1]:
			var foot := Vector3(x + edge * (depth * 0.5 - 0.12), -0.5, 0)
			_block(foot + UP * (h + 0.27) * 0.5, Vector3(0.18, h + 0.27, 0.40), INK)
			_block(foot + UP * (h + 0.11), Vector3(0.25, 0.12, 0.44), BRASS, 0.012)
		_turn = Basis(UP, -PI * 0.5)
		for side: int in [-1, 1]:
			var at := Vector3(side * 0.16, h - 1.08, -x)
			_jewel(at, 0.62, 0.31, 0.093, LIGHT, side)
			_jewel(at + Vector3.RIGHT * side * 0.088, 0.45, 0.20, 0.11, GARNET, side)
		_turn = Basis.IDENTITY
	return _finish()


func plinth() -> ArrayMesh:
	_block(Vector3(0, 0.17, 0), Vector3(1.65, 0.38, 1.65), INK, 0.065)
	_block(Vector3(0, 0.41, 0), Vector3(1.41, 0.18, 1.41), SHALE, 0.045)
	_block(Vector3(0, 0.55, 0), Vector3(1.30, 0.10, 1.30), BRASS, 0.021)
	_block(Vector3(0, 0.98, 0), Vector3(1.17, 0.84, 1.17), SHALE, 0.085)
	_block(Vector3(0, 1.36, 0), Vector3(1.32, 0.085, 1.32), PATINA, 0.018)
	_block(Vector3(0, 1.49, 0), Vector3(1.46, 0.204, 1.46), PLUM, 0.052)
	_jewel(Vector3(0.60, 0.96, 0), 0.35, 0.238, 0.072, BRASS, 1)
	_jewel(Vector3(0.68, 0.96, 0), 0.215, 0.131, 0.08, ROSE, 1)
	return _finish()


## The gate and both returns sit on a single keyed stone threshold.
func threshold() -> ArrayMesh:
	for j in 9:
		var tint := SHALE.lerp(EDGE, 0.17 * (j % 3))
		_block(Vector3(-0.15, -0.128, (j - 4) * 1.025), Vector3(1.91, 0.251, 1.014), tint, 0.028)
	for side: int in [-1, 1]:
		for i in 3:
			_block(
				Vector3(-0.233, 0.21 + 0.42 * i, side * 4.256), Vector3(2.74, 0.416, 0.752), SHALE
			)
		_block(Vector3(-0.233, 1.31, side * 4.256), Vector3(2.81, 0.188, 0.79), EDGE)
	return _finish()


func standard() -> ArrayMesh:
	_block(Vector3(0, 0.23, 0), Vector3(0.89, 0.49, 0.86), INK, 0.08)
	_block(Vector3(0, 0.54, 0), Vector3(0.70, 0.20, 0.69), BRASS, 0.04)
	_block(Vector3(0, 2.38, 0), Vector3(0.212, 3.69, 0.204), PATINA, 0.03)
	for y in [0.74, 3.85, 4.27]:
		_block(Vector3(0, y, 0), Vector3(0.29, 0.13, 0.29), LIGHT, 0.02)
	_block(Vector3(-0.15, 4.06, 0), Vector3(0.18, 0.15, 2.48), BRASS, 0.026)
	for side: int in [-1, 1]:
		_block(Vector3(-0.15, 4.06, side * 1.25), Vector3(0.22, 0.24, 0.205), LIGHT, 0.03)
	_jewel(Vector3(0, 4.41, 0), 0.52, 0.221, 0.205, BRASS, -1)
	_jewel(Vector3(-0.092, 4.41, 0), 0.36, 0.148, 0.20, GARNET, -1)
	return _finish()


## A fixed top seam and a varying, split hem. The shader ripples the cloth.
func banner() -> ArrayMesh:
	var wide := 20
	var tall := 16
	for i in tall + 1:
		var y := float(i) / tall
		for j in wide + 1:
			var x := float(j) / wide
			var tear := 0.21 if j in [3, 16] else 0.04 * (1.0 + sin(j * 3.6))
			var height := 3.28 + 0.55 * (1.0 - absf(2 * x - 1.0)) - tear
			_tool.set_uv(Vector2(x, y))
			_tool.set_normal(Vector3.LEFT)
			_tool.add_vertex(Vector3(-0.245, 4.05 - y * height, (x - 0.5) * 2.12))
			if i > 0 and j > 0:
				var p := i * (wide + 1) + j
				for index in [p - wide - 2, p - 1, p, p - wide - 2, p, p - wide - 1]:
					_tool.add_index(index)
	return _tool.commit()
