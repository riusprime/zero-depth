// Keep the attack's actual footprint over a lifted block. A second,
// dimmer value distinguishes a far warning behind solid architecture.
// Clear the hero's projected body but retain the texture under their feet.
uniform sampler2D occlusion : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 floor_hero = vec3(10000.0, 0.0, 10000.0);

float floor_visibility(vec3 v, vec2 uv, float depth, mat4 view) {
	float blocked = step(depth + 0.00002, textureLod(occlusion, uv, 0.0).r);
	vec3 feet = (view * vec4(floor_hero, 1.0)).xyz;
	vec2 line = view[1].xy * 1.24;
	float u = clamp(dot(v.xy - feet.xy, line) / max(0.005, dot(line,line)),0.0,1.0);
	float gap = length(v.xy - feet.xy - line*u);
	float guard = smoothstep(0.17,0.49,gap) * 0.9 + 0.1;
	return mix(1.0,0.67*guard,blocked);
}
