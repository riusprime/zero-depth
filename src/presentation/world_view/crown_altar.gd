extends AltarStage
## The arrival altar's footprint and cadence. Two independent channels lead in
## from the pylons. Once the Crown rises, all three courses settle under the
## combat telegraphs and each fallen body extinguishes an opposing pair of gems.
const Stone := preload("crown_stone.gd")
const FLUSH := 0.01
const CRIMSON := Color("#e12646")
const SINK_TICKS := 39.0
const GRAIN := preload("res://assets/textures/kit/stone_hollow_crown.png")
const MEDALLION := preload("res://assets/textures/kit/altar_crown_relief.png")
const FINISH := preload("crown_altar.gdshader")

var surface := ShaderMaterial.new()
var courses: Array[MeshInstance3D] = []
var channels: Array[StandardMaterial3D] = []
var sunk := 0.0
var _right := false
var _phase := -1
var _lost := 0.0


func _build() -> void:
	body.name = "Body"
	add_child(body)
	surface.shader = FINISH
	surface.set_shader_parameter("stone", GRAIN)
	surface.set_shader_parameter("seal", MEDALLION)
	surface.set_shader_parameter("seal_radius", Stone.SEAL_R)
	for tier in MODEL_STEPS.size():
		var piece := _mesh("Course%d" % tier, Stone.new().course(tier), surface, Vector3.ZERO, body)
		courses.append(piece)
	for i in 2:
		var line := StandardMaterial3D.new()
		_emissive(line, look.color)
		line.albedo_color = Color("#201728")
		line.emission = Color("#492888")
		var slot := _mesh("Vein%d" % i, Stone.new().channels(i), line, Vector3.ZERO, courses[0])
		slot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		channels.append(line)
	look.rune_size = 0.43
	look.rune_height = 1.04
	_build_effects(MODEL_TOP)
	landing.visible = false
	motes.amount = 32
	var grit := dust.mesh.material as StandardMaterial3D
	grit.albedo_texture = FxTextures.soft_dot()
	grit.albedo_color = Color("#a187b5")


func _build_jewels() -> void:
	var shape := Stone.new().garnet()
	for j in look.jewels:
		var mat := Stone.material(0.26)
		mat.roughness = 0.17
		mat.metallic_specular = 0.74
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		mat.emission = Color("#773781")
		_jewel_mats.append(mat)
		var at := Stone.socket(j) + Vector3.UP * MODEL_TOP
		var ruby := _mesh("Garnet%d" % j, shape, mat, at, courses[0])
		ruby.rotation.y = TAU * j / 6.0
		jewels.append(ruby)
	_jewel_glow.resize(look.jewels)


func height_at(at: Vector3) -> float:
	var d := Vector2(at.x - position.x, at.z - position.z).length()
	for tier in MODEL_STEPS:
		if d <= tier.x:
			return lerpf(tier.y, FLUSH, sunk)
	return 0.0


func read_state(reader: WorldReader) -> void:
	_right = reader.approach_pylon_lit(0)
	_phase = reader.final_phase()
	_lost = _phase + reader.final_shatter_permille() * 0.001
	if reader.final_won():
		_lost = 3.0
	var elapsed := reader.tick() - reader.approach_fight_tick()
	var depth := 0.0 if _phase < 0 else (1.0 if calm else smoothstep(0.0, SINK_TICKS, elapsed))
	if sunk == depth:
		return
	sunk = depth
	for gem in jewels:
		gem.scale.y = lerpf(1.0, 0.095, sunk)
	for k in courses.size():
		courses[k].position.y = (FLUSH - MODEL_STEPS[k].y) * sunk
		# Once flush, no step should cast over the warning decals.
		courses[k].cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if sunk >= 1.0
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		)


func _powered(right: bool) -> float:
	return 1.0 if share >= 1.0 or (share > 0.0 and right == _right) else 0.0


func rune_glow(i: int) -> float:
	if _phase >= 0:
		return energy * (1.0 - sunk)
	if progress < 0.0:
		return _powered(runes[i].position.dot(Stone.SIDE) > 0.0)
	return super.rune_glow(i) * (1.0 - 0.3 * energy)


func jewel_glow(j: int) -> float:
	if _phase >= 0:
		var pair := clampf(1 + j % 3 - _lost, 0.0, 1.0)
		return pair * lerpf(1.0, 0.3, sunk)
	return _powered(Stone.socket(j).dot(Stone.SIDE) > 0.0) + energy


func _apply() -> void:
	super._apply()
	var lit := 1.0 - sunk
	for j in jewels.size():
		var gem := _jewel_mats[j]
		gem.albedo_color = Color.WHITE if _jewel_glow[j] > 0.0 else Color("#a17587")
		gem.emission_energy_multiplier = 0.035 * lit + 0.47 * _jewel_glow[j]
	for i in 2:
		var channel := channels[i]
		var charge := _powered(i == 0) * (1.1 + 1.2 * energy)
		channel.emission_energy_multiplier = (0.12 + charge) * lit
	surface.set_shader_parameter("charge", energy * lit)
	light.light_energy *= 0.38 * lit
	swirl.visible = false  # The inlaid crown takes the charge instead of the flat spawn sigil.
	if calm:
		ring.rotation.y = 0.0
		shock.visible = false


func set_burst(t: float) -> void:
	super.set_burst(-1.0 if calm else t)


func puff() -> void:
	if not calm:
		super.puff()
