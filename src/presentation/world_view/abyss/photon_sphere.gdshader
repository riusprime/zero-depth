shader_type spatial;
render_mode blend_add, cull_back, unshaded, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 furnace = vec4(0.0);
uniform float bright = 1.0;
const float SHELL = 1.54;

void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float r = sqrt(max(0.0, 1.0 - f * f)) * SHELL;
	float d = abs(r - 1.005);
	float angle = atan(NORMAL.y, NORMAL.x + 0.0001);
	float t = furnace.x;
	float local = sin(angle * 3.0 + t - r * 5.3) * sin(angle * 2.0 - t * 1.62 + r * 1.79);
	float corona = exp2(-d * 4.9) * (0.097 + 0.081 * local);
	float inner = exp2(-d * 18.8) * (0.48 + 0.23 * local);
	float lip = exp2(-d * 103.0) * 1.27;
	float lensed = sin(angle * 6.0 - d * 26.0 + t * 1.61);
	float arc = exp2(-abs(d - 0.078 - 0.03 * local) * 101.0) * max(0.0, lensed);
	float opacity = 1.0 - smoothstep(1.2, 1.53, r);
	opacity *= smoothstep(0.79, 0.97, r);
	vec3 color = vec3(0.55,0.091,1.14) * (corona + inner);
	color += vec3(1.36,0.72,1.98) * (lip + arc * 0.17);
	color += vec3(0.91,0.38,0.052) * (corona + inner) * furnace.z;
	ALBEDO = color * (1.0 + furnace.y + furnace.w * 0.33) * bright;
	ALPHA = opacity;
}
