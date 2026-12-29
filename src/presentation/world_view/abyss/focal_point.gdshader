shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled, blend_add;

uniform float time_s = 0.0;
varying flat vec4 spec;

void vertex() {
	spec = INSTANCE_CUSTOM;
}

void fragment() {
	float dot_view = abs(dot(NORMAL, VIEW));
	float r = sqrt(max(0.0, 1.0 - dot_view*dot_view));
	float l = atan(NORMAL.y + 0.00001, NORMAL.x + 0.00001);
	float t = time_s;
	float h = pow(abs(cos(l * 3.0 - t * 0.58)), 22.0);
	float flare = exp2(-abs(r - 0.54 + 0.017 * sin(t * 4.1 + 5.0 * l)) * 29.0);
	float white = exp2(-r * r * 14.0) * (2.31 + spec.z * 0.97);
	float rays = h * 0.74 + flare * 0.32;
	float gas = exp2(-r * 3.76) * 1.63;
	vec3 edge = mix(vec3(0.58,0.12,1.58), vec3(1.43,0.31,0.16), spec.y * 0.69);
	ALBEDO = (vec3(2.2,1.94,2.4) * white + edge * (rays + gas)) * spec.x;
	ALPHA = 1.0 - smoothstep(0.29, 0.99, r);
}
