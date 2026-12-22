extends Node3D
## A light well shared by each bank of high windows in the nave. The footprint
## uses the ground shader's lattice, so dust and light stay pinned in world
## space when the camera moves. One static mesh per visible room.
const GLASS := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
uniform float wind = 1.0;
void fragment() {
	vec2 p = UV - 0.5;
	float bar = smoothstep(0.06,0.27,abs(fract(UV.x*4.)-0.5));
	float across = smoothstep(0.0,0.18,0.5-abs(p.x));
	float vertical = smoothstep(0.0,0.47,0.5-abs(p.y));
	float dust = 0.009 * sin(49.*p.x + 0.4*wind*TIME) + 0.005*cos(83.*p.x);
	ALBEDO = vec3(1.,0.531,0.184);
	ALPHA = (0.080-0.051*bar+dust) * across * vertical;
}
"""
var _mat := ShaderMaterial.new()


func queue_rooms(q: ViewBuildQueue, reader: WorldReader, rooms: Array) -> void:
	name = "WindowLight"
	_mat.shader = FxTextures.shader(GLASS)
	_mat.set_shader_parameter("wind", 0.0 if ViewPrefs.reduced_motion else 1.0)
	var hidden := reader.hidden_rooms()
	for k in rooms.size():
		if k != reader.boss_room() and k not in hidden:
			q.add_next("shafts", _room.bind(rooms[k]))


func _room(room: Rect2) -> void:
	var vertices := PackedVector3Array()
	var tex := PackedVector2Array()
	var base := room.get_center()
	var x := base.x - base.y * 0.32
	var z := -base.y - base.x * 0.45
	var span := room.size.length() * 0.57
	for bay in range(ceili((x - span) / 15.0), floori((x + span) / 15.0) + 1):
		var u := bay * 15.0
		# Same phase as window_light in stage_ground.gdshader.
		var phase := sin(float(bay) * 1.218 + 13.41) * 5.0
		for row in range(ceili((z - span + phase) / 26.), floori((z + span + phase) / 26.) + 1):
			var v := row * 26.0 - phase + 1.7
			var point := Vector2(u - 0.32 * v, -v - 0.45 * u) / 1.144
			if not room.grow(-2.32).has_point(point):
				continue
			var foot := SimPlane.to_3d(point, 0.08)
			var top := foot + Vector3(1.05, 7.15, -7.2)
			var edge := Vector3(2.27, 0.0, -0.47)
			var a := foot - edge
			var b := foot + edge
			var c := top + edge * 0.83
			var d := top - edge * 0.83
			vertices.append_array([a, b, c, a, c, d])
			tex.append_array(
				[Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]
			)
	if vertices.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vertices
	arr[Mesh.ARRAY_TEX_UV] = tex
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
