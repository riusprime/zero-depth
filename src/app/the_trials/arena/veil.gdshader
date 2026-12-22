shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float time;
uniform float span;
uniform bool wave;
uniform float change;
uniform vec3 keeper;
varying vec2 separation;
varying float x;
varying float h;

void vertex() {
	x = VERTEX.x * span;
	h = VERTEX.y + 0.5;
	float peak = 0.07 * sin(2.15 * x + time * 4.55) + 0.1 * cos(4.55 * x - time * 3.0);
	VERTEX.y += h * peak;
	if (wave) {
		VERTEX.z += 0.48 * h * h + 0.18 * h * cos(3.0 * x + time * 3.0);
		VERTEX.y += 0.17 * sin(3.0 * x + time * 5.0) * h;
	} else {
		VERTEX.z += 0.08 * h * sin(2.0 * x + time * 1.7);
	}
	separation = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) - VIEW_MATRIX * vec4(keeper, 1.0)).xy;
}

void fragment() {
	float eddy = sin(x*4.4 + h*2.7 + sin(3.6*x + time*2.5)) * 0.5 + 0.5;
	float pulse = sin(x*6.2 + sin(x*3.1 + time*2.07) - h*7.6 + time*4.3) * 0.5 + 0.5;
	if (wave) {
		float crest = smoothstep(0.54, 0.95, h + 0.19 * pulse);
		float foam = smoothstep(0.78, 0.97, pulse * 0.46 + eddy * 0.21 + h * 0.54);
		ALBEDO = mix(vec3(0.006,0.12,0.48), vec3(0.08,0.73,1.08), h + 0.14*eddy);
		ALBEDO += vec3(0.76, 0.92, 0.98) * max(foam, crest * 0.81);
		ALPHA = (0.57 + 0.21 * crest + 0.12 * eddy) * smoothstep(0.0,0.15,h);
	} else {
		float lip = 1.0 - smoothstep(0.04, 0.25, h);
		float threads = smoothstep(0.46, 0.95, pulse * 0.32 + eddy * 0.68);
		vec3 violet = mix(vec3(0.17,0.035,0.52), vec3(0.69,0.26,1.04), threads);
		ALBEDO = mix(violet, vec3(1.0,0.17,0.09), 0.74*change) + vec3(0.35,0.28,0.64)*lip;
		ALPHA = (0.42 + 0.26 * threads + 0.22 * lip) * (1.0-smoothstep(0.50, 1.0, h));
	}
	ALPHA *= 0.17 + 0.83 * smoothstep(0.59, 1.57, length(separation / vec2(0.55,0.70)));
}
