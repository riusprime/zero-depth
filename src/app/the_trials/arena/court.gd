extends Node3D
## The Trials' floating court. The combat floor is flush with the sim plane.
## The balcony and all of the audience move together with the arena centre.

const Mason := preload("res://src/presentation/world_view/crown_masonry.gd")
const Brazier := preload("res://src/presentation/world_view/crown_brazier.gd")
const Choir := preload("choir.gd")
const Regalia := preload("regalia.gd")
const FLOOR := preload("court_floor.gdshader")
const PAVING := preload("res://assets/textures/kit/ground_hollow_crown.png")
const SEAL := preload("res://assets/textures/kit/altar_crown_relief.png")
const STONE := preload("res://assets/textures/kit/stone_hollow_crown.png")
const VOID := Color("#09061a")
## Violet, glacial blue, rose. Each pair spans the natural variation between
## spectators. Shader tints are linear. Only Frenzy turns the litany gold.
const PALETTES := [
	{
		"crown": Color("#d898fb"),
		"spirits": [Vector3(0.23, 0.52, 1.0), Vector3(0.63, 0.28, 1.0)],
		"mist": [Vector3(0.14, 0.43, 1.0), Vector3(0.56, 0.19, 1.0)],
		"glyphs": Vector3(0.27, 0.24, 0.66),
	},
	{
		"crown": Color("#85d9ff"),
		"spirits": [Vector3(0.10, 0.46, 1.0), Vector3(0.08, 0.78, 0.87)],
		"mist": [Vector3(0.04, 0.40, 0.86), Vector3(0.03, 0.61, 0.73)],
		"glyphs": Vector3(0.065, 0.39, 0.63),
	},
	{
		"crown": Color("#f897ce"),
		"spirits": [Vector3(0.92, 0.20, 0.53), Vector3(0.69, 0.24, 0.90)],
		"mist": [Vector3(0.85, 0.12, 0.51), Vector3(0.62, 0.14, 0.84)],
		"glyphs": Vector3(0.59, 0.15, 0.43),
	},
]

var _frame := Node3D.new()
var _throne := Node3D.new()
var _choir := Choir.new()
var _paving := ShaderMaterial.new()
var _stone := StandardMaterial3D.new()
var _crown_light := OmniLight3D.new()
var _seat := 0.0
var _judgment := 0.0
var _condemned := false
var _target := 0.0
var _fervor := 0.0
var _palette := 0
var _crown_tint: Color = PALETTES[0].crown


func setup(centre: Vector2, radius: float) -> void:
	name = "TheCourt"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Local +X is screen right, -Z is the far side of the arena.
	_frame.name = "Balcony"
	_frame.position = SimPlane.to_3d(centre)
	_frame.rotation_degrees.y = IsoRig.YAW_DEG
	add_child(_frame)
	_light()
	_sky()
	_floor(radius)
	_masonry(radius)
	_crown(radius)
	_frame.add_child(_choir)
	_choir.build(radius)
	_apply_palette()


func set_cycle(cycle: int) -> void:
	var palette := (maxi(cycle, 1) - 1) % PALETTES.size()
	if palette == _palette:
		return
	_palette = palette
	if _choir.get_parent() != null:
		_apply_palette()


func _apply_palette() -> void:
	var colors: Dictionary = PALETTES[_palette]
	_crown_tint = colors.crown
	_crown_light.light_color = _crown_tint.lerp(Color("#ffbc91"), _fervor)
	_choir.set_palette(colors)


## A state, never a gameplay timer. Each transition can be interrupted.
func react(stirred: bool, frenzy: bool, cursed := false) -> void:
	_condemned = cursed
	_target = 1.0 if frenzy else (0.36 if stirred else 0.0)


func _process(delta: float) -> void:
	var rise := 1.0 if _condemned else 0.0
	if _fervor == _target and _judgment == rise:
		return
	var speed := 1.9 if _target > _fervor else 1.0
	_fervor = move_toward(_fervor, _target, delta * speed)
	var lean := 0.0 if ViewPrefs.reduced_motion else smoothstep(0.36, 1.0, _fervor)
	_judgment = move_toward(_judgment, rise, delta * 1.45)
	var motion := 0.18 if ViewPrefs.reduced_motion else 1.0
	_throne.rotation.x = (lean * 0.18 + _judgment * 0.12) * motion
	_throne.position.y = 0.26 + _judgment * 0.78 * motion
	_throne.position.z = _seat + _judgment * 0.65 * motion
	_crown_light.light_energy = 1.8 + 4.0 * _fervor + 6.3 * _judgment
	var tint := _crown_tint.lerp(Color("#ffbc91"), _fervor)
	_crown_light.light_color = tint.lerp(Color("#ff397a"), _judgment)
	_paving.set_shader_parameter(&"fervor", _fervor)
	_choir.react(_fervor)


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = VOID
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b0a7e4")
	env.ambient_light_energy = 0.59
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.glow_enabled = GraphicsSettings.glow
	env.glow_intensity = 0.77
	env.glow_hdr_threshold = 1.05
	env.ssao_enabled = GraphicsSettings.ambient_occlusion
	env.ssao_radius = 1.25
	env.ssao_intensity = 2.4
	var space := WorldEnvironment.new()
	space.environment = env
	add_child(space)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 150, 0)
	sun.light_energy = 1.30
	sun.light_color = Color("#e6dcff")
	sun.shadow_enabled = GraphicsSettings.shadows != "off"
	sun.shadow_blur = StageView.SHADOW_BLUR
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	RenderSwitches.apply_sun(sun)
	add_child(sun)


