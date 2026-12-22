shader_type spatial;
uniform sampler2D facade : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D basalt : source_color, filter_linear_mipmap, repeat_enable;

void fragment() {
	vec4 art = texture(facade, UV);
	vec3 grain = texture(basalt, UV2).rgb;
	float veins = dot(grain, vec3(0.24,0.64,0.12));
	float chips = texture(basalt, UV2 * 2.8).g;
	float noise = clamp(0.47 + (veins - 0.39) * 3.4 + (chips - 0.39) * 1.3, 0.12, 0.96);
	vec3 stone = vec3(0.018,0.014,0.033) + noise * vec3(0.088,0.067,0.118);
	vec3 bronze = vec3(0.076,0.039,0.025) + grain * vec3(0.20,0.14,0.075);
	float edge = max(COLOR.r,1.0-smoothstep(0.52,0.96,art.a));
	vec3 base = mix(art.rgb,mix(stone,bronze,COLOR.g),edge);
	float hot = smoothstep(0.012,0.053,art.r-3.1*art.g) * (1.0-edge);
	float core = (1.0 - smoothstep(0.018,0.055,abs(UV.x-0.50))) * (1.0-smoothstep(0.20,0.315,UV.y));
	float backing = smoothstep(0.36,0.55,UV.y);
	backing *= (1.0-smoothstep(0.70,0.99,UV.y)*0.84) * (0.32 + art.r * 3.2);
	ALBEDO = base;
	METALLIC = COLOR.g*0.37;
	ROUGHNESS = 0.79-COLOR.g*0.31;
	EMISSION = base*0.098 + hot * (base * core*1.52 + vec3(0.14,0.006,0.013) * backing);
}
