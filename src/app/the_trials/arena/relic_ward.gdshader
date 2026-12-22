shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec4 hue : source_color = vec4(1.0);
uniform float focus = 0.0;
uniform float time = 0.0;
uniform bool floor_ring = false;
uniform bool motes = true;

float line(float d, float half_width) {
	return 1.0 - smoothstep(half_width, half_width + 0.012, abs(d));
}

float sigil(vec2 p, float r) {
	// Split radial marks, eight gilded tips and a second ring on approach.
	float a = atan(p.y, p.x) + 0.07 * time;
	float foot = line(r - 0.68, 0.004) + 0.55 * line(r - 0.637, 0.003);
	float cut = step(0.22, abs(sin(a * 4.0)));
	float rays = line(sin(a * 32.0), 0.11) * line(r - 0.727, 0.019);
	float theta = mod(a + PI / 8.0, PI / 4.0) - PI / 8.0;
	vec2 q = vec2(cos(theta), sin(theta)) * r - vec2(0.70, 0.0);
	float diamond = abs(q.x) + 2.0 * abs(q.y);
	float gem = line(diamond - 0.106, 0.004) + (1.0 - smoothstep(0.025, 0.043, diamond));
	return (foot * cut + gem) * (0.50 + 0.42 * focus) +
		(rays + line(r - 0.828, 0.004)) * focus * 0.55;
}

float aura(vec2 p, float r) {
	float nimbus = max(0.0, 1.0 - r);
	float mist = nimbus * nimbus * (0.47 + focus * 0.38);
	if (motes) {
		// Tiny rising diamonds stay behind the solid relic and below its label.
		vec2 q = p * vec2(5.5, 3.0);
		float phase = fract(sin(floor(q.x) * 51.29 + 0.77) * 284.74);
		q.y += time * (0.41 + 0.25 * phase) + phase;
		vec2 shard = abs(fract(q) - 0.5);
		float dust = 1.0 - smoothstep(0.018, 0.10, shard.x + 0.8 * shard.y);
		mist += dust * nimbus * (1.08 + focus);
	}
	return mist;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float alpha = floor_ring ? sigil(p, r) : aura(p, r);
	ALBEDO = hue.rgb * (1.15 + focus * 0.42);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
