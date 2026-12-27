extends RefCounted
## Project the floor's light onto moving surfaces, in their existing pass.
## Region numbers, the 32 m repeat and the 0.08 shear match StageGround.
## All settings belong to a floor's own materials. Another open viewport or
## a floor waiting under cover must never recolour the live one.
const FIELD := """
uniform int zd_region = 0;
uniform sampler2D zd_fields : source_color, filter_linear_mipmap, repeat_enable;

float zd_noise(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
float zd_cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(zd_noise(i),zd_noise(i+vec2(1,0)),f.x),
		mix(zd_noise(i+vec2(0,1)),zd_noise(i+vec2(1,1)),f.x),f.y);
}

// Keep only broad pools on moving figures. Tiny leaf shadows and grout
// would flicker at gameplay scale. No animation clock or extra lights.
vec3 zd_daylight(vec2 p, float up) {
	float sky = 0.26 + 0.74*smoothstep(-0.15,0.87,up);
	if (zd_region < -1) {
		vec4 field = texture(zd_fields, vec2(p.x-0.08*p.y,p.y)/32.0, 0.8);
		if (zd_region == -2) {
			return vec3(0.69,0.79,1.03) + sky*field.g*vec3(0.70,1.10,1.26);
		}
		if (zd_region == -3) {
			return vec3(0.68,0.78,1.0) + sky*field.a*vec3(1.59,0.93,0.29);
		}
		if (zd_region == -4) {
			return vec3(0.84,0.78,0.95) + sky*field.g*vec3(1.09,0.81,0.41);
		}
		return vec3(0.81,0.75,1.0) + sky*field.a*vec3(0.26,1.14,1.07);
	}
	if (zd_region == 1) {
		float pool = smoothstep(0.53,0.87,zd_cloud(p*0.335));
		return vec3(0.63,0.88,1.01) + pool*sky*vec3(1.26,0.94,0.20);
	}
	if (zd_region == 2) {
		vec2 q = vec2(p.x+p.y*0.32,p.y-p.x*0.45);
		float bay = floor((q.x+7.5)/15.);
		float x = mod(q.x+7.5,15.)-7.5;
		float y = mod(q.y+13.+sin(bay*1.218+13.41)*5.,26.)-13.;
		float col = abs(fract(x/1.16)-0.5);
		float row = abs(fract(y/3.8)-0.5);
		float bars = (1.-smoothstep(0.29,0.46,col))*(1.-smoothstep(0.38,0.47,row));
		float opening = (1.-smoothstep(2.15,2.52,abs(x)))*smoothstep(-6.,3.8,y)
			*(1.-smoothstep(2.1,7.9-1.6*col*col,abs(y)));
		float pool = bars*opening + 0.245*exp(-0.15*x*x-0.023*y*y);
		return vec3(0.76,0.84,1.02) + pool*sky*vec3(1.42,0.88,0.32);
	}
	if (zd_region == 3) {
		float band = abs(mod(p.y*0.63-p.x+10.,20.)-10.);
		float shade = (1.-smoothstep(1.97,3.54,band))*smoothstep(0.13,0.74,zd_cloud(p*0.13));
		return mix(vec3(1.11,1.0,0.93),vec3(0.55,0.67,0.89),shade);
	}
	// The ice has no projected roof. Give downward folds a little snow bounce.
	if (zd_region == -1) return vec3(0.93,1.,1.05) + (1.-sky)*vec3(0.03,0.075,0.13);
	return vec3(1.0);
}
"""

## Both baked crowd and skinned armor render through their existing body
## pass. Keep the original painted plate colors stronger than the daylight.
const PLATE := """
		vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX,1.)).xz;
		float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
		ALBEDO *= mix(vec3(1.), zd_daylight(p,up), 0.64);
"""

