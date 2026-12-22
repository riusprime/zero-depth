shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

// A dark keyline keeps a hostile core legible over both white spirits and dark stone.
// Billboard the marker at the projectile's own centre. Leave the existing art visible.
void vertex() {
	float diameter = length(MODEL_MATRIX[0].xyz);
	vec4 centre = VIEW_MATRIX * MODEL_MATRIX[3];
	POSITION = PROJECTION_MATRIX * (centre + vec4(VERTEX.xy * diameter, 0.0, 0.0));
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float aa = max(fwidth(d), 0.025);
	float outer = 1.0 - smoothstep(0.94 - aa, 0.94 + aa, d);
	float rim = smoothstep(0.46 - aa, 0.46 + aa, d) * (1.0 - smoothstep(0.73 - aa, 0.73 + aa, d));
	float core = 1.0 - smoothstep(0.29 - aa, 0.29 + aa, d);
	ALBEDO = mix(vec3(0.032, 0.006, 0.018), vec3(1.0, 0.32, 0.012), rim);
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.96, 0.53), core);
	ALPHA = outer * max(0.9, rim);
}
