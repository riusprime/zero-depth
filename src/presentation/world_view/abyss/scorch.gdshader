shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, blend_mix;
#include "floor_clarity.gdshaderinc"

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
uniform vec4 stage = vec4(0.0); // intensity, locked, firing, cooling
uniform float turn = 0.0;
uniform float age = 0.0;
uniform float fade = 1.0;
varying vec2 field;

void vertex() {
	field = VERTEX.xz;
}

void fragment() {
	float u = field.x * 0.5 + 0.5;
	float v = field.y * 2.5;
	float d = abs(v);
	float t = time_s;
	float n = texture(clouds, vec2(u*4.74, v*0.17)).r;
	float edge = abs(d - 1.0);
	float cusp = exp2(-edge * 16.0);
	float shade = 1.0 - smoothstep(0.9, 1.0, d);
	float aura = exp2(-edge * 3.1);
	float fill = 0.41 + 0.25 * stage.y + 0.13 * stage.z;
	float spark = exp2(-abs(0.54 - (fract(u * 7.3 - t * 1.13) + d * 0.29)) * 14.0);
	float arrow = spark * (1.0 - smoothstep(0.54, 0.97, d));
	float warning = cusp + 0.37 * aura + arrow * 0.61;
	float end = smoothstep(0.96, 1.0, u);
	float arms = 0.0;
	if (abs(turn) > 0.5 && stage.w < 0.5) {
		// Local -Z is the positive angular direction in the simulation.
		float x = abs(fract(u * 5.0) - 0.5);
		float y = -v * turn;
		float flow = 0.13 * sin(t * 5.72);
		float hook = abs(y - 2.07 + x * 2.26 - flow);
		arms = (1.0 - smoothstep(0.061, 0.17, hook)) * (1.0 - smoothstep(0.27,0.37,x));
		arms *= (1.0 - stage.z * smoothstep(0.83,1.0,age));
	}
	float spots = 0.54 + 0.47 * (1.0 - smoothstep(0.13,0.25,abs(n-0.47)));
	vec3 red = mix(vec3(0.37,0.022,0.042), vec3(1.02,0.047,0.027), stage.y);
	vec3 gold = mix(vec3(1.39,0.29,0.096),vec3(2.07,0.92,0.34),stage.y + stage.z);
	ALBEDO = red * spots + gold * (warning + 0.59 * arms + 0.61 * end * shade);
	float mask = shade * fill + warning + end * shade + arms;
	ALPHA = stage.x * min(1.0, mask);
	if (stage.w > 0.5) {
		// A dim spent, cooling scar remains after the harmful ray vanishes.
		float r = abs(v + 0.51 * (n - 0.4) + 0.13 * sin(61.0 * u));
		float crack = exp2(-r * 9.0);
		float bank = exp2(-abs(r - 0.46) * 9.0);
		float ash = 1.0 - smoothstep(0.19, 1.12, r);
		ALBEDO = vec3(0.57,0.09,0.85) * (crack * spots + 0.20 * bank) * fade;
		ALPHA = ash * fade;
	}
	ALPHA *= floor_visibility(VERTEX, SCREEN_UV, FRAGCOORD.z, VIEW_MATRIX);
}
