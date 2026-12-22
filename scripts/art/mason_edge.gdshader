shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Keep the silhouette crisp at small card sizes. Only bright facets cast a halo.
const float GOLDEN = 2.39996323;

void fragment() {
	vec4 here = texture(TEXTURE, UV);
	vec3 halo = vec3(0.0);
	float edge = 0.0;
	for (int i = 0; i < 128; i++) {
		float angle = float(i) * GOLDEN;
		vec2 ray = vec2(cos(angle), sin(angle));
		float t = (float(i) + 1.0) / 128.0;
		vec4 tap = texture(TEXTURE, UV + ray * 0.083 * t);
		float light = max(tap.r, max(tap.g, tap.b));
		float sat = light - min(tap.r, min(tap.g, tap.b));
		halo += tap.rgb * tap.a * smoothstep(0.59, 0.96, light) * (0.32 + sat) * (1.0 - t);
		if (i < 20) {
			edge += texture(TEXTURE, UV + ray * 0.009).a;
		}
	}
	halo *= 0.042;
	float glow = max(halo.r, max(halo.g, halo.b));
	vec3 hue = halo / max(glow, 0.001);
	float rim = smoothstep(0.5, 14.0, edge);
	float opacity = clamp(glow * 0.76, 0.0, 0.72);
	float back = rim + (1.0 - rim) * opacity;
	vec3 tint = mix(hue * opacity, vec3(0.055, 0.038, 0.094) + 0.12 * halo, rim);
	vec3 front = here.rgb / max(here.a, 0.001);
	float mid = dot(front, vec3(0.27, 0.57, 0.16));
	front = pow(max(mix(vec3(mid), front, 1.26), vec3(0)), vec3(1.12));
	front += 0.12 * (1.0 - smoothstep(11.0, 20.0, edge)) * front;
	vec3 color = front * here.a + (1.0 - here.a) * tint;
	float alpha = here.a + (1.0 - here.a) * back;
	COLOR = vec4(color / max(alpha, 0.002), alpha);
}
