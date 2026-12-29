shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, unshaded;

// The pressure crest bends up at the leading edge. Animate the soot and hot
// pockets from each instance's lifetime so hit stop, skip and pause agree.
uniform bool ash = false;
varying vec3 local;
varying float near_lip;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.103, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float pockets(vec3 p) {
	vec3 i = floor(p);
	vec3 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	vec4 d = vec4(0.0, 1.0, 0.0, 1.0);
	return mix(
		mix(mix(hash31(i), hash31(i + d.yxx), u.x),
			mix(hash31(i + d.xyx), hash31(i + d.yyx), u.x), u.y),
		mix(mix(hash31(i + d.xxy), hash31(i + d.yxy), u.x),
			mix(hash31(i + d.xyy), hash31(i + d.yyy), u.x), u.y), u.z);
}

void vertex() {
	local = VERTEX;
	near_lip = 0.0;
	if (!ash) {
		// Lower only the lip between the camera and the target. An enemy
		// winding up in the blast must keep its feet and floor tell visible.
		vec3 side = mat3(MODELVIEW_MATRIX) * vec3(local.x, 0.0, local.z);
		near_lip = smoothstep(-0.15, 0.60, side.z / max(length(side), 0.001));
		VERTEX.y *= 1.0 - 0.69 * near_lip;
	}
}

void fragment() {
	float life = clamp(COLOR.a, 0.0, 1.0);
	float age = 1.0 - life;
	float edge = 1.0 - abs(dot(VIEW, NORMAL));
	vec3 curl = local * vec3(4.0, 3.2, 4.0) + vec3(age * 0.77, -age * 2.7, age * 0.93);
	float veins = pockets(curl);
	float grain = pockets(curl * 2.64 + vec3(veins, age, veins));
	float noise = veins * 0.62 + grain * 0.38;
	if (ash) {
		float core = 1.0 - smoothstep(0.15, 0.57, length(local * vec3(0.87, 1.1, 1.1)));
		float hot = smoothstep(0.23, 0.69, life) * (noise * 0.92 + 0.28);
		ALBEDO = mix(vec3(0.104, 0.056, 0.074), vec3(2.94, 0.63, 0.045), hot);
		ALPHA = (0.16 + 0.55 * core) * (0.41 + 0.56 * noise) * (1.0 - 0.67 * edge) * smoothstep(0.0, 0.23, life);
	} else {
		float r = length(local.xz);
		float lift = local.y + (noise - 0.5) * 0.53;
		float flare = smoothstep(0.22, 0.80, noise + 0.19 * life - lift * 0.72);
		float ridge = 1.0 - smoothstep(0.02, 0.18, abs(r - 0.91 + 0.08 * (noise - 0.5)));
		float fleck = smoothstep(0.58, 0.78, grain + edge * 0.18);
		float t = clamp(0.7 * flare + 0.36 * ridge + 0.12 * fleck, 0.0, 1.0);
		vec3 ember = mix(vec3(0.60, 0.038, 0.004), vec3(2.54, 0.42, 0.015), t);
		ember = mix(ember, vec3(3.35, 1.57, 0.23), smoothstep(0.58, 1.0, t));
		ALBEDO = ember * (0.6 + life * 0.4);
		float holes = smoothstep(0.08, 0.50, noise + life * 0.11 - lift * 0.53 - age * 0.12);
		float toes = smoothstep(0.46, 0.76, r) * (1.0 - smoothstep(0.93, 1.0, r));
		ALPHA = holes * (0.17 + 0.30 * t + 0.22 * ridge) * smoothstep(0.0, 0.63, life)
			* (1.0 - 0.30 * near_lip) * (0.47 + 0.53 * toes);
	}
}
