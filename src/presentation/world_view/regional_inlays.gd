extends Node3D
## Flat finishing details for the three districts. Each room owns one cullable
## batch. Keep raised fixtures, gameplay decals and puzzle spaces unobscured.
const LEAVES := [Color("#ac672a"), Color("#c47e32"), Color("#835229"), Color("#b99849")]
const GLAZE := [Color("#216260"), Color("#af5332"), Color("#dcaa61")]
const BRONZE := Color("#916337")
const GOLD := Color("#dca465")
const FINISH := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D finish : source_color, filter_linear_mipmap, repeat_disable;
uniform int region;
varying vec2 world_point;
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment() {
	vec2 sample_at = world_point * (region == 2 ? 0.21 : 0.13);
	vec2 offset = region == 2 ? vec2(0.,0.5) : vec2(0.,0.);
	vec3 grain = textureGrad(finish, offset+0.006+fract(sample_at)*0.488,
		dFdx(sample_at)*0.488,dFdy(sample_at)*0.488).rgb;
	vec3 scale = vec3(0.65) + vec3(1.82,2.38,4.3)*grain;
	ALBEDO = COLOR.rgb * clamp(scale, vec3(0.56), vec3(1.62));
	METALLIC = region == 2 ? 0.22 : 0.;
	ROUGHNESS = region == 1 ? 0.97 : 0.65;
}
"""

var _rng := RandomNumberGenerator.new()
var _mat := ShaderMaterial.new()
var _v := PackedVector3Array()
var _c := PackedColorArray()


func queue_rooms(
	q: ViewBuildQueue, reader: WorldReader, biome: StringName, rooms: Array, doors: Array
) -> void:
	name = "RoomInlays"
	_mat.shader = FxTextures.shader(FINISH)
	_mat.set_shader_parameter(&"region", BiomeBackdrop.VISTAS.find(biome) + 1)
	var surface := "bazaar_courses" if biome == &"hanging_market" else "region_craft"
	_mat.set_shader_parameter(&"finish", load("res://assets/textures/kit/%s.png" % surface))
	_rng.seed = reader.seed_value() ^ 72469
	var hidden := reader.hidden_rooms()
	var named := reader.floor_purpose_rects()
	var layouts: Array = []
	q.add_next_worker("inlay_geometry", _prepare.bind(biome, layouts, doors))
	for k in rooms.size():
		var main := (
			reader.floor_room_layout(k) in [&"wispwood_glade", &"belfry_nave", &"market_court"]
		)
		if k != reader.boss_room() and k not in hidden and (main or rooms[k] not in named):
			var item := {"bounds": rooms[k]}
			layouts.append(item)
			q.add_next("inlays", _attach.bind(item))


func _room(biome: StringName, room: Rect2, doors: Array) -> void:
	_attach({"surface": _pack(biome, room, doors)})


## Sample each room in order from the floor's private cosmetic stream.
## The render jobs only create a cullable mesh from the completed arrays.
func _prepare(biome: StringName, layouts: Array, doors: Array) -> void:
	for item: Dictionary in layouts:
		item.surface = _pack(biome, item.bounds, doors)


func _pack(biome: StringName, room: Rect2, doors: Array) -> Array:
	_v = PackedVector3Array()
	_c = PackedColorArray()
	var center := room.get_center()
	if biome == &"belfry":
		_clock(center, room.size)
	else:
		for n in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var normal: Vector2 = n
			var axis := normal.orthogonal()
			var length := absf(axis.dot(room.size))
			var origin := center - normal * absf(normal.dot(room.size)) * 0.5
			if biome == &"wispwood":
				_litter(origin, axis, normal, length)
			else:
				_border(origin, axis, normal, length, doors)
	if _v.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_COLOR] = _c
	var normals := PackedVector3Array()
	normals.resize(_v.size())
	normals.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = normals
	return arr


func _attach(item: Dictionary) -> void:
	var arr: Array = item.surface
	item.erase("surface")
	if arr.is_empty():
		return
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color, h := 0.009) -> void:
	var pigment := color.srgb_to_linear()
	pigment.a = 1.0
	var points := [a, b, c, a, c, d] if (b - a).cross(c - a) < 0 else [a, c, b, a, d, c]
	for p: Vector2 in points:
		_v.append(SimPlane.to_3d(p, h))
		_c.append(pigment)


func _tile(at: Vector2, u: Vector2, v: Vector2, color: Color, h := 0.009) -> void:
	_quad(at - u - v, at + u - v, at + u + v, at - u + v, color, h)


func _litter(origin: Vector2, axis: Vector2, normal: Vector2, length: float) -> void:
	var run := maxf(0.0, length * 0.5 - 0.96)
	for k in maxi(2, int(length * 0.42)):
		var p := origin + axis * _rng.randf_range(-run, run)
		for j in 17:
			var drift := _rng.randf()
			var t := (
				p + axis * _rng.randf_range(-0.74, 0.74) + normal * (0.17 + 1.67 * drift * drift)
			)
			var u := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.061, 0.158)
			var v := u.orthogonal() * 0.52
			_quad(t - u, t - v, t + u, t + v, LEAVES[_rng.randi_range(0, 3)], 0.009 + j * 0.0007)


func _border(origin: Vector2, axis: Vector2, normal: Vector2, length: float, doors: Array) -> void:
	var count := floori((length - 1.6) / 0.42)
	for k in count:
		var p := origin + axis * (k - (count - 1) * 0.5) * 0.42 + normal * 0.68
		if _door_at(p, doors):
			continue
		var deep := 0.82 if _rng.randf() < 0.6 else 1.0
		_tile(p, axis * 0.204, normal * 0.205, GLAZE[0] * deep)
		_quad(
			p - axis * 0.18,
			p - normal * 0.18,
			p + axis * 0.18,
			p + normal * 0.18,
			GLAZE[2] * deep,
			0.014
		)
		_quad(
			p - axis * 0.096,
			p - normal * 0.096,
			p + axis * 0.096,
			p + normal * 0.096,
			GLAZE[1] * deep,
			0.019
		)
		if k % 3 == 0:
			_tile(p + normal * 0.257, axis * 0.206, normal * 0.027, GLAZE[1])


func _door_at(at: Vector2, doors: Array) -> bool:
	for door: Rect2 in doors:
		if door.grow(1.0).has_point(at):
			return true
	return false


func _clock(center: Vector2, size: Vector2) -> void:
	# Two inset arcs bracket an open aisle. Segment gaps and tarnish
	# distinguish the clock inlay from an enemy's continuous warning ring.
	var radius := minf(10.2, minf(size.x, size.y) * 0.416)
	var turn := _rng.randf_range(-0.25, 0.25)
	for k in 120:
		var a := turn + TAU * k / 120.0
		var b := a + TAU / 120.0 - 0.002
		var u := Vector2.from_angle(a)
		var v := Vector2.from_angle(b)
		var outer := radius + 0.17
		if k % 60 > 12 and k % 60 < 48:
			var patina := _rng.randf_range(0.72, 1.03)
			_quad(
				center + u * radius,
				center + v * radius,
				center + v * outer,
				center + u * outer,
				BRONZE * patina
			)
			if k % 5 == 0:
				_tile(center + u * (radius + 0.07), u * 0.26, u.orthogonal() * 0.039, GOLD, 0.015)
		elif k % 30 == 0:
			var p := center + u * (radius - 0.42)
			var t := u.orthogonal()
			_tile(p, u * 0.66, t * 0.66, Color("#372732"))
			_tile(p, u * 0.61, t * 0.61, Color("#947053"), 0.014)
			_tile(p, u * 0.57, t * 0.57, Color("#675141"), 0.017)
			_tile(p, u * 0.53, t * 0.53, Color("#806651"), 0.020)
			for i in [-1, 1]:
				for j in [-1, 1]:
					_tile(p + (u * i + t * j) * 0.49, u * 0.036, t * 0.036, GOLD, 0.026)
