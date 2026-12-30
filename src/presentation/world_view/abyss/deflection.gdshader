shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// Local refraction shell. Orthographic metre-to-UV conversion gives the
// same apparent bend at every zoom. Guard both samples against the hero.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float time_s = 0.0;
uniform float radius = 1.0;
varying float u;
varying vec2 thrust;

void vertex() {
	u = VERTEX.y + 0.5;
	VERTEX.y = u;
	VERTEX.xz *= radius;
	vec2 d = normalize(MODELVIEW_MATRIX[1].xy);
	thrust = vec2(-d.y, d.x);
}

void fragment() {
	float a = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.045,0.62,a);
	float wave = sin(17.2 * u - 5.7 * time_s);
	float strength = 0.16 * (0.9 + wave * 0.31);
	float weight = rim * smoothstep(0.0,0.08,min(u,1.0-u));
	vec2 offset = thrust * dot(thrust, NORMAL.xy) * weight * strength;
	vec2 delta = offset * vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) * 0.5;
	vec2 sample_uv = clamp(SCREEN_UV + delta, vec2(0.0), vec2(1.0));
	float depth = textureLod(opaque_depth, sample_uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(sample_uv, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(sample_uv * 2.0 - 1.0, depth);
#endif
	vec4 q = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float clear = smoothstep(0.086, 0.37, VERTEX.z - q.z / q.w);
#ifdef ABYSS_OPTIC
	clear *= clear_view(VERTEX + vec3(offset,0.0), VIEW_MATRIX);
#endif
	vec3 bg = textureLod(screen, sample_uv, 0.0).rgb;
	ALBEDO = bg * (1.0 - 0.17 * weight) + vec3(0.046,0.007,0.126) * weight;
	ALPHA = clear * weight;
}
