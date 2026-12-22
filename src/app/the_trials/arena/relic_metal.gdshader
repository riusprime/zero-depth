shader_type spatial;
render_mode cull_disabled;

// One material covers the altar, real bevels, engraved brass and cut stones.
// Each mesh vertex stores its fraction of stained crystal and its inner light.
uniform vec4 hue : source_color = vec4(1.0);
uniform float focus = 0.0;

void fragment() {
	float gem = UV.x;
	float rim = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	vec3 dye = mix(vec3(1.0), hue.rgb, gem);
	// A soft facet key keeps each carved face distinct inside its own light.
	float key = smoothstep(-0.45, 0.9, dot(NORMAL, vec3(-0.54, 0.78, 0.23)));
	vec3 tint = COLOR.rgb * dye * mix(1.0, 0.48 + 0.81 * key, gem);
	ALBEDO = tint;
	ROUGHNESS = mix(0.52, 0.23, gem);
	METALLIC = mix(0.35, 0.17, gem);
	SPECULAR = 0.37;
	EMISSION = tint * (0.23 + UV.y * (0.80 + 0.55 * focus))
		+ gem * rim * rim * (hue.rgb + 0.11) * (0.31 + 0.32 * focus);
}
