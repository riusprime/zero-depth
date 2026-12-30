shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, diffuse_burley, specular_schlick_ggx;

// Keep the lip metallic and the broad, rolling air below it translucent. The per-instance
// strength is driven by the simulation beat. A paused or reduced-motion shot stays still.
varying vec3 profile;

void vertex() {
	profile = VERTEX;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float rim = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 2.4);
	float pressure = clamp(COLOR.a * 1.25, 0.0, 1.0);
	float a = atan(profile.z, profile.x);
	float flute = 0.68 + 0.32 * abs(sin(a * 6.0));
	float height = clamp(profile.y / max(0.35, flute), 0.0, 1.2);
	float band = 1.0 - smoothstep(0.015, 0.25, abs(height - 0.82));
	float lip = smoothstep(0.33, 1.1, UV.x);
	float ledge = 1.0 - smoothstep(0.0, 0.085, abs(height - 0.29));
	vec3 amber = vec3(1.0, 0.42, 0.045);
	vec3 sun = vec3(1.0, 0.87, 0.40);
	vec3 metal = mix(COLOR.rgb, amber, 0.28);
	ALBEDO = metal;
	METALLIC = UV.y;
	ROUGHNESS = 0.30;
	EMISSION = pressure * (metal * (0.32 + rim * 1.7 + ledge * 0.75) + sun * (1.85 * band + 1.45 * lip));
	ALPHA = clamp(0.055 + 0.14 * rim + 0.55 * lip + 0.19 * band + 0.10 * ledge, 0.0, 0.93)
		* pressure;
}
