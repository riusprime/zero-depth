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
		pigment *= mix(vec3(0.22,0.70,0.96),vec3(0.68,1.40,1.23),contact);
		float opening = smoothstep(0.94,1.045,patina) * is_top;
		pigment *= vec3(1.0) + vec3(1.65,0.73,0.03)*opening;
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
uniform sampler2D stone_fields : source_color, filter_linear_mipmap, repeat_enable;
uniform int stone_style = 0;
uniform int prop_finish = 0;
varying flat float is_top;
varying vec3 world_pos;
varying flat float across;
void vertex() {
	is_top = COLOR.a;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	across = step(abs(NORMAL.x), abs(NORMAL.z));
}
vec3 calm(sampler2D s, vec2 uv, float contrast) {
	vec3 sharp = texture(s, uv).rgb;
	vec3 soft = texture(s, uv, //BIAS).rgb;
	vec3 mean = textureLod(s, uv, 12.0).rgb;
	return mean + (mix(soft, sharp, detail) - mean) * contrast;
}
// Project on the stone itself. Solid and faded versions use identical coordinates.
vec3 cover_finish(vec2 uv_stone, vec3 n, vec4 light_mask) {
	vec3 base = texture(face_tex, uv_stone, 0.75).rgb;
	float grain = dot(base, vec3(0.27,0.57,0.16));
	float top = smoothstep(0.32, 0.88, n.y);
	float edge = smoothstep(0.05, 0.75, n.y) * (1.0 - smoothstep(0.82, 1.0, n.y));
	float sky = top + 0.93 * edge;
	float exposed = smoothstep(0.0, 0.86, world_pos.y);
	if (prop_finish == 2) {
		// Keep the paint and grain. Only exposed planes receive the amber light.
		vec3 sun = vec3(1.95, 1.26, 0.56) * (0.73 + 0.81 * light_mask.a);
		return base + (base + vec3(0.06,0.038,0.014)) * sky * sun;
	}
	vec3 stone = mix(vec3(grain), base, 0.36) + vec3(0.058,0.06,0.078);
	stone *= mix(0.65, 1.0, exposed);
	if (stone_style == -2) {
		return stone * (vec3(0.61,0.68,0.89) + sky * vec3(0.49,0.8,1.08) * (1.0 + light_mask.g));
	}
	vec3 sun = vec3(1.97,1.15,0.43) * (0.62 + 0.62*light_mask.a);
	return stone + (0.31 + grain) * sky * sun;
}
vec3 masonry(vec2 uv_stone, vec3 n, vec3 tint) {
	vec2 p = world_pos.xz;
	vec2 uv = vec2(p.x - 0.08*p.y, p.y) / 32.0;
	vec4 light_mask = texture(stone_fields, uv);
	if (prop_finish != 0) {
		return cover_finish(uv_stone, n, light_mask);
	}
	vec2 course = p / 12.0;
	float old;
	if (is_top > 0.5) {
		old = texture(top_tex, uv_stone, 1.6).r;
	} else {
		course = vec2(mix(p.y, p.x, across)/10.0, (1.39-world_pos.y)/5.56);
		old = texture(face_tex, uv_stone, 1.4).r;
	}
	float block = texture(stone_fields, course).b;
	float wear = (old - 0.30) * detail;
	float value = mix(0.42, block, mix(face_contrast, top_contrast, is_top));
	float lip = smoothstep(0.58, 0.78, block);
	if (stone_style == -2) {
		vec3 cool = vec3(0.63, 0.62, 0.80) + vec3(0.52, 0.95, 1.22) * light_mask.g;
		cool += vec3(0.10, 0.18, 0.33) * is_top;
		return ((value + wear * 0.20) * cool + vec3(0.37,0.88,1.43)*lip) * tint;
	}
	vec3 warm = vec3(0.64,0.65,0.69) + vec3(2.07,1.09,0.26)*light_mask.a;
	warm += vec3(1.38,0.82,0.29)*is_top;
	return ((value + wear * 0.21) * warm + vec3(0.31,0.19,0.09)*lip) * tint;
}
void fragment() {
	// All three vertices of a procedural wall triangle select the same map.
	if (stone_style != 0) {
		ALBEDO = masonry(UV, mat3(INV_VIEW_MATRIX) * NORMAL, COLOR.rgb);
	} else if (is_top > 0.5) {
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
