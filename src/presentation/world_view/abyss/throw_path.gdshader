shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, blend_mix;
#include "floor_clarity.gdshaderinc"
uniform float time_s = 0.0;
varying vec2 field;
varying flat vec4 spec;

void vertex() {
	field = VERTEX.xz;
	spec = INSTANCE_CUSTOM;
}

void fragment() {
	float u = field.x * 0.5 + 0.5;
	float v = abs(field.y);
	float marked = spec.y;
	float full = smoothstep(0.0, 0.45, spec.x);
	float edge = abs(v - 0.64);
	float boundary = exp2(-edge * (14.0 - 4.0 * marked));
	float outer = exp2(-edge * 4.6);
	float step_m = u * spec.w * mix(1.06, 0.71, marked);
	float tick = fract(step_m - time_s * 1.14);
	float barb = abs(tick - 0.67 + v * 0.41);
	float arrow = exp2(-barb * 17.0) * (1.0 - smoothstep(0.39, 0.76, v));
	float rim = boundary * (0.63 + 0.37 * full);
	float falloff = 1.0 - smoothstep(0.27 + marked * 0.54,1.0,u);
	float ramp = (0.74 + 0.26 * full) * falloff;
	float strip = 1.0 - smoothstep(0.63, 0.71, v);
	float fog = strip * (0.052 + 0.13 * full + 0.11 * marked);
	float fresh = exp2(-u * 16.0);
	float glow = 0.41 * rim + 0.58 * arrow + 0.12 * outer;
	vec3 fill = vec3(0.47, 0.024, 0.036);
	vec3 line = mix(vec3(1.56,0.11,0.067),vec3(2.07,0.71,0.214),spec.x);
	ALBEDO = fill + glow * line + vec3(1.31,0.46,0.21) * (fresh * strip + rim * spec.x * spec.x);
	// The offset volley can start warning before the preceding crystals
	// have left the muzzle. Preserve its direction without erasing a gap.
	float amount = mix(0.54,0.76,marked) * (1.0 - spec.z * (0.34 - 0.14 * marked));
	ALPHA = amount * ramp * min(1.0, glow + fog + fresh * strip);
	ALPHA *= floor_visibility(VERTEX, SCREEN_UV, FRAGCOORD.z, VIEW_MATRIX);
}
