extends Node3D
## The actual outfit and animation rig, posed only from the double's cues.
## The moving fracture shader belongs to this copy alone.

const Heroes := preload("../heroes/rigs.gd")
const Energy := preload("energy_ball.gd")
const PH := WorldReader.FORGOTTEN_PHASE
const M := WorldReader.FORGOTTEN_MOVE
const CLOTH := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 dye : source_color;
uniform bool woven;
uniform float height;
uniform vec3 centre;
uniform float time;
uniform float struck;
uniform float hot;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec3 p = world-centre;
	float ripple = sin(p.x*23.4 + p.z*17.3 + sin(p.y*26.0 + time));
	float wave = sin(17.2*p.y + 13.2*p.z + p.x*5.2 + ripple*0.43 + time*0.77);
	float edge = height - p.y + ripple*0.057 + wave*0.031;
	if (edge<0.0) { discard; }
	vec3 tint = dye * (woven ? COLOR.rgb : vec3(1.0));
	float cut = 0.145*sin(p.y*18.0+time) + 0.09*sin(57.0*p.y+time*0.6);
	float vein = abs(sin(9.8*p.x+5.0*p.z + 5.2*p.y + cut*3.1 + 0.41*wave + time*0.38));
	float rim = pow(1.0-abs(dot(normalize(NORMAL),VIEW)), 2.5);
	float light = (1.0-smoothstep(0.012,0.12,vein)) * smoothstep(0.0,0.38,wave+0.38);
	ALBEDO = vec3(0.021,0.009,0.039) + tint * vec3(0.29,0.21,0.38);
	ROUGHNESS = 0.67;
	EMISSION = tint*0.08 + vec3(0.46,0.096,1.0)*(rim*0.81+light*(2.5+hot)+hot*0.055);
	EMISSION += vec3(1.66,0.61,2.4)*exp(-17.0*edge) + vec3(0.78,0.39,1.05)*struck;
}
"""
const ACCENTS := {
	&"ember_core": Color("#FF9A5E"),
	&"frost_core": Color("#79DDFF"),
	&"storm_core": Color("#FFDF6A"),
	&"venom_core": Color("#A6E963"),
	&"blood_core": Color("#FA506D"),
	&"gun_spread": Color("#EDBBFF")
}

var avatar: PlayerAvatar
var _blade: SummonedBlade
var _materials: Dictionary = {}
var _palm: MeshInstance3D
var _hit_tick := -999
var _last_hp := 0


func setup(r: WorldReader, actors: ActorViews, z: Dictionary) -> void:
	name = "TheForgottenSelf"
	var look := actors.hero_look.duplicate(true)
	var rig := Heroes.Reed if DuelistAvatar.wears(r, look) else actors.hero_rig
	avatar = rig.new()
	avatar.setup()
	avatar.set_look(look)
	if z.hero == &"blade":
		_blade = SummonedBlade.new()
		_blade.pose_reflection(Vector3.UP * 0.65, 0.0, 1.44)
		add_child(_blade)
	add_child(avatar)
	# Suppress player-only rune rings and keep the player's weapon pose separate.
	avatar.set_process(false)
	avatar.runes.hide()
	avatar.runes.back.hide()
	avatar.arms.blade = _blade
	_darken(self)
	_palm = Energy.sphere(self, 0.145, Energy.emissive(Color("#DEBBFF"), 2.4))
	hide()


func _darken(n: Node) -> void:
	if n is MeshInstance3D and n.mesh != null:
		var color := Color.WHITE
		var woven := true
		var src: Material = n.material_override
		if src == null and n.mesh.get_surface_count():
			src = n.mesh.surface_get_material(0)
		if src is StandardMaterial3D:
			color = src.albedo_color
			woven = src.vertex_color_use_as_albedo
		if n == avatar.visor:
			color = Color("#FF6EFA")
		var key := Vector2i(color.to_rgba32(), int(woven))
		if not _materials.has(key):
			var ink := ShaderMaterial.new()
			ink.shader = FxTextures.shader(CLOTH)
			ink.set_shader_parameter("dye", color)
			ink.set_shader_parameter("woven", woven)
			_materials[key] = ink
		n.material_override = _materials[key]
		n.material_overlay = null
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in n.get_children():
		_darken(child)


func sync(r: WorldReader, z: Dictionary) -> void:
	var age: int = z.elapsed
	var duel: bool = z.phase == PH.DUEL
	var assembling: bool = z.phase == PH.INTRO
	var falling: bool = z.phase == PH.REVEAL
	var show_body := (
		duel or (assembling and age >= 70) or (falling and age <= WorldReader.SOUL_RISE)
	)
	visible = show_body
	avatar.set_process(show_body)
	if not show_body:
		return
	var at: Vector2 = z.fall if falling else z.pos
	position = SimPlane.to_3d(at)
	var tick := r.tick()
	var calm := ViewPrefs.reduced_motion
	var k := 1.0
	if assembling:
		k = smoothstep(70.0, 145.0, age)
	elif falling:
		k = 1.0 - smoothstep(10.0, WorldReader.SOUL_RISE, age)
	var cutting: bool = duel and z.move == M.CUT
	var since := int(z.age) - WorldReader.DOUBLE_TELL
	var wind: bool = duel and z.move not in [M.STEP, M.REST]
	var aim: int = z.facing
	if cutting:
		var cut := since - WorldReader.DOUBLE_CUT_SWING
		var sweep := smoothstep(-1.0, 7.0, cut)
		var back := smoothstep(30.0, 46.0, since)
		var strike := float(WorldReader.DOUBLE_CUT_ARC) * (1.0 - 2.0 * sweep)
		aim = z.aim if since >= 10 and since < 30 else z.facing
		_pose_blade(aim, lerpf(strike, 0.0, back), lerpf(1.6, 2.45, smoothstep(-9, 0, cut)))
	elif _blade != null:
		_pose_blade(aim, 470.0, 1.48)
	var swing := (
		clampi(since - WorldReader.DOUBLE_CUT_SWING + 10, 1, 24) if cutting and since > 8 else 0
	)
	var pulse := wind and since >= 0 and since < 3
	var held := wind or (assembling and age > 106)
	avatar.apply_state(
		{
			"tick": tick,
			"pos": at,
			"aim": aim,
			"dead": falling,
			"dashing":
			(
				duel
				and (
					z.move == M.STEP
					or (
						cutting
						and (since >= 0 and since < 11 or since >= WorldReader.DOUBLE_CUT_BACK)
					)
				)
			),
			"gun": z.hero != &"blade",
			"shooting": held,
			"shot": pulse,
			"combo": 0,
			"swing_t": swing,
			"swing_angle": aim,
			"swing_ticks": 24,
			"sweep_ticks": 14,
			"active_tick": 10
		}
	)
	if avatar.has_method("command"):
		avatar.call("command", held, pulse, false, aim)
	if duel and z.hp < _last_hp:
		_hit_tick = tick
	_last_hp = z.hp
	var hit := (1.0 - smoothstep(0.0, 5.0, tick - _hit_tick)) * (0.1 if calm else 0.35)
	var heat := clampf(float(z.age) / WorldReader.DOUBLE_TELL, 0, 1) if wind else 0.0
	for ink: ShaderMaterial in _materials.values():
		ink.set_shader_parameter("time", tick / (220.0 if calm else 60.0))
		ink.set_shader_parameter("height", lerpf(-0.15, 1.64, k))
		ink.set_shader_parameter("centre", position)
		ink.set_shader_parameter("struck", hit)
		ink.set_shader_parameter("hot", heat)
	_palm.visible = held and z.hero == &"gun" and k > 0.72
	if _palm.visible:
		_palm.position = (
			avatar.call("palm_centre") if avatar.has_method("palm_centre") else Vector3.UP * 0.72
		)
		_palm.scale = Vector3.ONE * (0.51 + heat * 0.83)
		var mat := _palm.material_override as StandardMaterial3D
		mat.emission = ACCENTS.get(z.accent, Color("#C17AFF"))
		mat.albedo_color = mat.emission


func _pose_blade(aim: int, offset: float, span: float) -> void:
	var angle := SimPlane.yaw_of(aim) + offset * TAU / 4096.0
	_blade.pose_reflection(Vector3.UP * 0.665, angle, span)
