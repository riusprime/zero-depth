extends RefCounted
## A single transparent batch beneath the existing chunked decorations.
## R = sole, G = lower half, B = upper silhouette, A = diffuse occlusion.
## All four channels come from the kit mesh, offline. The shadow's horizontal
## offset uses the projected sun vector in the oriented model's own frame.
const KIT := [
	&"rubble_small",
	&"debris_low",
	&"boulder_small",
	&"bone_pile",
	&"grass_tuft",
	&"dry_shrub",
	&"mushroom_cluster",
	&"snow_drift",
	&"ice_shard",
	&"star_crystal",
	&"meteorite",
	&"fire_barrel",
	&"brazier_pole"
]
const MAP := "res://assets/textures/kit/scatter_contact.res"
const CORNERS := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
const SHADE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D profile : filter_linear_mipmap, repeat_disable;
uniform vec3 ink : source_color = vec3(.047, .041, .073);
uniform float projected = 1.0;
vec4 layer(vec2 at, vec2 cell) {
	// Leave a gutter at every edge so other cells never show on long shadows.
	return texture(profile, cell + clamp(at / 1.6, vec2(-.468), vec2(.468)) * .25);
}
void fragment() {
	vec2 offset = (COLOR.rg - .5) * 1.6;
	vec4 floor_mark = layer(UV, UV2);
	float foot = .54 * floor_mark.r + .34 * floor_mark.a;
	float low = layer(UV - offset * .25, UV2).g;
	float high = layer(UV - offset * .67, UV2).b;
	float sun = max(low, high * .94) * .52 * COLOR.a * projected;
	ALBEDO = ink;
	ALPHA = COLOR.b * (foot + (1.0-foot) * sun);
}
"""
var positions := PackedVector3Array()
var coords := PackedVector2Array()
var cells := PackedVector2Array()
var settings := PackedColorArray()
var indices := PackedInt32Array()
var ray := Vector3.ZERO
var gain := .95


func _init(mood: BiomeMood) -> void:
	var direction := -(
		Basis.from_euler(Vector3(deg_to_rad(mood.sun_pitch_deg), deg_to_rad(mood.sun_yaw_deg), 0)).z
	)
	ray = direction / maxf(.38, -direction.y)
	gain = clampf(.54 + .70 * mood.contact_strength, .66, 1.0)


func add(id: StringName, xf: Transform3D, casts: bool) -> void:
	var index := KIT.find(id)
	if index < 0 or absf(xf.basis.determinant()) < .000001:
		return
	var plane := Vector2(index % 4 + .5, floori(index / 4.0) + .5) * .25
	var sun := xf.basis.inverse() * ray * xf.basis.y.length()
	var shift := Vector2(sun.x, sun.z).limit_length(.77)
	var weight := gain
	if id in [&"grass_tuft", &"dry_shrub"]:
		weight *= .69
	elif id == &"snow_drift":
		weight *= .54
	var data := Color(.5 + shift.x / 1.6, .5 + shift.y / 1.6, weight, 0.0 if casts else 1.0)
	var first := positions.size()
	for corner: Vector2 in CORNERS:
		var at := corner * .76
		if not casts:
			at += (shift + corner * shift.abs()) * .39
		var point := xf * Vector3(at.x, 0, at.y)
		point.y = .009
		positions.append(point)
		coords.append(at)
		cells.append(plane)
		settings.append(data)
	for j: int in [0, 1, 2, 0, 2, 3]:
		indices.append(first + j)


func mount(host: Node3D) -> void:
	if positions.is_empty() or not ResourceLoader.exists(MAP):
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_TEX_UV2] = cells
	arrays[Mesh.ARRAY_COLOR] = settings
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(SHADE)
	mat.render_priority = -2
	mat.set_shader_parameter(&"profile", load(MAP))
	mat.set_shader_parameter(&"projected", 0.0 if GraphicsSettings.shadows == "off" else 1.0)
	var node := MeshInstance3D.new()
	node.name = "ScatterContact"
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(node)
