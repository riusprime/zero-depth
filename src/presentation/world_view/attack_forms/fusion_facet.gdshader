shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Per-face energy and metalness share a single opaque, depth-writing material. An instance's
// alpha is the current pulse strength, so overlapping live rails never sort as billboards.
void fragment() {
	vec3 tint = COLOR.rgb;
	float pulse = COLOR.a;
	float glow = UV.x * (0.20 + pulse * 1.65);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = tint;
	METALLIC = UV.y;
	ROUGHNESS = mix(0.82, 0.30, UV.y);
	EMISSION = tint * (glow + rim * (0.13 + 0.25 * UV.y) + 0.05);
}
