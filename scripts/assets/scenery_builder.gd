extends RefCounted
## Small, offline cut-stone and sheet-metal workshop. Flat normals are explicit
## per plane. A bevel never shares a normal with the large face beside it.
const Occlusion := preload("stage_occlusion.gd")

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


## Corner cut lengths follow the perimeter from (-X, -Z).
func block(
	at: Vector3, size: Vector3, paint: Color, bevel := 0.012, chips := Vector4.ZERO, yaw := 0.0
) -> void:
	var r := size * 0.5
	var b := minf(bevel, minf(r.x, minf(r.y, r.z)) * 0.48)
	var cut := chips.max(Vector4.ONE * maxf(b, 0.0004)).min(Vector4.ONE * minf(r.x, r.z) * 0.87)
	var s := PackedVector2Array(
		[
			Vector2(-r.x + cut.x, -r.z),
			Vector2(r.x - cut.y, -r.z),
			Vector2(r.x, -r.z + cut.y),
			Vector2(r.x, r.z - cut.z),
			Vector2(r.x - cut.z, r.z),
			Vector2(-r.x + cut.w, r.z),
			Vector2(-r.x, r.z - cut.w),
			Vector2(-r.x, -r.z + cut.x)
		]
	)
	var turn := Basis(Vector3.UP, yaw)
	var hi := PackedVector3Array()
	var lo := PackedVector3Array()
	var cap := PackedVector3Array()
	var foot := PackedVector3Array()
	for u: Vector2 in s:
		var arm := turn * Vector3(u.x, 0, u.y)
		var inset := turn * Vector3(u.x * (1.0 - b / r.x), 0, u.y * (1.0 - b / r.z))
		lo.append(at + arm + Vector3.DOWN * (r.y - b))
		hi.append(at + arm + Vector3.UP * (r.y - b))
		foot.append(at + inset + Vector3.DOWN * r.y)
		cap.append(at + inset + Vector3.UP * r.y)
	_sides(at, lo, hi, paint)
	if b > 0.0:
		_sides(at, foot, lo, paint * Color(0.78, 0.78, 0.79))
		_sides(at, hi, cap, paint * Color(1.14, 1.12, 1.08))
	face(cap, Vector3.UP, paint)
	face(foot, Vector3.DOWN, paint)


## A narrow band of metal, a split board or a diagonal brace.
func bar(
	a: Vector3, b: Vector3, width: float, depth: float, paint: Color, axis := Vector3.UP
) -> void:
	var forward := (b - a).normalized()
	var u := forward.cross(axis).normalized() * (width * 0.5)
	var v := forward.cross(u).normalized() * (depth * 0.5)
	assert(u.length_squared() > 0.0)
	var ends := PackedVector3Array([a - u - v, a - u + v, a + u + v, a + u - v])
	var tips := PackedVector3Array([b - u - v, b - u + v, b + u + v, b + u - v])
	_sides((a + b) * 0.5, ends, tips, paint)
	face(ends, -forward, paint)
	face(tips, forward, paint)


func pipe(a: Vector3, b: Vector3, radius: float, paint: Color, steps := 7, taper := 1.0) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	var base := PackedVector3Array()
	var tips := PackedVector3Array()
	for j in steps:
		var theta := TAU * j / steps
		var d := (u * cos(theta) + v * sin(theta)) * radius
		base.append(a + d)
		tips.append(b + d * taper)
	_sides((a + b) * 0.5, base, tips, paint)
	face(base, -axis, paint)
	face(tips, axis, paint)


func _sides(
	at: Vector3, lower: PackedVector3Array, upper: PackedVector3Array, paint: Color
) -> void:
	for j in lower.size():
		var k := (j + 1) % lower.size()
		var outward := (lower[j] + lower[k] + upper[k] + upper[j]) * 0.25 - at
		face(PackedVector3Array([lower[j], lower[k], upper[k], upper[j]]), outward, paint)


func face(loop: PackedVector3Array, out: Vector3, paint: Color) -> void:
	var start := _v.size()
	var n := (loop[2] - loop[0]).cross(loop[1] - loop[0]).normalized()
	assert(n.length_squared() > 0.99)
	# A bevel between unequal corner cuts can twist. Give each plane its
	# own normal in that case, even if the difference spans only a pixel.
	if loop.size() == 4:
		var other := (loop[3] - loop[0]).cross(loop[2] - loop[0]).normalized()
		if n.dot(other) < 0.99999:
			face(PackedVector3Array([loop[0], loop[1], loop[2]]), out, paint)
			face(PackedVector3Array([loop[0], loop[2], loop[3]]), out, paint)
			return
	var reverse := n.dot(out) < 0.0
	if reverse:
		n = -n
	# Loops also feed the next shelf. Never reverse a caller's packed array.
	for j in loop.size():
		_v.append(loop[loop.size() - 1 - j] if reverse else loop[j])
		_n.append(n)
		_c.append(paint)
	for j in range(1, loop.size() - 1):
		_i.append(start)
		_i.append(start + j)
		_i.append(start + j + 1)


## Normalize each authored variant to the existing unit footprint and height.
## Different cover arrangements reuse the same material and one surface.
func finish() -> ArrayMesh:
	if _v.is_empty():
		return null
	var bounds := AABB(_v[0], Vector3.ZERO)
	for p: Vector3 in _v:
		bounds = bounds.expand(p)
	var origin := bounds.get_center() - Vector3.UP * bounds.size.y * 0.5
	var uv := PackedVector2Array()
	for j in _v.size():
		_v[j] = (_v[j] - origin) / bounds.size
		_n[j] = (_n[j] * bounds.size).normalized()
		uv.append(Vector2(_v[j].x + _v[j].z, _v[j].y))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _v
	data[Mesh.ARRAY_NORMAL] = _n
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = _i
	data[Mesh.ARRAY_COLOR] = _c
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return Occlusion.shade(raw, bounds.size, true)
