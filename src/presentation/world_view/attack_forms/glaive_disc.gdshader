shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 core : source_color;
uniform vec4 edge : source_color;
uniform vec4 deep : source_color;
uniform float spin;
uniform float hot;

// In disc space the three hooked blades share a single cutting profile.
const float SECTOR = TAU / 3.0;
varying vec2 point;

void vertex() {
	point = VERTEX.xz * 2.0;
}

float line(float d, float half_width, float aa) {
	return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(d));
}

void fragment() {
	vec2 p = point;
	float r = length(p);
	float aa = max(fwidth(r) * 0.62, 0.002);
	float phase = atan(p.y, p.x + 0.00001) + spin;
	float a = mod(phase + 0.48, SECTOR) - 0.48;
	float t = clamp((a + 0.28) / 1.68, 0.0, 1.0);
	float tip = sqrt(t);
	float outside = 0.57 + 0.69 * tip - 0.37 * t;
	float inside = 0.12 + 0.77 * t;
	// Raked heel, dark fuller and polished bevel. Keep the specular light
	// fixed in world space so the faces catch it in succession as they turn.
	float heel = (a + 0.31) * r + 0.055 * (0.54 - r);
	float wall = min(min(outside - r, r - inside), heel);
	float blade = smoothstep(-aa, aa, wall) * (1.0 - smoothstep(1.34, 1.4, a));
	float h = clamp((outside - r) / max(outside - inside, 0.001), 0.0, 1.0);
	float light = clamp(0.52 + dot(p, vec2(-0.54, -0.75)), 0.0, 1.0);
	vec3 steel = mix(vec3(0.028, 0.044, 0.09), deep.rgb, 0.22);
	vec3 shine = mix(core.rgb, vec3(1.0), 0.45);
	vec3 face = steel * (0.44 + 2.1 * light);
	face += mix(edge.rgb, shine, 0.48) * (0.22 + 1.25 * light * light) * (1.0 - smoothstep(0.15, 0.29, h));
	face += edge.rgb * line(h - 0.51, 0.027, aa * 2.0) * (1.0 - tip) * 1.2;
	face += edge.rgb * (0.42 + hot) * smoothstep(0.72, 0.84, h);
	face += shine * line(wall, 0.024, aa) * (1.15 + light + hot);
	face += core.rgb * (1.0 + hot) * smoothstep(0.55, 0.96, t);

	// Three sockets around the luminous crystal, set into a dark collar.
	float radial = cos(phase * 3.0);
	float collar = 0.285 + 0.043 * radial;
	float hub = 1.0 - smoothstep(collar - aa, collar + aa, r);
	vec3 gem = steel + edge.rgb * 0.12;
	gem += mix(edge.rgb, shine, light) * line(r - collar + 0.023, 0.018, aa);
	gem += edge.rgb * line(r - 0.15, 0.014, aa) * 1.8;
	gem += edge.rgb * (1.0 - smoothstep(0.07, 0.15, r)) * 1.9;
	gem += shine * (1.0 - smoothstep(0.07 - aa, 0.07 + aa, r + 0.013 * radial)) * 3.0;

	// Each point draws a thin, fading arc of light. On recall the arcs
	// run the other way and meet to form a hotter, almost continuous edge.
	float u = fract((phase - 1.40) * (1.0 - 2.0 * hot) / SECTOR);
	float sweep = (1.0 - u) * (1.0 - u) * smoothstep(0.0, 0.045, u);
	float spark = (1.0 + hot) / (1.0 + 300.0 * (r - 0.89) * (r - 0.89)
		+ 22.0 * (1.0 - cos(3.0 * (phase - 1.4))));
	float orbit = r - 0.89 + (u - u * u) * 0.18;
	float arc = line(orbit, 0.009 + 0.012 * sweep, aa) * (sweep + hot * 0.32);
	arc += 0.5 * line(orbit - 0.07, 0.008, aa) * sweep;
	float aura = (0.57 + 0.4 * hot) / (1.0 + 480.0 * orbit * orbit);
	vec3 energy = edge.rgb * (aura + 1.1 * arc + spark) + core.rgb * (arc + 1.6 * spark);
	face += shine * spark + edge.rgb * (0.25 + 0.8 * hot) * (1.0 - h);
	float haze = (aura + arc + spark) * (1.0 - smoothstep(0.94, 1.0, r));
	float solid = max(hub, blade);
	ALBEDO = mix(energy / max(0.15, haze), mix(face, gem, hub), solid);
	ALPHA = mix(min(haze, 1.0), 1.0, solid);
}
