shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;
uniform float time_s = 0.0;
varying flat vec4 signal_data;

void vertex() {
	signal_data = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 q = 2.0 * UV - 1.0;
	float r = length(q);
	float d = abs(r - 0.767);
	float a = atan(q.y, q.x + 0.00001);
	float teeth = 0.5 + 0.5 * cos(8.0 * a);
	float golden = signal_data.x;
	float urgency = signal_data.z;
	float t = time_s;
	float run = 0.5 + 0.5 * cos(a * 2.0 - t * 2.4);
	float hub = exp2(-r * 3.2);
	float slip = exp2(-abs(r - 0.51) * 23.0) * (0.27 + 0.53 * teeth);
	float contact = exp2(-d * 18.0) + exp2(-d * 110.0) * 1.48;
	float track = max(0.0, cos(a * 4.0));
	float glyph = abs(r - 0.653 + abs(sin(a * 2.0)) * 0.31);
	float arrow = exp2(-glyph * 51.0) * pow(track, 2.2);
	float along = 0.38 + 0.42 * teeth * teeth + 0.24 * run;
	float foot = contact * along + slip * signal_data.w + hub * 0.58;
	vec3 tone = mix(vec3(0.48,0.09,0.88),vec3(1.42,0.74,0.083),golden);
	ALBEDO = tone * (foot + arrow * golden) + vec3(1.0,0.48,0.08) * urgency * arrow;
	if (signal_data.w > 0.9 && golden < 0.5) {
		ALBEDO += vec3(2.23,0.16,0.07) * exp2(-d*91.0) * (1.91 + 0.57 * teeth);
	}
	ALPHA = signal_data.y * (1.0 - smoothstep(0.85, 1.0, r));
}
