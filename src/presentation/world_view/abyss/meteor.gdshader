shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, blend_add;
uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float time_s = 0.0;
uniform vec2 hero_xz = vec2(10000.0);
varying flat float near_hero;
varying flat vec4 spec;

void vertex() {
	spec = INSTANCE_CUSTOM;
	near_hero = 1.0 - smoothstep(2.71, 5.18, length(MODEL_MATRIX[3].xz - hero_xz));
}

void fragment() {
	float c = clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	float r = sqrt(max(0.0, 1.0 - c * c));
	float a = atan(NORMAL.y, NORMAL.x + 0.0001);
	// Keep a small danger rim over ruins, even behind an obelisk.
	float depth = textureLod(opaque_depth,SCREEN_UV,0.0).r;
	float blocked = step(FRAGCOORD.z + 0.00002,depth);
	float lobe = abs(cos(a * 2.0 + spec.w * 0.22));
	float sharp = 1.0 - max(spec.x, spec.y);
	float edge = abs(r - mix(0.698,0.64,spec.y) + (1.0 - lobe) * sharp * 0.12);
	float corona = exp2(-edge * 22.4) + 0.24 * exp2(-edge * 7.1);
	float facet = cos(4.0 * a + time_s * 4.72 + spec.w);
	float tongue = max(0.0, facet) * (1.0 - r) * 0.23;
	vec3 warm = mix(vec3(1.89,0.094,0.022),vec3(2.13,0.24,0.51),spec.x);
	vec3 inner = mix(warm,vec3(0.54,0.21,1.56),sharp);
	ALBEDO = warm * (corona * (0.96 - 0.31 * spec.y)) + inner * tongue * (1.0 - blocked);
	// Keep the moving physical shot identifiable behind a tilted socket or
	// an arc of the shell. Its outline remains the danger colour and size.
	float diamond = 1.0 - smoothstep(0.21,0.43,r + (1.0 - lobe) * 0.18);
	ALBEDO += inner * diamond * blocked * (0.32 + 0.31 * lobe);
	ALPHA = spec.z * (1.0 - smoothstep(0.78,1.0,r)) * mix(1.0,0.28 + 0.46*near_hero,blocked);
}
