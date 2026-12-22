shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Distance in metres to each stroke. Soften the sloping edges at low
// resolutions without increasing their brightness where strokes meet.
uniform float fervor = 0.0;
uniform vec3 inscription;

void fragment() {
	float end = max(-UV.x, UV.x - UV2.x);
	float d = length(vec2(max(0.0, end), UV.y));
	float aa = max(0.009, 0.55 * fwidth(UV.y));
	float ink = 1.0 - smoothstep(0.022 - aa, 0.022 + aa, d);
	float halo = 1.0 - smoothstep(0.0, 0.095, d);
	ALBEDO = mix(inscription, vec3(1.1, 0.59, 0.29), fervor);
	ALPHA = clamp(ink * (0.76 + 0.24 * fervor) + halo * (0.09 + 0.14 * fervor), 0.0, 1.0);
}
