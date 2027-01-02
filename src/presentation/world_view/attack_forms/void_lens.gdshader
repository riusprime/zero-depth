shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D lens_tex : source_color, filter_linear;
uniform float has_tex = 0.0;
uniform vec4 rim : source_color;
uniform vec4 glow : source_color;
instance uniform float orbit = 0.0;
instance uniform float contact = 0.0;
// Heading and signed speed. A negative speed marks the returning front.
instance uniform vec2 flight = vec2(0.0);
uniform int primary = 0;
uniform int secondary = 0;
uniform bool batched = false;
varying vec2 state;
varying vec3 leading;
uniform float motion = 1.0;
uniform float to_cam = 0.0;

void vertex() {
	state = batched ? INSTANCE_CUSTOM.xy : vec2(orbit, contact);
	vec2 course = batched ? INSTANCE_CUSTOM.zw : flight;
	vec3 velocity = mat3(VIEW_MATRIX) * vec3(cos(course.x), 0.0, -sin(course.x));
	leading = vec3(velocity.xy * vec2(1.0, -1.0) / max(length(velocity.xy), 0.001), course.y);
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s,
		INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_MATRIX[3].z += to_cam;
}

float band(float x, float width) {
	float u = x / width;
	return exp2(-u * u);
}

#include "void_elements.gdshaderinc"

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Age advances with the simulation. Each shot starts at its own point
	// in the orbit, so a volley doesn't rock in unison.
	float time = state.x * motion;
	float hit = primary > 0 ? state.y * motion : 0.0;
	float tilt = 0.26 + 0.36 * sin(5.5 * time) + 0.075 * sin(10.0 * time);
	float pitch = 0.52 + 0.46 * sin(6.7 * time + 0.7);
	vec2 axis = vec2(cos(tilt), -sin(tilt));
	vec2 d = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	float r = length(p);
	float pixel = max(fwidth(p.x), 0.001);
	if (r > 1.0) {
		discard;
	}
	vec2 n = p / max(r, 0.001);
	vec2 tangent = vec2(-n.y, n.x);
	// A travelling distortion around the light ring. Offset in lens radii
	// so the distortion shrinks with the core on collapse.
	float phase = time * 10.2;
	vec2 knot = vec2(cos(phase), sin(phase));
	float sweep = dot(d, knot);
	float horizon = r - 0.36;
	float outer = smoothstep(-pixel, pixel, horizon);
	float bend = (1.0 - smoothstep(0.43, 1.0, r)) * (0.32 + 0.10 * sweep + 0.09 * hit);
	vec2 deflect = n * bend + tangent * (0.13 + 0.09 * dot(tangent, knot)) * bend;
	vec3 bg = textureLod(screen_tex, SCREEN_UV - deflect / (pixel * VIEWPORT_SIZE), 0.0).rgb;
	vec3 col = bg * smoothstep(0.45, 0.91, r);
	vec3 tint = mix(glow.rgb, rim.rgb, 0.25);
	vec3 white = mix(rim.rgb, vec3(1.0), 0.45);
	if (primary > 0) {
		// Gas sinks under the near ribbon. A second element occupies a
		// different current across the far side instead of blending to grey.
		float angle = atan(d.y, d.x + 0.00001);
		vec3 material = flow(primary, d, angle, r, time, pixel, hit);
		if (secondary > 0) {
			float side = 0.45 + 0.29 * sin(2.0 * angle + 4.3 * r - 3.8 * time);
			vec3 second = flow(secondary, d, angle, r, time, pixel, hit);
			material = mix(material, second, side) * 1.26;
		}
		float pulse = band(r - 0.36 - 0.50 * (1.0 - hit), 0.054 + pixel);
		col += material * (0.90 + 0.23 * hit) + glow.rgb * (pulse * hit * 0.85);
		tint = mix(glow.rgb, rim.rgb, 0.15);
		white = mix(rim.rgb, vec3(1.0), primary == 5 ? 0.04 : 0.24);
	}

	// The hot spot orbits behind the shadow and crosses in front on the
	// near side. Foreshortening changes both the arc and the ribbon below.
	float far_y = 0.42 + pitch * 0.10;
	float arc = length(d / vec2(0.65, far_y)) - 1.0;
	float back = 1.0 - smoothstep(-0.15, 0.12, d.y);
	float far_spot = band(1.0 - dot(d / vec2(0.65, far_y), knot), 0.16);
	vec3 far_light = tint * (0.72 + 0.6 * sweep) * band(arc, 0.17)
		+ rim.rgb * (0.26 + far_spot * 1.55) * band(arc, 0.047 + pixel);
	col += outer * (far_light * back + tint * 0.43 * band(horizon, 0.17));
	float glint = smoothstep(0.55, 1.0, dot(n, knot));
	col += glow.rgb * (0.46 + glint) * band(horizon, 0.058);
	col += white * (0.95 + 1.35 * glint) * band(horizon, 0.012 + 0.38 * pixel);
	if (has_tex > 0.5 && primary == 0) {
		vec4 tex = texture(lens_tex, UV);
		col += rim.rgb * tex.a * dot(tex.rgb, vec3(0.333)) * outer;
	}

	float x = d.x;
	float u = 1.0 - x * x;
	float y = d.y - u * (0.035 + (0.025 + 0.145 * pitch) * exp(-7.0 * x * x));
	float near_spot = band(x - 0.65 * knot.x, 0.16) * smoothstep(-0.14, 0.20, knot.y);
	float width = 0.006 + u * (0.010 + 0.012 * pitch) + 0.34 * pixel;
	if (primary > 0) {
		float turn = x * 12.0 - 7.0 * time;
		y += (0.018 * sin(turn) + 0.007 * sin(x * 29.0 - 10.1 * time)) * u;
		width *= 1.0 + 0.25 * sin(turn + 0.7) + 0.27 * hit;
	}
	vec3 disk = white * (1.10 + 1.9 * near_spot) * band(y, width)
		+ tint * (0.77 + 1.3 * near_spot) * band(y, width * 2.45);
	col += disk * (1.0 - smoothstep(0.48, 0.95, abs(x)));
	// Compress the leading rim as a well gathers speed. On a return
	// the glint bends inward and runs into the shadow, even at Low.
	if (abs(leading.z) > 0.01) {
		float front = smoothstep(0.13, 0.99, dot(n, leading.xy));
		float ramp = clamp((abs(leading.z) - 0.75) * 0.5, 0.0, 1.0);
		float bow = band(r - 0.67 - 0.10 * front, pixel + 0.021 + 0.012 * ramp);
		if (leading.z < 0.0) {
			float inward = fract(1.9 * time + 0.26 * dot(tangent, leading.xy));
			float edge = band(r - mix(0.38, 0.78, inward), pixel + 0.034);
			vec3 ice = vec3(0.42, 0.96, 1.0);
			col += ice * (1.3 * front * bow + edge * outer * (0.32 + 0.48 * front));
		} else {
			col += white * (0.16 + ramp * 1.40) * front * bow;
		}
	}
	ALBEDO = col;
	ALPHA = 1.0 - smoothstep(0.82, 1.0, r);
}
