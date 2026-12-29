shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

// A pair of carved channels feed the suspended prism. After contact the
// streams collapse from the sockets inwards, leaving only falling chips.
uniform float clock;
uniform float charge;
uniform float clip;
uniform float calm;
uniform float activity;
uniform float density;
varying vec3 tint;
varying float strength;

vec3 stream(float t, float s) {
	float wind = sin(t * PI) * (1.0 - 0.6 * calm);
	float arc = t * TAU + clock * 1.8;
	vec3 p = mix(vec3(0.425 * s, 0.384, 0.175), vec3(0.0, 1.07, -0.084), t);
	p.y += 0.136 * sin(t * PI);
	p.x += s * wind * (0.117 * cos(arc) + 0.118);
	p.z += wind * (s * 0.114 * sin(arc) - 0.085);
	return p;
}

void vertex() {
	float t = UV.x;
	float hot = 1.0 - smoothstep(0.0, 0.19, abs(clip - 0.48));
	vec3 ice = vec3(0.44, 0.78, 1.0);
	vec3 sun = vec3(1.0, 0.64, 0.22);
	float side = UV2.x < 0.5 ? -1.0 : 1.0;
	tint = mix(side > 0.0 ? ice : sun, vec3(1.0,0.96,0.85), hot * 0.72);
	if (UV2.x < 1.5) {
		float phi = TAU * UV.y;
		float wave = pow(max(0.0, cos(10.0 * t - clock * 6.0)), 4.0);
		float envelope = sin(t * PI) * smoothstep(clip - 0.46, clip - 0.04, t * 0.5);
		vec3 p = stream(t,side);
		vec3 axis = normalize(stream(t+0.001,side)-p);
		vec3 a = normalize(cross(axis,vec3(0.0,0.0,1.0)));
		vec3 b = cross(axis,a);
		float r = (0.012 + charge*0.012 + wave*0.011 + hot * 0.023) * envelope;
		VERTEX = p + (a * cos(phi) + b * sin(phi)) * r;
		tint *= 0.72 + 0.3 * cos(phi) + 0.63 * wave;
		strength = activity * envelope * (0.28 + charge * 0.34 + 0.48*wave);
	} else {
		float k = UV2.y;
		float seed = fract(k * 23.864);
		float u = fract(k * 17.0 + clock * (0.32 + seed * 0.44));
		float burst = smoothstep(0.37, 0.94, clip);
		float w = TAU * (k + burst * 0.5) + clock;
		float r = 0.072 + u * (1.0 - u) * 0.77 + burst * (0.3 + seed * 0.61);
		float y = 0.54 + 0.84 * u + (2.15 * seed * burst - 2.24 * burst * burst);
		vec3 p = vec3(cos(w)*r, max(0.035,y), sin(w)*r-0.085);
		vec3 shard = VERTEX * (0.011 + 0.006 * seed + 0.018 * hot);
		shard.xy = mat2(vec2(cos(w),sin(w)),vec2(-sin(w),cos(w))) * shard.xy;
		VERTEX = p + shard;
		strength = activity * sin(PI*u) * (1.0 - step(density, k));
		strength *= (0.52 + charge * 0.5 + hot) * (1.0-calm);
		tint = mix(ice, sun, step(0.48, seed)) * (0.65 + t);
	}
}

void fragment() {
	ALBEDO = tint * 1.78;
	ALPHA = clamp(strength, 0.0, 1.0);
}
