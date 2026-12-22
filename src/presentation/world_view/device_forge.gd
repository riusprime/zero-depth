extends RefCounted
## Assemble the components of a moving part into one indexed, textured mesh.
## UV holds the glow energy and the metal fraction. Grain stays object-local.
const STONE := preload("res://assets/textures/kit/stone_hollow_crown.png")
const SHADER := """
shader_type spatial;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	vec2 p = local.xz + local.y * vec2(0.39, 0.81);
	float grain = texture(patina, p * 0.36).g;
	float fine = texture(patina, p.yx * 1.27).g;
	float wear = clamp(0.52 + (grain - 0.651) * 13.5 + (fine - 0.651) * 7.5, 0.0, 1.0);
	vec3 dye = COLOR.rgb;
	ALBEDO = dye * (0.48 + wear * 0.87);
	METALLIC = UV.y;
	ROUGHNESS = 0.83 - UV.y * 0.45 - wear * 0.16;
	EMISSION = dye * (0.07 + UV.x);
}
"""

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var _tool := SurfaceTool.new()


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish() -> ArrayMesh:
	_tool.index()
	var mesh := _tool.commit()
	_finish_metal(mesh)
	return mesh


func pack() -> Array:
	_tool.index()
	return _tool.commit_to_arrays()


static func from_arrays(surface: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	_finish_metal(mesh)
	return mesh


static func _finish_metal(mesh: ArrayMesh) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(SHADER)
	mat.set_shader_parameter(&"patina", STONE)
	mesh.surface_set_material(0, mat)


func put(parent: Node3D, label: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = finish()
	parent.add_child(part)
	return part


func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 0.000000000001:
		return
	_tool.set_normal(normal.normalized())
	_tool.add_vertex(a)
	_tool.add_vertex(c)
	_tool.add_vertex(b)


func _join(a: PackedVector3Array, b: PackedVector3Array) -> void:
	for i in a.size():
		var j := (i + 1) % a.size()
		_tri(a[i], a[j], b[i])
		_tri(a[j], b[j], b[i])


func _caps(first: PackedVector3Array, last: PackedVector3Array) -> void:
	for i in range(1, first.size() - 1):
		_tri(first[0], first[i + 1], first[i])
		_tri(last[0], last[i], last[i + 1])


## Bevelled timber, curb or casting, in the object's local frame.
func block(at: Vector3, size: Vector3, dye: Color, turn := Basis.IDENTITY, metal := 0.0) -> void:
	var h := size * 0.5
	var cut := minf(0.045, minf(h.x, minf(h.y, h.z)) * 0.43)
	var base := PackedVector3Array()
	var last := PackedVector3Array()
	_tool.set_uv(Vector2(0.0, metal))
	for level in 4:
		var step := cut * 0.64 if level == 0 or level == 3 else 0.0
		var x := h.x - step
		var z := h.z - step
		var a := x - cut * 0.68
		var b := z - cut * 0.68
		var y: float = [-h.y, -h.y + cut, h.y - cut, h.y][level]
		var rim := PackedVector3Array()
		for q: Vector2 in [
			Vector2(-a, -z),
			Vector2(-x, -b),
			Vector2(-x, b),
			Vector2(-a, z),
			Vector2(a, z),
			Vector2(x, b),
			Vector2(x, -b),
			Vector2(a, -z)
		]:
			rim.append(at + turn * Vector3(q.x, y, q.y))
		_tool.set_color((dye.lightened(0.08) if level == 3 else dye).srgb_to_linear())
		if level == 0:
			base = rim
		else:
			_join(last, rim)
		last = rim
	_tool.set_color(dye.srgb_to_linear())
	_caps(base, last)


## A turned profile. Each row is the distance along the axis and its radius.
func lathe(
	at: Vector3, profile: Array, dye: Color, axis := Y, n := 12, metal := 0.0, glow := 0.0
) -> void:
	_tool.set_color(dye.srgb_to_linear())
	_tool.set_uv(Vector2(glow, metal))
	var u := axis.cross(X if absf(axis.x) < 0.85 else Z).normalized()
	var v := axis.cross(u)
	var base := PackedVector3Array()
	var last := PackedVector3Array()
	for row in profile:
		var rim := PackedVector3Array()
		for k in n:
			var a := TAU * k / n
			rim.append(at + axis * row[0] + (u * cos(a) + v * sin(a)) * row[1])
		if last.is_empty():
			base = rim
		else:
			_join(last, rim)
		last = rim
	_caps(base, last)


func pole(a: Vector3, b: Vector3, r: float, color: Color, end := -1.0, metal := 0.0) -> void:
	var span := b - a
	var top := end if end >= 0.0 else r
	lathe(a, [[0.0, r], [span.length(), top]], color, span.normalized(), 7, metal)


func disc(
	at: Vector3, radius: float, depth: float, dye: Color, axis := Y, metal := 0.0, glow := 0.0
) -> void:
	var h := depth * 0.5
	lathe(at, [[-h, radius], [h, radius]], dye, axis, 12, metal, glow)


func oval(at: Vector3, len_m: float, r: float, dye: Color, axis := Y, glow := 0.0) -> void:
	var h := len_m * 0.5
	lathe(
		at, [[-h, 0.001], [-h * 0.21, r], [h * 0.45, r * 0.75], [h, 0.001]], dye, axis, 6, 0, glow
	)


func gear(at: Vector3, r: float, dye: Color, axle := X, n := 10) -> void:
	var u := axle.cross(Y).normalized()
	var thick := 0.28 * r
	disc(at, r * 0.86, thick, dye, axle, 0.56)
	disc(at, r * 0.64, thick * 1.08, dye.darkened(0.59), axle, 0.46)
	disc(at, r * 0.27, thick * 1.4, dye, axle, 0.46)
	for i in n:
		var a := i * TAU / n
		var arm := u.rotated(axle, a)
		var rot := Basis(axle, arm.cross(axle), arm)
		block(at + arm * (r * 0.89), Vector3(thick, r * 0.22, r * 0.24), dye, rot, 0.55)
