extends RefCounted
## Existing MultiMesh chunks, same texture and shadow policy. Movement is in
## model space so the soil end never slides and all instances share a draw.
const STYLES := {&"grass_tuft": 0, &"dry_shrub": 1, &"mushroom_cluster": 2}
const Light := preload("actor_light.gd")
const SHADER := (
	"""
shader_type spatial;
render_mode cull_back, diffuse_burley;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 dye : source_color = vec4(1.0);
uniform bool shading = true;
uniform float wind = 0.0;
uniform int flora = 0;
varying vec3 warmth;
"""
	+ Light.FIELD
	+ """
void vertex() {
	float h = clamp(VERTEX.y,0.0,1.0);
	vec2 at = MODEL_MATRIX[3].xz;
	float phase = dot(at,vec2(0.33,0.59));
	float patch = fract(dot(at,vec2(7.315,-8.213)));
	float tip = h*h;
	vec3 fleck = mix(vec3(0.92,0.93,0.89), vec3(1.21,1.08,0.83), patch);
	warmth = mix(vec3(0.81,0.89,0.91),fleck,h);
	if (flora == 3) {
		// Seat solid fragments on the floor. Vary stone by cluster, not by face.
		vec3 rock = mix(vec3(.84,.87,.94),vec3(1.13,1.04,.92),patch);
		warmth = rock * mix(.65, 1.0, smoothstep(.02,.65,h));
	} else if (flora == 2) {
		// Cap color varies between moss beds. Keep the stalk neutral.
		warmth *= mix(vec3(1.0), vec3(1.37,1.17,0.89),tip);
	} else if (wind > 0.0) {
		float bend = sin(phase+TIME*1.35) + 0.33*sin(phase*1.61+TIME*2.15+VERTEX.x);
		float sway = (flora == 0 ? 0.064 : 0.029) * wind * tip * bend;
		VERTEX.xz += vec2(sway,0.38*sway);
	}
}
void fragment() {
	vec3 base = texture(paint,UV).rgb * dye.rgb;
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	vec3 sun = zd_daylight(p,up);
	ALBEDO = base * warmth * (shading ? COLOR.rgb : vec3(1.0)) * sun;
	ROUGHNESS = 0.94;
}
"""
)

var _wind: Array[ShaderMaterial] = []
var _moving := false


static func program(double_sided: bool) -> Shader:
	var code := SHADER.replace("cull_back", "cull_disabled") if double_sided else SHADER
	return FxTextures.shader(code)


func finish(id: StringName, source: StandardMaterial3D, shade: bool, style := &"") -> Material:
	if (
		ArtLayers.has(ArtLayers.SCENERY)
		and (
			STYLES.has(id)
			or (
				not style.is_empty()
				and (
					id
					in [
						&"rubble_small",
						&"debris_low",
						&"bone_pile",
						&"boulder_small",
						&"meteorite",
						&"star_crystal",
						&"ice_shard",
						&"snow_drift"
					]
				)
			)
		)
		and source.albedo_texture != null
		and source.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and ViewPrefs.effects_density != "low"
	):
		var mat := ShaderMaterial.new()
		mat.shader = program(source.cull_mode == BaseMaterial3D.CULL_DISABLED)
		mat.set_shader_parameter(&"paint", source.albedo_texture)
		mat.set_shader_parameter(&"dye", source.albedo_color)
		mat.set_shader_parameter(&"shading", shade)
		mat.set_shader_parameter(&"flora", STYLES.get(id, 3))
		Light.apply(mat, style)
		if id in [&"grass_tuft", &"dry_shrub"]:
			_wind.append(mat)
			_moving = not ViewPrefs.reduced_motion
			mat.set_shader_parameter(&"wind", 1.0 if _moving else 0.0)
		return mat
	if not shade:
		return source
	var solid := source.duplicate() as StandardMaterial3D
	solid.vertex_color_use_as_albedo = true
	solid.vertex_color_is_srgb = false
	return solid


func sync() -> void:
	var move := not ViewPrefs.reduced_motion and ViewPrefs.effects_density != "low"
	if move == _moving:
		return
	_moving = move
	for material: ShaderMaterial in _wind:
		material.set_shader_parameter(&"wind", 1.0 if _moving else 0.0)
