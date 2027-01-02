shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Sim seconds freeze with gameplay. Every position gets an independent phase.
uniform float ember_time = 0.0;
varying float phase;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise_at(vec2 p) {
	vec2 i = floor(p);
	vec2 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), u.x), u.y);
}

void vertex() {
	phase = hash21(MODEL_MATRIX[3].xz) * TAU;
}

void fragment() {
	// Match the red tips and orange core of status_burn. Keep the hero's
	// soft, broken edge rather than drawing a hostile warning ring.
	vec3 coal = vec3(0.076, 0.014, 0.006);
	vec3 ember = vec3(1.34, 0.045, 0.002);
	vec2 p = UV * 2.0 - 1.0;
	float now = ember_time + phase;
	float curl = noise_at(p * 3.5 + vec2(sin(now * 0.56), cos(now * 0.42)) * 0.45);
	float ash = noise_at(p * 8.0 + vec2(curl, phase));
	float fleck = noise_at(p * 19.0 - vec2(curl, 0.28 * now));
	float heat = 0.57 * ash + 0.32 * curl + 0.11 * fleck;
	float radius = length(p) + 0.14 * (ash - 0.5) + 0.08 * (fleck - 0.5);
	float still_hot = 1.0 - smoothstep(0.52, 0.92, radius);
	float fissure = 1.0 - smoothstep(0.018, 0.077, abs(heat - 0.51));
	float chips = smoothstep(0.57, 0.82, heat);
	// The cracks carry the same ground-safe tint as a plain Fire patch.
	vec3 tint = mix(coal, COLOR.rgb, (0.42 * fissure + 0.31 * chips) * still_hot);
	tint += ember * (0.16 + 0.15 * curl) * still_hot;
	float opacity = (1.0 - smoothstep(0.73, 1.0, radius)) * (0.64 + 0.16 * fissure);
	ALBEDO = tint;
	ALPHA = opacity * COLOR.a;
}
