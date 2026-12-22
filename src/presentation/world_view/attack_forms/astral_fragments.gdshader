shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Crystal, thorn, blade, cinder, flame, ground light, vapor, streamer.
// Mesh batches share the same simulation clock, including hit stops.
uniform int form = 0;
uniform float seconds;
uniform vec3 keeper;
varying vec2 separation;
uniform float motion = 1.0;
varying vec4 tint;
varying vec4 detail;
varying vec3 local;
varying vec3 surface;
varying float side_distance;
varying vec2 vapor_offset;
varying vec2 ground;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yxz + 33.33);
	return fract((h.x + h.y) * h.z);
}

float noise(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f*f*(3.0 - 2.0*f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	tint = COLOR;
	detail = INSTANCE_CUSTOM;
	local = VERTEX;
	float time = seconds * motion;
	float phase = detail.x * 17.83;
	if (form == 4) {
		float h = clamp(VERTEX.y, 0.0, 1.0);
		float beat = time * 9.0 + phase;
		VERTEX.xz += vec2(sin(h * 4.7) * 0.27, h*h * 0.39);
		VERTEX.xz *= 0.95 + 0.18 * sin(beat + h * 7.3 + local.z);
		VERTEX.xz += vec2(0.13,0.07) * sin(phase + h*9.3 - time*12.7) * h;
		VERTEX.y *= 1.0 + sin(beat * 1.33) * 0.15;
		VERTEX.x += h*h*(0.34*sin(beat-h*3.1) + 0.24);
		VERTEX.z += h*h*0.26*cos(beat + h*4.8);
	} else if (form == 7) {
		// The curves meet both endpoints, even as the tether stretches.
		float theta = VERTEX.y * detail.z + time * 7.0 + phase;
		VERTEX.xz += vec2(sin(theta), cos(theta)) * sin(VERTEX.y * 3.141593) * 1.8;
	}
	// Project a cross section independently of the elongated shell's normals.
	side_distance = dot(local.xz, normalize(vec2(MODELVIEW_MATRIX[0].x, MODELVIEW_MATRIX[2].x) + vec2(0.00001)));
	vapor_offset = vec2(0.0);
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	if (form == 6) {
		// Project each plume independently into the orthographic view. At the
		// edge, both surfaces vanish before the mesh outline becomes visible.
		vec3 right = normalize(vec3(MODELVIEW_MATRIX[0].x, MODELVIEW_MATRIX[1].x, MODELVIEW_MATRIX[2].x));
		vec3 up = vec3(MODELVIEW_MATRIX[0].y, MODELVIEW_MATRIX[1].y, MODELVIEW_MATRIX[2].y);
		up = normalize(up - right * dot(right, up));
		vapor_offset = vec2(dot(local, right), dot(local, up));
	}
	surface = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	separation = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) - VIEW_MATRIX * vec4(keeper, 1.0)).xy;
}

