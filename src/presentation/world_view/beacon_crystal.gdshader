shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D paint : source_color, filter_linear_mipmap;
uniform sampler2D grain : hint_normal, filter_linear_mipmap;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap;
uniform float clock;
uniform float energy;
uniform float progress : hint_range(0, 1);
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// The Tripo model is one baked mesh. Isolate the cut crystal by height
	// and distance from the axis, leaving the brass prongs and socket intact.
	float mask = smoothstep(0.055, 0.145, local.y)
		* (1.0 - smoothstep(0.153, 0.181, length(local.xz)));
	float rim = pow(1.0 - max(dot(VIEW, NORMAL), 0.0), 2.0);
	float vein = 0.5 + 0.5 * sin(local.y * 31.0 - 2.5 * clock + local.z * 9.0);
	float facet = clamp(0.4 + 0.5 * NORMAL.x + 0.2 * NORMAL.y, 0.0, 1.0);
	float fill = 1.0 - smoothstep(0.08 + 0.43 * progress, 0.14 + 0.43 * progress, local.y);
	vec3 dye = texture(paint, UV).rgb;
	vec3 orm = texture(surface, UV).rgb;
	float inlay = smoothstep(0.026, 0.19, min(dye.g, dye.b) - dye.r);
	float jewel = max(mask, inlay);
	float luma = dot(dye, vec3(0.22, 0.62, 0.16));
	vec3 amber = mix(vec3(0.59, 0.066, 0.006), vec3(1.0, 0.56, 0.047), facet);
	vec3 sun = vec3(1.0, 0.78, 0.35);
	ALBEDO = mix(dye * vec3(1.12, 0.99, 0.91), amber * (0.25 + 0.85 * luma), jewel);
	NORMAL_MAP = texture(grain, UV).rgb;
	ROUGHNESS = mix(orm.g, 0.22, jewel);
	METALLIC = mix(orm.b, 0.12, jewel);
	EMISSION = jewel * energy * (amber * (0.34 + 0.95 * luma)
		+ sun * (0.48 * rim + 0.14 * vein + 0.45 * fill));
}
