extends RefCounted
## Low-opacity shafts. Their feet are anchored in the same repeating world
## field as the ground shader. One shared finish, one culled mesh per room.
## Half-widths and half-lengths in metres. Asymmetric bays in a broken roof.
## The braces interrupt the light at oblique angles. Edges have a soft penumbra.
const OPENINGS := [
	Vector4(1.0, 8.0, 0.62, 4.3),
	Vector4(3.0, 7.0, 1.05, 5.2),
	Vector4(3.0, 24.0, 1.58, 6.1),
	Vector4(5.3, 25.0, 0.48, 3.3),
	Vector4(9.0, 18.0, 0.87, 4.3),
	Vector4(12.5, 30.0, 0.69, 3.8),
	Vector4(14.5, 1.0, 1.03, 5.2),
	Vector4(14.5, 15.0, 0.74, 3.0),
	Vector4(16.2, 15.5, 0.40, 4.0),
	Vector4(20.0, 26.0, 1.32, 5.2),
	Vector4(22.2, 27.0, 0.43, 3.5),
	Vector4(22.5, 13.0, 0.57, 4.8),
	Vector4(24.6, 14.0, 1.08, 6.5),
	Vector4(27.5, 5.5, 0.80, 3.4),
	Vector4(29.0, 21.0, 0.68, 5.2),
	Vector4(31.1, 20.0, 1.08, 6.2),
]

const MOON := [Vector4(11.0, 30.5, 2.81, 1.0), Vector4(22.0, 11.5, 2.17, 0.65)]
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled, fog_disabled;
uniform vec3 tint;
uniform float wind = 0.0;
void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = UV.y;
	float center = 1.0-smoothstep(0.10,1.0,abs(x));
	float screen = smoothstep(0.0,0.16,y) * (1.0-smoothstep(0.23,1.0,y));
	float dust = 0.065 * sin(18.5*x + COLOR.r*12.7 + 0.57*wind*TIME);
	float slats = 0.69 + 0.23*smoothstep(-0.88,0.91,cos(14.0*x+COLOR.r*4.9));
	ALBEDO = tint;
	ALPHA = COLOR.a * center * screen * (slats+dust);
}
"""
var _finish: ShaderMaterial
var _moving := false


func queue(
	parent: Node3D, q: ViewBuildQueue, style: StringName, rooms: Array, hidden: PackedInt32Array
) -> void:
	if not ArtLayers.has(ArtLayers.LIGHT) or ViewPrefs.effects_density == "low":
		return
	if style != &"night_rocks" and style != &"ruins":
		return
	var moon := style == &"night_rocks"
	_finish = ShaderMaterial.new()
	_finish.shader = FxTextures.shader(SHADER)
	_finish.set_shader_parameter(
		&"tint", Vector3(0.30, 0.59, 1.0) if moon else Vector3(1, 0.58, 0.23)
	)
	sync(ViewPrefs.reduced_motion)
	for index in rooms.size():
		if index not in hidden:
			q.add_next("roof_light", _attach.bind(parent, rooms[index], moon))


func sync(calm: bool) -> void:
	if _finish == null or _moving == (not calm):
		return
	_moving = not calm
	_finish.set_shader_parameter(&"wind", 1.0 if _moving else 0.0)


func _attach(parent: Node3D, room: Rect2, moon: bool) -> void:
	var arrays := surface(room, moon)
	if arrays.is_empty():
		return
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "Skylight"
	node.mesh = mesh
	node.material_override = _finish
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


## Invert the floor shader's 32 m repeat and horizontal shear. Exclude the
## perimeter and skip small openings. Angled strips soften before their ends.
static func surface(room: Rect2, moon: bool) -> Array:
	var safe := room.grow(-1.78)
	if not safe.has_area():
		return []
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for slot: Vector4 in MOON if moon else OPENINGS:
		if slot.z < 0.72:
			continue
		var z := ceilf((-safe.end.y - slot.y) / 32.0) * 32.0 + slot.y
		while z <= -safe.position.y:
			var start := slot.x + 0.08 * z
			var x := ceilf((safe.position.x - start) / 32.0) * 32.0 + start
			while x < safe.end.x:
				var p := Vector3(x, 0.05, z)
				var high := p + (Vector3(1.0, 7.3, -4.75) if moon else Vector3(-1.65, 6.1, -4.09))
				var r := Vector3(0.706, 0, -0.706) * slot.z * (1.05 if moon else 1.17)
				var a := p - r
				var b := p + r
				var c := high + r * 0.68
				var d := high - r * 0.68
				v.append_array([a, b, c, a, c, d])
				uv.append_array(
					[
						Vector2.ZERO,
						Vector2.RIGHT,
						Vector2.ONE,
						Vector2.ZERO,
						Vector2.ONE,
						Vector2.DOWN
					]
				)
				var k := slot.w * 0.029 if moon else 0.052
				for corner in 6:
					colors.append(Color(slot.x / 32.0, 0, 0, k))
				x += 32.0
			z += 32.0
	if v.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colors
	return arrays
