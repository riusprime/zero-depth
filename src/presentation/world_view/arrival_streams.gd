extends MultiMeshInstance3D
## One bent strip per socket, a finer thread alongside it and the wakes of the
## orbiting gems in one draw. The same geometry runs outwards as the hero arrives.
## The view's progress drives the shader, so pausing, a short frame or skipping
## to the end cannot leave a trail alive.

const FLOW := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color;
uniform float charge;
uniform float release;

varying float strength;
varying float pulse;

void vertex() {
	// Each strip is oriented along its socket's radius. x runs from the
	// socket to the apex, y across the width of the moving ribbon.
	float t = UV.x;
	float side = UV.y * 2.0 - 1.0;
	float seed = INSTANCE_CUSTOM.y;
	float fine = INSTANCE_CUSTOM.z;
	float width = mix(0.13, 0.045, fine);
	float r, a, h;
	if (fine > 1.5) {
		float speed = charge * charge * (1.0 - smoothstep(0.0, 0.9, release));
		a = -(1.0 - t) * (0.13 + 0.39 * speed);
		r = INSTANCE_CUSTOM.x + 0.12 * (1.0 - t) * speed;
		h = INSTANCE_CUSTOM.w + 0.08 * side + 0.09 * sin(seed * 10.0) * (1.0 - t);
		width = 0.07 * t;
		pulse = pow(t, 6.0);
		strength = speed * t * t * 0.75;
		fine = 0.0;
	} else if (release < 0.0) {
		float power = smoothstep(0.1, 0.93, charge);
		float lead = smoothstep(0.0, 0.78, charge - seed * 0.09);
		float bow = sin(t * PI);
		a = t * (1.3 + power * 3.8) + bow * (0.25 * sin(seed * 26.0 + t * 5.0) - fine * 0.32);
		r = INSTANCE_CUSTOM.x * (1.0 - t) + bow * (0.52 - power * 0.38 + fine * 0.07);
		h = mix(INSTANCE_CUSTOM.w, 1.56, t) + bow * (0.22 + 0.26 * seed + 0.15 * fine);
		pulse = pow(0.5 + 0.5 * cos(t * 12.0 - charge * 26.0 + seed * 8.0), 6.0);
		strength = smoothstep(0.0, 0.18, charge) * (1.0 - smoothstep(lead - 0.15, lead + 0.03, t));
		strength *= (0.45 + power * 0.5) * (1.0 - smoothstep(0.87, 1.0, t));
		width *= 0.45 + 0.7 * power + 0.4 * pulse;
	} else {
		// Expelled sparks follow ballistic arcs. Each tip has a shorter,
		// dimmer tail and falls below the rim at the end of its flight.
		float f = clamp(release * (1.0 + seed * 0.36) - (1.0 - t) * 0.28, 0.0, 1.0);
		a = f * (0.4 + seed * 0.45) - fine * 0.25;
		r = 0.32 + f * (2.0 + seed * 1.6 + fine * 0.6);
		h = 0.12 + (3.3 + seed * 2.6 - fine) * f * (1.0 - f) - 0.4 * f * f;
		pulse = smoothstep(0.72, 0.96, t);
		strength = smoothstep(0.0, 0.04, f) * (1.0 - smoothstep(0.57, 0.94, f)) * t;
		width *= (0.26 + t) * (1.0 - smoothstep(0.95, 1.0, t));
	}
	// The strip twists as it climbs so its edges catch the light even
	// where it crosses the camera axis.
	float tilt = a * 0.8 + seed * 2.0;
	float lip = side * width;
	r += lip * cos(tilt);
	h += lip * sin(tilt);
	VERTEX = vec3(cos(a) * r, h + lip * 0.38, sin(a) * r);
	strength *= 1.0 - 0.44 * fine;
}

void fragment() {
	float v = abs(UV.y * 2.0 - 1.0);
	float haze = (1.0 - v) * (1.0 - v);
	float edge = 1.0 - smoothstep(0.02, 0.26, v);
	vec3 color = mix(tint.rgb, vec3(0.92, 0.99, 1.0), pulse * edge);
	ALBEDO = color * strength * (0.5 * haze + 1.6 * edge) * (0.78 + 1.2 * pulse);
}
"""

var _flow := ShaderMaterial.new()
var _count: int


func _init(color: Color, sockets: Array[MeshInstance3D] = [], top := 0.0, wakes := 0) -> void:
	name = "ArrivalStreams"
	# Pose runs once per displayed frame, including frames outside the physics step.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false
	position.y = top
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flow.shader = FxTextures.shader(FLOW)
	_flow.set_shader_parameter("tint", color)
	var strip := PlaneMesh.new()
	strip.size = Vector2.ONE
	strip.subdivide_width = 31
	strip.material = _flow
	_count = 6 if sockets.is_empty() else sockets.size()
	multimesh = MultiMesh.new()
	multimesh.mesh = strip
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.instance_count = 2 * _count + wakes
	# Include the vertex shader's full sweep, even when the centre is off screen.
	multimesh.custom_aabb = AABB(Vector3(-4.5, -0.5, -4.5), Vector3(9, 3, 9))
	for i in 2 * _count:
		var j := i % _count
		var p := sockets[j].position if not sockets.is_empty() else Vector3.ZERO
		var a := atan2(p.z, p.x) if not sockets.is_empty() else TAU * j / _count
		var radius := Vector2(p.x, p.z).length()
		var data := Color(radius, fposmod(j * 0.618, 1.0), 1.0 if i >= _count else 0.0, p.y - top)
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO))
		multimesh.set_instance_custom_data(i, data)


func pose(charge: float, release: float) -> void:
	var density := ViewPrefs.effects_density
	visible = (charge > 0.0 or release >= 0.0) and release < 1.0 and density != "low"
	if not visible:
		return
	var count := multimesh.instance_count if density == "high" else _count
	if multimesh.visible_instance_count != count:
		multimesh.visible_instance_count = count
	_flow.set_shader_parameter("charge", charge)
	_flow.set_shader_parameter("release", release)


func wake(i: int, angle: float, radius: float, height: float) -> void:
	if not visible or ViewPrefs.effects_density != "high":
		return
	var index := 2 * _count + i
	var data := Color(radius, fposmod(i * 0.618, 1.0), 2.0, height - position.y)
	multimesh.set_instance_transform(index, Transform3D(Basis(Vector3.UP, -angle), Vector3.ZERO))
	multimesh.set_instance_custom_data(index, data)
