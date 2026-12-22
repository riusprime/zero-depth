shader_type spatial;
render_mode cull_disabled;
// Radial masonry on the tier fronts, cut stone on the treads.
uniform sampler2D masonry : source_color, filter_linear_mipmap_anisotropic;
uniform float angle;
uniform float radius;
uniform float height;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	float r = length(pos.xz);
	float h = height - pos.y;
	float a = atan(pos.z, pos.x) - angle;
	float arc = atan(sin(a), cos(a));
	float x = abs(fract(arc * 9.0 + 0.5) - 0.5);
	float lip = r - radius;
	float face = smoothstep(0.12, 0.19, h);
	float groove = smoothstep(0.465, 0.492, x);
	float cut = 1.0 - smoothstep(0.006,0.023,abs(lip-1.11));
	float recess = smoothstep(0.29, 0.34, h) * (1.0 - smoothstep(0.82, 0.87, h))
		* (1.0 - smoothstep(0.395, 0.42, x));
	vec2 uv = vec2(arc * radius, lip - h) / 5.0;
	// End caps run radially, so both axes need their own texture coordinate.
	if (abs(arc) > 1.899) {
		uv = vec2(lip,h) / 3.0;
	}
	vec3 grain = texture(masonry, uv).rgb;
	vec3 stone = vec3(0.017, 0.013, 0.034) + grain * vec3(0.073, 0.052, 0.094);
	stone *= (1.0-0.64*groove)*(1.0-0.30*cut)*(1.0-0.54*recess)*(1.0-0.2*face);
	stone *= mix(0.46, 1.0, smoothstep(0.0,0.55,1.8-lip));
	stone *= 0.84 + 0.17 * fract(sin(floor(arc*9.0+0.5)+radius)*384.5);
	float band = 1.0 - smoothstep(0.019, 0.042, abs(h - 0.22));
	float gem = 1.0 - smoothstep(0.10, 0.14, 1.96 * x + abs(h - 0.58));
	vec3 gold = vec3(0.56, 0.265, 0.105);
	ALBEDO = mix(stone, gold, band * 0.68 + gem);
	EMISSION = gold * (0.09 * band + 0.26 * gem);
	ROUGHNESS = 0.81 - band * 0.23;
}
