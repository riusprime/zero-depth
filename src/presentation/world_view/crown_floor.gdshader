shader_type spatial;
// One cut-stone court. The lacquered brass inlay and the pylon axis run
// from the centre of the altar to the seal, regardless of camera position.
uniform sampler2D court : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform float radius = 15.0;
uniform vec2 gate = vec2(-0.707107,-0.707107);
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

void fragment() {
	vec2 local = vec2(dot(point,vec2(-gate.y,gate.x)), -dot(point,gate));
	vec2 uv = vec2(0.498,0.495) + local * (0.508 / radius);
	vec3 stone = texture(court, uv).rgb;
	vec3 fleck = texture(grain, local*0.42).rgb;
	float bronze = smoothstep(0.025,0.122, stone.r - stone.b);
	float dist = length(local)/radius;
	float edge = smoothstep(0.78,1.0,dist);
	float contact = 1.0 - smoothstep(0.15,0.208,dist);
	float relief = 0.87 + clamp(fleck.r*0.9,0.0,0.28);
	vec3 tint = mix(vec3(0.88,0.97,1.16), vec3(1.34,1.15,0.92), bronze);
	ALBEDO = stone * tint * relief * (1.0 - 0.42*edge - 0.38*contact);
	METALLIC = 0.07 + 0.34*bronze;
	ROUGHNESS = 0.80 - 0.24*bronze + 0.04*fleck.g;
	SPECULAR = 0.27;
	EMISSION = stone * (0.032 + bronze*0.24);
}
