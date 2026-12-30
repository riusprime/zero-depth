extends RefCounted
## Dress the full trading post. Preserve the painted wrinkles, counters,
## wares and merchant of the source model, including its original pivot.
const Forge := preload("res://src/presentation/world_view/device_forge.gd")
const FABRIC := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D painted : source_color, filter_linear_mipmap;
uniform sampler2D weave : repeat_enable, filter_linear_mipmap;
uniform vec3 canvas : source_color;
uniform vec3 hem : source_color;
uniform float rib;
uniform bool abyss = false;
uniform vec3 hero = vec3(0.0, -32.0, 0.0);
varying vec3 local;
void vertex() {
	local = VERTEX;
	float edge = smoothstep(1.89,2.13,local.y);
	float span = 1.0 - smoothstep(0.1,1.58,abs(local.z));
	VERTEX.y -= edge * span * (0.065 + 0.026 * sin(local.x*4.2 + local.z));
}
void fragment() {
	// A soft cutaway follows the hero only where the canopy is actually in front.
	vec3 focus = (VIEW_MATRIX * vec4(hero,1.0)).xyz;
	float block = smoothstep(0.05,0.42,VERTEX.z - focus.z);
	if (block > 0.0) {
		float offset = length((VERTEX.xy-focus.xy) * vec2(1.0,0.78));
		float noise = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(0.06711,0.00584))));
		if (noise < block * (1.0-smoothstep(0.566,0.77,offset))) { discard; }
	}
	vec3 original = texture(painted, UV).rgb;
	float light = dot(original, vec3(0.30,0.59,0.11));
	float phase = local.z*1.35 + sin(local.x*2.7 + local.z)*0.024;
	float band = abs(fract(phase+0.5)-0.5);
	float selvedge = smoothstep(rib,rib+0.017,band);
	float stripe = 1.0 - smoothstep(0.012,0.022,abs(band-rib+0.042));
	vec3 dye = mix(canvas,hem, max(selvedge,stripe*0.68));
	float cloth = smoothstep(1.827,2.032,local.y);
	vec2 sheet = local.xz + local.y * vec2(0.21,0.56);
	float grain = clamp((texture(weave, sheet*0.34).g-0.65)*10.0,-0.27,0.29);
	float roll = sin(phase*7.2 + local.x)*0.065 + sin(phase*14.3 + local.x*2.7)*0.046;
	vec3 thread = dye * (0.65 + 1.52*light + grain + roll) + original*0.21;
	vec3 wood = original * (1.24 + grain * 1.23);
	ALBEDO = mix(wood, thread, cloth);
	EMISSION = ALBEDO*mix(0.066,0.205,cloth);
	if (abyss) {
		// The dark canopy keeps the hand-painted fabric folds. Silver-violet
		// selvedges pick up the crystals while the warm lights stay under it.
		vec3 plum = mix(canvas,hem,max(selvedge,stripe*0.68));
		vec3 roof = plum * (0.32 + 1.53 * light + grain * 0.62 + roll * 0.8);
		vec3 stain = vec3(0.52,0.45,0.76) + vec3(0.09,0.05,0.14) * light;
		ALBEDO = mix(wood * stain, roof, cloth);
		EMISSION = ALBEDO * mix(0.042,0.29,cloth) + vec3(0.009,0.001,0.025) * cloth;
	}
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.92;
}
"""
const DYES := {
	&"wispwood": ["#678147", "#D9AC5E", 0.401],
	&"belfry": ["#553344", "#C78E48", 0.43],
	&"hanging_market": ["#237D7B", "#F4D597", 0.26],
	&"void": ["#501D76", "#CD88F4", 0.401],
}
const BRASS := Color("#af783a")
const Y := Vector3.UP
const X := Vector3.RIGHT


static func dress(stall: MeshInstance3D, biome: StringName, glow: Material) -> void:
	stall.name = "TradingPost"
	var source := stall.material_override as StandardMaterial3D
	if source == null or source.albedo_texture == null:
		return
	var colors: Array = DYES[biome]
	var fabric := ShaderMaterial.new()
	fabric.shader = FxTextures.shader(FABRIC)
	fabric.set_shader_parameter("painted", source.albedo_texture)
	fabric.set_shader_parameter("weave", Forge.STONE)
	fabric.set_shader_parameter("canvas", Color(colors[0]))
	fabric.set_shader_parameter("hem", Color(colors[1]))
	fabric.set_shader_parameter("rib", colors[2])
	fabric.set_shader_parameter("abyss", biome == &"void")
	stall.material_override = fabric
	var hardware := Forge.new()
	var glass := Forge.new()
	for at: Vector3 in [Vector3(1.207, 2.536, -1.479), Vector3(-1.051, 2.456, 1.71)]:
		var s := signf(at.x)
		hardware.disc(at, 0.12, 0.116, BRASS, Y, 0.49)
		var bar := at + X * s * 0.289
		hardware.pole(at, bar, 0.045, BRASS)
		hardware.pole(bar, bar - Y * 0.254, 0.022, BRASS)
		var bulb := bar - Y * 0.435
		hardware.lathe(bulb, [[0.118, 0.152], [0.174, 0.087], [0.213, 0.028]], BRASS, Y, 8, 0.56)
		hardware.disc(bulb - Y * 0.146, 0.123, 0.068, BRASS, Y, 0.42)
		glass.lathe(bulb, [[-0.139, 0.093], [0.063, 0.123], [0.122, 0.095]], Color.WHITE, Y, 8)
		for j in 4:
			var u := X.rotated(Y, j * PI / 2)
			hardware.pole(bulb + u * 0.125 + Y * 0.123, bulb + u * 0.106 - Y * 0.143, 0.015, BRASS)
		match biome:
			&"wispwood":
				for j in 5:
					var v := X.rotated(Y, j * TAU / 5.0)
					hardware.oval(
						at + Y * 0.112 + v * 0.078,
						0.351,
						0.063,
						Color("#92ad4c"),
						(v + Y * 0.98).normalized()
					)
			&"belfry":
				hardware.gear(at + Y * 0.139, 0.178, BRASS, X, 8)
			&"void":
				# A split basalt finial around a lilac core. Both ride the bracket's single draw.
				var stone := Color("#67408D")
				hardware.lathe(at, [[0.048, 0.089], [0.225, 0.189]], stone, Y, 4, 0.32)
				hardware.lathe(
					at,
					[[0.224, 0.12], [0.297, 0.166], [0.359, 0.099]],
					Color("#FD83DB"),
					Y,
					4,
					0.0,
					1.65
				)
				hardware.lathe(
					at, [[0.345, 0.177], [0.71, 0.012]], Color("#B444DE"), Y, 4, 0.21, 0.59
				)
			_:
				hardware.oval(at + Y * 0.117, 0.332, 0.087, Color("#37ac9c"))
	_stock(hardware, colors)
	hardware.put(stall, "Brackets")
	var lamps := glass.put(stall, "Lanterns")
	lamps.material_override = glow
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The back of the merchant's shelves faces the camera in westward rooms.
## A folded runner and sample jars make that face as recognizable as the counter.
static func _stock(f: Forge, dyes: Array) -> void:
	var dyed := Color(dyes[0])
	var hem := Color(dyes[1])
	var shelf := Vector3(-1.314, 1.655, 0.065)
	f.block(shelf, Vector3(0.405, 0.056, 1.237), dyed)
	for i in 10:
		var at := (
			shelf
			+ Vector3(
				-0.174 + 0.013 * sin(i * 2.8), -0.209 + 0.023 * sin(i * 0.7), 0.108 * (i - 4.5)
			)
		)
		f.block(at, Vector3(0.062, 0.475, 0.119), dyed.lightened(0.03 * (i % 2)))
		f.block(at - Y * 0.175, Vector3(0.071, 0.033, 0.116), hem)
		f.pole(at - Y * 0.229, at - Y * 0.32, 0.013, hem)
	for i in 3:
		var p := shelf + Vector3(0.053, 0.025, 0.313 * (i - 1))
		var h := 0.131 + 0.053 * (i % 2)
		f.lathe(
			p, [[0, 0.09], [0.076, 0.132], [h, 0.095], [h + 0.063, 0.074]], hem.darkened(i * 0.23)
		)
		f.disc(p + Y * (h + 0.058), 0.092, 0.032, BRASS, Y, 0.37)
		f.disc(p + Y * (h + 0.079), 0.054, 0.014, dyed)
