shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Team identity stays readable through shadow and on warm and icy stone.
// Keep the line still and leave charging, filling and pulses to the attacks.
uniform vec4 team : source_color;
uniform bool keeper;
instance uniform float submerged = 0.0;

void fragment() {
	float x = UV.x;
	float axis = abs(fract(UV.y + .5) - .5);
	float aa = clamp(fwidth(x) * .67, .005, .029);
	float point = max(0., 1. - axis * (keeper ? 12. : 17.));
	float shoulder = smoothstep(.055, .103, axis);
	float neck = 1. - clamp(1. - shoulder - point, 0., 1.) * .62;
	float half_line = (keeper ? .037 : .030) * neck + point * (keeper ? .061 : .036);
	float ink = 1. - smoothstep(half_line-aa, half_line+aa, abs(x));
	float haze = 1. - smoothstep(.02, .148, abs(x));
	float glint = smoothstep(-.032, .037, x) + point * .54;
	vec3 tone = team.rgb * (.79 + glint * .54) + vec3(.085) * point;
	ALBEDO = mix(team.rgb * .19, tone, ink);
	ALPHA = max(ink * (keeper ? .98 : .9), haze * (keeper ? .54 : .4)) * team.a;
	// Four bearings through the displaced stone. The separate eruption
	// warning is the only full circle while the Matriarch is underground.
	if (submerged > 0.5) {
		float shoulder_mark = 1.0 - smoothstep(.081,.126,axis);
		float notch = smoothstep(.015,.031,abs(axis-.061));
		ALPHA *= shoulder_mark * (0.25 + 0.48 * notch);
	}
}
