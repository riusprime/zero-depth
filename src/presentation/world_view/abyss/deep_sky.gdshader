shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// Drift much more slowly than the forward masonry to establish depth.
// Violet bounce light catches the undersides of the suspended foundations.
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform vec2 center;
uniform float radius;
uniform float time_s = 0.0;
uniform float tension = 0.0;
varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = (world_point - center) / radius;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float t = time_s * 0.069;
	float flow = 0.21 + 0.14 * cos(a*3.0 - t);
	float ring = r - flow - 0.83;
	float n = texture(clouds, p * 0.91 + t * vec2(-0.02,0.041)).r;
	float fringe = exp2(-abs(ring + (n-0.5)*0.84) * 6.2) * n * n;
	float sparkle = pow(max(0.0,cos(a * 31.0 - r * 31.0 + t)),6.0) * 0.29;
	float sun = fringe * (0.17 + sparkle) * (1.0 + tension * 0.51);
	vec3 tone = mix(vec3(0.11,0.012,0.35), vec3(0.28,0.026,0.38), n * n);
	ALBEDO = vec3(0.0021,0.00071,0.0058) + tone * sun;
}
