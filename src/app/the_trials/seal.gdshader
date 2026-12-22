shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float radius;
uniform vec2 axis;
uniform float gap;
uniform float half_gap;
uniform float half_band;
uniform int pattern;
uniform vec2 origin;
uniform vec2 rings;
uniform float star_radius;
uniform float star_spacing;
uniform float half_orbit;
uniform float lane;
uniform float lane_pitch;
uniform float half_lane;
uniform float warning;
uniform float front;
uniform float fade;
uniform float age;
uniform bool moving;
uniform bool reduced_motion;
varying vec2 ground;

void vertex() {
	// SimPlane.to_3d maps sim y to -z, including at a nonzero room origin.
	ground = vec2(VERTEX.x, -VERTEX.z);
}

// Veins of hot stone. Advect them towards the approaching front, then
// lift the brightest parts into the particle layer at impact.
float random_cell(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(
		mix(random_cell(i), random_cell(i+vec2(1.0,0.0)), t.x),
		mix(random_cell(i+vec2(0.0,1.0)), random_cell(i+vec2(1.0,1.0)), t.x), t.y);
}

float magma(vec2 p, float t) {
	float n = cloud(p * 0.84 + vec2(0.12, -0.21) * t);
	float cracks = abs(cloud(p*2.35 + n*1.52 - t*0.19) - 0.5);
	return 0.54 * n + 0.46 * (1.0 - smoothstep(0.0, 0.19, cracks));
}

vec4 sweep(vec2 p, float t) {
	float edge = abs(p.y-gap) - half_gap;
	float live = smoothstep(-0.035, 0.035, edge);
	float dist = p.x - front;
	float ahead = smoothstep(-0.85, -half_band, dist);
	if (ahead <= 0.0) { return vec4(0.0); }
	// Mint is confined to the actual opening. Stretched currents show which
	// way the rest of the floor will travel, even when the front is offscreen.
	float n = magma(vec2((p.x-t*3.7)*0.43, p.y), t);
	float bank = exp(-abs(edge) * 3.9);
	vec3 cool = mix(vec3(0.005,0.14,0.16), vec3(0.11,1.56,1.2), bank*0.8+n*0.30);
	vec3 hot = mix(vec3(0.64,0.009,0.002), vec3(1.7,0.26,0.032), n);
	float flame = moving ? 1.0 - smoothstep(half_band, half_band + n*0.83, abs(dist)) : 0.0;
	float spark = flame * (0.32 + 0.68 * n);
	hot = mix(hot, vec3(3.2,1.35,0.42), spark);
	float fire = max(0.055 + 0.28*n*n + bank*0.37, flame * (0.61 + n*0.39));
	float water = min(0.93, 0.23 + n*0.28 + bank*0.50);
	return vec4(mix(cool, hot, live), mix(water, fire, live) * ahead);
}

// The same signed distances as TurningSeal._distance. Width is the distance
// from the centreline to the damaging edge and drives the closing tell.
vec2 footprint(vec2 p, vec2 across, float r) {
	if (pattern == 1) {
		vec2 local = ground - origin;
		float x = abs(dot(local, axis));
		float y = abs(dot(local, across));
		float m = max(x, y);
		vec2 q = vec2(min(m, abs(m - star_spacing)), min(x, y));
		return vec2(length(q) - star_radius, star_radius);
	}
	if (pattern == 2) {
		vec2 d = abs(vec2(r) - rings);
		return vec2(min(d.x, d.y) - half_orbit, half_orbit);
	}
	float x = p.y - lane;
	float edge = abs(x - lane_pitch * floor(x / lane_pitch + 0.5));
	return vec2(edge - half_lane, half_lane);
}

vec4 burst(vec2 p, vec2 mark, float t) {
	float d = mark.x;
	if (d > 0.22) { return vec4(0.0); }
	// A single soft lip and a crisp inner cutoff follow the hit test.
	// Heat spreads across the entire footprint as the fuse runs down.
	float inside = 1.0 - smoothstep(-0.04, 0.025, d);
	float lip = 1.0 - smoothstep(0.0, 0.22, abs(d));
	float n = magma(p, t);
	vec3 ember = vec3(0.91, 0.022, 0.014);
	vec3 amber = vec3(1.65, 0.37, 0.044);
	if (moving) {
		float heat = smoothstep(0.16, 0.96, n + 0.35*lip);
		vec3 lit = mix(amber, vec3(3.1, 1.52, 0.44), heat);
		return vec4(lit, (0.46 + 0.43*n)*inside + 0.26*lip);
	}
	if (fade < 1.0 || warning >= 1.0) {
		return vec4(ember, (0.19 + n*0.18)*inside);
	}
	float depth = clamp(-d / mark.y, 0.0, 1.0);
	float heat = 1.0 - smoothstep(warning-0.18, warning+0.12, depth+0.18-n*0.36);
	vec3 base = mix(vec3(0.50,0.007,0.01), ember, n);
	vec3 lit = mix(base, amber, max(lip*0.89, heat*n*0.85));
	float fill = 0.24 + 0.16*n + heat*(0.14+n*0.13);
	return vec4(lit, inside * fill + lip * 0.52);
}

void fragment() {
	float r = length(ground);
	if (r > radius) { discard; }
	vec2 across = vec2(-axis.y, axis.x);
	vec2 p = vec2(dot(ground, axis), dot(ground, across));
	float t = reduced_motion ? 0.0 : age;
	vec4 paint;
	if (pattern == 0) {
		paint = sweep(p, t);
	} else {
		paint = burst(p, footprint(p, across, r), t);
	}
	ALBEDO = paint.rgb;
	ALPHA = clamp(paint.a * fade, 0.0, 1.0);
}
