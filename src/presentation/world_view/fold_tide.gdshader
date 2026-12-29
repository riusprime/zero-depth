shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float time_s = 0.0;
uniform float strength = 1.0;
uniform float pitch_m = 26.0;
uniform vec2 focus = vec2(0.0);
varying vec3 tint;

void vertex() {
	// Nine copies of the same volume cover the orthographic view, wrapping
	// exactly one cell at a time. Airborne debris never reaches the walk plane.
	vec2 origin = mod(focus + pitch_m * 0.5, pitch_m) - pitch_m * 0.5;
	float seed = UV.x;
	float dust = step(0.5, UV.y);
	float t = fract(seed + time_s * (0.046 + 0.049 * fract(13.13 * seed)));
	float fade = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.83, 1.0, t));
	float progress = 0.18 * t + 0.82 * t * t;
	float radius = mix(11.8, 1.53, progress);
	float theta = seed * 171.2 - progress * (3.4 + 0.9 * t);
	vec2 arm = vec2(cos(theta), sin(theta));
	float high = mix(5.1 * (1.0 - progress), t * 7.7, dust);
	vec3 turn = VERTEX;
	turn.xz = turn.x * arm + turn.z * vec2(-arm.y, arm.x);
	turn.z *= 1.0 + progress;
	VERTEX = turn * fade * (0.4 + strength * 0.6);
	VERTEX += vec3(arm.x * radius - origin.x, high + 0.2, arm.y * radius - origin.y);
	float glint = max(0.0, dot(NORMAL, normalize(vec3(arm.x, 0.55, arm.y))));
	vec3 rock = vec3(0.012, 0.002, 0.022) + vec3(0.086, 0.026, 0.21) * glint;
	rock += vec3(0.28, 0.071, 0.57) * smoothstep(0.7, 0.88, glint);
	tint = mix(rock, vec3(1.56, 1.12, 1.84), dust) * strength;
}

void fragment() {
	ALBEDO = tint;
}
