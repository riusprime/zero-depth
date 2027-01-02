extends "keeper_rig.gd"
## A full-speed glide travels 2.8 m per cycle. The heal pulse runs on
## simulation ticks and keeps its phase when the Mender starts or stops.
const GLIDE_M := 2.8
const HEIGHT := 1.45

var _moving := false
var _still := 0.0
var _glide := 0.0
var _patient := -1
var _start_tick := 0
var _heal_frame := 0.0


func build(a: HordeAvatar) -> bool:
	if not mount(a, a.body, &"mender", HEIGHT):
		return false
	# Regional metalwork uses metre-sized fittings facing +X.
	if EnemyPalettes.Swatch.region(a.enemy_tint) != &"":
		a.parts["crystal"] = _fitting(&"Crystal", 0.09)
		a.parts["cross"] = _fitting(&"Flower", 0.04)
	return true


func _fitting(bone: StringName, lift: float) -> Node3D:
	var joint := BoneAttachment3D.new()
	skeleton.add_child(joint)
	joint.bone_name = bone
	var pivot := Node3D.new()
	joint.add_child(pivot)
	pivot.basis = model.basis.inverse()
	pivot.position.y = lift / HEIGHT
	return pivot


func patient(id: int, tick: int) -> void:
	if _patient != id:
		_start_tick = tick
		_patient = id
	_heal_frame = float((tick - _start_tick) % 30)


func pose(a: HordeAvatar, dt: float, distance: float) -> void:
	var facing := a.get_parent() as Node3D
	var yaw := facing.rotation.y if facing != null else 0.0
	var d := clampf(a._die_t / HordeAvatar.DEATH_SECONDS, 0.0, 1.0)
	a.body.position.y = (a._rise - 1.0 + d * 0.04) * a.height
	a.body.rotation.z = d * 0.7
	a.body.scale = Vector3.ONE * (1.0 - d * 0.35)
	if distance > 0.0001 and distance < 0.5 and d == 0.0:
		_still = 0.0
		_moving = true
		_glide = fposmod(_glide + distance * RATE / GLIDE_M, RATE)
	else:
		_still += dt
		# Bridge render frames between two simulation ticks.
		if _still >= 0.05 or d > 0.0:
			_moving = false
	if _patient >= 0 and d == 0.0:
		sample(&"heal_walk" if _moving else &"heal", _heal_frame, dt, yaw)
	elif _moving:
		sample(&"walk", _glide, dt, yaw)
	elif clip == &"walk" or clip == &"heal_walk":
		sample(&"stop", 0.0, dt, yaw)
	elif clip == &"stop" and at + dt * RATE < 48.0:
		sample(&"stop", at + dt * RATE, dt, yaw)
	else:
		sample(&"idle", at + dt * RATE if clip == &"idle" else 0.0, dt, yaw)


## Missing model in a development checkout.
static func fallback(a: HordeAvatar) -> void:
	a._piece(
		a.body, ArcCasterAvatar._frustum(0.32, 0.16, 0.9, 8), Vector3(0, 0.1, 0), a._col(&"body")
	)
	a._piece(
		a.body,
		NeedleAvatar._chamfer_box(Vector3(0.26, 0.24, 0.26), 0.06, 0.02),
		Vector3(0, 1.1, 0),
		a._col(&"trim")
	)
	if EnemyPalettes.eyes_on_all():
		a._eye(a.body, Vector3(0.012, 0.04, 0.16), Vector3(0.135, 1.1, 0))
	for side in [-1.0, 1.0]:
		a._piece(
			a.body,
			NeedleAvatar._chamfer_box(Vector3(0.08, 0.3, 0.08), 0.02),
			Vector3(0.1, 1.0, 0.22 * side),
			a._col(&"grey")
		)
	var crystal := MeshInstance3D.new()
	crystal.mesh = a._shared_mesh(ArcCasterAvatar._octahedron(0.1))
	crystal.material_override = a._glow_mat
	crystal.position = Vector3(0.14, 1.36, 0)
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.body.add_child(crystal)
	a._glow_pieces.append(crystal)
	var cross := Node3D.new()
	cross.position = Vector3(0, 1.62, 0)
	a.body.add_child(cross)
	for size in [Vector3(0.26, 0.07, 0.07), Vector3(0.07, 0.26, 0.07)]:
		var bar := MeshInstance3D.new()
		bar.mesh = a._box(size)
		bar.material_override = a._glow_mat
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cross.add_child(bar)
		a._glow_pieces.append(bar)
	a.parts["cross"] = cross
