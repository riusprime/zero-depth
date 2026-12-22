extends RefCounted
## Matched curb ornaments for a landing. The six mounts share one opaque
## surface. All relief, including the little claws, lives in the mesh.
const GRAIN := preload("res://assets/textures/kit/stone_hollow_crown.png")
const INK := Color("#201929")
const STONE := Color("#504660")
const OXIDE := Color("#67413D")
const BRASS := Color("#B47D50")
const GLINT := Color("#DFB480")
const RUBY := Color("#A71531")
const MATERIAL := """
shader_type spatial;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = local.xz + local.y * vec2(0.52, -0.46) + vec2(0.33, 0.67);
	vec3 grain = texture(stone, p * 0.47).rgb;
	vec3 fleck = texture(stone, p.yx * 1.94).rgb;
	float wear = clamp(0.52 + dot(grain + 0.62 * fleck - 0.63, vec3(0.9, 2.4, 0.4)), 0.0, 1.0);
	float metal = UV.x;
	float gem = UV.y;
	vec3 bronze = mix(vec3(0.16, 0.35, 0.41), vec3(1.0, 0.98, 0.90), smoothstep(0.03, 0.72, wear));
	vec3 basalt = vec3(0.48 + 0.6 * wear);
	vec3 dye = COLOR.rgb * mix(mix(basalt, bronze, metal), vec3(0.90 + 0.17 * wear), gem);
	float facing = max(0.0, dot(NORMAL, VIEW));
	float edge = pow(1.0 - facing, 3.0);
	vec3 reflection = reflect(-VIEW, NORMAL);
	float gleam = pow(max(dot(reflection, normalize(vec3(0.35, 0.66, 0.69))), 0.0), 26.0);
	ALBEDO = dye;
	METALLIC = 0.57 * metal;
	ROUGHNESS = mix(0.86 - 0.19 * wear, 0.19, gem) - metal * (0.13 + 0.18 * wear);
	// Hot amber core under the cut garnet. The dark lower facets keep
	// the silhouette of the stone distinct from its setting.
	float core = smoothstep(0.62, 0.73, local.y);
	EMISSION = dye * (0.055 + 0.19 * metal + 0.29 * gem)
		+ gem * (vec3(1.7, 0.60, 0.13) * core * (0.35 + facing)
		+ vec3(0.72, 0.20, 0.035) * (gleam + 0.4 * edge));
}
"""

const ROCK := Vector2.ZERO
const ALLOY := Vector2.RIGHT
const JEWEL := Vector2.DOWN
var _tool := SurfaceTool.new()
var _mesh: ArrayMesh


func mount(flight: Node3D, x: float, half_width: float) -> void:
	if not _mesh:
		_mesh = _build()
	for side in [-1, 1]:
		var piece := MeshInstance3D.new()
		piece.name = "ClaspLeft" if side < 0 else "ClaspRight"
		piece.mesh = _mesh
		piece.position = Vector3(x, 0, (half_width - 0.32) * side)
		flight.add_child(piece)
		# Short, fixed pools of light. No shadow maps or animation on the approach.
		var glow := OmniLight3D.new()
		glow.name = "Amber"
		glow.position = Vector3(0, 1.06, -0.38 * side)
		glow.light_color = Color("#FFA462")
		glow.light_energy = 2.08
		glow.light_specular = 0.28
		glow.omni_range = 4.1
		glow.omni_attenuation = 1.55
		glow.shadow_enabled = false
		piece.add_child(glow)


