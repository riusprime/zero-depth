extends Node3D
## Static bowls share geometry. Each mounted fire is a local sprite batch so
## offscreen lights and flames cull independently around the arena.
const FIRE := preload("crown_brazier.gdshader")
const STONE := Color("#201C32")
const PLUM := Color("#483551")
const BRASS := Color("#AC7950")
const RECESS := Color("#100E1D")
const GARNET := Color("#A22240")
const LIGHT := Color("#B46BFF")
const ENERGY := 1.92
const SIDES := 12
const LAYERS := 9
const SURFACE := """
shader_type spatial;

uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
varying vec2 stone_uv;

void vertex() {
	stone_uv = vec2(VERTEX.x + VERTEX.z * 0.77, VERTEX.y - VERTEX.z * 0.41);
}

void fragment() {
	float mottling = texture(patina, stone_uv).r;
	ALBEDO = COLOR.rgb * (0.74 + 0.54 * mottling);
	ROUGHNESS = 0.72 - UV.y * 0.27;
	METALLIC = UV.y;
	float rim = 1.0 - max(0.0, dot(NORMAL, VIEW));
	EMISSION = COLOR.rgb * (UV.x + rim * rim * 0.24);
}
"""

var _bowl: ArrayMesh
var _quad := QuadMesh.new()
var _fire := ShaderMaterial.new()
var _lights: Array[OmniLight3D] = []
var _fires: Array[MultiMesh] = []
var _phases := PackedFloat32Array()
var _seconds := 0.0
var _layers := 0


func _init() -> void:
	_bowl = _make_bowl()
	_fire.shader = FIRE
	_fire.set_shader_parameter(&"atlas", FxTextures.get_tex("fx_flame_shapes"))
	_fire.set_shader_parameter(&"noise_sheet", FxTextures.get_tex("fx_fire_noise"))
	_quad.material = _fire


func mount(root: Node3D, index: int) -> void:
	var bowl := MeshInstance3D.new()
	bowl.name = "Bowl"
	bowl.mesh = _bowl
	root.add_child(bowl)

	var phase := index * 2.39996
	var sprites := MultiMesh.new()
	sprites.transform_format = MultiMesh.TRANSFORM_3D
	sprites.use_custom_data = true
	sprites.mesh = _quad
	sprites.instance_count = LAYERS
	for k in LAYERS:
		sprites.set_instance_transform(k, Transform3D.IDENTITY)
		sprites.set_instance_custom_data(k, Color(k, phase, 0.0, 0.0))
	sprites.visible_instance_count = _layer_count()
	var plume := MultiMeshInstance3D.new()
	plume.name = "StarFire"
	plume.position.y = 0.638
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.extra_cull_margin = 1.8
	plume.multimesh = sprites
	root.add_child(plume)

	var light := OmniLight3D.new()
	light.name = "Glow"
	light.position.y = 1.14
	light.light_color = LIGHT
	light.light_energy = ENERGY
	light.omni_range = 6.0
	light.shadow_enabled = false
	root.add_child(light)
	_lights.append(light)
	_fires.append(sprites)
	_phases.append(phase)


## The first two sprites are the central flame and halo. Then two shorter
## tongues and finally the drifting sparks. A still flame never sheds embers.
func _layer_count() -> int:
	if ViewPrefs.effects_density == "low":
		return 2
	if ViewPrefs.reduced_motion:
		return 4
	return 6 if ViewPrefs.effects_density == "medium" else LAYERS


func _process(delta: float) -> void:
	var layers := _layer_count()
	if layers != _layers:
		_layers = layers
		for sprites in _fires:
			sprites.visible_instance_count = layers
	if ViewPrefs.reduced_motion:
		return
	_seconds += delta
	_fire.set_shader_parameter(&"seconds", _seconds)
	for k in _lights.size():
		var p := _phases[k]
		var beat := sin(_seconds * 5.4 + p) + 0.55 * sin(_seconds * 11.6 + p * 1.7)
		_lights[k].light_energy = ENERGY + beat * 0.13


