shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;

// Use the actual animated hood and cloak. If a body comes between the
// viewer and the Keeper, trace their silhouette through it in moonlight.
void fragment() {
	float depth = textureLod(depth_map, SCREEN_UV, 0.0).r;
	vec3 ndc;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 point = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float gap = point.z / point.w - VERTEX.z;
	float hidden = smoothstep(0.68, 0.99, gap);
	float contour = pow(clamp(1.0 - abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.1);
	ALBEDO = mix(vec3(0.12,0.65,0.88), vec3(1.14,1.71,2.1), contour);
	ALPHA = 0.15 * contour + (0.32 + 0.36 * contour) * hidden;
}
