shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
varying flat vec4 spec;

void vertex() {
	spec = INSTANCE_CUSTOM;
}

void fragment() {
	float slope = abs(dot(VIEW, NORMAL));
	float glint = pow(slope, 4.0);
	vec3 violet = vec3(0.55,0.116,1.43);
	vec3 amber = vec3(1.9,0.66,0.035);
	vec3 dark = vec3(0.047,0.017,0.089);
	vec3 tone = mix(violet, amber, spec.y);
	float shine = (0.43 + 0.68 * spec.z + 0.91 * glint) * spec.w;
	ALBEDO = mix(dark, tone + vec3(0.67,0.58,1.0) * glint, shine);
}
