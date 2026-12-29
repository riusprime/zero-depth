shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// The cracked bedrock receives its strongest light on the oblique inner
// facets. Fade through plum to black as each piece descends into the gap.
uniform float time_s = 0.0;
uniform float tension = 0.0;
varying vec3 local;
varying vec3 face;

void vertex() {
	local = VERTEX;
	face = NORMAL;
}

void fragment() {
	float depth = max(-local.y,0.0);
	float a = atan(local.z,local.x + 0.00001);
	float mag = 0.52 + 0.36 * sin(a * 3.0 - time_s * 1.29 + depth);
	float light = (0.52 + 0.63 * mag + 0.31 * tension) * exp2(-depth*1.23);
	float inner = max(0.0,-dot(normalize(local.xz), normalize(face.xz + vec2(0.0001))));
	float direct = max(0.0,dot(face, normalize(vec3(0.27,0.48,-0.41))));
	float side = 0.37 + 0.47 * inner + 0.54 * direct;
	float vein = smoothstep(0.31,0.86,COLOR.b);
	vec3 sky = vec3(0.069,0.009,0.157) * exp2(-abs(depth-0.88)*3.1);
	vec3 hue = mix(vec3(0.49,0.23,0.87), vec3(0.46,0.087,0.97), clamp(tension,0.0,1.0));
	vec3 spill = hue * (0.11 + 0.46 * light) * vein;
	// The tilted ledges catch scattered light from below. Let the glow
	// travel up the broken faces, leaving the bottom of the shaft black.
	float cut = 0.18 * sin(7.0*a + local.y) + 0.11 * sin(15.0*a);
	float lip = 0.53 + cut;
	float lower = 1.36 - 0.7*cut + 0.19*sin(6.0*a);
	float reflected = exp2(-abs(depth-lip)*3.1) + 0.41*exp2(-abs(depth-lower)*4.7);
	float stone = 0.42 + 0.23 * inner + 0.85 * abs(face.y);
	float wake = 0.58 + 0.29*mag + 0.24*tension;
	float glint = exp2(-abs(depth-lower)*23.0) * max(0.0,cos(5.0*a + 0.8*depth));
	vec3 scatter = vec3(0.105,0.023,0.219) * reflected * stone * wake;
	scatter += vec3(0.35,0.081,0.64) * glint * (0.31 + 0.61*mag);
	vec3 bed = COLOR.rgb * side * light + sky * (0.74 + 0.31 * mag) + spill;
	// Keep the level rim dark. Light the exposed faces and displaced
	// scree beneath it, leaving the profile of each course distinct.
	float face_glow = smoothstep(0.0,0.59,depth);
	vec3 bounce = vec3(0.056,0.004,0.071) * (0.32 + 0.79*mag);
	float wall_light = 0.43 + 0.65*inner + 0.22*direct;
	bed += scatter*(0.62 + 2.19*face_glow) + bounce * face_glow * wall_light;
	ALBEDO = bed * (1.0 - smoothstep(1.37,3.21,depth));
}
