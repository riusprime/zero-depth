extends RefCounted
## The Seeker's ordinary bolt and Rapid Fire tracer share three batched passes. Shape the
## pulse with the shot's existing transform, so interpolation, Big Shot and density still
## use the same inputs on the native and GDScript paths.

const CORE := """
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec4 hot : source_color;
uniform vec4 tint : source_color;
uniform bool rapid;
uniform float power;
uniform float motion = 1.0;
varying float axial;

void vertex() {
	axial = VERTEX.x;
	float behind = max(-axial, 0.0);
	float width = rapid ? 0.69 - 0.34 * abs(axial) : 0.90 - 0.47 * behind;
	VERTEX.yz *= width;
	VERTEX.x *= rapid ? 1.33 : 0.96 + 0.27 * behind;
}

void fragment() {
	float facing = max(dot(NORMAL, VIEW), 0.0);
	float phase = TIME * motion * 10.0;
	float focus = pow(facing, rapid ? 2.4 : 3.8) * smoothstep(-0.88, 0.12, axial);
	float glint = 1.0 - smoothstep(0.0, 0.17, facing);
	float ripple = sin(axial * 11.0 + phase + 7.0 * facing);
	vec3 edge = tint.rgb * (0.18 + 0.35 * glint + 0.06 * ripple);
	vec3 heart = mix(hot.rgb, vec3(1.0), 0.28) * (1.34 + 0.06 * sin(phase));
	ALBEDO = mix(edge, heart, smoothstep(0.0, 0.89, focus)) * power;
}
"""

## A soft mantle and a slim curved glint. Use view-space axes so the outline stays
## equally readable when the camera pitches and the shot turns up-screen.
const MANTLE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color;
uniform bool rapid;
uniform float motion = 1.0;
varying vec2 point;

void vertex() {
	vec4 centre = MODELVIEW_MATRIX[3];
	vec2 axis = MODELVIEW_MATRIX[0].xy;
	vec2 dir = axis / max(length(axis), 0.00001);
	vec2 side = vec2(-dir.y, dir.x);
	float radius = length(MODELVIEW_MATRIX[1].xyz);
	float pulse = 1.0 + 0.035 * motion * sin(TIME * 10.0 + float(INSTANCE_ID) * 2.4);
	point = VERTEX.xy * 2.0;
	centre.xy += radius * pulse * (dir * point.x * (rapid ? 1.85 : 1.56)
		+ side * point.y * (rapid ? 1.06 : 1.49));
	POSITION = PROJECTION_MATRIX * centre;
}

void fragment() {
	vec2 p = point;
	float d = length(p);
	float halo = 1.0 - smoothstep(0.0, 1.0, d);
	// The break in the arc points towards the tail.
	p.x += rapid ? 0.13 : 0.23;
	float ring = length(vec2(p.x * (rapid ? 0.72 : 0.68), p.y));
	float arc = (1.0 - smoothstep(0.012, 0.062, abs(ring - 0.49)))
		* smoothstep(-0.57, 0.35, p.x) * smoothstep(0.025, 0.22, abs(p.y));
	ALBEDO = tint.rgb;
	ALPHA = 0.85 * halo * halo + 0.60 * arc;
}
"""

const TAIL := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color;
uniform bool rapid;
uniform float motion = 1.0;
varying vec2 point;

void vertex() {
	vec4 centre = MODELVIEW_MATRIX[3];
	vec2 axis = MODELVIEW_MATRIX[0].xy;
	vec2 dir = axis / max(length(axis), 0.00001);
	vec2 side = vec2(-dir.y, dir.x) * length(MODELVIEW_MATRIX[1].xyz);
	point = vec2(VERTEX.x + 0.5, 2.0 * VERTEX.y);
	centre.xy += axis * VERTEX.x + side * VERTEX.y * 1.65;
	POSITION = PROJECTION_MATRIX * centre;
}

void fragment() {
	float x = point.x;
	float sway = sin(x * 5.0 - TIME * 11.0) * motion * (1.0 - x);
	float y = abs(point.y + 0.08 * sway);
	float mist = 1.0 - smoothstep(0.0, 0.27 + 0.68 * x, y);
	float track = rapid ? 0.42 - 0.19 * x * x : 0.28 + 0.38 * x;
	float streak = 1.0 - smoothstep(0.0, 0.15, abs(y - track));
	float taper = smoothstep(0.0, 0.78, x) * (1.0 - smoothstep(0.83, 1.0, x));
	ALBEDO = tint.rgb;
	ALPHA = taper * (streak * 0.76 + mist * (rapid ? 0.23 : 0.70));
}
"""

static var _shaders: Array[Shader] = []


static func materials(rapid: bool, colors: Array[Color], energy: float) -> Array[Material]:
	if _shaders.is_empty():
		for code: String in [CORE, MANTLE, TAIL]:
			var shader := Shader.new()
			shader.code = code
			_shaders.append(shader)
	var parts: Array[Material] = []
	for i in _shaders.size():
		var mat := ShaderMaterial.new()
		mat.shader = _shaders[i]
		mat.set_shader_parameter("tint", colors[i + 1])
		mat.set_shader_parameter("rapid", rapid)
		if i == 0:
			mat.set_shader_parameter("hot", colors[0])
			mat.set_shader_parameter("power", energy)
		parts.append(mat)
	return parts
