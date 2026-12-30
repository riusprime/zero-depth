shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, blend_mix;
#include "floor_clarity.gdshaderinc"

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
varying flat vec4 spec;
varying vec2 point;

void vertex() {
	// Core to pull ratio, warning clock, open fraction, time left.
	spec = INSTANCE_CUSTOM;
	point = VERTEX.xz;
	float lip = abs(length(point) - spec.x);
	VERTEX.y += spec.z * 0.23 * exp2(-lip * 21.0);
}

void fragment() {
	vec2 p = point;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float t = time_s;
	float edge = r - spec.x;
	float ring = abs(edge);
	float danger = exp2(-ring * 96.0) + 0.46 * exp2(-ring * 32.0);
	float hot = 1.0 - smoothstep(-0.02,0.008,edge);
	float ridges = 0.18 + 0.82 * smoothstep(0.35,0.85,spec.y);
	vec3 magma = vec3(1.81,0.068,0.034);
	vec3 lilac = vec3(0.68,0.083,1.66);
	vec3 gold = vec3(2.06,0.57,0.17);
	// Embers run along irregularly fractured spokes, ending well short
	// of the dotted pull radius. The burning band is the damage radius.
	float steps = abs(fract(4.18 * r) - 0.5) + 0.16 * abs(fract(15.8 * r) - 0.5);
	float cracks = abs(sin(a * 4.0 + 1.69 * steps + 0.57 * sin(a * 7.0 + r * 2.4)));
	float split = exp2(-cracks * (6.0 + 14.0 * r));
	split *= 1.0 - smoothstep(0.09,max(0.12,0.66 * spec.y),r);
	float timing = exp2(-abs(r - spec.y * spec.x) * 81.0);
	vec3 warning = magma * (0.32 + 0.42 * spec.y) + gold * (0.77 * timing + split);
	float swirl = a + 4.68 * r + 0.89 * t;
	vec2 gas = vec2(cos(swirl), sin(swirl));
	float grain = texture(clouds, gas * r * 0.72 + vec2(0.0, t * 0.11)).r;
	float dust = texture(clouds, gas * r * 1.61 - vec2(t * 0.29,0.0)).g;
	float spool = pow(0.5 + 0.5 * cos(4.0 * swirl + dust * 2.79), 4.0);
	float veil = (1.0 - smoothstep(0.19, 0.98, r)) * (0.13 + 0.46 * grain + spool * 0.56);
	float rim = exp2(-abs(edge - 0.052) * 32.0);
	float corona = exp2(-abs(edge - 0.071) * 49.0);
	vec3 stroke = mix(lilac, vec3(0.85,0.29,1.34), dust);
	vec3 spiral = stroke * (veil * 0.63 + (rim + 0.54 * corona) * (spool + 0.19));
	vec3 vortex = mix(spiral,vec3(0.0009,0.0,0.002),hot);
	float clear = 1.0 - smoothstep(0.90, 1.0, r);
	float aperture = exp2(-abs(r - 0.978) * 156.0) * smoothstep(-0.48,0.34,cos(a * 22.0));
	float inset = fract(r * 2.3 + t * 0.61);
	float arrows = abs(inset - 0.24 - abs(sin(a * 4.0)) * 0.31);
	float current = exp2(-arrows * 37.0) * pow(max(0.0,cos(a * 8.0)),3.0);
	current *= smoothstep(0.31,0.53,r) * clear;
	float outer = aperture * 0.52 + current * 0.61;
	float tint = danger * ridges;
	vec3 field = mix(warning, vortex, spec.z) + magma * tint + gold * (0.52 * tint * tint);
	field += vec3(1.15,0.39,0.76) * outer;
	float warn_a = 0.36 * hot + 0.62 * split + 0.94 * timing + 0.1 * clear;
	float draw_a = hot + veil + 0.61 * rim;
	ALBEDO = field;
	ALPHA = clamp(mix(warn_a, draw_a, spec.z) + tint + outer, 0.0, 1.0) * spec.w;
	ALPHA *= floor_visibility(VERTEX, SCREEN_UV, FRAGCOORD.z, VIEW_MATRIX);
}