## The carried lamp is a fill, so the sun still models the folds. Backfaces
## are lining. Silhouette bounce is narrow and cool. Hit and heat readouts
## override the bounce, while the visor keeps its independent material.
const CLOTH := (
	"""
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 dye : source_color = vec4(1.);
uniform bool patterned = true;
uniform float cloth_edge = 0.7;
uniform vec3 rest = vec3(0.);
uniform vec3 heat = vec3(0.);
uniform vec4 hit = vec4(0.);
uniform bool cowl = false;
// Direction of the shoulders in the cloth mesh, hip height, signed pressure.
uniform vec4 pressure = vec4(0.);
varying vec3 cut;
"""
	+ FIELD
	+ """
void vertex() {
	cut = VERTEX;
	vec3 ink = COLOR.rgb;
	COLOR.rgb = mix(ink/12.92,pow((ink+0.055)/1.055,vec3(2.4)),step(vec3(0.04045),ink));
}
void fragment() {
	vec3 pigment = dye.rgb * (patterned ? COLOR.rgb : vec3(1.0));
	vec2 p = (INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xz;
	float up = (mat3(INV_VIEW_MATRIX)*NORMAL).y;
	vec3 sky = zd_daylight(p,up);
	float edge = 1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0);
	vec3 bounce = mix(vec3(0.036,0.065,0.117),vec3(0.126,0.166,0.206),pigment);
	ALBEDO = pigment*sky*(FRONT_FACING ? 1.0 : 0.58);
	ROUGHNESS = 0.96;
	float rim = edge*edge*edge*cloth_edge;
	vec3 glow = heat;
	if (abs(pressure.w) > 0.001) {
		// Follow the local lower hem of the hood and the two shoulder
		// folds on the moving robe. The face and its lens are separate.
		float side = abs(cowl ? cut.z : dot(cut.xz,pressure.xy));
		float front = abs(cowl ? cut.x : dot(cut.xz,vec2(pressure.y,-pressure.x)));
		float seam = cowl ? cut.y + 0.080 - front*0.11 - max(0.,side-0.23)
			: cut.y - pressure.z - 0.167 - side*0.23 + front*0.14;
		float mask = smoothstep(0.039,0.162,side);
		float spill = mask * (1.-smoothstep(0.035,0.156,abs(seam)));
		float piping = mask * (1.-smoothstep(0.015,0.042,abs(seam)));
		if (pressure.w > 0.) {
			// Even a sunlit white fabric takes a deep red edge. Keep
			// its lit facets and the hit override through the pulse.
			ALBEDO *= mix(vec3(1.),vec3(0.38,0.023,0.005),min(1.,pressure.w*spill*1.18));
			glow = glow * 0.27 + pressure.w * (spill*vec3(1.08,0.017,0.002)
				+ piping*vec3(1.49,0.31,0.016));
		} else {
			ALBEDO *= mix(vec3(1.),vec3(0.22,0.34,0.47),-pressure.w*spill);
			glow += -pressure.w * piping * vec3(0.047,0.133,0.19);
		}
	}
	EMISSION = mix(rest + glow + pigment*vec3(0.147,0.174,0.214) + bounce*rim,hit.rgb,hit.a);
}
void light() {
	float angle = max(0.,dot(NORMAL,LIGHT));
	float lambert = mix(angle,smoothstep(0.,0.88,angle),0.38);
	float weight = LIGHT_IS_DIRECTIONAL ? 1.24 : 0.61;
	vec3 lit = lambert*weight*LIGHT_COLOR*ATTENUATION/PI;
	// Roll off saturated fire on the cloth only. The carried fill is
	// warmer than white but has enough green to fall outside this range.
	// Scale all channels together so sparks keep their hue.
	if (!LIGHT_IS_DIRECTIONAL && lit.r > 0.19) {
		float fire = 1.0-smoothstep(0.25,0.50,max(lit.g,lit.b)/lit.r);
		float excess = lit.r-0.19;
		float soft = 0.19+0.20*excess/(0.20+excess);
		lit *= mix(1.0,soft/lit.r,fire);
	}
	DIFFUSE_LIGHT += lit;
}
"""
)

var style := &""
var _cloth: Array[ShaderMaterial] = []
var _hit := Vector4.ZERO
var _heat := Vector3.ZERO
var _pressure := Vector4.ZERO


static func apply(material: ShaderMaterial, biome: StringName) -> void:
	if material == null or biome.is_empty():
		return
	if not ArtLayers.has(ArtLayers.LIGHT):
		return
	# Stage foliage also uses this projection. Resolve the map once the
	# stage script is loaded to avoid a circular preload on startup.
	var district := load("res://src/presentation/world_view/regional_stage.gd") as Script
	var region := 0
	if biome in district.STONE_STYLES:
		region = district.STONE_STYLES[biome]
		material.set_shader_parameter(&"zd_fields", load(district.GROUND_TEXTURES[biome]))
	elif biome == &"frozen_shore":
		region = -1
	elif biome in BiomeBackdrop.VISTAS:
		region = BiomeBackdrop.VISTAS.find(biome) + 1
	material.set_shader_parameter(&"zd_region", region)


func dress(hero) -> void:
	_cloth.clear()
	_fit(hero.hood.get_child(0), hero._hood_mat, 0.89, true)
	if hero.epic != null:
		_fit(hero.epic.cape, hero.epic.fabric_mat, 0.34)
	else:
		_fit(hero.cloak, hero._cloak_mat, 0.65)


func _fit(mesh: MeshInstance3D, source: StandardMaterial3D, edge: float, cowl := false) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(CLOTH)
	apply(mat, style)
	mat.set_shader_parameter(&"dye", source.albedo_color)
	mat.set_shader_parameter(&"patterned", source.vertex_color_use_as_albedo)
	mat.set_shader_parameter(&"cloth_edge", edge)
	mat.set_shader_parameter(&"heat", _heat)
	mat.set_shader_parameter(&"cowl", cowl)
	mat.set_shader_parameter(&"pressure", _pressure)
	mat.set_shader_parameter(&"hit", _hit)
	if source.has_meta(&"rest"):
		var rest: Array = source.get_meta(&"rest")
		var c: Color = rest[0].srgb_to_linear()
		mat.set_shader_parameter(&"rest", Vector3(c.r, c.g, c.b) * rest[1])
	mesh.material_override = mat
	_cloth.append(mat)


func set_hit(value: Vector4) -> void:
	if value == _hit:
		return
	_hit = value
	for m in _cloth:
		m.set_shader_parameter(&"hit", value)


func set_heat(c: Color) -> void:
	var v := Vector3(c.r, c.g, c.b)
	if _heat == v:
		return
	_heat = v
	for m in _cloth:
		m.set_shader_parameter(&"heat", v)


func set_pressure(frame: Transform3D, amount: float) -> void:
	var v := Vector4.ZERO
	if amount != 0.0:
		v = Vector4(frame.basis.z.x, frame.basis.z.z, frame.origin.y, amount)
	if _pressure == v:
		return
	_pressure = v
	for m in _cloth:
		m.set_shader_parameter(&"pressure", v)