func _build() -> ArrayMesh:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Square-shouldered plinth, aged bronze lip and recessed black seat.
	var base := _octagon(Vector3.UP * 0.094, 0.50, 0.284, 0.29)
	for level in [
		[0.309, 0.566, 0.313, 0.27, INK, ROCK],
		[0.379, 0.553, 0.308, 0.27, STONE, ROCK],
		[0.424, 0.499, 0.254, 0.31, STONE.lightened(0.15), ROCK],
		[0.439, 0.513, 0.282, 0.29, OXIDE, ALLOY],
		[0.480, 0.521, 0.291, 0.28, BRASS, ALLOY],
		[0.504, 0.498, 0.268, 0.28, GLINT, ALLOY],
		[0.506, 0.449, 0.221, 0.31, BRASS, ALLOY],
		[0.475, 0.417, 0.194, 0.33, OXIDE, ALLOY]
	]:
		var top := _octagon(Vector3.UP * level[0], level[1], level[2], level[3])
		_join(base, top, level[4], level[5])
		base = top
	_lid(base, INK, ROCK)
	# A narrow girdle separates the dark pavilion from the cut crown.
	var seat := _octagon(Vector3.UP * 0.476, 0.33, 0.168, 0.84)
	var girdle := _octagon(Vector3.UP * 0.591, 0.39, 0.225, 0.85)
	var rim := _octagon(Vector3.UP * 0.615, 0.387, 0.223, 0.85)
	var crown := _octagon(Vector3.UP * 0.679, 0.265, 0.157, 0.64)
	var table := _octagon(Vector3.UP * 0.73, 0.113, 0.067, 0.84)
	_join(seat, girdle, RUBY.darkened(0.41), JEWEL)
	_join(girdle, rim, RUBY.lightened(0.09), JEWEL)
	_join(rim, crown, RUBY.darkened(0.14), JEWEL)
	_join(crown, table, RUBY, JEWEL)
	_lid(table, Color("#BF293D"), JEWEL)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var foot := Vector3(sx * 0.218, 0.467, sz * 0.172)
			var knuckle := Vector3(sx * 0.198, 0.606, sz * 0.159)
			var tip := Vector3(sx * 0.169, 0.661, sz * 0.115)
			var toe := _octagon(foot, 0.063, 0.054, 0.4)
			var bend := _octagon(knuckle, 0.051, 0.042, 0.4)
			var nail := _octagon(tip, 0.029, 0.024, 0.44)
			_join(toe, bend, BRASS, ALLOY)
			_join(bend, nail, GLINT, ALLOY)
			_lid(nail, BRASS, ALLOY)
		var pin := Vector3(sx * 0.447, 0.472, 0)
		var cuff := _octagon(pin, 0.071, 0.081, 0.78)
		var head := _octagon(pin + Vector3.UP * 0.065, 0.047, 0.055, 0.78)
		_join(cuff, head, GLINT, ALLOY)
		_lid(head, Color("#9C86A2"), ROCK)
	_tool.index()
	var mesh := _tool.commit()
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(MATERIAL)
	mat.set_shader_parameter(&"stone", GRAIN)
	mesh.surface_set_material(0, mat)
	return mesh


func _octagon(p: Vector3, x: float, z: float, cut: float) -> PackedVector3Array:
	var a := x * (1.0 - cut)
	var b := z * (1.0 - cut)
	return PackedVector3Array(
		[
			p + Vector3(-a, 0, -z),
			p + Vector3(-x, 0, -b),
			p + Vector3(-x, 0, b),
			p + Vector3(-a, 0, z),
			p + Vector3(a, 0, z),
			p + Vector3(x, 0, b),
			p + Vector3(x, 0, -b),
			p + Vector3(a, 0, -z)
		]
	)


func _join(a: PackedVector3Array, b: PackedVector3Array, dye: Color, kind: Vector2) -> void:
	for i in 8:
		var j := (i + 1) % 8
		var tone := dye
		if kind == JEWEL:
			tone = dye.darkened([0.11, 0.26, 0.34, 0.15, 0.0, 0.18, 0.28, 0.13][i])
		_face(a[i], a[j], b[i], tone, kind)
		_face(a[j], b[j], b[i], tone.lightened(0.1) if kind == JEWEL else tone, kind)


func _lid(points: PackedVector3Array, dye: Color, kind: Vector2) -> void:
	for i in range(1, 7):
		_face(points[0], points[i], points[i + 1], dye, kind)


func _face(a: Vector3, b: Vector3, c: Vector3, dye: Color, kind: Vector2) -> void:
	_tool.set_normal((b - a).cross(c - a).normalized())
	_tool.set_color(dye.srgb_to_linear())
	_tool.set_uv(kind)
	_tool.add_vertex(a)
	_tool.add_vertex(c)
	_tool.add_vertex(b)
