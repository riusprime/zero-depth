shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
uniform float strength = 1.0;
uniform float pitch_m = 26.0;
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
	vec2 p = mod(drift + 0.5 * pitch_m, pitch_m) - 0.5 * pitch_m;
	float r = length(p);
	float tide = 1.0 - smoothstep(1.0, 0.5 * pitch_m, r);
	// The distant nebula has no hard wrap. Keep the angular shear bounded
	// even on long runs. Only the two inner stream layers rotate as a whole.
	vec2 field = drift + spin(p, 1.86 * tide * tide) - p;
	float dark = texture(clouds, field * 0.029 - time_s * vec2(0.001, 0.002), 2.7).r;
	float smoke = texture(clouds, field.yx * 0.064 + time_s * vec2(-0.002, 0.002), 1.35).r;
	float ebb = 0.68 + 0.32 * sin(0.56 * time_s + field.x * 0.23 - field.y * 0.11);
	vec3 mist = vec3(0.00072, 0.00019, 0.0035);
	mist += vec3(0.018, 0.002, 0.057) * dark * dark * (0.32 + smoke * 0.61);
	mist += vec3(0.007, 0.001, 0.022) * smoke * (0.32 + 0.53 * ebb);
	mist *= 0.53 + 0.47 * strength;

	// The eye is cut into a broad moving disk. Streams narrow and brighten
	// toward the horizon, then vanish entirely under the lip of the lens.
	float t = 0.15 * time_s;
	float pull = 10.7 / (1.14 + r);
	vec2 q = spin(p, pull + t);
	vec2 fine = spin(p, 1.7 * pull + 0.62 * t);
	float vapour = texture(clouds, q * 0.071 + vec2(0.009 * time_s, 0.2), 0.7).r;
	float filaments = texture(clouds, fine * vec2(0.094, 0.046) - vec2(0.0, 0.075 * t), 0.38).r;
	float angle = atan(p.y, p.x + 0.00001);
	float wave = sin(3.0 * (angle + t) + 6.7 * log(0.55 + r) + 1.16 * vapour);
	float thread = 0.5 + 0.5 * sin(7.0 * (angle + t) + 14.3 * log(0.31 + r) + 1.7 * filaments);
	float stream = 0.5 + 0.5 * wave;
	float profile = 0.2 + 0.52 * stream * stream + 0.66 * thread * thread * thread;
	float eye = 1.47 + 0.018 * wave + 0.027 * filaments;
	float lens = exp2(-abs(r - eye - 0.14) * 6.9);
	float falloff = exp2(-max(0.0, r - eye) * 0.82) * tide;
	float backlight = 0.55 + 0.45 * sin(angle - 1.7 + 0.87 * sin(t));
	vec3 gas = vec3(0.139, 0.031, 0.335) * (0.055 + 1.66 * falloff);
	gas *= profile * (0.17 + 1.18 * vapour) * (0.27 + 1.08 * filaments) * tide * tide;
	gas += vec3(0.24, 0.077, 0.51) * stream * falloff * (0.19 + 0.79 * vapour);
	gas += vec3(0.65, 0.27, 0.94) * lens * (0.43 + 0.47 * backlight + 0.18 * wave);
	float horizon = smoothstep(eye - 0.085, eye + 0.18, r);
	ALBEDO = horizon * (mist + gas * (0.24 + 0.76 * strength));
}
