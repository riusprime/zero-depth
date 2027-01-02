shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;

uniform float progress : hint_range(0, 1);
uniform float clock;
uniform bool inside;

float band(float r, float d, float width) {
	return 1.0 - smoothstep(width, width + max(0.002, fwidth(r)), abs(r - d));
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.24;
	float r = length(p);
	float a = atan(p.x, -p.y);
	float u = fract(a / TAU + 1.0);
	float filled = 1.0 - step(progress, u);
	float breath = 0.5 + 0.5 * sin(clock * 2.7);
	float seg = abs(fract(24.0 * u + 0.5) - 0.5);
	float bars = smoothstep(0.03, 0.07, seg) * band(r, 0.946, 0.027);
	float d = abs(fract(8.0 * u + 0.5) - 0.5) * 0.58 + abs(r - 0.825);
	float gems = band(d, 0.051, 0.006);
	float arc = band(r, 1.0, 0.006) + band(r, 0.89, 0.003);
	float ripple = pow(0.5 + 0.5 * cos(r * 26.0 + clock * 3.8 + 0.4 * sin(a * 6.0)), 4.0);
	float veil = (0.055 + 0.14 * ripple) * smoothstep(0.14, 0.89, r) * (1.0 - smoothstep(0.89, 1.0, r));
	float bloom = exp(-abs(r - 0.96) * 17.0);
	float head = exp(-length(p - vec2(sin(progress * TAU), -cos(progress * TAU)) * 0.95) * 16.0);
	vec3 tint = inside ? vec3(1.0, 0.42, 0.046) : vec3(0.55, 0.37, 0.21);
	vec3 ink = tint * (arc * 0.82 + bars * 0.24 + gems * 0.7 + veil + bloom * (0.12 + breath * 0.08));
	ink += mix(tint, vec3(1.0, 0.87, 0.45), 0.45) * filled * (bars + 0.4 * bloom + gems);
	ink += vec3(1.0, 0.94, 0.70) * (head * 1.8 + 0.2 * gems);
	// Feather to zero before the plane boundary, even under bloom.
	ALBEDO = ink * (1.0 - smoothstep(1.005, 1.115, r));
	ALPHA = 1.0;
}
