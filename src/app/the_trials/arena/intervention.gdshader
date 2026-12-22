shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Local coordinates match the simulation plane, even when the arena follows
// a nonzero room origin. Darkening lives on the paving, below all actors.
uniform int event_id;
uniform float time;
uniform float radius;
uniform vec2 axis;
uniform vec2 across;
uniform float warning;
uniform bool striking;
uniform float front;
uniform float gap;
uniform float half_gap;
uniform float width;
uniform vec2 gates;
uniform vec2 future;
uniform vec2 lights[6];
uniform vec2 prints[3];
uniform vec3 ages;
uniform int stamps;
varying vec2 ground;

void vertex() {
	ground = vec2(VERTEX.x, -VERTEX.z);
}

float shimmer(vec2 p) {
	float n = sin(p.x + sin(p.y * 1.13 + time)) + sin(p.y * 1.79 + p.x * 0.39);
	return 0.5 + 0.25 * n;
}

float pool(vec2 p) {
	float d = 100.0;
	for (int i = 0; i < 6; i++) {
		d = min(d, length(p - lights[i]));
	}
	return d;
}

vec4 lanterns() {
	float dist = pool(ground);
	float wisp = shimmer(ground * 1.65 + vec2(time * 0.64, -time * 0.17));
	float outside = smoothstep(width - 1.1, width + 0.64, dist + 0.16 * wisp);
	float warmth = 1.0 - smoothstep(0.1, width, dist);
	vec3 deep = vec3(0.002, 0.003, 0.019) + wisp * vec3(0.003, 0.005, 0.018);
	return vec4(mix(vec3(0.94, 0.49, 0.13), deep, outside),
		0.80 * outside + 0.29 * warmth);
}

vec4 flood(vec2 q) {
	float edge = abs(q.y - gap) - half_gap;
	float x = q.x - front;
	float leading = smoothstep(-1.6, -0.5, x);
	float path = 1.0 - smoothstep(-0.2, 0.12, edge);
	float wash = shimmer(q * vec2(3.1, 2.4) - vec2(time * 3.6, time * 0.4));
	float foam = 1.0 - smoothstep(0.08, 0.6, abs(x - width * 0.55 + wash * 0.43));
	float wave = striking ? 1.0 - smoothstep(width - 0.25, width + 0.14, abs(x)) : 0.0;
	float crest = wave * foam;
	float stream = pow(0.5+0.5*cos(q.x*1.6 + 0.4*wash - time * 4.7), 7.0);
	vec3 current = mix(vec3(0.014, 0.1, 0.32), vec3(0.025, 0.54, 1.0), wash);
	vec3 open = vec3(0.07, 0.95, 0.65);
	float safe = 0.15 + 0.22 * stream + 0.11 * wash;
	float close = 1.0 - smoothstep(0.04, 0.50, abs(edge));
	float water = 0.06 + stream * 0.17 + wave * 0.65 + crest * 0.2;
	return vec4(mix(current + crest * vec3(1.1,1.2,1.3), open, path),
		leading * max(mix(water, safe, path), close * 0.6));
}

vec4 gates_of_light(vec2 q) {
	float d = min(abs(q.y - gates.x), abs(q.y - gates.y));
	float next = min(abs(q.y - future.x), abs(q.y - future.y));
	float light = 1.0 - smoothstep(0.05, 2.5, abs(q.x));
	float usable = 1.0 - smoothstep(half_gap - 0.14, half_gap + 0.03, d);
	float shifting = smoothstep(0.03, 0.65, warning);
	float preview = (1.0 - smoothstep(half_gap - 0.18, half_gap, next)) * shifting;
	float glitter = shimmer(q * vec2(5.5, 3.1) + time);
	float fade = (0.25 + 0.28 * glitter) * light;
	vec3 portal = mix(vec3(0.11, 0.96, 0.81), vec3(1.0, 0.13, 0.04), shifting);
	vec3 wall = mix(vec3(0.29, 0.08, 0.84), vec3(0.03, 0.85, 0.68), preview);
	vec3 tint = mix(wall, portal, usable);
	return vec4(tint, fade + (1.0 - usable) * (1.0 - smoothstep(width, width + 0.14, abs(q.x))) * 0.44);
}

vec4 echoes() {
	float alpha = 0.0;
	vec3 tint = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		if (i >= stamps || ages[i] < 0.0) { continue; }
		vec2 p = ground - prints[i];
		float d = length(p);
		float u = ages[i];
		float inside = 1.0 - smoothstep(width - 0.12, width, d);
		float curl = shimmer(p * 4.7 - vec2(0.0, time * 2.4));
		float charge = 1.0 - smoothstep(width*u - 0.19, width*u + 0.14, d);
		float a = inside * (0.27 + 0.25 * curl + 0.28 * charge);
		float edge = (1.0 - smoothstep(0.015, 0.17, abs(width - d))) * 0.82;
		if (max(a, edge) > alpha) {
			alpha = max(a, edge);
			tint = mix(vec3(0.42, 0.003, 0.08), vec3(1.6, 0.14, 0.06), max(edge, charge * curl));
			if (u >= 1.0) { tint += vec3(1.2,0.64,0.18); }
		}
	}
	return vec4(tint, alpha);
}

vec4 gaze(vec2 q) {
	float d = abs(q.y - gap);
	float inside = 1.0 - smoothstep(width - 0.065, width + 0.015, d);
	float texture_k = shimmer(q * vec2(2.2, 4.85) - vec2(time * 7.0, 0.0));
	float charge = smoothstep(0.0, 1.0, warning);
	vec3 c = mix(vec3(0.71,0.012,0.065), vec3(1.52,0.16,0.019), texture_k);
	float a = 0.26 + 0.26 * charge + 0.21 * texture_k;
	float edge = 1.0 - smoothstep(0.02, 0.18, abs(width-d));
	if (striking) {
		c += (1.0 - smoothstep(0.0, width, d)) * vec3(1.6,1.15,0.43);
		a = 0.91;
	}
	return vec4(c, max(edge * 0.79, inside * a));
}

void fragment() {
	if (length(ground) > radius) { discard; }
	vec2 q = vec2(dot(ground,axis), dot(ground,across));
	vec4 paint;
	if (event_id == 0) { paint = lanterns(); }
	else if (event_id == 1) { paint = flood(q); }
	else if (event_id == 2) { paint = gates_of_light(q); }
	else if (event_id == 3) { paint = echoes(); }
	else { paint = gaze(q); }
	if (paint.a < 0.005) { discard; }
	ALBEDO = paint.rgb;
	ALPHA = clamp(paint.a, 0.0, 1.0);
}
