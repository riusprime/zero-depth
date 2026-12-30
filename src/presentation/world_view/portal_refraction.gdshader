shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A small annulus around the wound, not a viewport pass. Reject foreground occluders at
// both sample positions and keep the hero's whole projected capsule free of distortion.
uniform sampler2D scenery : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float proximity = 0.0;
uniform float step_time = 0.0;
uniform float formed = 1.0;
uniform vec3 hero_offset = vec3(100.0, 0.0, 100.0);
uniform vec2 span = vec2(0.8, 1.7);
varying vec2 feet;
varying vec2 head;
varying vec2 axis_x;
varying vec2 axis_y;
varying float guard_radius;

vec2 projected(mat4 vp, vec3 point) {
	vec4 p = vp * vec4(point, 1.0);
	return p.xy / p.w * 0.5 + 0.5;
}

void vertex() {
	mat4 vp = PROJECTION_MATRIX * VIEW_MATRIX;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 origin = projected(vp, at);
	axis_x = projected(vp, at + MODEL_MATRIX[0].xyz * span.x) - origin;
	axis_y = projected(vp, at + MODEL_MATRIX[1].xyz * span.y) - origin;
	feet = projected(vp, at + hero_offset);
	head = projected(vp, at + hero_offset + vec3(0.0, 1.95, 0.0));
	guard_radius = abs(PROJECTION_MATRIX[1][1]) * 0.40;
}

float guard(vec2 uv, vec2 aspect) {
	vec2 ray = (head - feet) * aspect;
	vec2 rel = (uv - feet) * aspect;
	float dot_t = clamp(dot(rel, ray) / max(0.000001, dot(ray, ray)), 0.0, 1.0);
	return smoothstep(0.78, 1.15, length(rel - ray * dot_t) / guard_radius);
}

float visibility(vec2 uv, float front, mat4 inv_proj) {
	float depth = textureLod(opaque_depth, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth);
#endif
	vec4 q = inv_proj * vec4(ndc, 1.0);
	return smoothstep(0.10, 0.42, front - q.z / q.w);
}

void fragment() {
	vec2 field = mix(max(span, vec2(0.93, 1.17)), span, smoothstep(0.05, 0.77, formed));
	vec2 p = (UV - 0.5) * vec2(4.14, -6.32) / max(vec2(0.20), field);
	float r = length(p);
	if (r < 0.001 || r < 0.89 * smoothstep(0.41, 0.95, formed) || r > 1.79) {
		discard;
	}
	vec2 dir = p / r;
	vec2 tangent = vec2(-dir.y, dir.x);
	float t = step_time;
	float bend = 1.0 - smoothstep(1.0, 1.79, r);
	float flare = 0.5 + 0.5 * sin(t * 1.68);
	float ripple = sin(r * 16.0 - t * 1.7 + dir.y * 1.5);
	// The offset at the rim is 0.37-0.64 of a projected radius. It tapers to zero
	// at the outer edge, leaving the other portal and HUD out of the pass.
	vec2 curl = dir * (0.43 + ripple * 0.079) + tangent * (0.21 + 0.095 * flare);
	vec2 offset = (axis_x * curl.x + axis_y * curl.y) * bend * (0.73 + proximity * 0.57);
	// Read beyond the current point so the undistorted scenery appears
	// to fall toward the core, without reading the aperture's own depth.
	vec2 sample_uv = clamp(SCREEN_UV + offset, vec2(0.0), vec2(1.0));
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	float safe = min(guard(SCREEN_UV, aspect), guard(sample_uv, aspect));
	safe *= min(visibility(SCREEN_UV, VERTEX.z, INV_PROJECTION_MATRIX),
				visibility(sample_uv, VERTEX.z, INV_PROJECTION_MATRIX));
	if (safe < 0.005) {
		discard;
	}
	vec3 bg = textureLod(scenery, sample_uv, 0.0).rgb;
	bg *= 1.0 - bend * (0.58 + 0.31 * (1.0 - formed));
	bg += vec3(0.115, 0.018, 0.215) * bend * (0.26 + 0.73 * flare * flare);
	ALBEDO = bg;
	ALPHA = safe * smoothstep(0.0, 0.91, bend) * smoothstep(0.0, 0.17, formed);
}
