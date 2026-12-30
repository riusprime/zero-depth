shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, shadows_disabled;

// A crown of cut prisms unfolds, sheds its points, then winds into the
// existing device. No screen read. The floor is sampled by the light.
uniform float phase : hint_range(0.0, 1.0);
uniform vec4 hue : source_color;
uniform float span;
uniform float density;
varying vec3 tint;
varying float strength;

void vertex() {
	float n = UV2.x;
	float group = UV2.y;
	float seed = fract(n * 18.137);
	float hand = group > 0.5 ? -1.0 : 1.0;
	float t = clamp((phase - seed * 0.105) * 1.13, 0.0, 1.0);
	float rot = n * TAU + hand * (1.0 - pow(1.0 - t, 3.0)) * (group > 1.5 ? 2.45 : 0.86);
	vec3 side = vec3(cos(rot), 0.0, sin(rot));
	vec3 up = vec3(0, 1, 0);
	vec3 across = vec3(side.z, 0.0, -side.x);
	float open = smoothstep(0.0, 0.42, t);
	float vanish = smoothstep(0.49, 1.0, t);
	float lift = 4.0 * t * (1.0 - t);
	float height = (0.21 + 0.82 * seed) * (1.0 + 0.46 * open) * lift;
	float dist = span * (0.81 + open * 0.53 - vanish * 0.75);
	float w = span * (0.12 + 0.048 * seed) * lift;
	vec3 center = side * dist + up * (0.014 + height * 0.43);
	vec3 pivot = up * height + side * (0.45 * open - 0.54 * vanish);
	if (group > 1.5) {
		// Thin crystal splinters ride a spiral into the vertical beam.
		center = side * (dist + span * 0.39 * seed) + up * (0.075 + (2.4 + 0.96 * seed) * t);
		pivot = up * lift * (0.1 + 0.25 * seed) - across * 0.12 * lift;
		w *= 0.22;
		if (fract(n * 51.1) > density) { w = 0.0; }
	} else if (group > 0.5) {
		// Scalloped second lip skimming the floor in the other direction.
		center = side * span * (0.59 + open * 0.79 + vanish * 0.16) + up * (0.095 + 0.08 * lift);
		pivot = across * (0.45 * span * lift) - up * (0.085 * lift);
		across = up;
		w *= 0.54;
	}
	strength = min(1.0, 3.0 * lift) * (1.0 - vanish * 0.76);
	tint = mix(hue.rgb, vec3(1.0, 0.96, 0.9), 0.37 * UV.x + 0.15 * seed);
	tint *= (0.72 + 1.62 * UV.y) * (1.0 + 0.44 * lift);
	VERTEX = center + side * VERTEX.x * w + across * VERTEX.z * w + pivot * VERTEX.y;
}

void fragment() {
	ALBEDO = tint;
	ALPHA = strength * (0.83 - 0.46 * UV.x);
}
