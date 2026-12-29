shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// A recessed volume under the individual pavers. The streams appear only
// along the broken faces, through the joints and in recently vacated slots.
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
uniform bool bottom = false;
uniform float tension = 0.0;
uniform float dark = 0.0;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	if (!bottom && r < 0.459) {
		discard;
	}
	float t = time_s;
	float phase = r * 2.23 + 0.087 * t;
	float c = cos(phase);
	float s = sin(phase);
	vec2 spun = vec2(q.x*c - q.y*s, q.x*s + q.y*c);
	float live = smoothstep(0.0, 0.77, tension);
	vec3 gas = texture(clouds, 1.78 * spun - vec2(t*0.063, t*0.038)).rgb;
	float a = atan(q.y, q.x + 0.00001);
	float eddy = a * 4.0 + r * 15.1 + (gas.x - 0.5) * 3.32 + t * 1.83;
	float seam = exp2(-abs(sin(eddy)) * 11.0);
	float veil = pow(0.5 + 0.5 * cos(eddy * 2.0), 2.0);
	float foot = 1.0 - smoothstep(0.39, 0.89, r);
	float exposure = (0.39 + 0.61 * foot) * (1.0 + tension * 0.80);
	vec3 deep = vec3(0.009, 0.002, 0.025);
	vec3 sheen = mix(vec3(0.14, 0.017, 0.38), vec3(0.43, 0.038, 0.56), live);
	float roil = gas.b * (0.33 + 0.37 * veil) + seam * (0.18 + gas.r * 0.32);
	ALBEDO = deep + sheen * roil * exposure * (0.88 - dark * 0.72);
	if (bottom) {
		float far_glow = smoothstep(0.29,0.73,r) * (0.41 + 0.59 * gas.g);
		ALBEDO = vec3(0.00061, 0.00019, 0.0017) + vec3(0.015,0.0004,0.039)*far_glow;
	}
}
