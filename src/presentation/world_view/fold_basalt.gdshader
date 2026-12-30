shader_type spatial;
render_mode diffuse_lambert;

uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
uniform float strength = 1.0;
varying vec3 stone;
varying float underside;
varying vec3 split;

void vertex() {
	stone = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	underside = max(0.0, -normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
	// The upper facets and cap of a suspended boulder share one local
	// fracture across the faces. The small loose stones carry a shared phase on every vertex.
	split = vec3(VERTEX.xz + VERTEX.y * vec2(0.28, 0.17), step(2.0, UV.y));
	UV.y -= 2.0 * split.z;
	if (UV.y < -0.5) {
		VERTEX.y += sin(time_s * 1.58 - UV.y) * 0.058;
		UV.y = 0.36;
	}
}

void fragment() {
	vec2 xz = stone.xz + stone.y * vec2(0.39, 0.81);
	float grain = texture(patina, xz * 0.29).g;
	float fine = texture(patina, xz.yx * 1.38).g;
	float wear = clamp(0.46 + (grain - 0.651) * 13.5 + (fine - 0.651) * 8.5, 0.0, 1.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float depth = smoothstep(0.0, 9.5, -stone.y);
	float ebb = 0.67 + 0.33 * sin(1.25 * time_s + dot(stone, vec3(0.27, 0.13, 0.17)));
	float exposed = smoothstep(-1.5, 0.0, stone.y);
	vec3 basalt = COLOR.rgb * (0.65 + (wear - 0.28) * (0.27 + 0.51 * exposed));
	ALBEDO = basalt * (1.0 - 0.8 * depth);
	METALLIC = UV.y;
	ROUGHNESS = 0.76 - 0.26 * UV.y - 0.12 * wear;
	// Pale reflected light catches worn corners. Vertical faces take the upward
	// wash from the abyss but retain enough shadow to separate the ledges.
	vec3 violet = vec3(0.35, 0.062, 0.74);
	float rim = edge * (0.058 + 0.07 * wear) * (0.5 + 0.5 * UV.y);
	EMISSION = basalt * (0.09 + UV.x * (0.55 + 0.65 * ebb) * strength);
	EMISSION += violet * (rim + depth * 0.012 + depth * UV.y * ebb * 0.043 * strength);
	// An upward shaft catches thin spire tips. The stepped haze softens
	// distant faces without lifting their unlit side above mid-violet.
	float shaft = max(0.0, sin(stone.x * 0.64 + stone.z * 0.51) * 0.7 + 0.3);
	EMISSION += vec3(0.31, 0.12, 0.53) * shaft * depth * (0.045 + 0.076 * ebb * strength);
	float relief = smoothstep(0.36, 2.64, -stone.y);
	float glow = shaft * shaft * shaft * (0.18 + 0.82 * ebb);
	EMISSION += vec3(0.315, 0.069, 0.85) * relief * (0.009 + 0.15 * glow) * strength;
	// Chips, broken stair lips and raw lower facets catch light from below.
	// Keep every silhouette above the walk plane on the quiet stone palette.
	float submerged = smoothstep(0.16, 1.03, -stone.y);
	float glass = smoothstep(0.18, 0.41, COLOR.r) * smoothstep(0.30, 0.46, UV.y);
	float wash = submerged * (0.32 + 0.68 * ebb) * (0.51 + 0.49 * shaft) * strength;
	EMISSION += vec3(0.61, 0.12, 1.38) * wash * (0.49 * glass + 0.094 * underside);
	if (split.z > 0.5) {
		// A torn lip and two narrow returns, fixed to the local rock.
		float z = split.y;
		vec2 zig = abs(fract(z * vec2(1.63, 3.42)) - 0.5);
		float d = split.x + dot(zig, vec2(0.47, 0.18)) - 0.16 - z * 0.31;
		float bank = min(abs(d), abs(d - max(0.0, z + 0.36) * 0.68));
		float tear = exp2(-bank * 13.0) * 0.21 + exp2(-bank * 75.0) * 1.4;
		EMISSION += vec3(0.73, 0.17, 1.09) * tear * strength * ebb;
	}
	// COVER_FADE
}
