shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
// v0.10.0 VX8: the Blade's swing ribbon in the VFX pack's style. Adapted from the beam pack's beam_outer.gdshader
// (assets/BinbunVFX/beam_vfx/src/shader/, not edited): the same scrolling noise mixed between the primary and secondary
// colours, with the beam's axis (UV.y) turned into the ribbon's (UV.x, 0 at the oldest sample, 1 at the blade) and the
// scroll driven by `phase` (the view adds to it only while it is not held, so a hit-stop holds the noise too). The
// ribbon's own fade (vertex alpha: clear inside and at the tail, bright at the tip edge) is kept.

group_uniforms Color;
uniform vec3 primary_color : source_color = vec3(0.72, 0.94, 1.0);
uniform vec3 secondary_color : source_color = vec3(0.0, 0.81, 0.96);
uniform vec3 tertiary_color : source_color = vec3(0.19, 0.36, 0.89);
uniform float emission : hint_range(0.0, 10.0, 0.01) = 1.6;

group_uniforms Noise;
uniform sampler2D noise_texture : repeat_enable;
uniform float noise_twist = 0.5;
uniform float noise_tiles = 2.0;
uniform float phase = 0.0;

group_uniforms Transparency;
uniform float edge_softness : hint_range(0.0, 1.0, 0.01) = 0.8;

// 0 retains the original trail for the layer selector. 1 cuts across the
// arc, 2 draws a lance down the aim. No TIME so hit-stop holds both samples.
uniform int slice_mode = 0;
uniform float distortion = 1.0;

void fragment() {
	if (slice_mode != 0) {
		float u = UV.x;
		float v = UV.y;
		bool stab = slice_mode == 2;
		float flow = phase * distortion;
		float broad = texture(noise_texture, vec2(u * .81 - flow * .37, v * .55 + .17)).r - .5;
		float warp = distortion * broad * .17;
		float y = v + warp * (1.0 - u);
		vec2 swirls = vec2(u * 1.72 - flow, y * 4.1 + u * .64 + warp);
		float grain = texture(noise_texture, swirls).r;
		float taper = pow(max(4.0 * u * (1.0 - u), 0.0), .61);
		float line = stab ? .5 : .93 - .19 * (1.0-u) * (1.0-u);
		float width = (stab ? .16 : .245) * taper + .012;
		float delta = line - y;
		float distance_to_cut = abs(delta) / width;
		float outside = (!stab && delta < 0.0) ? 2.45 : 1.0;
		float cut = 1.0 - distance_to_cut * outside;
		// Subtract streaks from the wake, leaving an uninterrupted hot spine.
		float erosion = smoothstep(.16, .83, grain) * (1.24 - .77 * u);
		float wake = smoothstep(-.18, .38, cut - erosion);
		float core = 1.0 - smoothstep(.045, .24, distance_to_cut);
		float second = (1.0 - smoothstep(.03, .14, abs(distance_to_cut - 1.17)))
			* smoothstep(.31, .75, grain) * (stab || delta > 0.0 ? 1.0 : 0.0);
		float ends = smoothstep(.0, .23, u) * (1.0 - smoothstep(.94, 1.0, u));
		float opacity = max(core, .82 * wake + .56 * second);
		float borders = smoothstep(0., .05, v) * (1.0 - smoothstep(.966, 1., v));
		vec3 hue = mix(tertiary_color, secondary_color, wake);
		hue = mix(hue, mix(primary_color, vec3(1.0), .55), core);
		ALBEDO = hue * emission;
		ALPHA = opacity * borders * ends * clamp(COLOR.a * 2.2, 0., 1.);
	} else {
	vec2 uv = vec2(UV.x * noise_tiles - phase, UV.y * 1.8 + UV.x * noise_twist);
	float noise = texture(noise_texture, uv).r;
	vec3 color = mix(secondary_color, primary_color, smoothstep(0.35, 0.85, noise));
	color = mix(tertiary_color, color, smoothstep(0.0, 0.5, COLOR.a));
	ALBEDO = color * emission;
	float shaped = mix(1.0, smoothstep(0.15, 0.75, noise) * 1.3, edge_softness);
	ALPHA = clamp(COLOR.a * (0.1 + 1.5 * shaped), 0.0, 1.0) * smoothstep(0.0, 0.06, COLOR.a);
	}
}
