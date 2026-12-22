shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The same two-by-two flame sheet and rising noise used by VfxLayer.prop_fire.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_sheet : filter_linear_mipmap, repeat_enable;
uniform float seconds = 0.0;

varying flat float layer;
varying flat float phase;
varying flat float strength;
varying flat vec2 cell;

void vertex() {
	layer = INSTANCE_CUSTOM.x;
	phase = INSTANCE_CUSTOM.y + layer * 1.731;
	strength = 1.0;
	cell = vec2(0.0);
	vec2 size;
	vec2 offset;
	if (layer > 3.5) {
		// Different lifetimes keep the little coals from rising together.
		float r = fract(phase * 0.374);
		float u = fract(seconds * (0.76 + 0.52 * r) + phase * 0.723);
		strength = sin(u * PI);
		size = vec2(0.047, 0.089) * (1.0 - 0.56 * u);
		float drift = sin(phase * 3.3) * (0.20 + 0.14 * u);
		offset = vec2(drift + 0.052 * sin(phase + u * 7.0), 0.18 + u * (1.04 + r * 0.58));
	} else if (layer == 1.0) {
		size = vec2(1.85);
		offset = vec2(0.0, 0.29);
		strength = 0.13 + 0.022 * sin(seconds * 5.4 + phase);
	} else {
		bool center = layer == 0.0;
		float beat = 0.91 + 0.09 * sin(seconds * (5.4 + layer) + phase);
		float height = (center ? 1.09 : 0.69) * beat;
		float side = center ? 0.0 : (layer == 2.0 ? -0.17 : 0.17);
		size = vec2(height * 0.88, height);
		offset = vec2(side, 0.5 * height - 0.072);
		strength = center ? 1.0 : 0.51;
		float frame = mod(floor(seconds * (5.0 + layer * 0.52) + phase), 4.0);
		cell = vec2(mod(frame, 2.0), floor(frame * 0.5));
	}
	// The effect stays camera-facing, rooted at the bowl's lip.
	MODELVIEW_MATRIX[0] = vec4(1.0, 0.0, 0.0, 0.0);
	MODELVIEW_MATRIX[1] = vec4(0.0, 1.0, 0.0, 0.0);
	MODELVIEW_MATRIX[2] = vec4(0.0, 0.0, 1.0, 0.0);
	VERTEX.xy = VERTEX.xy * size + offset;
}

void fragment() {
	vec2 centered = 2.0 * UV - 1.0;
	if (layer > 3.5) {
		vec2 d = abs(centered);
		ALBEDO = vec3(1.7, 0.71, 3.2);
		ALPHA = strength * (1.0 - smoothstep(0.52, 1.0, d.x + d.y));
	} else if (layer == 1.0) {
		float falloff = max(0.0, 1.0 - dot(centered, centered));
		ALBEDO = vec3(0.32, 0.045, 1.47);
		ALPHA = strength * falloff * falloff * falloff;
	} else {
		vec2 n = texture(noise_sheet, UV * vec2(0.7, 0.6) + vec2(phase, seconds * 0.9)).rg - 0.5;
		vec2 uv = clamp(UV + n * 0.1 * (1.0 - UV.y), 0.005, 0.995);
		vec4 flame = texture(atlas, (uv + cell) * 0.5);
		// Preserve the painted steps from cool violet edges to a near-white heart.
		vec3 hue = mix(vec3(0.18, 0.009, 0.77), vec3(0.47, 0.075, 1.34), smoothstep(0.10, 0.32, flame.g));
		hue = mix(hue, vec3(0.87, 0.48, 1.78), smoothstep(0.35, 0.91, flame.g));
		ALBEDO = hue;
		ALPHA = flame.a * strength;
	}
}
