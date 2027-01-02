// Element ids follow VoidView.ELEMENTS. All flows are evaluated on the distorted
// surface of the lens. Time and impact come from the projectile's simulation age.
const float TURN = 6.28318530718;

// A field that tiles at the angular seam. The small scales advect at different
// speeds so long hot streams fold, split and disappear at the event horizon.
vec3 burning_gas(float angle, float r, float t, float pixel, float hit) {
	float drag = 1.0 / (r + 0.21);
	float lane = angle - 2.4 * drag - 3.2 * t;
	float curl = sin(3.0 * lane + 1.1 * sin(1.7 * t + 5.0 * r));
	float gas = 0.48 * curl + 0.32 * sin(7.0 * lane + 2.6 * curl + 4.7 * t);
	gas += 0.18 * cos(13.0 * lane + 3.2 * gas - 6.2 * t);
	gas += 0.11 * sin(24.0 * lane + 4.0 * gas + 3.6 * t);
	float tongues = 0.65 + 0.23 * gas + 0.065 * sin(5.0 * lane + t);
	float fuel = smoothstep(0.0, 0.32, tongues - r + 0.08 * hit);
	float ridge = sin(28.0 * r - 2.0 * angle + 8.8 * t + 2.7 * gas);
	float split = sin(5.0 * lane + 1.2 * ridge + 7.0 * t);
	float warp = 0.13 * cos(2.0 * lane + 1.8 * t) + 0.07 * gas;
	float hot = band(r - 0.51 - warp, 0.087 + pixel);
	float ember = band(ridge, 0.15 + 1.5 * pixel) * (0.50 + 0.5 * split);
	vec3 flame = mix(vec3(0.86, 0.021, 0.0007), vec3(1.86, 0.32, 0.009),
		smoothstep(-0.65, 0.80, gas));
	flame += vec3(1.3, 0.49, 0.04) * hot + vec3(1.6, 1.12, 0.36) * ember;
	return flame * fuel + vec3(1.1, 0.16, 0.003) * band(r - tongues, 0.024 + pixel) * 0.57;
}

float corner(float a) {
	return 4.0 * abs(fract(a) - 0.5) - 1.0;
}

// A succession of branching discharges. Each lock holds for a short time and
// releases along the old path before the next connection strikes.
vec3 ion_storm(vec2 d, float r, float t, float pixel, float hit) {
	float phase = t * 5.25;
	float step_id = floor(phase);
	float a = 0.32 + 2.38 * step_id;
	vec2 axis = vec2(cos(a), sin(a));
	vec2 z = vec2(dot(d, axis), dot(d, vec2(-axis.y, axis.x)));
	float x = z.x + step_id;
	float fork = 0.106 * corner(2.31 * x) + 0.052 * corner(5.08 * x + 0.3)
		+ 0.019 * corner(11.6 * x + 0.1 * sin(6.0 * t));
	float split = smoothstep(0.0, 0.7, abs(z.x));
	float main = z.y - fork - 0.16 * sin(7.1 * z.x + a);
	float branch = main - sign(z.x) * (0.56 + 0.12 * corner(6.3 * x)) * split;
	float w = 0.011 + 0.46 * pixel;
	float fork_light = band(main, w) + 0.85 * band(branch, w) * smoothstep(0.04, 0.42, split);
	float cloud = band(main, 0.066) + band(branch, 0.074) * split;
	float surge = 0.43 + 0.6 * (1.0 - fract(phase)) + 0.5 * hit;
	float corona = band(r - 0.49 - 0.044 * corner(3.0 * atan(d.y, d.x + 0.0001)
		/ TURN + phase) - 0.04 * sin(15.0 * d.y + a), w * 1.12);
	return (vec3(1.52, 2.15, 2.94) * fork_light + vec3(0.05, 0.31, 1.33) * cloud
		+ vec3(0.12, 0.7, 1.8) * corona) * surge * (1.0 - smoothstep(0.65, 0.91, r));
}

