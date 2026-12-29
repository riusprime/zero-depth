shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Existing cloth and hood surfaces only. In particular there is no vertex displacement,
// glow, through-wall layer or extra fill in front of the visor or under the boots.
uniform vec4 dye : source_color = vec4(0.92, 0.86, 0.80, 1.0);
uniform bool mantle = false;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// Projected discs cover hostile shots on both their previous and current tick.
uniform vec4 shot_a = vec4(0.0, 0.0, 0.0, -1.0);
uniform vec4 shot_b = vec4(0.0, 0.0, 0.0, -1.0);
uniform vec4 shot_c = vec4(0.0, 0.0, 0.0, -1.0);
varying vec3 a;
varying vec3 b;
varying vec3 c;
varying float rise;

void vertex() {
	a = vec3((VIEW_MATRIX * vec4(shot_a.xyz, 1.0)).xy, shot_a.w);
	b = vec3((VIEW_MATRIX * vec4(shot_b.xyz, 1.0)).xy, shot_b.w);
	c = vec3((VIEW_MATRIX * vec4(shot_c.xyz, 1.0)).xy, shot_c.w);
	rise = mantle ? smoothstep(0.20, 0.52, VERTEX.y) : 1.0;
}

float clear_of_shot(vec2 p, vec3 shot) {
	return smoothstep(shot.z, shot.z + 0.08, distance(p, shot.xy));
}

void fragment() {
	vec3 n = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	float plane = abs(dot(n, VIEW));
	float edge = 1.0 - smoothstep(0.15, 0.46, plane);
	float top = smoothstep(-0.15, 0.78, dot(n, vec3(-0.33, 0.85, 0.41)));
	vec3 shade = mix(vec3(0.010, 0.024, 0.063), dye.rgb * 0.24, 0.26);
	vec3 sky = mix(dye.rgb, vec3(0.58, 0.88, 1.0), 0.25);
	vec3 cloth = mix(shade, sky, top * smoothstep(0.21, 0.67, plane));
	// Cool bevel at the outermost fold, separated from the crown by a deep ink crease.
	cloth = mix(cloth, vec3(0.19, 0.68, 0.84), 1.0 - smoothstep(0.055, 0.18, plane));
	float safety = min(clear_of_shot(VERTEX.xy, a), clear_of_shot(VERTEX.xy, b));
	safety = min(safety, clear_of_shot(VERTEX.xy, c));
	ALBEDO = cloth;
	ALPHA = strength * rise * safety * mix(0.76, 0.95, edge);
}