void fragment() {
	vec3 color = tint.rgb;
	float opacity = tint.a;
	float phase = detail.x * 17.83;
	float t = seconds * motion;
	float intensity = detail.y;
	if (form == 4) {
		// Break up the silhouette as well as the colour. The base dissolves
		// into a bed of coals and wisps detach from the rising plume.
		float h = clamp(local.y, 0.0, 1.0);
		float lift = t * (1.87 + detail.x * 0.54);
		vec2 uv = vec2(side_distance * 0.94 + local.z * 0.19, h) + vec2(phase, -lift);
		float eddy = noise(uv * vec2(1.7, 3.9));
		float curl = noise(uv * vec2(4.6, 6.7) + 1.46 * eddy);
		float grain = noise(uv * 11.6 + eddy);
		float flow = 0.57 * eddy + 0.31 * curl + 0.12 * grain;
		// Let the moving hot gas set the silhouette, fading both faces of
		// the shell before its edges. The tip separates into small wisps.
		float radius = max(0.075, pow(1.0-h, 0.77));
		float across = abs(side_distance/radius + (curl-0.5)*0.43);
		float plume = 1.0 - smoothstep(0.16,0.87,across + 0.48*(0.5-eddy));
		float heat = 0.85 - h * 0.91 + (flow-0.5)*1.64 - across*0.34;
		float root = smoothstep(0.0, 0.24, h);
		opacity *= (0.10 + root*0.84) * smoothstep(0.055,0.38,heat) * plume;
		opacity *= 1.0 - smoothstep(0.85,1.0,h);
		vec3 amber = mix(vec3(1.03,0.017,0.001), vec3(1.92,0.25,0.006), smoothstep(0.23,0.69,heat));
		color = mix(amber, vec3(2.91,1.58,0.25), smoothstep(0.61,1.02,heat));
	} else if (form == 5) {
		vec2 p = UV * 2.0 - 1.0;
		float d = length(p);
		float f = noise(p * 4.25 + phase + vec2(t * 0.38, -t * 0.35));
		float edge = 1.0 - smoothstep(0.35, 1.0, d + (f - 0.46) * 0.28);
		float sparks = smoothstep(0.65, 0.89, noise(p * 14.0 - vec2(0.0, t * 1.23)));
		color *= 0.48 + 0.90 * f + 0.74 * sparks;
		if (detail.z > 2.5) {
			// Wind-swept frost spreads under the ice spikes.
			float ridges = noise(p * 7.3 + vec2(f*1.6, -f) + phase);
			float ice = smoothstep(0.27,0.82,ridges + 0.39*f);
			float spine = 1.0 - smoothstep(0.0,0.086,abs(ridges - 0.52));
			color = mix(vec3(0.03,0.16,0.31),vec3(0.39,0.95,1.14),ice);
			color += spine * vec3(0.28,0.48,0.58);
			opacity *= 0.37 + 0.63*ice;
		} else if (detail.z > 1.5) {
			// A cracked surface catches the blue flash from above. Its bright
			// branches lose energy toward the edge of the impact.
			float broken = noise(p*5.2 + 1.6*f + phase);
			float split = 1.0 - smoothstep(0.018, 0.084, abs(broken - 0.51));
			color = mix(vec3(0.035,0.008,0.14), vec3(0.17,0.26,0.89), f);
			color += vec3(1.05,1.4,2.1) * (split * f + pow(max(1.0-d,0.0), 3.0));
		} else if (detail.z > 0.5) {
			// A trail consists of overlapping footprints. Sample the coals in
			// metres so they meet across those seams and have a readable size.
			float bed = noise(ground*1.95 + vec2(0.0, -t*0.24));
			float coal = noise(ground*4.85 + bed*1.57 + t*0.14);
			float width = min(0.14, 0.39*fwidth(coal));
			float fracture = 1.0 - smoothstep(0.03,0.109 + width,abs(coal-0.5));
			float glint = smoothstep(0.62, 0.90, noise(ground*6.8 - vec2(0.0, t*1.3)));
			vec3 charred = mix(vec3(0.032,0.012,0.005), vec3(0.70,0.044,0.001), bed*bed);
			color = mix(charred, vec3(2.30,0.40,0.012), max(fracture*bed, glint));
		}
		opacity *= edge * (0.53 + 0.47 * f);
	} else if (form == 6) {
		vec3 n = normalize(surface);
		float rim = abs(dot(n, VIEW));
		float patch = noise(local.xy * 3.6 + local.z * 2.0 + phase + vec2(t * 0.27, -t * 0.64));
		if (detail.z > 1.5) {
			// A broken, rolling combustion front. Its lower edge stays alight
			// as the top curls up, cools and disperses into soot.
			float age = clamp(detail.z - 2.0, 0.0, 1.0);
			vec2 uv = vec2(local.x + local.z * 0.79, local.y - age * 1.55);
			float convect = noise(uv * 2.3 + patch * 1.57 + phase);
			float curl = noise(uv * 5.85 + convect * 2.4 - phase);
			float flecks = noise(uv * 13.3 + curl * 2.67 - phase);
			float billow = 0.29*patch + 0.35*convect + 0.23*curl + 0.13*flecks;
			float hot = 0.9 - age*1.19 - 0.38*local.y + (billow - 0.5)*2.75;
			float cloud = smoothstep(0.31,0.68,billow + rim*0.13 - age*0.17);
			float edge = length(vapor_offset) + max(0.0,0.62 - billow)*0.45;
			float plume = 1.0 - smoothstep(0.51,0.92,edge);
			vec3 ash = mix(vec3(0.024,0.011,0.03),vec3(0.19,0.085,0.048),curl);
			vec3 flame = mix(vec3(0.95,0.031,0.003),vec3(2.38,0.59,0.023),smoothstep(0.27,0.79,hot));
			color = mix(ash,flame,smoothstep(0.13,0.41,hot));
			color += vec3(1.0,1.1,0.42)*smoothstep(0.82,1.15,hot);
			opacity *= cloud * plume;
		} else if (detail.z > 0.5) {
			// Thunder lights the surrounding air. Mottled, tapered shells
			// wrap around the strike and drift apart along the contact.
			vec2 uv = vec2(local.x + local.z * 0.43, local.y * 1.84 - t * 1.65);
			float mist = noise(uv * vec2(3.2, 4.7) + patch + phase);
			float eddy = (mist-0.5)*0.43 + (patch-0.5)*0.41;
			float veil = pow(1.0 - smoothstep(0.0,0.91,abs(side_distance + eddy)), 2.0);
			veil *= 1.0 - smoothstep(0.34,0.84,abs(side_distance));
			opacity *= veil * (0.38 + 0.62*mist) * (1.0 - smoothstep(0.42, 1.0, abs(local.y)));
			color = mix(vec3(0.20,0.045,0.97), color*1.6, mist*veil);
		} else {
			opacity *= (1.0 - smoothstep(0.16, 0.92, length(vapor_offset))) * (0.4 + patch * 0.6);
			color *= 0.63 + 0.75 * patch;
		}
	} else {
		// Facets stay visible even in the Crown's blackout.
		vec3 n = normalize(surface);
		float glint = pow(1.0 - abs(dot(n, VIEW)), 2.8);
		float side = 0.42 + 0.74 * abs(dot(n, vec3(0.37, 0.84, 0.39)));
		float height = clamp(local.y, 0.0, 1.0);
		float tip = smoothstep(0.59, 1.0, height);
		if (form == 1) {
			color *= mix(0.13, 1.3, height);
			color += tip*vec3(0.86, 0.16, 0.29);
		} else if (form == 0) {
			color = color * (0.32 + height) + vec3(0.47, 0.64, 0.80) * tip;
		} else if (form == 2) {
			color *= 0.79 + 0.43 * cos(phase + local.z * 6.0 + t * 8.0);
		} else if (form == 7) {
			color *= 1.1 + 0.54 * sin(height * 21.0 + phase - t * 9.0);
		}
		color = color * side + glint * (color + vec3(0.18)) * 0.82;
	}
	// The combat camera is orthographic. Foreground magic can roll over
	// the Keeper's feet without hiding their hands, facing or cloak.
	if (form != 5 && form != 3) {
		float clear = smoothstep(0.65, 1.55, length(separation / vec2(0.55,0.70)));
		opacity *= 0.075 + 0.925 * clear;
	}
	if (opacity < 0.014) { discard; }
	ALBEDO = color * intensity;
	ALPHA = clamp(opacity, 0.0, 1.0);
}
