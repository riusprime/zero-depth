extends AvatarBase
## Shared rigs for the cut models and their hand-built fallbacks. Each pose
## writes the same drives to the live pivots or the VAT crowd.
const Motion := preload("motion.gd")
const Forest := preload("wispwood.gd")
const Tower := preload("belfry.gd")
const Bazaar := preload("market.gd")
const Bench := preload("workbench.gd")
const Facets := preload("void_relief.gd")
const FoldMotion := preload("fold_motion.gd")

## [builder, pattern, height for bar and spawn sink, tell colour]
const MODELS := {
	WorldReader.KIND_VOID_RAY: [Facets, &"void_ray", 1.12, Color("#FF6FEF")],
	WorldReader.KIND_VOID_BLOOM: [Facets, &"void_bloom", 1.44, Color("#FD84FF")],
	WorldReader.KIND_VOID_WEAVER: [Facets, &"void_weaver", 1.29, Color("#DF60FF")],
	WorldReader.KIND_VOID_STALKER: [Facets, &"void_stalker", 0.9, Color("#C862FF")],
	WorldReader.KIND_VOID_KNIGHT: [Facets, &"void_knight", 1.87, Color("#D264FF")],
	WorldReader.KIND_FAULT_REGENT: [Facets, &"fault_regent", 2.84, Color("#FFB561")],
	WorldReader.KIND_VOID_SENTRY: [Facets, &"void_sentry", 1.38, Color("#EA7DFF")],
	WorldReader.KIND_ROOTBINDER: [Forest, &"rootbinder", 1.43, Color("#bbf84d")],
	WorldReader.KIND_THORNBACK: [Forest, &"thornback", 0.88, Color("#ff8b29")],
	WorldReader.KIND_BELL_KEEPER: [Tower, &"bell_keeper", 1.59, Color("#de9aff")],
	WorldReader.KIND_CHAIN_WRAITH: [Tower, &"chain_wraith", 1.52, Color("#d898ff")],
	WorldReader.KIND_CARPET_RIDER: [Bazaar, &"carpet_rider", 1.2, Color("#ff4631")],
	WorldReader.KIND_GLASSBLOWER: [Bazaar, &"glassblower", 1.21, Color("#ffb138")],
}
static var _patterns := {}

var kind: int
var joints: Dictionary[StringName, Node3D] = {}
var accent: StandardMaterial3D

var vat := false
var has_model := false

var _fold: FoldMotion
var _body: Node3D
var _rows := []
var _drives := PackedFloat32Array()
var _lift := 0.0
var _glow := 0.0
var _height := 0.0
var _rise := 1.0
var _stride := 0.0
var _walk := 0.0
var _wind := 0.0
var _raised := 0.0
var _state := WorldReader.STATE_MOVE
var _beat := 0
var _first_impact := 0.0
var _facing := Vector2.RIGHT
var _bank := 0.0
var _lean := 0.0
var _rebound := 0.0
var _wave_phase := 0.0


func attach(view: ActorViews, root: Node3D, facing: Node3D, p_kind: int) -> float:
	kind = p_kind
	look_kind = kind
	view._solo_vat(root, self, p_kind)
	# Use the floor warm-up key, including for variants with their own skin.
	enemy_tint = view.enemy_tint
	setup()
	facing.add_child(self)
	root.set_meta(&"enemy_avatar", self)
	if kind == WorldReader.KIND_FAULT_REGENT:
		root.set_meta(&"elite", true)
	root.set_meta(&"mats", body_materials.duplicate())
	return _height


func setup() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var info: Array = MODELS[kind]
	_height = info[2]
	name = String(info[1]).to_pascal_case()
	if info[0] == Facets:
		_fold = FoldMotion.new()
		_drives.resize(FoldMotion.DRIVES.size())
	else:
		_drives.resize(Motion.DRIVES.size())
	# Fold cuts carry vertex dyes directly. Only the regional models use a texture atlas.
	var model: Dictionary = {} if _fold != null else EnemyModels.get_model(info[1])
	has_model = not model.is_empty()
	if vat:
		_pose()
		return
	_body = Node3D.new()
	_body.name = "Stride"
	add_child(_body)
	var coat := ActorViews.flashable(plain_material(Color.WHITE))
	coat.roughness = 0.76
	body_materials.append(coat)
	accent = plain_material(info[3])
	accent.emission_enabled = true
	accent.emission = info[3]
	if has_model:
		coat.albedo_texture = model["texture"]
		coat.set_meta(&"enemy_tex", true)
		coat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_imported(model, coat)
	else:
		coat.vertex_color_use_as_albedo = true
		_local(info, coat)
	if _fold != null:
		_rows = FoldMotion.rows_for(kind, _body, joints)
	else:
		_rows = Motion.rows_for(kind, _body, joints)
	_pose()