## A turned, twelve-facet foot, stem and open bowl, followed by six chipped
## brass points with inset red cabochons. The inside falls back to the coals.
func _make_bowl() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := Vector2(0.31, 0.0)
	for row in [
		[0.355, 0.048, STONE],
		[0.355, 0.096, PLUM],
		[0.31, 0.127, BRASS],
		[0.245, 0.134, STONE],
		[0.174, 0.223, PLUM],
		[0.18, 0.276, STONE],
		[0.232, 0.29, BRASS],
		[0.232, 0.325, BRASS],
		[0.32, 0.363, STONE],
		[0.469, 0.516, PLUM],
		[0.48, 0.568, STONE],
		[0.508, 0.584, BRASS],
		[0.524, 0.636, PLUM],
		[0.515, 0.67, BRASS],
		[0.45, 0.674, BRASS],
		[0.391, 0.573, RECESS],
		[0.295, 0.562, STONE],
		[0.0, 0.581, Color("#3B185C")]
	]:
		var next := Vector2(row[0], row[1])
		_band(tool, prev, next, row[2])
		prev = next
	for i in 6:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
		var pin := arm * 0.443 + Vector3.UP * 0.568
		var tilt := (arm * 0.455 + Vector3.UP).normalized()
		_leaf(tool, pin, arm, tilt, Vector3(0.127, 0.297, 0.090), BRASS)
		_leaf(tool, pin + arm * 0.045, arm, tilt, Vector3(0.085, 0.19, 0.068), STONE)
		_leaf(tool, pin + arm * 0.085, arm, tilt, Vector3(0.043, 0.081, 0.052), GARNET)
	for i in 8:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
		var pin := arm * 0.264 + Vector3.UP * 0.589
		var size := Vector3(0.10, 0.129, 0.061 if i % 2 else 0.079)
		_leaf(tool, pin, Vector3.UP, arm.cross(Vector3.UP), size, Color("#6F34AB"))
	tool.index()
	var mesh := tool.commit()
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(SURFACE)
	mat.set_shader_parameter(&"patina", FxTextures.get_tex("fx_fire_noise"))
	mesh.surface_set_material(0, mat)
	return mesh


func _band(tool: SurfaceTool, a: Vector2, b: Vector2, tint: Color) -> void:
	tool.set_color(tint.srgb_to_linear())
	var glow := 0.66 if b.x == 0.0 else 0.15
	tool.set_uv(Vector2(glow, 0.46 if tint == BRASS else 0.0))
	var x := Vector3.RIGHT
	for i in SIDES:
		var y := Vector3.RIGHT.rotated(Vector3.UP, -TAU * (i + 1) / SIDES)
		var lo := x * a.x + Vector3.UP * a.y
		var hi := x * b.x + Vector3.UP * b.y
		var across := y * a.x + Vector3.UP * a.y
		_face(tool, lo, hi, across)
		if b.x > 0.0:
			_face(tool, across, hi, y * b.x + Vector3.UP * b.y)
		x = y


func _leaf(
	tool: SurfaceTool, p: Vector3, arm: Vector3, tilt: Vector3, size: Vector3, tint: Color
) -> void:
	var up := tilt * size.y
	var side := tilt.cross(arm).normalized() * size.x
	var corners := [p + up, p - side, p - up, p + side]
	var ridge := arm * size.z
	tool.set_color(tint.srgb_to_linear())
	tool.set_uv(Vector2(0.85 if tint == GARNET else 0.22, 0.47 if tint == BRASS else 0.0))
	for k in 4:
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[(k + 1) % 4]
		_face(tool, a, b, p + ridge)
		_face(tool, b, a, p - ridge)


func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.set_normal((b - a).cross(c - a).normalized())
	tool.add_vertex(a)
	tool.add_vertex(c)
	tool.add_vertex(b)
