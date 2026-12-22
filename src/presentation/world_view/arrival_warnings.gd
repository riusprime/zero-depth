extends Node3D
## Reuse the live warning meshes. Each has one instanced draw on the stairs,
## one copy per tread. The shader clips it to that annulus in the sim plane.
## Neither the original floor warning nor the depth test changes.
const CLIP := """
uniform vec2 altar;
varying vec2 offset;
varying vec2 limit;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	offset = vec2(at.x, -at.z) - altar;
	limit = INSTANCE_CUSTOM.rg;
}
void fragment() {
	float r2 = dot(offset, offset);
	if (r2 < limit.x || r2 >= limit.y) discard;
"""
const SOLID := (
	"""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 dye : source_color;
"""
	+ CLIP
	+ """
	ALBEDO = dye.rgb;
	ALPHA = dye.a;
}
"""
)
var center: Vector2
var steps: Array[Vector2] = []
var _pool := {}
var _live: Array[MultiMeshInstance3D] = []
var _materials := {}
var _shader := Shader.new()
var _sigil := Shader.new()


func _init(altar: AltarStage) -> void:
	name = "ArrivalWarnings"
	center = SimPlane.to_sim(altar.position)
	_shader.code = SOLID
	_sigil.code = FxTextures.SIGIL.replace("void fragment() {", CLIP)
	if altar.uses_model:
		steps.assign(AltarStage.MODEL_STEPS)
	else:
		for i in AltarStage.STEPS:
			var r := lerpf(AltarStage.TOP_R, AltarStage.RADIUS, float(i) / (AltarStage.STEPS - 1))
			steps.append(Vector2(r, (AltarStage.STEPS - i) * AltarStage.STEP_H))


func height_at(at: Vector2) -> float:
	var d := center.distance_to(at)
	for step in steps:
		if d <= step.x:
			return step.y
	return 0.0


func clear() -> void:
	for node in _live:
		node.hide()
	_live.clear()


func reaches(at: Vector2, radius: float) -> bool:
	return at.distance_squared_to(center) <= (AltarStage.RADIUS + radius) ** 2


## Test the whole transformed bounds, never just the centre or endpoints.
## A dynamically rebuilt ImmediateMesh is shared, not copied back to the CPU.
func project(root: Node3D) -> void:
	for source: MeshInstance3D in root.get_children():
		if not source.visible or source.name == &"Bomb" or source.mesh.get_surface_count() == 0:
			continue
		var at := source.transform if source.top_level else root.transform * source.transform
		var box := at * source.mesh.get_aabb()
		var p := Vector2(center.x, -center.y)
		var closest := p.clamp(
			Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.end.z)
		)
		if closest.distance_squared_to(p) > AltarStage.RADIUS * AltarStage.RADIUS:
			continue
		var node: MultiMeshInstance3D = _pool.get(source)
		if node == null:
			node = _make(source)
		node.material_override = _material(source)
		for i in steps.size():
			node.multimesh.set_instance_transform(i, at.translated(Vector3.UP * steps[i].y))
		_live.append(node)
		node.show()


func _make(source: MeshInstance3D) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.mesh = source.mesh
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.instance_count = steps.size()
	var inner := 0.
	for i in steps.size():
		var outer := steps[i].x * steps[i].x
		batch.set_instance_custom_data(i, Color(inner, outer, 0., 1.))
		inner = outer
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Source meshes can change shape each tick. The projection never leaves
	# the platform even when a lane's far end is outside the camera.
	var r := AltarStage.RADIUS
	node.custom_aabb = AABB(SimPlane.to_3d(center) - Vector3(r, 0, r), Vector3(2 * r, 1.5, 2 * r))
	add_child(node)
	_pool[source] = node
	return node


func _material(source: MeshInstance3D) -> ShaderMaterial:
	var base := source.get_active_material(0)
	var mat: ShaderMaterial = _materials.get(base)
	if mat == null:
		if source.name == &"Sigil":
			mat = base.duplicate() as ShaderMaterial
			mat.shader = _sigil
		else:
			mat = ShaderMaterial.new()
			mat.shader = _shader
			mat.render_priority = 0 if source.name == &"Fill" else 1
		mat.set_shader_parameter("altar", center)
		_materials[base] = mat
	if base is BaseMaterial3D:
		mat.set_shader_parameter("dye", base.albedo_color)
	elif source.name == &"Sigil":
		for key in [&"turn", &"alpha"]:
			mat.set_shader_parameter(key, base.get_shader_parameter(key))
	else:
		mat.set_shader_parameter("dye", Color(ThemePalette.color(&"telegraph_hostile"), .45))
	return mat
