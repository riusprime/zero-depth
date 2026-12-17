shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 core : source_color;
uniform vec4 edge : source_color;
uniform vec4 deep : source_color;
// Seconds since launch, shot offset, internal motion enabled.
instance uniform vec3 clock = vec3(0.0, 0.0, 1.0);

varying float facing;

void vertex() {
	facing = normalize(MODELVIEW_MATRIX[0].xyz).z;
	float t = clock.x * clock.z;
	float z = VERTEX.z;
	float a = abs(z);
	float v = UV.y;
	float launch = smoothstep(0.0, 0.14, clock.x);
	float swell = smoothstep(0.0, 0.21, clock.x);
	float roll = sin(8.0*z - t*8.0 + clock.y);
	float chop = sin(18.0*z + t*11.0) + 0.55*sin(31.0*z - t*15.0);
	float curl = smoothstep(0.25, 0.64, v);
	float wing = 1.0 - 0.74*pow(a, 3.5);
	float wave = (0.056*roll + 0.028*chop) * curl;
	VERTEX.y *= (wing + wave) * (0.22 + 0.78*launch);
	VERTEX.x *= (0.31 + 0.69*swell) * (1.0 - 0.27*a*a);
	VERTEX.x += (0.035 - 0.61*z*z + 0.088*roll*curl) * launch;
	VERTEX.x += 0.13*curl*sin(t*9.0 + clock.y + v*4.5 + z*3.0)*wing;
}

float band(float x, float width) {
	return 1.0 - smoothstep(width*0.25, width, abs(x));
}

void fragment() {
	float z = UV.x * 2.0 - 1.0;
	float a = abs(z);
	float v = UV.y;
	float t = clock.x * clock.z;
	float q = z*7.0 + clock.y;
	// Streaks climb the face and bend over the lip.
	float r = sin(q*1.3 - 6.0*t + v*6.0);
	float s = sin(q*3.1 + 8.0*t - v*9.0 + r);
	float f = sin(q*6.8 - v*13.0 + 5.0*t + s);
	float flow = 0.48*r + 0.32*s + 0.2*f;
	float h = v + 0.034*flow;
	float crest = band(h - 0.534, 0.172);
	float foam = band(h - 0.533, 0.028) + 0.59*band(h - 0.686, 0.022);
	float swash = sin(v*32.0 - 13.0*t + 1.9*r + 1.1*s);
	float lace = smoothstep(0.54, 0.96, swash) * smoothstep(0.02, 0.68, flow + 0.4*f);
	float fingers = smoothstep(0.23, 0.87, flow);
	float wake = band(h - 0.273 + 0.025*r, 0.024) + 0.61*band(h - 0.134, 0.016);
	float shore = band(h - 0.938, 0.044);
	float tip = band(a - 0.92 + 0.04*s, 0.055);
	float glint = 0.38*wake + 0.63*lace + 0.13*shore + 0.36*tip;
	float bright = 0.36 + 0.22*flow + 0.26*fingers + 0.31*crest;
	vec3 colour = mix(deep.rgb*0.43, edge.rgb, bright) + edge.rgb*(0.84*crest + glint);
	float streak = band(sin(17.0*q + 3.0*s - v*8.0), 0.23) * fingers;
	colour += edge.rgb * (0.45*streak + 0.31*band(h - 0.8, 0.11));
	colour += (0.19*crest + glint*0.37) * sqrt(edge.rgb);
	colour = mix(colour, core.rgb*1.95, clamp(foam + glint*0.71, 0.0, 1.0));
	float opacity = 0.075 + 0.68*smoothstep(0.11, 0.44, h) + 0.41*crest + 0.54*glint;
	opacity *= smoothstep(0.025, 0.226, v + 0.042*flow);
	// When travelling away, let the wake show through the underside of the curl.
	opacity *= 1.0 - 0.94*smoothstep(0.63, 0.81, v)*(1.0-smoothstep(-0.65, 0.1, facing));
	opacity *= 1.0 - smoothstep(0.876, 1.0, v + 0.014*flow);
	opacity *= 1.0 - smoothstep(0.92, 1.0, a);
	ALBEDO = colour;
	ALPHA = clamp(opacity, 0.0, 0.97);
}
