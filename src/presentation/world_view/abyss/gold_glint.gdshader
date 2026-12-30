shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled, blend_add;

uniform float time_s = 0.0;
varying flat vec4 spec;

void vertex() {
	spec = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = NORMAL.xy;
	float r = length(p);
	float pulse = 0.54 + 0.46 * cos(time_s * 4.12 + spec.x * 6.28);
	float glow = exp2(-r * 4.26) * 0.73;
	float lens = exp2(-abs(p.y - p.x * 0.17) * 62.0) * (1.0 - smoothstep(0.21,0.93,r));
	float glint = exp2(-abs(p.x + p.y * 0.14) * 34.0) * (1.0 - smoothstep(0.13,0.67,r));
	ALBEDO = vec3(1.58,0.48,0.027) * glow + vec3(2.27,1.38,0.44) * pulse * (lens + glint);
	ALPHA = spec.y * (1.0 - smoothstep(0.49,0.99,r));
}
