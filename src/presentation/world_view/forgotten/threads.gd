extends MeshInstance3D
## Short-lived ribbons share one vertex-coloured draw. No nodes are created
## for individual threads, flecks, cracks or motes.

const UP := Vector3.UP
const EYE := Vector3(0.52, 0.68, 0.52)
var _mesh := ImmediateMesh.new()
var _drawing := false


func _init() -> void:
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := StandardMaterial3D.new()
	ink.vertex_color_use_as_albedo = true
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = ink


func begin() -> void:
	if _mesh.get_surface_count():
		_mesh.clear_surfaces()


func end() -> void:
	visible = _drawing
	if _drawing:
		_mesh.surface_end()
		_drawing = false


func line(a: Vector3, b: Vector3, r: float, dye: Color) -> void:
	var side := (b - a).cross(EYE).normalized() * r
	if side.is_zero_approx() or dye.a <= 0.002:
		return
	if not _drawing:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_drawing = true
	_mesh.surface_set_color(dye)
	_mesh.surface_add_vertex(a - side)
	_mesh.surface_add_vertex(b - side)
	_mesh.surface_add_vertex(b + side)
	_mesh.surface_add_vertex(b + side)
	_mesh.surface_add_vertex(a + side)
	_mesh.surface_add_vertex(a - side)


func curl(a: Vector3, b: Vector3, bend: Vector3, phase: float, r: float, dye: Color) -> void:
	var last := a
	for i in range(1, 13):
		var u := i / 12.0
		var p := a.lerp(b, u) + bend * sin(PI * u)
		p += UP * sin(phase + u * TAU) * sin(u * PI) * 0.11
		line(last, p, r * (0.37 + 0.63 * sin(u * PI)), dye)
		last = p
