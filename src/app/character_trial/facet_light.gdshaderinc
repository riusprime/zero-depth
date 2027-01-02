// Both the joint atlas and individual machine parts store linear dye in COLOR.
// Keep a little light in shadow, reserving high emission for rune inlays.
void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	float sky = clamp((INV_VIEW_MATRIX * vec4(n, 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
	float inset = smoothstep(0.42, 1.3, UV.x);
	vec3 dye = COLOR.rgb;
	ALBEDO = dye * mix(0.72, 0.46, inset);
	ROUGHNESS = mix(0.64, 0.34, inset);
	SPECULAR = 0.24;
	// Thin cool top edges separate silhouettes without a white halo on the dark side.
	vec3 cool = mix(dye, vec3(0.16, 0.39, 0.56), 0.24);
	float bevel = edge * edge * (0.03 + 0.29 * sky);
	EMISSION = dye * (0.095 + 0.105 * sky + UV.x * (0.34 + 0.48 * inset)) + bevel * cool;
}
