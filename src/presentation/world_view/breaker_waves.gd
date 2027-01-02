extends Node3D
## Split basalt crests. The low amber wash shows the eight paths from the first
## windup frame. The two rising stone rings travel over those same paths, with
## the spaces between them left entirely clear.

const MARK := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float start;
uniform float end_m;
uniform float arc;
uniform float sectors;
uniform float tail;
varying vec2 p;
void vertex() {
	p = VERTEX.xz * end_m;
	VERTEX.xz = p;
}
void fragment() {
	float r = length(p);
	float pitch = TAU / sectors;
	float d = abs(mod(atan(p.y, p.x) + 0.5 * pitch, pitch) - 0.5 * pitch);
	float dist = (arc - d) * r;
	float rim = 1.0 - smoothstep(0.018, 0.06, abs(dist - 0.05));
	float a = smoothstep(0.0, 0.06, dist) * smoothstep(start - 0.04, start + 0.08, r);
	a *= 1.0 - smoothstep(end_m - 0.18, end_m, r);
	float chevron = abs(fract((r + d * r * 0.54) / 2.6) - 0.5);
	float arrow = (1.0 - smoothstep(0.015, 0.04, chevron)) * (1.0 - smoothstep(0.24, 0.54, d*r));
	float border = max(rim, arrow);
	a *= smoothstep(tail - 0.4, tail + 0.1, r);
	ALBEDO = mix(vec3(0.8, 0.13, 0.025), vec3(1.0, 0.54, 0.13), border);
	ALPHA = a * (0.15 + 0.54 * border);
}
"""

const CREST := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float radius;
uniform float half_width;
uniform float arc;
uniform float sectors;
void vertex() {
	float angle = VERTEX.z * TAU / sectors + VERTEX.x * arc;
	VERTEX.xz = vec2(cos(angle), -sin(angle)) * (radius + UV.x * half_width);
}
void fragment() {
	ALBEDO = COLOR.rgb * (1.0 + COLOR.a * 2.0);
}
"""

const STEPS := 14
const BOUNDS := AABB(Vector3(-17, -1, -17), Vector3(34, 3, 34))
var _warning := ShaderMaterial.new()
var _ridges: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []


func _init() -> void:
	name = "BreakerWaves"
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var floor_mark := PlaneMesh.new()
	floor_mark.size = Vector2(2, 2)
	_warning.shader = FxTextures.shader(MARK)
	_add(floor_mark, _warning)
	var crest := _build()
	for j in 2:
		var m := ShaderMaterial.new()
		m.shader = FxTextures.shader(CREST)
		_mats.append(m)
		_ridges.append(_add(crest, m))
	set_meta(ShaderWarmup.WARM_META, true)


func _add(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	mat.set_shader_parameter("sectors", 8.0)
	piece.mesh = mesh
	piece.material_override = mat
	piece.custom_aabb = BOUNDS
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece


## Vertex x is local arc progress and z is the branch index. The shader expands
## the same faceted mesh to the exact sim radius without stretching its depth.
static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := Color(1.0, .66, .18, .8)
	var dark := Color(.075, .036, .015, 0)
	var rock := Color(.28, .14, .06, 0)
	for branch in 8:
		for k in STEPS:
			var a := 2.0 * k / STEPS - 1.0
			var b := 2.0 * (k + 1) / STEPS - 1.0
			var h := .21 + .036 * float((branch * 3 + k * 7) % 8)
			var tip := .01 + .027 * float((branch + k * 5) % 7)
			var profile := [
				Vector2(-1, .02),
				Vector2(-.78, .08),
				Vector2(-.23, h),
				Vector2(tip, h + .046),
				Vector2(.64, .095),
				Vector2(1, .015)
			]
			var colours := [dark, rock, edge, dark, edge]
			for band in colours.size():
				st.set_color(colours[band])
				for v in [0, 1, 2, 1, 3, 2]:
					var p: Vector2 = profile[band + (int(v) >> 1)]
					st.set_uv(Vector2(p.x, 0))
					st.add_vertex(Vector3(a if v % 2 == 0 else b, p.y, branch))
	return st.commit()


func sync(d: Dictionary) -> void:
	visible = true
	position = SimPlane.to_3d(d["origin"], .055)
	rotation.y = SimPlane.yaw_of(d["angle"])
	var arc := SimPlane.yaw_of(d["half_angle"])
	var radii: Vector2 = d["radii"]
	_warning.set_shader_parameter("arc", arc)
	_warning.set_shader_parameter("start", d["inner"])
	_warning.set_shader_parameter("end_m", d["outer"])
	_warning.set_shader_parameter("tail", radii.y)
	_warning.set_shader_parameter("sectors", float(d["sectors"]))
	for j in 2:
		_ridges[j].visible = radii[j] > 0.0
		if _ridges[j].visible:
			_mats[j].set_shader_parameter("arc", arc)
			_mats[j].set_shader_parameter("radius", radii[j])
			_mats[j].set_shader_parameter("half_width", d["half_width"])
			_mats[j].set_shader_parameter("sectors", float(d["sectors"]))
