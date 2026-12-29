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
uniform bool art_light = true;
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
	if (region == 1 && !art_light) {
		pigment *= mix(vec3(0.57,0.87,0.94),vec3(1.,1.35,1.12),contact);
	} else if (region == 1) {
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
uniform bool art_light = true;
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
	if (stone_style == -4) {
		float sunlit = sky * (0.42 + light_mask.g);
		return stone * vec3(1.30,0.69,0.49) + 0.37 * base + sunlit * vec3(0.89,0.43,0.12);
	}
	if (stone_style == -5) {
		vec3 inlay = vec3(1.28,0.58,1.41) * sky * (0.48 + light_mask.a);
		return base * vec3(1.12,0.77,1.19) + stone * inlay;
	}
	vec3 sun = vec3(1.97,1.15,0.43) * (0.62 + 0.62*light_mask.a);
	return stone + (0.31 + grain) * sky * sun;
}
vec3 masonry(vec2 uv_stone, vec3 n, vec3 tint) {
	vec2 p = world_pos.xz;
	vec2 uv = vec2(p.x - 0.08*p.y, p.y) / 32.0;
	vec4 light_mask = texture(stone_fields, uv);
	if (!art_light) light_mask.ga = vec2(0.0);
	if (prop_finish == 3) {
		// Hard faces retain the paint and baked cavities. Only bevels and
		// upward-facing planes take a strong edge of sky light.
		float sky = smoothstep(0.055,0.93,n.y);
		float side = 0.78 + 0.22 * smoothstep(0.0,1.14,world_pos.y);
		float dust = smoothstep(0.20,0.57,tint.r);
		vec3 gain = vec3(side);
		if (stone_style == -3) {
			gain += (0.25 + 0.85*sky) * vec3(1.74,0.92,0.21) * (0.59+light_mask.a);
			gain += sky * vec3(0.81,0.62,0.39);
			// Use the same slate grain at a smaller scale on vertical faces.
			vec2 local = vec2(p.x - p.y, world_pos.y + 0.32*(p.x+p.y));
			float wear = texture(stone_fields,local*0.095).r - 0.5;
			gain *= 0.93 + 0.13 * light_mask.r + 0.04 * dust + wear * 0.56;
			gain += vec3(0.036,0.043,0.069) * (1.0-sky);
		} else if (stone_style == -2) {
			gain += vec3(0.49,0.87,1.17)*(0.41+light_mask.g)*sky;
		} else if (stone_style == -4) {
			gain += vec3(1.12,0.95,0.61)*(0.25+sky)*(0.5+light_mask.g);
		} else {
			gain += vec3(1.14,0.76,1.16)*(0.25+sky)*(0.54+light_mask.a);
		}
		return tint * gain;
	}
	if (prop_finish != 0) {
		return cover_finish(uv_stone, n, light_mask) * tint;
	}
	vec2 course = p / 12.0;
	float old;
	if (is_top > 0.5) {
		old = texture(top_tex, uv_stone, 1.6).r;
	} else {
		course = vec2(mix(p.y, p.x, across)/10.0, (1.39-world_pos.y)/5.56);
		old = texture(face_tex, uv_stone, 1.4).r;
	}
	vec4 field = texture(stone_fields, course);
	float block = field.b;
	float wear = (old - 0.30) * detail;
	if (stone_style == -4) {
		vec3 rust = vec3(1.00,0.43,0.28) + vec3(0.82,0.68,0.43) * (light_mask.g + 0.36*is_top);
		return (0.17 + field.r*0.52 + wear*0.39) * rust * tint;
	}
	if (stone_style == -5) {
		vec3 violet = vec3(0.73,0.46,0.89) + vec3(0.91,0.69,0.91) * is_top;
		vec3 mineral = vec3(1.24,0.49,1.25)*light_mask.a;
		return (0.12 + field.b*0.39 + wear*0.34) * (violet+mineral) * tint;
	}
	if (stone_style == -6) {
		vec3 basalt = mix(vec3(0.28,0.18,0.43), vec3(0.89,0.68,1.21), is_top);
		float bevel = smoothstep(0.56, 0.72, field.b);
		return (0.19 + wear * 0.16 + field.r * 0.21 + bevel * 0.18) * basalt * tint;
	}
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


## Keep the authored material on plain walls and on the ice map. The two
## masonry programs use the same matte response as their matching paving.
static func for_look(faded: bool, look: Dictionary, alpha: float) -> Shader:
	return wall_shader(faded, look.has("courses"), alpha, look.has("stone_fields"))


## The see-through wall blends smoothly and writes depth so it sorts with itself.
static func wall_shader(faded: bool, regional: bool, alpha: float, stone := false) -> Shader:
	var code := COURSES if regional else SHADER.replace("//BIAS", str(SOFT_BIAS))
	if (regional or stone) and ArtLayers.has(ArtLayers.SURFACES):
		code = code.replace("diffuse_burley;", "diffuse_lambert, specular_disabled;")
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
