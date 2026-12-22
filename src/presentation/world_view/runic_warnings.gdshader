shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 hue : source_color;
uniform bool still;
varying vec4 style;
varying vec3 state;
varying vec2 point;

float cell(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031,0.1030,0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float hill(vec2 p) {
	vec2 i = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.0-2.0*t);
	return mix(
		mix(cell(i),cell(i+vec2(1.0,0.0)),t.x),
		mix(cell(i+vec2(0.0,1.0)),cell(i+vec2(1.0)),t.x), t.y);
}

void vertex() {
	style = COLOR;
	state = INSTANCE_CUSTOM.xyz;
	point = VERTEX.xz * state.xy;
}

void fragment() {
	vec2 half_size = state.xy;
	bool lane = style.r > 0.25 && style.r < 0.75;
	bool arc = style.r > 0.75;
	bool track = style.a > 0.25 && style.a < 0.75;
	bool locked = style.a > 0.75;
	float progress = locked ? 1.0 : state.z;
	float edge;
	float travel;
	if (lane) {
		vec2 margin = half_size - abs(point);
		edge = min(margin.x, margin.y);
		travel = 0.5 + 0.5 * point.x / half_size.x;
	} else {
		float r = length(point);
		float inner = style.g * half_size.x;
		edge = half_size.x - r;
		if (inner > 0.0) { edge = min(edge, r - inner); }
		if (arc) {
			float bearing = abs(atan(point.y, point.x));
			edge = min(edge, (style.b * 3.141593 - bearing) * r);
		}
		travel = (r - inner) / max(0.001, half_size.x - inner);
	}
	if (edge < 0.0) { discard; }
	// Show the whole threatened area from the first tick. Windup heat
	// reaches the exact outer limit on the release tick.
	float t = still ? 0.0 : progress;
	vec2 scroll = lane ? vec2(-t*4.4,0.0) : vec2(t,-t) * 0.48;
	float warp = hill(point*1.63 + scroll);
	float vein = abs(hill(point*4.3 + warp*1.92 + scroll) - 0.5);
	float cracks = 1.0 - smoothstep(0.0,0.12,vein);
	float lit = 1.0 - smoothstep(progress-0.09,progress+0.035,travel);
	float rim = 1.0 - smoothstep(0.0, 0.18 + 0.07*warp, edge);
	float fire = max(rim, (0.25+cracks*0.68) * lit);
	vec3 bed = mix(vec3(0.54,0.007,0.021), hue.rgb, 0.33 + 0.32*warp);
	vec3 flare = mix(hue.rgb*1.76,vec3(2.2,0.86,0.22),progress*0.66);
	ALBEDO = mix(bed, flare, fire);
	ALPHA = (0.24 + fire*0.52 + lit*0.11) * (track ? 0.68 : 1.0);
}
