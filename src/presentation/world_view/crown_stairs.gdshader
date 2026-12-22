shader_type spatial;
// Use the wall's ashlar at two scales. Each slab starts at its own offset
// in the quarried stone. UV holds distances in metres from the cut edges.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float half_width = 4.35;
varying vec3 world;
varying float across;

void vertex() {
	across = VERTEX.z;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz + world.y * vec2(0.28, 0.30);
	vec3 grain = texture(stone, p * 0.125 + UV2).rgb;
	vec3 fleck = texture(stone, p.yx * 0.55 + UV2).rgb;
	float veins = dot(grain, vec3(0.24, 0.64, 0.12));
	float wear = dot(fleck, vec3(0.24, 0.64, 0.12));
	float patina = clamp(0.55 + (veins - 0.39) * 3.2 + (wear - 0.39) * 1.35, 0.23, 1.04);
	float contact = smoothstep(0.014, 0.18 + 0.055 * wear, UV.x);
	float lip = 1.0 - smoothstep(0.037, 0.089 + 0.04 * wear, UV.y);
	// The footpath polishes the nosing. Leave the sheltered outer flags darker.
	float traffic = 1.0 - smoothstep(0.0, 0.98, abs(across) / half_width);
	float sheltered = smoothstep(0.2, 1.3, half_width - abs(across));
	// Lift the grain into the normal in view space, including on the cut faces.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float area = dot(dx, a);
	float height = veins * 0.052 + wear * 0.018;
	vec3 slope = sign(area) * (dFdx(height) * a + dFdy(height) * b);
	NORMAL = normalize(max(abs(area), 0.000001) * NORMAL - slope);
	float relief = 0.43 + 0.57 * contact + lip * (0.18 + traffic * 0.21);
	ALBEDO = COLOR.rgb * patina * relief * (0.73 + 0.27 * sheltered);
	ROUGHNESS = clamp(0.94 - wear * 0.31 - lip * 0.12 - 0.075 * traffic, 0.57, 0.9);
	SPECULAR = 0.25;
	EMISSION = ALBEDO * vec3(0.015, 0.014, 0.045);
}