func _joint(key: StringName, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = String(key).to_pascal_case()
	pivot.position = at
	joints[key] = pivot
	_body.add_child(pivot)
	return pivot


func _imported(model: Dictionary, coat: StandardMaterial3D) -> void:
	var factor: float = model["scale"]
	for key: StringName in model["parts"]:
		var part: Dictionary = model["parts"][key]
		var pivot := _joint(key, part["pivot"] * factor)
		var skin := MeshInstance3D.new()
		skin.mesh = part["mesh"]
		skin.scale = Vector3.ONE * factor
		skin.extra_cull_margin = 0.5
		var dye := EnemyPalettes.Swatch.coat_for(kind, key, coat, body_materials)
		for i in skin.mesh.get_surface_count():
			skin.set_surface_override_material(i, accent if part["surfaces"][i] == &"glow" else dye)
		pivot.add_child(skin)


func _local(info: Array, coat: StandardMaterial3D) -> void:
	if not _patterns.has(kind):
		if Facets.MESHES.has(info[1]):
			_patterns[kind] = Facets.plates(info[1])
		else:
			var maker: Bench = info[0].new()
			maker.call(info[1])
			_patterns[kind] = maker.finish()
	for key: StringName in _patterns[kind]:
		var data: Array = _patterns[kind][key]
		var size := 1.21 if kind == WorldReader.KIND_FAULT_REGENT else 1.0
		var pivot := _joint(key, data[0] * size)
		var surface := coat
		if _fold != null and key == &"mask":
			# Porcelain holds a soft moonlit value against dark side light.
			surface = coat.duplicate()
			surface.emission_enabled = true
			surface.emission = Color("#ADD0FF")
			surface.emission_energy_multiplier = 0.12
			body_materials.append(surface)
		if data[1] != null:
			_mount(pivot, data[1], surface, size)
		if data[2] != null:
			_mount(pivot, data[2], accent, size)


static func _mount(joint: Node3D, mesh: Mesh, mat: Material, size: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.scale = Vector3.ONE * size
	part.material_override = mat
	joint.add_child(part)


func sync(reader: WorldReader, i: int) -> void:
	_track_motion(reader.tick(), reader.actor_pos(i), 32.0)
	_facing = Vector2.from_angle(reader.actor_facing(i) * TAU / 4096.0)
	var beat := reader.actor_spell(i)
	var next := reader.actor_state(i)
	if kind == WorldReader.KIND_BELL_KEEPER and beat == 1 and _beat == 0:
		_first_impact = 1.0
	# Don't lose a one-tick release between two rendered frames. Glass can
	# enter recovery without firing, so it only swings on a confirmed shot.
	if (
		_state == WorldReader.STATE_WINDUP
		and next == WorldReader.STATE_RECOVER
		and _wind > 0.86
		and kind != WorldReader.KIND_GLASSBLOWER
	):
		strike_note(WorldReader.STATE_ACTIVE)
	_state = next
	strike_note(_state)
	_wind = windup_progress(reader, i)
	_beat = beat
	if _fold != null:
		_fold.sync(self, reader, i)
	if _fresh:
		_rise = 0.0 if _state == WorldReader.STATE_SPAWN else 1.0
		_t = fposmod(reader.actor_id(i) * 0.75488, 1.0)
		_fresh = false
	if _fold != null:
		# The obsidian bodies emerge during the spawn warning. They must
		# already be in position by the first attack, including after a load.
		_rise = 1.0
		if _state == WorldReader.STATE_SPAWN and not ViewPrefs.reduced_motion:
			_rise = 0.39 + 0.61 * smoothstep(0.0, 24.0, float(reader.actor_state_ticks(i)))
		_pose()


func advance(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.05)
	var spawning := _state == WorldReader.STATE_SPAWN
	_t += dt
	var snapping := strike_snapping()
	strike_advance(dt)
	if snapping and not strike_snapping():
		_rebound = 1.0
	else:
		_rebound = move_toward(_rebound, 0.0, dt * 3.9)
	if _fold == null:
		_rise = move_toward(_rise, 0.0 if spawning else 1.0, dt * 3.2)
	var speed := _vel.length()
	_walk = move_toward(_walk, minf(speed * 0.56, 1.0), dt * 8.0)
	# A grounded stance travels twice the foot excursion per half-cycle.
	# Reverse the gait when retreating. Airborne rigs bank into a strafe.
	var forward := _vel.dot(_facing)
	var cycle := 8.1 if kind == WorldReader.KIND_BELL_KEEPER else 10.8
	var step := minf(31.0, cycle * speed) * dt
	_stride = fposmod(_stride + (-step if forward < -0.15 else step), TAU)
	_bank = lerpf(_bank, clampf(_vel.cross(_facing) * 0.35, -1.0, 1.0), _rate(8.0, dt))
	_lean = lerpf(_lean, clampf(forward * 0.35, -1.0, 1.0), _rate(10.0, dt))
	_wave_phase = fposmod(_wave_phase + dt * (4.1 + 1.6 * _walk), TAU)
	_raised = strike_raised(
		_state == WorldReader.STATE_WINDUP, _wind, move_toward(_raised, 0.0, 6.0 * dt)
	)
	_first_impact = move_toward(_first_impact, 0.0, dt * 5.0)
	_pose(dt)


func _pose(dt := 0.0) -> void:
	if _fold != null:
		_fold.pose(self, dt)
		if not vat:
			Motion.apply(_rows, _drives)
			_body.position.y += _lift
			accent.emission_energy_multiplier = _glow
		return
	var calm := ViewPrefs.reduced_motion
	var blow := strike_swing()
	var sway := 0.0 if calm else sin(_t * 3.25)
	var motion := 0.42 if calm else 1.0
	var step := sin(_stride) * _walk * motion
	var kick := 0.0 if calm else sin(_rebound * TAU) * _rebound
	var charge := smoothstep(0.35, 0.94, _wind)
	var draw := _raised * (0.64 + 0.36 * charge)
	var bank := _bank * motion
	var lean := _lean * motion
	var foot := cos(_stride) * _walk * motion
	_lift = (_rise - 1.0) * _height + absf(foot) * 0.021
	_drives[Motion.PITCH] = 0.064 * draw - 0.084 * blow - 0.041 * lean
	_drives[Motion.BANK] = 0.068 * bank + 0.034 * step
	_drives[Motion.STEP] = step
	_drives[Motion.LIFT_L] = maxf(0, -foot) * 0.089
	_drives[Motion.LIFT_R] = maxf(0, foot) * 0.089
	_glow = 1.28 * tell_glow(_wind, _t, calm) * lerpf(0.25, 1.0, _rise)
	match kind:
		WorldReader.KIND_ROOTBINDER:
			# Plant, unfurl in sequence, strike across the body and spring back.
			_lift += 0.061 * charge - 0.048 * blow + 0.019 * kick
			_drives[Motion.PITCH] += 0.066 * draw - 0.072 * blow + 0.026 * kick
			var twist := sin(PI * _wind) * 0.12
			_drives[Motion.BANK] += twist
			if has_model:
				_pair(
					0.42 * draw - 1.03 * blow + sway * 0.048 + 0.13 * kick,
					-0.52 * draw + 0.31 * blow,
					step * 0.16 + twist * 1.64
				)
			else:
				_pair(1.05 * draw - 0.52 * blow, 0.57 * draw - 0.29 * blow, step * 0.18)
		WorldReader.KIND_THORNBACK:
			if has_model:
				# The hanging tip of the tail lies below all four paws.
				_lift -= 0.07
			# Quills stand up while the tail coils away from the head.
			var lash := 0.0 if calm else sin(_t * 4.7 - 0.9) * 0.09
			_lift += 0.028 * blow - 0.042 * draw + 0.037 * kick
			_drives[Motion.TOOL_L] = (0.41 if has_model else 0.63) * draw - 0.29 * blow
			_drives[Motion.TOOL_R] = lash + 0.21 * step - 0.49 * draw + 0.38 * blow + 0.18 * kick
			_drives[Motion.OPEN] = 0.07 * foot - 0.24 * draw + 0.17 * blow
		WorldReader.KIND_BELL_KEEPER:
			# Ring the +Z bell, let it hang through the opposite backswing,
			# then answer with the -Z bell. Each swing transfers weight.
			var hand := -1.0 if _beat == 0 else 1.0
			var arc := 1.28 * draw - 0.52 * blow
			_lift += 0.028 * draw - 0.044 * maxf(_first_impact, blow)
			_drives[Motion.BANK] += 0.145 * hand * (draw - blow + _first_impact)
			_pair(0.54 * arc, 0.32 * draw - 0.19 * blow, hand * 0.46 * arc + step * 0.18)
			_drives[Motion.TOOL_R] -= 0.56 * _first_impact
		WorldReader.KIND_CHAIN_WRAITH:
			_lift += 0.13 + 0.054 * sway + 0.108 * draw - 0.093 * blow
			_drives[Motion.PITCH] = -0.118 * lean + 0.13 * draw - 0.17 * blow
			_drives[Motion.BANK] = 0.19 * bank + 0.14 * draw - 0.18 * blow
			_drives[Motion.TOOL_L] = 0.132 * sway - 0.55 * draw + 0.19 * blow
			_drives[Motion.TOOL_R] = 1.37 * draw - 0.09 * blow + sway * 0.093
			_drives[Motion.THRUST] = 0.292 * blow
			if has_model:
				_drives[Motion.TOOL_R] = 0.77 * draw - 0.55 * blow + 0.092 * sway
				_drives[Motion.THRUST] = 0.063 * blow
				_drives[Motion.OPEN] = 0.23 * draw - 0.725 * blow
		WorldReader.KIND_CARPET_RIDER:
			# A travelling wave from the lip of the carpet to the fringe.
			var flutter := 0.0 if calm else sin(_wave_phase - 1.17) * 0.21
			var curl := 0.0 if calm else sin(_wave_phase)
			_lift += 0.037 * sway + 0.085 * draw + (0.182 if has_model else 0.0)
			_drives[Motion.BANK] = 0.19 * bank + 0.305 * draw - 0.205 * blow
			_drives[Motion.PITCH] = 0.073 * draw - 0.114 * blow - 0.061 * lean
			_drives[Motion.TOOL_L] = 0.053 * curl + 0.118 * draw - 0.062 * blow
			_drives[Motion.TOOL_R] = flutter + 0.32 * blow + 0.17 * kick
			_drives[Motion.OPEN] = 0.21 * sway + 0.34 * draw - 0.32 * bank
		WorldReader.KIND_GLASSBLOWER:
			if has_model:
				_lift += 0.29 + 0.054 * sway + 0.08 * draw - 0.086 * blow
				_drives[Motion.THRUST] = clampf(
					0.083 + 0.046 * sway + 0.181 * draw - 0.18 * blow, 0.0, 0.31
				)
			var inflate := 0.32 + 0.72 * smoothstep(0.0, 0.93, _wind)
			_drives[Motion.INFLATE] = maxf(0.035, inflate - 0.30 * blow)
			_drives[Motion.PITCH] = 0.18 * draw - 0.117 * blow - 0.087 * lean + 0.041 * kick
			_drives[Motion.BANK] = 0.132 * bank + 0.052 * sway
	if not vat:
		Motion.apply(_rows, _drives)
		_body.position.y = _lift
		accent.emission_energy_multiplier = _glow


func _pair(up: float, spread: float, alternate: float) -> void:
	_drives[Motion.TOOL_L] = up + alternate
	_drives[Motion.TOOL_R] = up - alternate
	_drives[Motion.OPEN] = spread


func vat_rig() -> Dictionary:
	var key := String(MODELS[kind][1])
	var out := FoldMotion.rig(key, _rows) if _fold != null else Motion.rig(key, _rows)
	if has_model:
		out["albedo_tex"] = vat_texture()
	return out


func vat_texture() -> Texture2D:
	return EnemyModels.get_model(MODELS[kind][1]).get("texture") if has_model else null


func vat_lift() -> float:
	return _lift


func vat_drives() -> PackedFloat32Array:
	return SoloVat.normalized(_drives, FoldMotion.DRIVES if _fold != null else Motion.DRIVES)


func glow_energy() -> float:
	return _glow
