shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
varying vec3 stream;
varying flat vec4 spec;

void vertex() {
	// Cylindrical coordinates sweep the whole strand. INSTANCE_CUSTOM carries
	// phase, gold fraction, brilliance and outer radius in metres.
	spec = INSTANCE_CUSTOM;
	float phase = spec.x;
	float u = VERTEX.y + 0.5;
	vec2 spoke = normalize(VERTEX.xz);
	float y = sin(3.14159265 * u);
	float t = time_s;
	float braid = 8.5 * u - 1.53 * t + phase;
	vec2 lateral = vec2(0.39 * sin(phase + 5.2 * u + 0.23 * t), 0.48 * cos(4.5 * u - phase + 0.22 * t));
	lateral += 0.056 * vec2(sin(braid), cos(braid));
	lateral *= y * min(1.0, spec.w * 4.2);
	VERTEX.xz = lateral + spoke * spec.w * (0.32 + y * 0.68);
	VERTEX.y = u;
	stream = vec3(u, spoke.xy);
}

void fragment() {
	float u = stream.x;
	float t = time_s;
	vec2 p = normalize(stream.yz);
	float side = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float phase = u * 9.41 - t * 1.71 + spec.x;
	float corrugation = 0.45 * p.x + 0.8 * p.y;
	float strand = sin(1.6 * phase) * p.y + cos(1.6 * phase) * p.x;
	float second = sin(phase * 2.3) * p.y + cos(phase * 2.3) * p.x;
	vec2 flow = vec2(u * 2.47 - t * 0.91, corrugation * 0.41 + spec.x);
	float gas = texture(clouds, flow).r;
	float n = 0.29 * gas + 0.041 * sin(12.0 * u - t);
	float ridge = exp2(-abs(strand + n) * 13.0) + 0.48 * exp2(-abs(second - n) * 18.0);
	float path = 0.57 + 0.43 * sin(phase * 1.42 - t * 5.13);
	float rim = exp2(-side * 7.5);
	float fog = exp2(-side * 2.19) * (0.09 + 0.29 * gas);
	float light = ridge * (0.32 + 0.87 * path) + 0.28 * rim + fog;
	vec3 color = mix(vec3(0.43,0.07,0.84),vec3(1.41,0.61,0.035),spec.y);
	ALBEDO = color * light + vec3(1.0,0.79,1.14) * light * light * 0.23;
	ALPHA = spec.z * (0.36 + 0.64 * (1.0 - side * side));
}
