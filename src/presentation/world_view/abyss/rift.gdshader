shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
varying flat vec4 spec;
varying vec3 local;

void vertex() {
	spec = INSTANCE_CUSTOM;
	local = VERTEX;
	float phi = atan(local.y, local.x + 0.0001);
	VERTEX.xy *= 1.0 + 0.051 * sin(5.0 * phi + time_s * 1.2 + spec.x);
}

void fragment() {
	vec2 p = local.xy;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float rot = a + 5.3*r - time_s * 1.93;
	vec2 flow = vec2(cos(rot),sin(rot)) * r;
	float ash = texture(clouds, flow * 0.53 + 0.4).g;
	float edge = r + 0.092 * (ash - 0.5);
	float fire = exp2(-abs(edge-0.8)*14.0) + 1.43 * exp2(-abs(edge-0.91)*67.0);
	float helix = pow(0.5+0.5*sin(2.0*rot+ash*6.2),4.0);
	vec3 tone = mix(vec3(1.42,0.18,2.4),vec3(2.37,0.54,0.045),spec.y);
	vec3 ribbon = tone * fire * (0.33 + 0.48*helix + ash*0.52);
	vec3 strands = tone * (0.062 + 0.17*helix) * smoothstep(0.51,0.83,r);
	// Backlight the figures in the tear just before their spawn. Each
	// repeated cell holds a head, pointed shoulders and two glowing eyes.
	float show = smoothstep(0.25, 0.81, spec.z) * (1.0 - smoothstep(0.93, 1.0, spec.z));
	vec2 q = vec2(p.x / 1.26 + 0.5, p.y + 0.31 * (1.0 - show));
	q.x = (fract(q.x * spec.w) - 0.5) * 2.0;
	float skull = length((q - vec2(0.0, 0.17)) * vec2(2.36, 4.5));
	float cloak = abs(q.x) + 1.9 * abs(q.y + 0.32);
	float shadow = 1.0 - smoothstep(0.92, 1.0, min(skull, cloak));
	float eyes = length((abs(q.x) - 0.17) * vec2(10.0, 0.0) + vec2(0.0, 28.0 * (q.y - 0.16)));
	float glow = 0.24 * (1.0 - shadow) + 0.9 * (1.0 - smoothstep(0.15, 1.0, eyes));
	float inner = show * (1.0 - smoothstep(0.54, 0.69, r));
	ALBEDO = vec3(0.008,0.002,0.022) + (ribbon+strands) * (0.55 + spec.z * 0.94)
		+ tone * glow * inner;
}
