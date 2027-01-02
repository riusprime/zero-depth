shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D runes : filter_linear, repeat_enable;
uniform int look = 1;
// Elapsed growth, live damage front, falloff progress, stable cast id.
uniform vec4 phase;
uniform float strength = 1.0;
uniform bool calm = false;
uniform bool art_burst = false;
// Half width in local units, cosine of half arc, direction of travel.
uniform vec3 front_band = vec3(0.0, -1.0, 1.0);
varying vec2 local_plane;

void vertex() {
	local_plane = VERTEX.xz;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise_at(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
		mix(hash(i + vec2(0,1)), hash(i + vec2(1)), f.x), f.y);
}

float glow(float distance_to, float width) {
	return exp2(-abs(distance_to) / width);
}

float line(float d, float half_width, float aa) {
	return 1.0 - smoothstep(max(0.0, half_width - aa), half_width + aa, abs(d));
}

float glyph(float angle, float radius, float band, float copies) {
	float y = 0.5 - radius / band;
	return texture(runes, vec2(angle * copies / TAU, y)).r * step(abs(y - 0.5), 0.5);
}

// Fold one arc onto the positive x-axis to draw repeated compass points.
vec2 sector(float angle, float count, float radius) {
	float slice = TAU / count;
	float a = mod(angle + slice * 0.5, slice) - slice * 0.5;
	return radius * vec2(cos(a), abs(sin(a)));
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.5;
	float r = length(p);
	float edge = phase.y;
	float t = calm ? 0.0 : phase.x;
	float fade = 1.0 - smoothstep(0.0, 1.0, phase.z);
	float mask = 1.0 - smoothstep(1.05, 1.23, r);
	mask *= 1.0 - smoothstep(0.09, 0.32, r - edge);
	float aa = max(fwidth(r) * 0.68, 0.0015);
	if (front_band.x > 0.0 && abs(r - edge) > front_band.x + 0.07) { discard; }
	if (front_band.y > -1.0) {
		// Local +X follows the cast heading. Allow the same minimum
		// perpendicular width as the collision strip near the origin.
		float side = min(r * front_band.y - local_plane.x, abs(local_plane.y) - front_band.x);
		if (local_plane.x < 0.0 || side > aa) { discard; }
		mask *= 1.0 - smoothstep(-aa, aa, side);
	}
	if (r > min(1.24, edge + 0.33)) { discard; }
	float a = atan(p.y, p.x + 0.00001);
	float d = r - edge;
	float size = max(edge, 0.28);
	float u = r / size;
	vec2 ray = p / max(0.001, r);
	vec2 drift = ray * (4.0 + r * 2.0) + phase.w;
	float clouds = noise_at(drift + vec2(d * 6.0, t * 2.0)) * 0.68
		+ noise_at(drift * 3.0 - d * 8.0) * 0.32;
	float rays = noise_at(ray * 44.0 + phase.w);
	float broken = smoothstep(phase.z * 1.25 - 0.31, phase.z * 1.25 + 0.03, clouds);
	float heat = calm ? 0.0 : 1.0 - smoothstep(0.0, 0.54, t);
	float body = (1.0 - smoothstep(-0.02, 0.04, d)) * smoothstep(0.02, 0.23, r);
	float trail = glow(d + 0.04, 0.145) * body;
	float mist = glow(d + 0.02 + 0.085 * (clouds - 0.5), 0.060);
	float aura = 0.42 * mist + trail * (0.32 + clouds * 0.6 + 0.50 * rays);
	float lip = glow(d, 0.008) + 0.35 * glow(d, 0.027);
	float inset = smoothstep(0.25, 0.62, edge);
	float ink = (0.25 + 0.21 * smoothstep(0.52, 0.88, u)) * body;
	vec3 bright = vec3(0.0);
	vec3 tint = vec3(0.0);
	vec3 white = vec3(2.4, 2.0, 2.5);
	if (look == 1) {
		// Inscribed gold leaf peels off a rotating amethyst seal.
		vec3 gold = vec3(2.13, 0.79, 0.15);
		vec3 violet = vec3(0.48, 0.064, 1.6);
		float turn = a + t * 0.37;
		float letters = glyph(turn, d + 0.126 * size, size * 0.153, 2.0);
		float orbit = line(d + 0.034 * size, 0.002, aa)
			+ line(d + 0.221 * size, 0.003, aa)
			+ 0.44 * line(d + 0.248 * size, 0.002, aa);
		vec2 tip = sector(a - 0.22 * t, 8.0, r);
		float jewel = abs(tip.x - size * 0.990) * 0.46 + tip.y;
		float gems = line(jewel - 0.05 * size, 0.004, aa)
			+ 1.8 * glow(jewel, 0.015) + glow(tip.y, 0.003) * glow(d, 0.1);
		float grid = 0.0;
		for (int i = 0; i < 2; i++) {
			vec2 arm = sector(a - t * 0.22 + float(i) * PI / 4.0, 4.0, r);
			grid += line(arm.x - 0.497 * size, 0.003, aa) * step(u, 0.71);
		}
		float core = glow(u - 0.44, 0.008) + glow(u - 0.706, 0.005);
		bright = violet * (aura * 0.62 + (grid * 0.65 + core) * inset + 0.4 * mist);
		bright += gold * (0.59 * orbit * inset + 0.91 * gems + letters * inset * 1.15);
		bright += vec3(1.8, 1.21, 2.55) * (lip * 0.82 + grid * 0.11) * broken;
		ink += 0.36 * smoothstep(0.72, 0.83, u) * body;
	} else if (look == 2) {
		// Twin lattices split into a star of glacial facets.
		vec3 blue = vec3(0.045, 0.42, 1.6);
		vec3 ice = vec3(0.36, 1.68, 2.35);
		vec2 facet = sector(a + 0.07, 12.0, r);
		float cut = facet.x + 1.58 * facet.y - size;
		float fracture = line(cut, 0.004, aa) + 0.45 * glow(cut, 0.027);
		float polygon = facet.x - size * 0.952;
		float facets = step(cut, 0.0) * smoothstep(0.37, 1.0, u) * (0.45 + rays);
		float text = glyph(a + 0.14 - 0.14 * t, d + size * 0.40, size * 0.19, 1.0);
		bright = blue * (aura * 0.42 + facets * 0.52 + mist * 0.12);
		bright += ice * (glow(polygon, 0.005) * 0.49 + fracture * 0.62 + lip * 0.26) * broken;
		bright += vec3(0.71, 0.7, 2.1) * (text + 0.6 * glow(u - 0.48, 0.011)) * inset;
	} else if (look == 3) {
		// Spiral between a violet accretion disc and a hollow, lightless centre.
		vec3 violet = vec3(0.47, 0.02, 1.2);
		vec3 rose = vec3(1.78, 0.082, 0.48);
		float spin = a + u * 3.1 - t * 3.52;
		vec2 swirl = vec2(cos(spin), sin(spin));
		float dust = noise_at(swirl * 5.2 + u * 0.8) * 0.63
			+ noise_at(swirl * 14.0 - u * 2.0) * 0.37;
		float nerve = sin(spin * 4.0 + dust * 1.6);
		float whorl = smoothstep(0.33, 0.91, u) * body * (dust + 0.23 * nerve);
		float horizon = d + size * (0.13 + 0.178 * nerve + 0.10 * (dust - 0.5));
		float stream = glow(horizon, 0.023) + 0.32 * glow(horizon, 0.08);
		float script = glyph(a - t * 0.81, d + size * 0.31, size * 0.19, 1.0);
		bright = violet * (whorl * 0.64 + 0.22 * aura + mist * 0.10);
		bright += rose * (stream * (0.25 + dust) + 0.86 * script * inset);
		bright += vec3(2.1, 1.26, 1.86) * (glow(horizon, 0.006) * dust * 2.0 + lip * 0.39) * broken;
		ink = (0.98 - 0.22 * whorl) * body;
		float gravity = glow(u - 0.36 - 0.038 * nerve, 0.012) * inset;
		bright += violet * gravity * 0.68;
		tint = vec3(0.019, 0.004, 0.044);
	} else {
		// A serrated corona, driven by the same pulse as the airborne discharges.
		vec3 hot = vec3(1.86, 0.39, 0.021);
		vec3 storm = vec3(0.35, 0.027, 0.23);
		float rattle = (clouds - 0.5) * 0.20 + (rays - 0.5) * 0.044;
		float arc = glow(d + rattle, 0.008) + 0.43 * glow(d + rattle, 0.027);
		vec2 sigil = sector(a - 0.1 * t, 6.0, r);
		float linework = glow(sigil.x - size * 0.575, 0.006) * step(u, 0.67);
		float script = glyph(a + t * 0.21, d + size * 0.224, size * 0.198, 2.0);
		bright = storm * (aura * 0.68 + mist * 0.39 + 0.68 * linework);
		bright += hot * (0.59 * arc + 0.16 * aura + script * 0.90 * inset);
		bright += vec3(2.2, 1.7, 1.1) * (glow(d + rattle, 0.005) + 0.23 * lip) * broken;
	}
	// A brief, coloured ignition and tapered radial streaks in its wake.
	vec3 spark = look == 2 ? vec3(0.19, 0.72, 1.45) : vec3(1.09, 0.33, 1.05);
	if (look == 4) {
		spark = vec3(1.65, 0.40, 0.025);
	}
	float streak = pow(max(0.0, rays), 5.0) * glow(d - 0.028, 0.074) * smoothstep(0.12, 0.38, edge);
	bright += spark * (1.28 * streak + heat * 0.51 * glow(r, 0.155));
	bright += white * heat * glow(d, 0.034) * 0.29;
	bright *= mix(0.38, 0.84, broken);
	if (art_burst) {
		// One crisp front tied to the damage edge. Lower the diffuse interior
		// to reveal the targets, especially under overlapping casts.
		float filament = 1.0 - smoothstep(0.0,0.008 + aa,abs(d));
		float core = filament * (0.25 + 0.62*broken) * inset;
		bright *= 0.82 + 0.19 * clamp(lip,0.0,1.0);
		bright += (0.17 * white + 0.27 * spark) * core;
		ink *= 0.66 + 0.31 * smoothstep(0.54,0.89,u);
	}
	if (front_band.x > 0.0) {
		float band = line(d, front_band.x, aa);
		float lead = glow(d - front_band.z * front_band.x, aa + 0.004);
		bright *= 0.47 + 0.48 * band;
		bright += (0.22 * spark * band + 0.43 * white * lead) * broken;
		ink *= 0.38 + 0.45 * band;
		mask *= 1.0 - smoothstep(front_band.x + 0.01, front_band.x + 0.07, abs(d));
	}
	float opacity = clamp(ink + max(max(bright.r, bright.g), bright.b) * 0.72, 0.0, 1.0);
	ALBEDO = tint + bright / max(0.06, opacity);
	ALPHA = opacity * fade * mask * strength;
}
