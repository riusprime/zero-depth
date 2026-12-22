shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

// x = individual phase, y = brightness, z = body tint. The crowd's
// movement stays on the GPU even with a full gallery.
uniform float fervor = 0.0;
uniform float motion = 1.0;
uniform vec3 shade_a;
uniform vec3 shade_b;
varying float energy;
varying vec3 light_tint;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float t = TIME * motion;
	float lift = smoothstep(0.0, 0.91, fervor - 0.08 * sin(phase));
	float bob = sin(t * 1.37 + phase);
	float hem = 1.0 - smoothstep(0.0, 0.54, VERTEX.y);
	VERTEX.y += motion * (0.092 * bob + lift * (0.44 + 0.05 * sin(phase)));
	VERTEX.x += motion * hem * (0.085 + lift * 0.14) * sin(t * 2.1 + phase);
	energy = INSTANCE_CUSTOM.y * (0.86 + 0.14 * bob) * (1.0 + lift * 1.3);
	vec3 cold = mix(shade_a, shade_b, INSTANCE_CUSTOM.z);
	light_tint = mix(cold, vec3(1.0, 0.67, 0.36), lift * lift);
}

void fragment() {
	ALBEDO = energy * (COLOR.rgb + UV.x * light_tint);
}
