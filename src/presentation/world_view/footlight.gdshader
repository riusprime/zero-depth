shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 team : source_color;

// Keep a distinct contact colour on the battlefield. Soft light pools
// fall away toward the outer edge so they can't resemble attack radii.
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float shadow = smoothstep(0.13,0.61,r);
	float edge = 1.0 - smoothstep(0.48,1.0,r);
	float flare = abs(p.x * p.y) * 2.0;
	float core = smoothstep(0.13,0.42,flare) * (1.0 - smoothstep(0.49,0.80,r));
	ALBEDO = team.rgb * (0.97 + 1.45 * core);
	ALPHA = clamp(shadow * edge * 0.68 + 0.36 * core, 0.0, 0.94);
}
