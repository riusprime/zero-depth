shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled, blend_add;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float time_s = 0.0;
varying vec3 stream;
varying flat vec4 spec;

void vertex() {
	spec = INSTANCE_CUSTOM; // half-width, layer, charge, feed to emitter
	float layer = spec.y;
	float u = VERTEX.y + 0.5;
	vec2 spoke = normalize(VERTEX.xz);
	float guide = spec.w;
	float bow = sin(PI * u);
	float t = time_s;
	float phase = u * mix(21.3, 5.2, guide) - t * 7.24;
	float wave = sin(phase + sin(phase * 2.71) * 0.23);
	vec2 jitter = vec2(cos(phase * 0.48), wave) * bow * 0.04;
	float radius = 0.29 + wave * 0.04;
	vec2 center = jitter;
	if (layer > 0.5) {
		radius = 1.07 + 0.07 * sin(phase * 0.57);
	}
	if (layer > 1.5) {
		float turn = phase * (layer < 2.5 ? 0.85 : -1.32) + layer;
		center += vec2(cos(turn),sin(turn)) * bow * (0.73 + wave * 0.14);
		radius = 0.29 + 0.069 * wave;
	}
	// Touch the heart in a curved arc, converging at the emitter.
	if (guide > 0.5) {
		center.y += 0.47 * bow;
		radius *= mix(1.38,0.82,u);
	}
	VERTEX.xz = (center + spoke * radius) * spec.x;
	VERTEX.y = u;
	stream = vec3(u, spoke);
}

void fragment() {
	float u = stream.x;
	vec2 p = normalize(stream.yz);
	float t = time_s;
	float path = u * mix(1.0, 0.22, spec.w);
	float side = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float phase = path * 19.0 - 8.82 * t;
	float helix = dot(p, vec2(cos(phase), sin(phase)));
	float rapid = dot(p, vec2(cos(phase * 1.46), sin(phase * 1.46)));
	float puff = texture(clouds, vec2(path * 2.78 - t * 1.08, dot(p,vec2(0.36,0.28)))).r;
	float crackle = exp2(-abs(helix + puff * 0.17) * 12.0);
	float hot = 0.5 + 0.5 * sin(phase * 1.56 - 4.77 * t);
	float fire = exp2(-side * 6.84);
	vec3 violet = vec3(0.59, 0.069, 1.46);
	vec3 frost = vec3(1.91, 1.29, 2.13);
	vec3 white = vec3(2.07, 1.94, 2.42);
	vec3 core = mix(frost, white, fire) * (1.09 + 0.28 * puff + 0.15 * hot);
	if (spec.y > 0.5) {
		float spun = 1.36 * crackle + 0.49 * exp2(-abs(rapid) * 14.2);
		float gas = 0.23 * puff + 0.048 + spun * (0.23 + 0.27 * hot);
		core = violet * (gas + 0.84 * fire) + frost * (0.071 * gas + fire * 0.27);
	}
	if (spec.y > 1.5) {
		core = violet * (0.43 + 0.86 * puff) + frost * (0.28 * fire + 0.49 * crackle);
	}
	ALBEDO = core * spec.z;
	ALPHA = 1.0 - smoothstep(0.36, 1.02, side);
}
