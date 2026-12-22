shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 core : source_color;
uniform vec4 edge : source_color;
uniform float motion = 1.0;

void fragment() {
	// Two blade-tip streaks and a finer, twisting thread share one plane.
	float u = UV.x;
	float v = UV.y * 2.0 - 1.0;
	float phase = 7.0 * u - 10.0 * TIME * motion;
	float curve = sin(phase);
	float stream = abs(v - curve * u * 0.13) - (0.72 - 0.43 * u);
	float strand = v - 0.46 * curve;
	float falloff = (1.0 - u) * (1.0 - u) * smoothstep(0.0, 0.16, u);
	float w = mix(0.056, 0.007, u) + fwidth(v) * 0.35;
	float silk = w * w / (w * w + stream * stream);
	float thread = 0.001 / (0.001 + strand * strand);
	float tail = 0.023 / (0.023 + stream * stream);
	ALBEDO = ((1.15 * edge.rgb + 0.55 * core.rgb) * silk
		+ edge.rgb * (0.65 * tail + 0.7 * thread)) * falloff
		* (1.0 - smoothstep(0.8, 1.0, abs(v)));
}
