shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// All the moving surfaces have real depth. The material only supplies soft
// refraction colours and travelling highlights, never a screen-space overlay.
// Time comes from the same paused, replayable clock as the attack canvas.
uniform float drift = 0.0;
uniform sampler2D vapour : repeat_enable, filter_linear_mipmap;
uniform int broken = 0;
varying float pane;
varying vec3 shape;
varying float intensity;

void vertex() {
	shape = VERTEX;
	pane = UV2.x;
	intensity = UV2.y;
	if (pane < 0.5) {
		float az = atan(shape.z, shape.x);
		float pull = max(0.0, 1.0 - length(shape.xz));
		float billow = sin(az * 18.5 + drift * 5.2) + sin(az * 39.0 - drift * 2.73);
		VERTEX.y *= 0.91 + 0.29 * billow;
		VERTEX.xz *= 1.0 - 0.047 * pull * billow;
	} else if (pane > 4.5) {
		float roll = sin(drift * 4.2 + shape.z * 7.5) * 0.18;
		VERTEX.xy += vec2(-0.74 * roll * shape.y, roll * (shape.x + 0.24));
	}
	// One sector of the shallow glass crown opens at each intercepted
	// bullet. The orb can only protect the player in one place at a time.
	if (pane > 1.5 && pane < 2.5) {
		int slot = int(floor(UV2.y + 0.5));
		if ((broken & (1 << slot)) != 0) {
			COLOR.a = 0.0;
		}
	}
}

void fragment() {
	vec3 ink = COLOR.rgb;
	float opacity = COLOR.a;
	if (pane < 0.5) {
		// Pressure front, with the nine cuts and the slate lip of Vent.
		// The froth rolls along the physical crest. Break its solid crown
		// into lit curls. Transparent cuts leave enemy telegraphs legible.
		float r = length(shape.xz);
		float az = atan(shape.z, shape.x);
		vec2 q = vec2(az * 0.81 - 0.041 * drift, r * 2.85 - shape.y * 1.54 - drift * 0.84);
		float grain = texture(vapour, q).r;
		float detail = texture(vapour, q.yx * 1.74 + grain * 0.19 + vec2(0.35, -0.07) * drift).r;
		float air = smoothstep(0.27, 0.84, grain * 0.68 + detail * 0.54);
		float foam = smoothstep(0.60, 0.95, grain * 0.85 + detail * 0.46);
		ink = mix(ink * vec3(0.56, 0.79, 0.97), ink * vec3(1.81, 1.57, 1.32), air);
		ink += vec3(0.35, 0.54, 0.82) * foam;
		float tip = smoothstep(0.072, 0.19, shape.y);
		opacity *= (0.39 + 0.66 * air) * (1.0 - tip * (0.49 - 0.27 * foam));
		opacity *= 0.57 + 0.43 * smoothstep(0.03, 0.18, abs(cos(az * 7.61) - grain * 0.21));
	} else if (pane < 1.5) {
		vec2 q = UV * vec2(0.75, 0.40);
		float fold = texture(vapour, q + vec2(-0.41, 0.06) * drift).r;
		float ice = texture(vapour, q.yx * 1.86 + vec2(0.04, -0.75) * drift + fold * 0.13).r;
		float steam = smoothstep(0.19, 0.84, fold * 0.6 + ice * 0.58);
		float curl = smoothstep(0.12, 0.96, abs(2.0 * UV.y - 1.0));
		opacity *= (0.36 + steam * 0.77) * (1.0 - curl);
		ink *= 0.64 + 0.86 * steam + intensity;
	} else if (pane < 2.5) {
		float rim = pow(clamp(1.0 - abs(dot(VIEW, NORMAL)), 0.0, 1.0), 3.0);
		float seam = exp(-abs(UV.x - 0.5) * 47.0);
		float halo = smoothstep(0.94, 1.0, UV.y);
		float glint = pow(max(0.0, sin(intensity * 0.524 + 2.1 * UV.y - drift * 1.35)), 8.0);
		float prism = abs(UV.x - 0.5);
		float edge = smoothstep(0.42, 0.5, prism);
		float facet = exp(-abs(0.57 + 0.63 * prism - UV.y) * 55.0);
		float reflection = texture(vapour, shape.xz * 1.14 + vec2(0.052, -0.073) * drift).r;
		float wave = smoothstep(0.42, 0.87, reflection + 0.32 * glint);
		ink = mix(ink * vec3(0.37, 0.77, 0.89), vec3(0.32, 1.38, 0.82), wave);
		ink *= 0.69 + rim * 0.95 + 0.82 * glint + 0.44 * halo;
		ink += vec3(0.63, 1.11, 0.72) * (0.37 * edge + facet) * (0.34 + 0.65 * glint);
		opacity *= (0.4 + 0.47 * glint + 0.31 * wave + 0.31 * rim + 0.48 * seam + 0.76 * halo + 0.34 * facet);
	} else if (pane < 3.5) {
		float cusp = exp(-abs(UV.y - 0.80) * 28.0);
		float ice = texture(vapour, UV * vec2(1.2, 0.1) - vec2(drift * 0.74, 0.0)).r;
		float violet = smoothstep(0.05, 0.48, UV.y) * (1.0 - smoothstep(0.50, 0.6, UV.y));
		ink += vec3(0.15, 0.08, 0.5) * (ice * 0.43 + 0.23) * violet;
		ink *= intensity + 0.66 + 0.41 * ice + 1.94 * cusp;
		opacity *= 0.75 + 0.58 * ice;
	} else if (pane < 4.5) {
		ink *= 0.62 + intensity;
	} else {
		vec2 q = UV * vec2(0.71, 0.55) - vec2(0.096, 0.87) * drift;
		float swirl = texture(vapour, q).r;
		float soft = texture(vapour, q.yx * 1.33 + vec2(0.058, -0.21) * drift + swirl * 0.19).r;
		float coverage = smoothstep(0.18, 0.79, 0.37 * swirl + 0.65 * soft);
		ink *= 0.85 + intensity + 0.39 * coverage;
		opacity *= 0.20 + 0.89 * coverage;
	}
	ALBEDO = ink;
	ALPHA = clamp(opacity, 0.0, 0.98);
}
