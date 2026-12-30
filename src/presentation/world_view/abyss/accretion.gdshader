shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform vec4 furnace = vec4(0.0);
uniform float breach = 0.0;
uniform float bright = 1.0;
uniform float span = 2.5;
uniform float inward = 0.0;
varying vec2 drift;

void vertex() {
	float t = furnace.x;
	float r = mix(0.89, span, UV.x);
	vec2 dir = VERTEX.xy;
	float spin = 0.71 * dir.x + 0.18 * cos(t * 0.64);
	float z = (0.053 * sin(spin * 5.6 + r * 3.13 - t * 1.4) + 0.03 * dir.y) * UV.x;
	// Bow the rear sheet around the horizon. Its near side crosses the
	// foreground, while its far side disappears behind the opaque sphere.
	z += (0.27 - r * 0.055) * (0.43 + dir.y * 0.55);
	// The cores pin two halves of the disk apart, exposing the gold heart.
	float side = smoothstep(-0.15, 0.15, dir.x) * 2.0 - 1.0;
	VERTEX = vec3(dir * r, z) + vec3(0.44 * side, 0.0, 0.13 * side) * breach;
	drift = vec2(r, UV.y);
}

void fragment() {
	float t = furnace.x;
	float r = drift.x;
	float a = drift.y;
	float v = a * 6.28318530718;
	float width = max(span - 0.89, 0.10);
	float u = (r - 0.89) / width;
	float rate = 1.0 / (0.36 + r * r);
	float phase = v + 3.81 * r + 0.41 * t * rate;
	vec2 gas = vec2(cos(phase), sin(phase));
	vec2 fog_uv = gas * (0.24 + r * 0.094) - vec2(t * 0.043, 0.0);
	float swirl = texture(clouds, fog_uv).r;
	float cloud = texture(clouds, fog_uv * 2.8 + vec2(0.0, t * 0.07)).g;
	float turbulent = (swirl + cloud * 0.32 - 0.63) * 0.14;
	float roll = 0.016 * sin(phase * 2.0 + t * 0.93) + 0.024 * sin(v * 3.0 + t * 0.68);
	float arm = u + roll + turbulent * (0.21 + 0.76 * u);
	float braid = 3.7 * arm + 0.053 * sin(v * 4.0 + 11.0 * r + t * 0.62);
	float flow = 0.5 + 0.5 * cos(v * 2.0 + t * 1.6 + arm * 17.0);
	float ribbon = pow(0.5 + 0.5 * cos(6.28318 * braid), 7.0);
	float fine = pow(0.5 + 0.5 * sin(57.0 * arm - t * (0.91 + 2.7 * inward)), 3.0);
	float crest = exp2(-abs(arm - 0.225) * 21.0);
	float lip = exp2(-abs(arm - 0.105) * 76.0);
	float veil = (1.0 - smoothstep(0.47, 1.0, u)) * smoothstep(0.0, 0.116, u);
	float energy = (0.23 + 0.62 * ribbon + 0.24 * fine) * (0.28 + 0.54 * flow + 0.62 * swirl);
	vec3 tone = mix(vec3(0.36, 0.044, 0.97), vec3(1.03,0.208,1.42), flow);
	vec3 hot = vec3(2.4,1.34,2.77) * (crest * 0.85 + lip * 0.77) * (0.59 + 0.46 * flow);
	vec3 light = hot + tone * energy;
	light += vec3(1.17,0.72,0.14) * furnace.z * (crest + ribbon);
	ALBEDO = light * (1.0 + furnace.y * 0.45 + furnace.w * 0.33) * bright;
	ALBEDO = mix(ALBEDO, vec3(2.4,1.05,0.12) * (energy + 1.2 * crest), breach);
	ALPHA = veil * mix(1.0, smoothstep(0.15, 0.69, abs(cos(v))), breach);
}
