class_name WallCalm
extends RefCounted
## v0.8.0 N15 (owner O73, "Night biome textures look busy - this is true, how could we make it less bussy keeping this
## model?"; "some biomes look too busy"): ProceduralWall's rule 6, calmer walls without changing the model. Each
## biome's values are data (BiomeMood's wall_* fields, validated, on the dev panel's lighting page); the defaults
## are N13's look. In the shader: the textures' finest detail blended toward a blurred sample ("detail") and their
## contrast squashed toward their own mean colour ("face_contrast", lower on the faces so the painted blocks don't
## double the modelled ones; "top_contrast"). In the builder: bigger top stones ("stone"), fewer missing, recessed
## and chipped blocks, gone top stones and missing quoins ("breaks"), less corner and height jitter ("jitter"),
## bigger, flatter fill lumps ("fill_lump", "fill_noise"), less vertex-colour noise ("tint") and a smaller
## rim-vs-fill value step ("fill_shade"). Only thresholds and ranges scale: the cosmetic stream's draws are the same
## whatever the values (EI-05). Presentation only.

## The builder's values at N13's look (calm_of's keys).
const BUILDER := {
	"stone": 1.0,
	"breaks": 1.0,
	"jitter": 1.0,
	"fill_lump": 1.2,  # ProceduralWall.FILL_LUMP
	"fill_noise": 1.0,
	"tint": 1.0,
	"fill_shade": 0.66,
}
## The shader's blurred sample: this many mip levels coarser than the sharp one.
const SOFT_BIAS := 2.5

## Continuous capstones across the core and its pillars. The spatial projection
## keeps the mosaic level through corners, chips, returns and occlusion fades.
const COURSES := """shader_type spatial;
render_mode cull_back, diffuse_burley;
uniform sampler2D face_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D top_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D courses : source_color, filter_linear_mipmap, repeat_disable;
uniform int region = 1;
uniform float detail = 1.0;
uniform float face_contrast = 1.0;
uniform float top_contrast = 1.0;
varying flat float is_top;
varying vec3 world_pos;
varying flat float across;
void vertex() {
	is_top = COLOR.a;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	across = step(abs(NORMAL.x),abs(NORMAL.z));
}

void fragment() {
	vec2 xz = world_pos.xz;
	float run = mix(xz.y,xz.x,across);
	vec2 field = xz / 3.75;
	float contact = smoothstep(0.0,0.65,world_pos.y);
	vec3 old;
	float contrast;
	if (is_top > 0.5) {
		old = texture(top_tex, UV * 0.73, 1.0).rgb;
		contrast = top_contrast;
	} else {
		// Course spacing is derived from the actual mesh block heights.
		field = vec2(run / 2.67, (1.39 - world_pos.y) / 1.39);
		if (region == 3) field.y = 0.5 - (world_pos.y - 0.521) * 0.61;
		old = texture(face_tex, UV, 1.0).rgb;
		contrast = face_contrast;
	}
	vec2 atlas = vec2(step(0.5,is_top),1.0)*0.5 + 0.004 + fract(field)*0.492;
	vec2 dx = dFdx(field)*0.492;
	vec2 dy = dFdy(field)*0.492;
	vec3 albedo = textureGrad(courses, atlas, dx, dy).rgb;
	vec3 worn = textureGrad(courses, atlas, dx*5., dy*5.).rgb;
	vec3 block = mix(worn,albedo,detail);
	float patina = 0.89 + 0.16*sin(xz.x*0.71 - xz.y*0.87 + sin(xz.y*1.72));
	vec3 pigment = mix(old, block, 0.72+0.21*contrast);
	if (region == 1) {
		pigment *= mix(vec3(0.57,0.87,0.94),vec3(1.,1.35,1.12),contact);
	} else if (region == 2) {
		pigment *= vec3(1.02,1.13,1.38);
		if (is_top < 0.5) {
			float line = 1.-smoothstep(0.008,0.021,abs(world_pos.y-0.64));
			pigment += vec3(0.30,0.161,0.043) * line;
		}
	} else {
		pigment *= vec3(1.04,1.16,1.26);
	}
	ALBEDO = pigment * COLOR.rgb * patina;
	ROUGHNESS = 0.94;
	//FADE
}
"""

## The walls' shader (ProceduralWall.material): the face or top texture by the vertex colour's alpha, times its
## colour (grime, tint); flat, rough stone; each texture's fine detail blended toward a sample SOFT_BIAS
## mips coarser (detail: 1 none of it, 0 all) and its contrast squashed toward its mean colour (its last mip; 1: as
## installed).
const SHADER := """shader_type spatial;
render_mode cull_back, diffuse_burley;
uniform sampler2D face_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D top_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail = 1.0;
uniform float face_contrast = 1.0;
uniform float top_contrast = 1.0;
varying flat float is_top;
void vertex() {
	is_top = COLOR.a;
}
vec3 calm(sampler2D s, vec2 uv, float contrast) {
	vec3 sharp = texture(s, uv).rgb;
	vec3 soft = texture(s, uv, //BIAS).rgb;
	vec3 mean = textureLod(s, uv, 12.0).rgb;
	return mean + (mix(soft, sharp, detail) - mean) * contrast;
}
void fragment() {
	// All three vertices of a procedural wall triangle select the same map.
	if (is_top > 0.5) {
		ALBEDO = calm(top_tex, UV, top_contrast) * COLOR.rgb;
	} else {
		ALBEDO = calm(face_tex, UV, face_contrast) * COLOR.rgb;
	}
	ROUGHNESS = 1.0;
	//FADE
}
"""


## The see-through wall blends smoothly and writes depth so it sorts with itself.
static func wall_shader(faded: bool, regional: bool, alpha: float) -> Shader:
	var code := COURSES if regional else SHADER.replace("//BIAS", str(SOFT_BIAS))
	if faded:
		code = code.replace("render_mode cull_back,", "render_mode cull_back, depth_draw_always,")
	return FxTextures.shader(code.replace("//FADE", "ALPHA = %s;" % alpha if faded else ""))


## A biome's builder values (BUILDER's keys) from its mood (null: the defaults).
static func calm_of(mood: BiomeMood) -> Dictionary:
	if mood == null:
		return BUILDER.duplicate()
	return {
		"stone": mood.wall_stone_scale,
		"breaks": mood.wall_breakage,
		"jitter": mood.wall_jitter,
		"fill_lump": mood.wall_fill_lump_m,
		"fill_noise": mood.wall_fill_noise,
		"tint": mood.wall_tint_noise,
		"fill_shade": mood.wall_fill_shade,
	}


## A biome's shader values from its mood ({"detail", "face_contrast", "top_contrast"}).
static func look_of(mood: BiomeMood) -> Dictionary:
	if mood == null:
		return {"detail": 1.0, "face_contrast": 1.0, "top_contrast": 1.0}
	return {
		"detail": mood.wall_detail,
		"face_contrast": mood.wall_face_contrast,
		"top_contrast": mood.wall_top_contrast,
	}
