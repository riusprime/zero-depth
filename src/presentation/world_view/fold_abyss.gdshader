shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
uniform float strength = 1.0;
uniform float pitch_m = 28.0;
uniform vec2 focus = vec2(0.0);
varying vec2 drift;

void vertex() {
	drift = VERTEX.xz + focus;
}

vec2 spin(vec2 p, float theta) {
	float s = sin(theta);
	float c = cos(theta);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	// Keep the outer vapour continuous across the space between gravity wells.
	vec2 p = mod(drift + 0.5 * pitch_m, pitch_m) - 0.5 * pitch_m;
	float r = length(p);
	float tide = 1.0 - smoothstep(1.0, 0.5 * pitch_m, r);
	float shear = (0.17 * time_s + 6.2 / (0.65 + r)) * tide;
	vec2 q = spin(p, shear);
	vec2 field = drift + q - p;
	float dark = texture(clouds, field * 0.021 - time_s * vec2(0.002, 0.004), 3.1).r;
	float smoke = texture(clouds, field.yx * 0.048 + time_s * vec2(-0.0024, 0.003), 2.75).r;
	vec2 wisps = spin(q, 4.1 / (0.53 + r) + 0.06 * time_s);
	float vapour = texture(clouds, wisps * 0.053 + vec2(0.024 * time_s, 0.0), 0.75).r;
	float ebb = 0.63 + 0.37 * sin(0.76 * time_s + field.x * 0.22 - field.y * 0.16);
	vec3 mist = vec3(0.009, 0.002, 0.028);
	mist += vec3(0.058, 0.012, 0.15) * dark * dark * (0.52 + smoke * 0.34);
	mist += vec3(0.03, 0.007, 0.092) * smoke * (0.32 + 0.44 * ebb);
	mist *= 0.34 + 0.66 * strength;

	// Moving highlights follow bent lanes. A bright thread around the horizon
	// separates the near-black center from the slowly rotating streams.
	float angle = atan(q.y, q.x + 0.00001);
	float wave = sin(3.0 * angle + 5.3 * log(0.6 + r) + 0.4 * time_s + 0.67 * dark);
	float stream = 0.5 + 0.5 * wave;
	float core = 1.57 + 0.052 * wave + 0.074 * dark;
	float lens = 1.0 - smoothstep(0.0, 0.17, abs(r - core - 0.14));
	float horizon = smoothstep(core - 0.18, core + 0.54, r);
	vec3 gas = vec3(0.212, 0.047, 0.57) * (0.23 + 0.77 * stream);
	gas += vec3(0.54, 0.27, 0.87) * pow(stream, 7.0) * (0.18 + 0.82 * vapour);
	gas *= (0.22 + 0.88 * vapour) * (0.59 + 0.41 * ebb);
	vec3 space = mix(vec3(0.001, 0.00015, 0.0038), mist + gas * tide * tide * strength, horizon);
	space += vec3(0.35, 0.11, 0.67) * lens * (0.21 + stream * 0.79) * strength;
	ALBEDO = space;
}
