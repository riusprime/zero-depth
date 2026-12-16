shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D ground_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color;
uniform float repeats_per_metre;

void vertex() {
	// All StageView tiles face up. Only the XZ weight of world triplanar is nonzero.
	UV = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz * repeats_per_metre;
}

void fragment() {
	ALBEDO = texture(ground_texture, UV).rgb * tint.rgb;
	ROUGHNESS = 1.0;
}
