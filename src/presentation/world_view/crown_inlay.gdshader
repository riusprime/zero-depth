shader_type spatial;
// UV is continuous across the rolled cloth and the landing.
// UV2 carries the material index and the occlusion along a rolled edge.
uniform sampler2D velvet : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D seal : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = local.xz * vec2(0.52,0.48);
	float coarse = texture(stone,p).g;
	float fine = texture(stone,p.yx*3.1).g;
	float patina = clamp(0.51 + (coarse-0.39)*2.8 + (fine-0.39)*1.48,0.04,0.98);
	float material = UV2.x;
	vec3 albedo;
	float brass = 0.0;
	float gem = 0.0;
	float height = 0.0;
	float light = 0.065;
	float rough = 0.83;
	if (material < 0.5) {
		vec3 texel = texture(velvet,UV).rgb;
		brass = smoothstep(0.018,0.086,texel.g);
		float edge = smoothstep(0.0,0.048,min(UV.x,1.0-UV.x));
		albedo = texel * mix(vec3(1.80,1.24,1.22),vec3(1.25,1.19,1.04),brass);
		albedo *= (0.67+edge*0.33)*(0.86+0.29*patina);
		albedo *= 1.0+0.33*brass;
		height = 0.008*brass + fine*0.006;
		light = 0.21;
		rough = 0.94;
	} else if (material < 1.5) {
		vec3 texel = texture(seal,UV).rgb;
		brass = smoothstep(0.02,0.1,texel.r-texel.b) * smoothstep(0.016,0.058,texel.g);
		gem = smoothstep(0.035,0.20,texel.r-3.1*texel.g);
		// Differentiate the worn bronze lips from the polished stone table.
		albedo = texel * mix(vec3(0.84,0.90,1.02),vec3(1.23,1.10,0.96),brass);
		albedo *= 0.9 + 0.20 * patina;
		height = 0.017*brass + 0.012*coarse + 0.02*dot(texel,vec3(0.25,0.55,0.20));
	} else {
		brass = 1.0;
		// Worn ochre alloy on the cast trim, with cool oxide in the pits.
		albedo = mix(vec3(0.053,0.034,0.035),vec3(0.67,0.34,0.092),patina);
		height = 0.014*patina;
	}
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float area = dot(dx,a);
	vec3 slope = sign(area) * (dFdx(height)*a + dFdy(height)*b);
	NORMAL = normalize(max(abs(area),0.000001)*NORMAL-slope);
	ALBEDO = albedo * UV2.y;
	METALLIC = 0.46*brass;
	ROUGHNESS = mix(mix(rough,0.42+0.18*patina,brass),0.21,gem);
	EMISSION = ALBEDO * (light + 0.23*brass + 0.49*gem);
}
