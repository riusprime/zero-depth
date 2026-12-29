shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// One batch of sculpted currents, faceted fragments, luminous dust and the curved
// wakes of the stones. A stone and its entire wake carry the same UV2.y seed.
uniform vec2 span = vec2(0.8, 1.7);
uniform float step_time = 0.0;
uniform float proximity = 0.0;
uniform float darkness = 0.0;
uniform float formed = 1.0;
uniform float density = 1.0;
uniform float still = 0.0;
uniform sampler2D vapour : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.24, 0.68, 1.0);
uniform vec3 hero_offset = vec3(100.0, 0.0, 100.0);

varying vec3 radiance;
varying float opacity;

mat2 spin(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

vec3 orbit(float theta, float r, float k) {
	float layer = cos(theta * 1.85 + k * 120.0);
	float lift = max(0.0, r - 1.0) * 0.72;
	float h = sin(theta) * span.y * (r - lift);
	float depth = (layer * 0.34 + 0.052) * formed * r;
	return vec3(depth, h + lift * 0.83 * formed, -cos(theta) * span.x * r);
}

void vertex() {
	float strand = UV2.x;
	float k = UV2.y;
	float t = step_time;
	float pace = 1.0 - still;
	float pulse = pow(0.5 + 0.5 * sin(t * 1.65), 4.0) * pace;
	float strength = 1.0 + proximity * 0.28 + pulse * darkness * 0.23;
	vec3 pearl = mix(vec3(0.52, 0.89, 1.0), vec3(0.88, 0.60, 1.0), darkness);
	vec3 hot = mix(tint, pearl, 0.61);
	if (strand < 2.5) {
		// Blue keeps its counter-currents. The outer two currents of the Void
		// accelerate around the opening and disappear into the inner shadow.
		float central = strand < 0.5 ? 1.0 : 0.0;
		float bend = (1.0 - central) * darkness;
		float u = UV.x;
		float theta = mix(u * TAU, strand * PI + t * 1.36 + u * (1.95 + u * 1.82), bend);
		float shell = UV.y * TAU;
		float wave = theta + t * (strand < 1.5 ? 1.45 : -0.83) + strand * 2.25;
		float sweep = 0.5 + 0.5 * cos(wave * 2.0 + 1.8 * sin(theta + t * 0.44));
		float gleam = pow(max(0.0, cos(wave * 3.0 - theta)), 8.0);
		float taper = mix(smoothstep(0.35, 0.9, sweep), 1.0, central);
		float envelope = smoothstep(0.0, 0.37, u) * (1.0 - smoothstep(0.67, 1.0, u));
		taper = mix(taper, (0.32 + sweep * 0.68) * envelope, bend);
		float braid = cos(wave * 3.0 + sin(theta * 2.0) * 0.64);
		float width = (0.022 + darkness * 0.016) * (0.64 + 0.54 * sweep + gleam * 0.23);
		width *= mix(0.47 + bend * 1.62, 1.0, central) * taper;
		float r = 1.0 + (0.015 + 0.026 * darkness) * cos(5.0 * theta - t * 1.7);
		r += (1.0 - central) * (0.054 + 0.08 * braid);
		r = mix(r, 1.72 - 1.13 * u + 0.059 * braid, bend);
		float raised = mix(0.095 + 0.24 * darkness, 0.049, central);
		float lift = sin(wave * 3.0 + 0.32 * strand) * raised;
		vec2 edge = vec2(cos(theta), sin(theta));
		vec2 xy = edge * (r * span + cos(shell) * width * formed);
		VERTEX = vec3((lift + sin(shell) * width) * formed, xy.y, -xy.x);
		if (bend > 0.5) {
			vec3 curl = orbit(theta, r, strand * 0.12);
			vec3 side = vec3(0.0, edge.y, -edge.x) * width * formed;
			VERTEX = curl + side * cos(shell) + vec3(sin(shell) * width * formed, 0.0, 0.0);
		}
		float fresnel = 0.5 + 0.5 * cos(shell + theta - wave * 2.0);
		radiance = mix(tint * 0.62, hot * 1.48, fresnel * 0.66 + sweep * 0.34);
		radiance += pearl * (gleam * 1.18 + pulse * 0.30);
		radiance *= strength;
		opacity = formed * taper * mix(0.53, 0.91, central);
	} else {
		bool rock = strand > 3.5;
		bool wake = strand > 4.5;
		float phase = fract(k * 23.733);
		float rate = mix(0.146, 0.271, phase) * (rock ? 0.78 : 1.16);
		float life = fract(k * 8.055 + t * rate);
		float appear = smoothstep(0.0, 0.17, life) * (1.0 - smoothstep(0.81, 1.0, life));
		float lag = wake ? min(life * 0.95, UV.x * (0.11 + 0.17 * phase)) : 0.0;
		float path = life - lag;
		float theta = TAU * k + (t - lag / rate) * (0.33 + 0.27 * phase);
		float r = mix(1.0 + path * (0.17 + 0.27 * phase), 1.68 - 1.13 * path * path, darkness);
		theta += darkness * (path * path * 3.85 + 1.3 * path);
		float max_count = rock ? (0.38 + density * 0.62) : density;
		float show = (k <= max_count ? 1.0 : 0.0) * (rock ? darkness : pace);
		if (still > 0.5 && rock) {
			r = 1.21;
			appear = 1.0;
		}
		float shrink = smoothstep(0.0, 0.54, formed);
		float size = mix(0.014, 0.032, phase) * (rock ? 4.85 : 1.0);
		vec3 piece = VERTEX * size * shrink * show * appear;
		piece.y *= rock ? (1.08 + 1.7 * path * path * path) : 1.68;
		piece.xy = spin(theta * 0.61 + k * 72.0) * piece.xy;
		piece.yz = spin(theta + t * 0.74) * piece.yz;
		float face = UV.x;
		radiance = mix(hot, pearl * 1.8, face) * strength;
		opacity = show * shrink * smoothstep(0.0, 0.18, appear);
		if (wake) {
			// A triangular cross-section sweeps back along the same orbit.
			float fade = pow(1.0 - UV.x, 1.3);
			float width = fade * size * appear * 0.68 * pace * show * shrink;
			float a = TAU * UV.y;
			piece = vec3(sin(a), sin(theta) * cos(a), -cos(theta) * cos(a)) * width;
			radiance = mix(tint * 0.43, pearl * strength, 0.14 + UV.y * 0.61);
			opacity *= fade * (0.29 + 0.28 * path + 0.17 * proximity) * pace;
		} else if (rock) {
			vec3 basalt = mix(vec3(0.009, 0.003, 0.024), vec3(0.118, 0.042, 0.218), face);
			radiance = mix(basalt, hot * strength, smoothstep(0.79, 0.99, face));
		}
		VERTEX = piece + orbit(theta, r, k);
		VERTEX.y += (1.0 - darkness) * life * life * 0.42;
	}
	// Protect the hero even when looking through the back of the portal.
	vec3 up = mat3(VIEW_MATRIX) * vec3(0.0, 1.75, 0.0);
	vec3 rel = mat3(MODELVIEW_MATRIX) * VERTEX - mat3(VIEW_MATRIX) * hero_offset;
	float h = clamp(dot(rel.xy, up.xy) / max(0.001, dot(up.xy, up.xy)), 0.0, 1.0);
	rel -= up * h;
	float guard = smoothstep(-0.45, 0.14, rel.z) * (1.0 - smoothstep(0.37, 0.9, length(rel.xy)));
	opacity *= 1.0 - guard * 0.92;
}

void fragment() {
	ALBEDO = radiance;
	ALPHA = opacity;
	if (UV2.x > 4.5) {
		vec2 layer = vec2(UV.x * 0.43 - step_time * 0.061, UV2.y * 1.7 + UV.y * 0.057);
		float gas = texture(vapour, layer).r;
		float glow = pow(0.5 + 0.5 * cos(UV.y * TAU - UV.x * 3.2), 3.0);
		float core = glow * (0.44 + 0.71 * gas);
		ALBEDO *= 0.52 + 1.9 * core;
		ALPHA *= (0.31 + 0.51 * gas + 0.43 * core) * smoothstep(0.0, 0.11, UV.x);
	}
}
