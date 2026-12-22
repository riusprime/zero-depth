shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, skip_vertex_transform;

// An additive, camera-facing veil a little behind each opaque hood.
// All three rows are one MultiMesh. The low effects tier omits this pass.
uniform float fervor = 0.0;
uniform float motion = 1.0;
uniform vec3 shade_a;
uniform vec3 shade_b;
varying vec3 tint;
varying float phase;

void vertex() {
	phase = INSTANCE_CUSTOM.x;
	float bob = sin(TIME * motion * 1.37 + phase);
	float lift = smoothstep(0.0, 0.91, fervor - 0.08 * sin(phase));
	vec3 cold = mix(shade_a, shade_b, INSTANCE_CUSTOM.z);
	tint = mix(cold, vec3(1.0, 0.45, 0.28), lift * lift * 0.86);
	tint *= INSTANCE_CUSTOM.y * (0.53 + 0.09 * bob + lift * 0.44);
	float height = 0.57 + motion * (0.092 * bob + lift * (0.44 + 0.05 * sin(phase)));
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, height, 0.0, 1.0)).xyz;
	VERTEX = centre + vec3(VERTEX.xy, -0.07);
}

void fragment() {
	vec2 arc = UV * 2.0 - 1.0;
	float tail = smoothstep(0.0, 0.63, arc.y);
	arc.x += tail * sin(7.0 * arc.y + TIME * motion * 1.41 + phase) * 0.11;
	float haze = max(0.0, 1.0 - dot(arc, arc));
	float wisp = tail * max(0.0, 1.0 - abs(arc.x) * 5.2);
	ALBEDO = tint;
	ALPHA = haze * (haze * 0.11 + wisp * wisp * 0.85);
}