func _sky() -> void:
	var sky := BiomeBackdrop.new()
	add_child(sky)
	sky.build(&"starfall", VOID)
	# The 30 m arena fits a wider view than a campaign room. Keep the
	# northern edge of the galaxy inside the rig's 100 m far plane.
	sky.deep.position.y = -8.0
	var deep := sky.deep.material_override as ShaderMaterial
	var mid := sky.mid.material_override as ShaderMaterial
	# These two transparent sheets extend behind the entire gallery.
	# Render both first, including behind the far braziers and spirit mist.
	deep.render_priority = -120
	mid.render_priority = -119
	deep.set_shader_parameter(&"brightness", 0.45)
	deep.set_shader_parameter(&"tile_m", 62.0)
	mid.set_shader_parameter(&"brightness", 0.32)
	mid.set_shader_parameter(&"tile_m", 54.0)


func _floor(radius: float) -> void:
	var base := CylinderMesh.new()
	base.radial_segments = 128
	base.top_radius = radius + 0.15
	base.bottom_radius = radius + 0.15
	base.height = 0.45
	_paving.shader = FLOOR
	_paving.set_shader_parameter(&"paving", PAVING)
	_paving.set_shader_parameter(&"seal", SEAL)
	_paving.set_shader_parameter(&"grain", STONE)
	_paving.set_shader_parameter(&"radius", radius)
	var slab := MeshInstance3D.new()
	slab.name = "Seal"
	slab.mesh = base
	slab.material_override = _paving
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slab.position.y = -0.5 * base.height
	_frame.add_child(slab)


func _masonry(radius: float) -> void:
	_stone.albedo_texture = STONE
	_stone.vertex_color_use_as_albedo = true
	_stone.vertex_color_is_srgb = true
	_stone.roughness = 0.71
	_stone.emission_enabled = true
	_stone.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_stone.emission = Color.WHITE
	_stone.emission_energy_multiplier = 0.19
	# Use the same mitred stone and brass as the final arena, sunken on the
	# near arc so even a Keeper pressed against the edge is in plain view.
	var reach := radius + Regalia.PARAPET_OFFSET
	var bays := MultiMesh.new()
	bays.transform_format = MultiMesh.TRANSFORM_3D
	bays.mesh = Mason.new().wall(0.0, false, reach)
	bays.instance_count = Regalia.BAYS
	for k in Regalia.BAYS:
		var azimuth := TAU * k / Regalia.BAYS
		var point := Vector3(cos(azimuth), 0.0, sin(azimuth)) * reach
		point.y = Regalia.bay_height(azimuth)
		bays.set_instance_transform(k, Transform3D(Basis(Vector3.UP, -azimuth), point))
	var ring := MultiMeshInstance3D.new()
	ring.name = "Parapet"
	ring.multimesh = bays
	ring.material_override = _stone
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_frame.add_child(ring)
	var trim := Regalia.new()
	trim.build(radius)
	_frame.add_child(trim)
	var plinth := Mason.new().plinth()
	var fires := Brazier.new()
	_frame.add_child(fires)
	for side: int in [-1, 1]:
		for i: int in [1, 3, 5, 7]:
			var angle := TAU * i / Regalia.BAYS * side
			var pillar := MeshInstance3D.new()
			pillar.mesh = plinth
			pillar.material_override = _stone
			pillar.scale = Vector3.ONE * 0.8
			pillar.rotation.y = -angle + PI * 0.5
			pillar.position = Vector3(sin(angle), 0.0, -cos(angle)) * (radius + 0.78)
			pillar.position.y = -0.71
			_frame.add_child(pillar)
			var bowl := Node3D.new()
			bowl.position.y = 1.60
			pillar.add_child(bowl)
			fires.mount(bowl, side * i)


func _crown(radius: float) -> void:
	_throne.name = "HollowCrown"
	_seat = -radius - 0.75
	_throne.position = Vector3(0, 0.26, _seat)
	_frame.add_child(_throne)
	var body := ColossusAvatar.new()
	body.setup()
	body.rotation.y = -PI * 0.5
	body.scale = Vector3.ONE * 0.83
	_throne.add_child(body)
	_crown_light.position = Vector3(0, 1.8, 1.55)
	_crown_light.omni_range = 4.0
	_crown_light.light_energy = 1.8
	_throne.add_child(_crown_light)
