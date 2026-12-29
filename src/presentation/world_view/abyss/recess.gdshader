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
	ALBEDO = (COLOR.rgb * side * light + sky * (0.74 + 0.31 * mag) + spill) * (1.0 - smoothstep(0.49,2.43,depth));
}
