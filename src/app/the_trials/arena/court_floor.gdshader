shader_type spatial;

// One surface for the Crown's paving, its circular seal and the luminous
// threshold. Friendly spells and hostile ground warnings stay above it.
uniform sampler2D paving : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D seal : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform float radius;
uniform float fervor = 0.0;

varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

void fragment() {
	vec2 p = point / radius;
	float r = length(p);
	vec3 slate = texture(paving, vec2(0.498, 0.495) + p * 0.493).rgb;
	vec3 crest = texture(seal, 0.5 + p * 1.84).rgb;
	vec3 stone = mix(crest * 0.79, slate, smoothstep(0.235, 0.260, r));
	float grit = texture(grain, point * 0.26).g;
	float gold = smoothstep(0.007, 0.075, stone.r - stone.b);
	float rim = smoothstep(0.80, 1.0, r);
	vec3 tint = mix(vec3(0.87, 0.98, 1.38), vec3(1.59, 1.30, 0.92), gold);
	float line = 1.0 - smoothstep(0.003, 0.0065, abs(r - 0.994));
	float inlay = 1.0 - smoothstep(0.0007, 0.0025, abs(r - 0.853));
	vec3 edge_light = mix(vec3(0.38, 0.27, 0.9), vec3(0.94, 0.51, 0.29), fervor);
	ALBEDO = stone * tint * (0.90 + grit * 0.31) * (1.0 - rim * 0.4);
	ROUGHNESS = 0.78 - gold * 0.33;
	METALLIC = 0.06 + gold * 0.43;
	SPECULAR = 0.25;
	EMISSION = stone * (0.13 + gold * 0.38)
		+ edge_light * (line * (0.41 + fervor * 0.62) + inlay * 0.09 + 0.039 * rim * rim);
}