// Repeated sectors grow a pointed outside face, slip, then shear toward the
// center. Separate lit edges and much darker backs keep the facets distinct.
vec3 ice_shear(float angle, float r, float t, float pixel) {
	float sector = 11.0 * (angle / TURN - 0.087 * t) + 0.82 * r;
	float i = floor(sector);
	float side = fract(sector) - 0.5;
	float phase = fract(0.93 * t + 0.5 + 0.49 * sin(4.0 * TURN * i / 11.0));
	float growth = smoothstep(0.0, 0.65, phase);
	float slip = smoothstep(0.72, 1.0, phase);
	float tip = 0.60 + 0.33 * growth - 0.34 * slip;
	float edge = tip - abs(side) * (0.63 + 0.48 * growth);
	float shape = 1.0 - smoothstep(edge - pixel, edge + pixel, r);
	float line = band(r - edge, 0.012 + pixel) + 0.64 * band(side, 0.012 + pixel);
	vec3 face = mix(vec3(0.014, 0.21, 0.24), vec3(0.38, 1.22, 1.04), step(0.0, side));
	face *= 0.46 + 0.58 * step(0.05, r - 0.46 - 0.44 * abs(side));
	return (face * shape + vec3(0.67, 1.62, 1.42) * line * (0.3 + 0.7 * shape))
		* (1.0 - slip) * smoothstep(0.34, 0.47, r);
}

// Bubbles move in the same angular current as the fluid. Their cavities widen
// and close, leaving a crescent of reflected light on the upstream side.
vec3 toxic_eddy(float angle, float r, float t, float pixel) {
	float lane = angle / TURN - 0.23 * t + 0.19 * r;
	float sector = 8.0 * lane;
	float seed = floor(sector);
	float phase = fract(t * 0.98 + 0.5 + 0.49 * cos(seed * 3.0 * TURN / 8.0));
	vec2 v = vec2((fract(sector) - 0.5) * 0.43, r - 0.76 + 0.30 * phase);
	float bubble = (0.065 + 0.07 * phase) * smoothstep(0.0, 0.22, phase)
		* (1.0 - smoothstep(0.73, 1.0, phase));
	float cavity = length(v) - bubble;
	float spec = band(cavity, 0.013 + pixel) * smoothstep(0.0, 0.05, bubble)
		* (0.6 + 0.4 * dot(normalize(v + vec2(0.001)), vec2(-0.6, 0.8)));
	float wave = sin(23.0 * r + 2.7 * sin(4.0 * angle + 8.0 * r - 7.0 * t) + 5.0 * t);
	float liquid = band(r - 0.55 - 0.088 * sin(3.0 * angle - 5.1 * t + wave), 0.152);
	return mix(vec3(0.001, 0.23, 0.016), vec3(0.14, 0.85, 0.022), 0.52 + 0.46 * wave)
		* liquid * smoothstep(-0.12, 0.02, cavity) + vec3(1.2, 1.86, 0.23) * spec;
}

vec3 blood_stream(float angle, float r, float t, float pixel) {
	float bend = angle - 3.3 * t + 5.5 * r + 0.33 * sin(3.0 * angle - 6.3 * t);
	float ribbon = sin(2.0 * bend);
	float pulse = 0.5 + 0.5 * cos(18.5 * r + 6.0 * t + 2.0 * angle);
	float width = 0.19 + 0.15 * pulse + pixel;
	float vein = band(ribbon, width);
	float weight = band(r - 0.49 - 0.22 * pulse, 0.21);
	float glint = band(ribbon - 0.13, width * 0.27) * smoothstep(0.45, 0.97, pulse);
	return (vec3(1.34, 0.002, 0.032) * vein + vec3(0.38, 0.0004, 0.022)
		* band(ribbon, width * 2.4) + vec3(1.04, 0.075, 0.135) * glint) * weight;
}

vec3 flow(int kind, vec2 d, float a, float r, float t, float pixel, float hit) {
	float edge = smoothstep(0.353 - pixel, 0.39 + pixel, r);
	if (kind == 1) {
		return edge * burning_gas(a, r, t, pixel, hit);
	}
	if (kind == 2) {
		return ion_storm(d, r, t, pixel, hit);
	}
	if (kind == 3) {
		return ice_shear(a, r, t, pixel);
	}
	if (kind == 4) {
		return edge * toxic_eddy(a, r, t, pixel);
	}
	return edge * blood_stream(a, r, t, pixel);
}
