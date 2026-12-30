shader_type spatial;
render_mode unshaded, cull_back, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

// A tapered volume below the playable plane. Its radial normal is shared by
// adjacent faces to let the glow disperse at the silhouette, even from above.
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
uniform float strength = 1.0;
varying vec3 radial;
varying vec3 local;
varying vec2 phase;

void vertex() {
	local = VERTEX;
	radial = MODELVIEW_NORMAL_MATRIX * vec3(VERTEX.x, 0.0, VERTEX.z);
	phase = MODEL_MATRIX[3].xz * vec2(0.137, 0.181);
}

void fragment() {
	vec3 n = normalize(radial);
	float face = clamp(dot(n, VIEW) * 1.24, 0.0, 1.0);
	float h = clamp(1.0 + local.y * 0.125, 0.0, 1.0);
	float t = time_s * 0.061;
	float u = dot(local.xz, vec2(0.223, -0.164)) + 0.12 * h * (1.0 - h);
	float drift = texture(clouds, phase + vec2(u * 0.55, h * 0.29 - t * 0.7), 2.3).r;
	vec2 current = vec2(u * 1.65 + drift * 0.068, h * 0.23 - 1.33 * t);
	float split = texture(clouds, current + phase.yx, 1.57).r;
	float tip = smoothstep(0.0, 0.33, h) * (1.0 - smoothstep(0.69, 0.98, h + 0.10 * split));
	float haze = tip * face * face * (0.44 + 0.63 * drift);
	float shaft = pow(face, 4.0) * (0.42 + 0.86 * split);
	float sparks = smoothstep(0.54, 0.85, drift * 0.51 + split * 0.66);
	float ebb = 0.81 + 0.19 * sin(phase.x * 9.0 + 1.13 * time_s);
	vec3 light = vec3(0.34, 0.041, 0.96) * (0.57 + 0.76 * drift);
	light += vec3(0.56, 0.16, 0.92) * shaft * (0.9 + 1.96 * sparks);
	ALBEDO = light * ebb;
	ALPHA = haze * strength * 0.205;
}
