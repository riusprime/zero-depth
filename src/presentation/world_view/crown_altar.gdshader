shader_type spatial;

// Shared weathering for the three courses. Use the local frame so the grain
// goes down with each course. The seal's top points toward the far gate.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D seal : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float seal_radius = 1.74;
uniform float crop = 0.481;
uniform float charge = 0.0;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 plane = vec2(point.x - point.z, point.x + point.z) * 0.70710678;
	vec2 rock_uv = plane + point.y * vec2(0.38, 0.91);
	float coarse = texture(stone, rock_uv * 0.24).r;
	float grit = texture(stone, mat2(vec2(1.33, -0.84), vec2(0.84, 1.33)) * rock_uv).g;
	float depth = clamp(1.02 + (coarse - 0.42) * 3.1 + (grit - 0.40) * 2.1, 0.44, 1.68);
	float radius = length(plane);
	float brass = smoothstep(0.013, 0.105, COLOR.r - COLOR.b);
	float wear = smoothstep(0.51, 0.83, grit * 0.6 + coarse * 0.7);
	vec3 grain = COLOR.rgb * depth;
	vec3 albedo = mix(grain, mix(grain, vec3(0.056, 0.066, 0.071), wear * 0.64), brass);
	float relief = 0.026 * coarse + 0.009 * grit;
	// Continue the mineral inclusions from the outside of the seal onto
	// the surrounding block faces. Each course has its own radial cut.
	if (radius > 1.863) {
		float cut = (radius - 1.87) / 0.71;
		vec2 dir = plane / radius;
		if (radius >= 2.95) {
			cut = (radius - 2.95) / 0.30;
			dir = vec2(dir.y, -dir.x);
		} else if (radius >= 2.58) {
			cut = (radius - 2.58) / 0.37;
			dir = -dir;
		}
		float band = mix(0.422, 0.482, clamp(cut, 0.0, 1.0));
		vec3 rock = texture(seal, vec2(0.497, 0.491) + dir * band).rgb;
		float grain_level = clamp(dot(rock, vec3(3.42, 4.65, 1.83)), 0.11, 0.84);
		albedo *= (0.36 + 1.61 * grain_level) * vec3(1.05, 0.94, 0.96);
		relief += grain_level * 0.041;
	}
	float contact = smoothstep(0.0, 0.085, min(abs(radius - 2.58), abs(radius - 2.95)));
	albedo *= 0.58 + 0.42 * contact;

	if (radius <= seal_radius && point.y > 0.441) {
		vec2 uv = vec2(0.497, 0.491) + plane * (crop / seal_radius);
		vec3 texel = texture(seal, uv).rgb;
		brass = smoothstep(0.013, 0.115, texel.r - texel.b);
		float edge = smoothstep(0.935, 1.0, radius / seal_radius);
		albedo = texel * mix(vec3(0.85, 0.89, 1.01), vec3(1.14, 1.05, 0.94), brass);
		albedo *= (0.90 + 0.12 * depth) * (1.0 - edge * 0.44);
		relief = dot(texel, vec3(0.46, 0.49, 0.05)) * 0.048 + grit * 0.004;
	}
	// Paired brass rails and inward chevrons mark the causeway-facing
	// opening. Keep the seal and the side courses clear of these marks.
	if (plane.y > 1.86 && radius > 2.23) {
		float offset = abs(plane.x);
		float rail = 1.0 - smoothstep(0.021, 0.045, abs(offset - plane.y * 0.49));
		float step_mark = abs(fract((plane.y - offset * 0.43) * 3.0) - 0.36);
		float point_mark = (1.0 - smoothstep(0.065, 0.13, step_mark))
			* (1.0 - smoothstep(0.36, 0.49, offset));
		float inlay = max(rail, point_mark);
		albedo = mix(albedo, vec3(1.0, 0.64, 0.23) * depth, inlay);
		brass = max(brass, inlay);
	}
	// Screen derivatives recover a shallow relief from the photographed grain
	// and engraved image without baking normals for each segment.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float det = dot(dx, a);
	vec3 grad = (a * dFdx(relief) + b * dFdy(relief)) * sign(det) / max(abs(det), 1e-8);
	NORMAL = normalize(NORMAL - clamp(grad, vec3(-0.31), vec3(0.31)));
	ALBEDO = albedo;
	METALLIC = mix(0.045, 0.52, brass);
	ROUGHNESS = clamp(0.83 - 0.34 * brass + 0.16 * (0.42 - grit), 0.32, 0.95);
	SPECULAR = 0.32;
	// Violet light rises inside the inlaid metal, leaving the stone unlit.
	float crest = 1.0 - smoothstep(1.31, 1.49, radius);
	float radiance = brass * charge * (0.09 + crest * 0.86);
	EMISSION = albedo * (0.058 + 0.19 * brass) + vec3(0.34, 0.13, 0.77) * radiance;
}
