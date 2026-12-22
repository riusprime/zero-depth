extends RefCounted
## Two bias-cut strips. Spring joints track the direction of the knot and the
## relative wind in avatar space. Fixed segment lengths prevent stretching.

const LENGTHS: Array[float] = [0.112, 0.131, 0.149]
const WIDTHS: Array[float] = [0.018, 0.034, 0.044, 0.001]
const JOINTS := 3

var mesh := ArrayMesh.new()
var _directions: Array[Vector3] = []
var _rates: Array[Vector3] = []


func _init() -> void:
	for i in 2 * JOINTS:
		_directions.append(Vector3.ZERO)
		_rates.append(Vector3.ZERO)


func advance(
	dt: float, time: float, xf: Transform3D, velocity: Vector3, slump: float, calm: bool
) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var wind := -velocity.limit_length(12.0) * 0.15
	var knot := xf * Vector3(-0.108, 0.259, 0.151)
	for tail in 2:
		var side := 1.0 if tail == 0 else -1.0
		var point := knot + xf.basis.y * 0.017 * side
		var lo := point - xf.basis.y * WIDTHS[0]
		var hi := point + xf.basis.y * WIDTHS[0]
		for j in JOINTS:
			var i := tail * JOINTS + j
			var wave := 0.0 if calm else sin(time * 3.8 - j * 0.82 + tail) * 0.085
			var lift: float = (
				(0.224 * side - 0.586 + wave + [0.18, 0.31, -0.46][j] - slump)
				/ (1.0 + wind.length())
			)
			var rest := xf.basis * Vector3(-0.67, lift, 1.0)
			var target := rest + wind
			if j > 0:
				target = target.lerp(_directions[i - 1], 0.55)
			_step(i, dt, target.normalized(), calm)
			# Keep the fabric outside the collar while the avatar turns through it.
			var dir := _directions[i]
			var away := xf.basis * Vector3(-0.6, 0.0, 0.8)
			dir += away * maxf(0.0, 0.18 - dir.dot(away))
			dir = dir.normalized()
			point += dir * LENGTHS[j] * (1.0 if tail == 0 else 0.96)
			var across := xf.basis.y.slide(dir).normalized()
			across = across.rotated(dir, -0.24 + j * 0.23 + wave * 2.0)
			var edge := across * WIDTHS[j + 1] * (1.0 if tail == 0 else 0.82)
			var a := point - edge
			var b := point + edge
			_facet(verts, normals, lo, hi, a)
			_facet(verts, normals, a, hi, b)
			lo = a
			hi = b
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _step(i: int, dt: float, target: Vector3, calm: bool) -> void:
	if dt == 0.0 or calm:
		_directions[i] = target
		_rates[i] = Vector3.ZERO
		return
	var steps := ceili(dt * 120.0)
	var h := dt / steps
	var freq := 24.0 - 4.0 * (i % JOINTS)
	for k in steps:
		var error := target - _directions[i]
		_rates[i] += (freq * freq * error - 1.35 * freq * _rates[i]) * h
		_directions[i] += _rates[i] * h


static func _facet(
	verts: PackedVector3Array, normals: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3
) -> void:
	var normal := (c - a).cross(b - a).normalized()
	verts.append_array([a, b, c, c, b, a])
	normals.append_array([normal, normal, normal, -normal, -normal, -normal])
