shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

// UV follows distance down the dash and across the airflow. The path
// supplies the local age so a paused room also pauses the ripples.
void fragment() {
	float t = UV.x;
	float age = 1.0 - COLOR.a;
	float crest = sin(t * PI);
	float y = UV.y * 2.0 - 1.0;
	float curl = sin(6.6 * t - 3.2 * age) * 0.13 + 0.05 * sin(t * 14.0 + age * 10.0);
	float d = abs(y + curl);
	float fog = 1.0 - smoothstep(0.0, 0.96, d);
	float silk = 1.0 - smoothstep(0.02, 0.24, abs(y + curl * 1.7 + 0.18 * crest));
	float rim = 1.0 - smoothstep(0.015, 0.08, abs(d - 0.55 + 0.15 * crest));
	float thread = 0.5 + 0.5 * sin(45.0 * (y - curl * 0.63) + t * 9.0);
	float fade = smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.89, 1.0, t));
	ALBEDO = mix(vec3(0.08, 0.48, 1.30), vec3(1.7, 1.96, 2.0), fog * fog + 0.12 * rim);
	ALPHA = COLOR.r * fade * COLOR.a * COLOR.a * (fog * (0.32 + 0.16 * thread) + 0.6 * silk + 0.58 * rim);
}
