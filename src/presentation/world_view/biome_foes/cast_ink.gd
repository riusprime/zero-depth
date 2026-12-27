extends RefCounted
## Every live enemy cast shares one draw. Instance axes describe the stroke
## in world space so the sim's clipped lanes and angles stay authoritative.
const CAPACITY := 1024
const ArrivalWarnings := preload("../arrival_warnings.gd")
const THREAD := 0.0
const LEAF := 1.0
const LINK := 2.0
const GLOW := 3.0
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying float shape;
uniform vec2 altar;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
varying vec2 offset;
varying vec2 radii;
void vertex() {
	shape = INSTANCE_CUSTOM.r;
	// Overlap consecutive ribbon segments at their ends. The hue and
	// profile stay continuous as the ground curves beneath the strand.
	if (shape < 0.5) VERTEX.x *= 1.075;
	radii = INSTANCE_CUSTOM.gb;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	offset = vec2(world.x, -world.z) - altar;
}
void fragment() {
	if (radii.y != 0.0) {
		float d2 = dot(offset, offset);
		if (d2 < radii.x || (radii.y > 0.0 && d2 >= radii.y)) discard;
	}
	vec2 xy = UV * 2.0 - 1.0;
	vec2 p = abs(xy);
	float grain = texture(grain_tex,(offset+altar)*0.63).r;
	float d = p.y;
	float glint = 1.0-smoothstep(0.06,0.28,abs(xy.y+0.29));
	if (shape > 2.5) {
		d = length(p);
		glint = 0.0;
	} else if (shape > 1.5) {
		// Split the chain link's bright shoulder from its dark underside.
		float radius = length(p);
		d = abs(radius-0.72)*3.58;
		glint = smoothstep(0.21,0.75,xy.x-xy.y) * (1.0-smoothstep(0.025,0.14,abs(radius-0.78)));
	} else if (shape > 0.5) {
		// The same little plane now has a taper and a curved leaf vein.
		float rib = xy.y + (1.0-p.x)*0.18*xy.x;
		d = p.x*p.x*0.94 + abs(rib);
		glint = 1.0-smoothstep(0.03,0.19,abs(rib));
	}
	float core = 1.0 - smoothstep(0.06, 0.65, d);
	float edge = 1.0 - smoothstep(0.64, 1.0, d);
	vec3 dye = pow(COLOR.rgb, vec3(2.4));
	vec3 hot = mix(dye, vec3(1.0, 0.91, 0.65), core * core * 0.18);
	vec3 enamel = mix(hot,vec3(1.0,0.76,0.42),glint*0.25);
	ALBEDO = enamel * (0.08 + 0.31*edge + 1.84*core*core + 0.94*glint) * (0.67+0.62*grain);
	float alpha = shape > 2.5 ? pow(max(1.0 - d, 0.0), 2.0) : (1.0 - smoothstep(0.46, 1.0, d));
	ALPHA = COLOR.a * alpha;
}
"""

var count := 0
var batch: MultiMesh
var batch_view: MultiMeshInstance3D
var surface: ArrivalWarnings


func set_surface(ground: ArrivalWarnings) -> void:
	surface = ground
	if batch != null:
		(batch.mesh.material as ShaderMaterial).set_shader_parameter("altar", ground.center)


func prepare(host: Node3D = null) -> void:
	if batch != null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER
	mat.set_shader_parameter("grain_tex", ProjectileMeshes.noise())
	if surface != null:
		mat.set_shader_parameter("altar", surface.center)
	mat.render_priority = 2
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	batch = MultiMesh.new()
	batch.mesh = quad
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.instance_count = CAPACITY
	batch.visible_instance_count = 0
	batch_view = MultiMeshInstance3D.new()
	batch_view.name = "RegionalCasts"
	batch_view.multimesh = batch
	batch_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if host != null:
		host.add_child(batch_view)


func mark(
	a: Vector2, b: Vector2, width: float, y: float, c: Color, shape := THREAD, rise := 0.0
) -> void:
	if count >= CAPACITY or c.a <= 0.0 or width <= 0.0:
		return
	var dir := b - a
	var across := dir.orthogonal().normalized() * width
	var basis := Basis(Vector3(dir.x, rise, -dir.y), Vector3(across.x, 0.0, -across.y), Vector3.UP)
	var at := SimPlane.to_3d((a + b) * 0.5, y + rise * 0.5)
	if surface == null or not surface.reaches((a + b) * .5, (dir.length() + width) * .5):
		_stroke(basis, at, c, shape)
		return
	# Split only strokes reaching a tread boundary. They keep the same UVs,
	# tilt and width, with the radial clips carried in the existing batch.
	var center := surface.center
	var point := Geometry2D.get_closest_point_to_segment(center, a, b) if a != b else a
	var near := point.distance_to(center) - width * .5
	var far := maxf(a.distance_to(center), b.distance_to(center)) + width * .5
	var inner := 0.0
	for step in surface.steps:
		if near < step.x:
			_stroke(basis, at + Vector3.UP * step.y, c, shape, inner, step.x * step.x)
			if far <= step.x:
				return
		inner = step.x * step.x
	_stroke(basis, at, c, shape, inner, -1.0)


func _stroke(basis: Basis, at: Vector3, c: Color, shape: float, inner := 0.0, outer := 0.0) -> void:
	if count >= CAPACITY:
		return
	batch.set_instance_transform(count, Transform3D(basis, at))
	batch.set_instance_color(count, c)
	batch.set_instance_custom_data(count, Color(shape, inner, outer, 1.0))
	count += 1


func halo(at: Vector2, radius: float, y: float, c: Color, shape := LINK) -> void:
	var d := Vector2(radius, 0)
	mark(at - d, at + d, radius * 2.0, y, c, shape)
