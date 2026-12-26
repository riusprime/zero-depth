shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D runes : filter_linear, repeat_enable;
uniform int look = 1;
uniform vec4 phase;
uniform float strength = 1.0;
uniform bool art_burst = false;

varying flat vec3 emission;
varying flat vec2 kind;
varying float along;

const vec3 UP = vec3(0, 1, 0);

float hash(float n) {
	vec3 v = fract(n * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

vec3 spoke(float a) {
	return vec3(cos(a), 0.0, sin(a));
}

// Adjacent strip segments share their endpoint. Two independent pulses
// retrace the same paths while the contact points follow the damage edge.
vec3 strike(float id, float f, float t, float edge, float seed) {
	if (id >= 12.0) {
		// Sky forks hit the crest in sequence.
		float target = (id - 12.0) * TAU / 3.0 + seed * 0.23 + 0.38;
		float key = seed * 15.0 + id * 31.0 + floor(f * 12.0 + 0.5);
		float sway = sin(key * 0.87 + t * 10.0);
		float random = (hash(key) - 0.5) * 0.22 + 0.042 * sway;
		return spoke(target) * edge + UP * f * 1.37 + sin(f * PI)
			* (spoke(target + PI / 2.0) * random + spoke(target) * (0.17 * f + 0.33 * random));
	}
	float n = mod(id, 6.0);
	float angle = n * TAU / 6.0 + seed * 0.23 + 0.38;
	float branch = step(6.0, id);
	float u = mix(f, 0.50 + f * 0.5, branch);
	float jitter = sin(PI * u);
	float key = seed + n * 117.0 + floor(u * 12.0 + 0.5);
	float side = hash(key + 17.0) - 0.5;
	float h = hash(key + 98.0);
	float crackle = sin(t * 20.0 + side * 16.0);
	vec3 dir = spoke(angle);
	vec3 tangent = cross(dir, UP);
	return dir * (edge * (0.42 + 0.58 * u) + jitter * 0.046 * crackle)
		+ tangent * ((side * 0.27 + 0.065 * crackle) * jitter * edge + branch * f * edge * 0.32)
		+ UP * (0.012 + (1.0 - u) * 0.11 + jitter * (0.07 + h * 0.16 + crackle * 0.04));
}

void vertex() {
	float group = VERTEX.x;
	float i = VERTEX.y;
	float part = VERTEX.z;
	float t = phase.x;
	float edge = phase.y;
	float tail = phase.z;
	float seed = phase.w * 28.7;
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 eye = normalize(INV_VIEW_MATRIX[2].xyz);
	float id = i + seed + group * 154.0;
	float n = hash(id + 19.0);
	float m = hash(id + 91.0);
	float z = hash(id + 1.0);
	float a = i * 2.39996 + seed * 0.55 + n;
	float decay = 1.0 - smoothstep(0.0, 1.0, tail);
	vec2 q = 2.0 * UV - 1.0;
	kind = vec2(group, i);
	along = UV.y;
	vec3 pos = vec3(0.0);
	vec3 col = vec3(0.0);
	vec3 tint = vec3(1.0);
	if (look == 1) {
		tint = mix(vec3(0.61, 0.14, 1.5), vec3(2.4, 1.1, 0.19), step(0.42, n));
	} else if (look == 2) {
		tint = mix(vec3(0.16, 0.41, 1.85), vec3(0.42, 2.1, 2.4), n);
	} else if (look == 3) {
		tint = mix(vec3(0.51, 0.05, 2.3), vec3(2.5, 0.32, 0.82), n);
	} else {
		tint = mix(vec3(1.0, 0.45, 2.5), vec3(2.7, 0.68, 0.06), step(0.24, n));
	}
	if (group < 0.5) {
		// Different takeoff times keep the initial flash and the spent embers distinct.
		float impact = step(62.0, i);
		float birth = mix(z * 0.46, 0.78 + z * 0.22, impact);
		float life = clamp((t - birth) / mix(0.67 + m * 0.48, 0.38 + z * 0.13, impact), 0.0, 1.0);
		float lift = mix(0.13 + n * 0.46, 0.09 + n * 0.19, impact);
		float run = mix(birth, mix(0.61 + 0.61 * m, 1.09 + m * 0.28, impact), life * (1.75 - 0.75 * life));
		float height = lift * 4.0 * life * (1.0 - life);
		float twist = look == 3 ? 2.4 : 0.14;
		vec3 dir = spoke(a - twist * life);
		vec3 tangent = cross(dir, UP);
		vec3 velocity = dir * (1.43 - life) - tangent * twist * run + UP * lift * (4.0 - 8.0 * life);
		vec3 axis = normalize(velocity + right * 0.0001);
		vec3 width = normalize(cross(axis, eye) + right * 0.0001);
		float stretch = (0.014 + 0.080 * z) * (1.0 - 0.72 * life);
		if (art_burst) {
			stretch *= 1.38 - 0.72*life;
			tint = mix(tint, vec3(2.44,2.25,2.52),0.28*(1.0-life));
		}
		pos = dir * run + UP * (height + 0.012) + axis * q.y * stretch + width * q.x * (0.005 + 0.013 * m);
		col = tint * smoothstep(0.0, 0.09, life) * (1.0 - smoothstep(0.55, 1.0, life));
	} else if (group < 1.5) {
		// Runes separate from the seal and stand upright, then burn out.
		float offset = i * TAU / 12.0 - 0.37 * t;
		float height = (0.16 + 0.12 * n) * sin(t * 2.07) + tail * (m + 0.30) * 0.28;
		float scale = smoothstep(0.08, 0.63, t);
		float extent = 0.10 * scale;
		float launch = smoothstep(0.12, 0.39, t) * (1.0 - smoothstep(0.1, 0.97, tail));
		if (look == 1) {
			pos = spoke(offset) * edge * (0.96 + tail * tail * 0.35) + UP * height;
			pos += (right * q.x - up * q.y) * extent;
			col = vec3(2.42, 0.96, 0.15) * launch;
		}
	} else if (group < 2.5) {
		// Each shard is a four-sided spike. The back facets are
		// dark and the side hit by the eruption catches a white-hot highlight.
		if (look == 2) {
			float life = clamp((t - 0.13 * m) / (1.29 - 0.11 * m), 0.0, 1.0);
			float thrust = pow(max(0.0, sin(PI * life)), 0.68);
			float offset = i * TAU / 24.0 + 0.07 + 0.072 * (n - 0.5);
			vec3 dir = spoke(offset);
			vec3 side = cross(dir, UP);
			float slope = 0.29 + z + (1.0 - life) * 0.36;
			float len = (0.20 + 0.38 * n) * thrust * (1.0 - 0.5 * tail);
			float minor = mod(i, 2.0) > 0.5 ? 0.66 : 1.0;
			vec3 axis = normalize(dir + slope * UP + side * (m - 0.5) * 0.67);
			vec3 across = normalize(cross(side, axis));
			float spin = (part + UV.x) * PI / 2.0 + t * (n + 0.25) + m * 1.8;
			vec3 facet = across * cos(spin) + side * sin(spin);
			float wide = (0.043 + 0.048 * z) * thrust * minor;
			pos = dir * (max(0.0, edge - 0.12) * (0.54 + 0.46 * minor) + tail * 0.17);
			pos += UP * (0.08 * thrust + tail * n * 0.32);
			pos += UV.y < 0.5 ? facet * wide : axis * len * minor;
			col = mix(vec3(0.015, 0.036, 0.25), vec3(0.041, 0.43, 1.53), hash(i * 4.0 + part + 31.0));
			col *= 0.45 + 0.72 * m;
		}
	} else if (group < 3.5) {
		float f = (part + UV.y) / 12.0;
		if (look == 3) {
			// Comet trails roll above and below the rim of the vortex.
			float fader = sin(PI * f);
			float spin = TAU * i / 15.0 + 2.23 * t + f * (0.78 + m * 0.84);
			float radius = edge * (0.58 + n * 0.24 + 0.26 * f) + 0.10 * tail;
			float lift = (0.09 + n * 0.41) * fader * edge;
			vec3 width = normalize(UP + spoke(spin) * (2.0 * z - 1.0));
			pos = spoke(spin) * radius + UP * (0.024 + lift) + width * q.x * fader * (0.03 + m * 0.075);
			along = f;
			col = mix(vec3(0.25, 0.012, 1.28), vec3(1.71, 0.088, 0.52), z)
				* (0.44 + 0.78 * m) * smoothstep(0.05, 0.37, t);
		} else if (look == 4) {
			pos = strike(i, f, t, edge, phase.w);
			float fork = step(6.0, i) - step(12.0, i);
			pos += (right + up * 0.48) * 0.002;
			vec3 segment = strike(i, (part + 1.0) / 12.0, t, edge, phase.w)
				- strike(i, part / 12.0, t, edge, phase.w);
			pos += normalize(cross(eye, segment) + right * 0.0001) * q.x * (0.049 - fork * 0.023);
			pos += normalize(segment + right * 0.0001) * q.y * 0.008;
			along = f;
			float energy = 0.66 + 0.18 * sin(t * 17.0 + i * 5.0);
			if (i >= 12.0) {
				float hit = t - 0.30 - (i - 12.0) * 0.26;
				energy = (1.0 - smoothstep(0.0, 0.20, abs(hit))) * (1.0 - smoothstep(0.47, 1.0, f));
			}
			col = vec3(3.2, 0.99, 0.094) * energy * (1.0 - 0.44 * fork) * smoothstep(0.0, 0.29, t);
		}
	} else {
		// Starbursts wink at the leading edge and one central flare marks ignition.
		float centre = 1.0 - step(0.5, i);
		float life = mix(smoothstep(0.0, 0.38, t) * pow(max(0.0, sin(PI * clamp(t * 1.62 - 1.18 * m, 0.0, 1.0))), 2.0),
			1.0 - smoothstep(0.0, 0.47, t), centre);
		float reach = mix((0.087 + 0.14 * n), 0.39, centre) * life;
		pos = spoke(a - (look == 3 ? 1.8 * t : 0.0)) * (1.0 - centre) * edge;
		pos += UP * mix(0.06 + z * 0.21, 0.19, centre);
		pos += (right * q.x * (1.0 + centre) + up * q.y) * reach;
		col = mix(tint, vec3(2.1, 1.5, 2.3), centre * 0.54) * life;
	}
	VERTEX = pos;
	emission = col * decay * strength;
}

void fragment() {
	vec2 q = abs(UV * 2.0 - 1.0);
	vec3 energy;
	if (kind.x < 0.5) {
		float needle = exp2(-q.x * 7.5) * (1.0 - q.y * q.y);
		if (art_burst) needle *= 0.52 + 0.94*UV.y;
		energy = emission * needle * 1.86;
	} else if (kind.x < 1.5) {
		float rune = texture(runes, vec2((kind.y + UV.x) / 12.0, UV.y)).r;
		energy = emission * (rune * 1.26 + 0.16 * exp2(-length(q) * 3.0));
	} else if (kind.x < 2.5) {
		energy = emission * (0.36 + along * 0.88) + vec3(0.29, 0.79, 1.57)
			* (exp2(-14.0 * (1.0 - q.x)) + along * along * 0.84) * strength * (1.0 - phase.z);
	} else if (kind.x < 3.5) {
		if (look == 3) {
			energy = emission * (0.53 * exp2(-q.x * 4.0) + 1.18 * exp2(-q.x * 14.0));
			energy += emission * vec3(0.24, 3.20, 0.52) * exp2(-q.x * 22.0);
			energy *= sin(PI * along);
		} else {
			energy = emission * (0.32 * exp2(-q.x * 4.3) + exp2(-q.x * 15.0) * 2.0);
			energy += emission * vec3(0.4, 1.6, 9.0) * (1.0 - smoothstep(0.04, 0.093, q.x));
		}
	} else {
		float star = exp2(-q.x * 48.0 - q.y * 3.8) + exp2(-q.y * 48.0 - q.x * 3.8);
		energy = emission * (star * 2.1 + exp2(-length(q) * 6.5));
	}
	ALBEDO = energy;
	ALPHA = 1.0;
}
