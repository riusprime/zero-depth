extends PlayerAvatar
## A short, square-cut hood above two independently weighted layers.
const Cut := preload("cut.gd")
const Cloth := preload("keeper_cloth.gd")

var casting := 0.0
## Only a selection event starts the palm-light gesture. Staying focused
## or aiming at rest doesn't hold the pose. Gameplay reads the shot clock.
var offering := 0.0
var _greeting := -1.0
var _reach := 0.0
var _sleeves: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _fingers: Array[MeshInstance3D] = []


func setup() -> void:
	super.setup()
	_fit(0.17)
	stride.brace_depth = 0.014
	hood.position = Vector3(0.027, 0.909 - HIP_Y, 0)
	(hood.get_child(0) as MeshInstance3D).name = "KeeperHood"
	Cut.cowl(
		self,
		[
			[
				Vector3(0.262, 0.116, 0),
				Vector3(0.262, 0.12, 0.134),
				Vector3(0.246, -0.082, 0.134),
				Vector3(0.242, -0.133, 0.102),
				Vector3(0.233, -0.212, 0)
			],
			[
				Vector3(0.098, 0.212, 0),
				Vector3(0.12, 0.201, 0.176),
				Vector3(0.055, -0.068, 0.236),
				Vector3(0.012, -0.162, 0.175),
				Vector3(-0.02, -0.163, 0)
			],
			[
				Vector3(-0.15, 0.193, 0),
				Vector3(-0.14, 0.184, 0.17),
				Vector3(-0.23, -0.047, 0.223),
				Vector3(-0.202, -0.143, 0.184),
				Vector3(-0.19, -0.16, 0)
			],
			[
				Vector3(-0.235, 0.169, 0),
				Vector3(-0.235, 0.165, 0.132),
				Vector3(-0.235, -0.054, 0.153),
				Vector3(-0.235, -0.121, 0.136),
				Vector3(-0.235, -0.138, 0)
			]
		],
		Vector3(0.239, -0.019, 0),
		Vector2(0.116, 0.071),
		true
	)
	var core := Cut.new()
	core.turn(
		[Vector4(0.325, 0.128, 0.16, 0), Vector4(0.785, 0.135, 0.138, 0)], [Color("#21202F")], 6
	)
	core.attach(self, _head_yaw, "Doublet", Vector3.DOWN * HIP_Y)
	for i in 2:
		_sleeve(i)
	_pose(0.0)
	_rebuild_cloak()
	_match_robe()


func set_look(look: Dictionary) -> void:
	super.set_look(look)
	if hood != null:
		_match_robe()


func _match_robe() -> void:
	for shoulder in _sleeves:
		shoulder.visible = epic == null and (_gun or _swing == 0.0) and _slump < 0.85
	if epic != null and epic.hood_sheen != null:
		epic.fit_visor()
		epic.hood_sheen.mesh = (hood.get_child(0) as MeshInstance3D).mesh


func _sleeve(i: int) -> void:
	var shoulder := Node3D.new()
	shoulder.name = "Shoulder%d" % i
	add_child(shoulder)
	var elbow := Node3D.new()
	elbow.name = "Elbow"
	shoulder.add_child(elbow)
	var wrist := Node3D.new()
	wrist.name = "Wrist"
	elbow.add_child(wrist)
	var upper := Cut.new()
	upper.turn(
		[Vector4(0.01, 0.047, 0.048, 0), Vector4(-0.173, 0.051, 0.052, 0)], [Color("#211F2E")], 6
	)
	upper.attach(self, shoulder, "Sleeve")
	var cuff := Cut.new()
	cuff.turn(
		[
			Vector4(0.014, 0.052, 0.054, 0),
			Vector4(-0.102, 0.046, 0.049, 0),
			Vector4(-0.114, 0.051, 0.054, 0),
			Vector4(-0.155, 0.05, 0.052, 0)
		],
		[Color("#302C3D"), Color("#514859"), Color("#3E3548")],
		6
	)
	cuff.attach(self, elbow, "Forearm")
	var hand := Cut.new()
	var sign_z := 1.0 if i == 0 else -1.0
	hand.turn(
		[Vector4(0.01, 0.032, 0.044, 0), Vector4(-0.058, 0.025, 0.049, 0)], [Cut.NIGHT], 6, 0.52
	)
	var digits := Cut.new()
	for j in 4:
		var z := (j - 1.5) * 0.021
		var point := Vector3(0, 0, z)
		var knuckle := point + Vector3(0.008, -0.032, z * 0.25)
		var tip := knuckle + Vector3(0.023, -0.023 + absf(z) * 0.23, z * 0.23)
		digits.pin(point, knuckle, 0.013, Cut.NIGHT, 5, 0.03)
		digits.pin(knuckle, tip, 0.012, Color("#2A293A"), 5, 0.04)
	hand.pin(
		Vector3(0, -0.023, -sign_z * 0.032),
		Vector3(0.04, -0.043, -sign_z * 0.053),
		0.016,
		Cut.NIGHT,
		5
	)
	hand.attach(self, wrist, "Palm")
	_fingers.append(digits.attach(self, wrist, "Fingers", Vector3.DOWN * 0.051))
	_sleeves.append(shoulder)
	_elbows.append(elbow)
	_hands.append(wrist)


func play_flourish() -> void:
	if not ViewPrefs.reduced_motion and not epic and not _dead:
		_greeting = 0.0


func end_flourish(immediate := false) -> void:
	_greeting = -1.0
	if immediate and offering > 0.0:
		# A paused preview gets no further positive time step to recover.
		offering = 0.0
		_pose(0.0)
		stride.pose(self)
		_reset_springs()
		_rebuild_cloak()


func _offer(dt: float) -> void:
	if _dead or epic or ViewPrefs.reduced_motion:
		end_flourish()
		offering = 0.0
	if _greeting >= 0.0:
		_greeting += dt
		var up := smoothstep(0.065, 0.555, _greeting)
		var lower := smoothstep(1.02, 1.58, _greeting)
		offering = maxf(up - lower, move_toward(offering, 0.0, dt * 2.85))
		if _greeting >= 1.58:
			end_flourish()
	else:
		offering = move_toward(offering, 0.0, dt * 2.85)
	stride.step_out = offering


func _pose(dt: float) -> void:
	super._pose(dt)
	if _sleeves.is_empty():
		return
	hood.rotation.z += HOOD_TILT * 0.92
	_offer(dt)
	var reaching := _gun and _face_aim and not (_dead or _dashing)
	_reach = move_toward(_reach, float(reaching), dt * (18.0 if reaching else 5.3))
	casting = maxf(_reach, offering)
	if epic != null:
		epic.reach = casting
	var xf := _cloak_frame()
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var lift := casting if i == 0 else _brace * 0.75
		var at := xf * Vector3(0.04 + 0.053 * lift, 0.209, 0.16 * side)
		var idle := (
			xf
			* Vector3(
				0.089 + 0.101 * _walk * side * sin(_phase) - 0.089 * _dash,
				-0.107 + 0.021 * _walk,
				0.264 * side
			)
		)
		var aim := Basis(Vector3.UP, _aim_yaw)
		var cast := aim * Vector3(0.338 - _cast * 0.031, 0.575 + 0.026 * _cast, side * 0.234)
		if i == 0 and offering > 0.0:
			cast = Vector3(0.417, 0.654, side * 0.071)
			at += xf.basis * Vector3(0.033, -0.022, -0.062) * offering
		var target := idle.lerp(cast, lift)
		var pole := xf.basis * Vector3(-0.3, -1.0, side * 0.46)
		var solved := HeroArms.reach(at, target, 0.166, 0.154, pole)
		var first := Basis(Quaternion(Vector3.DOWN, (solved[0] - at).normalized()))
		var second := Basis(Quaternion(Vector3.DOWN, (solved[1] - solved[0]).normalized()))
		var tuck := 1.0 - lift
		var palm := (
			xf.basis.slerp(aim, lift)
			* Basis(Vector3.UP, side * 0.96 * tuck)
			* Basis(Vector3.BACK, 1.62 * lift)
		)
		_fingers[i].rotation.z = 0.883 * tuck
		_fingers[i].scale.z = 1.0 - 0.215 * tuck
		var casting_hand := i == 0 and _gun and casting > 0.06
		_sleeves[i].visible = (
			(epic == null or casting_hand) and (_gun or _swing == 0.0) and _slump < 0.85
		)
		_sleeves[i].transform = Transform3D(first, at)
		_elbows[i].transform = Transform3D(first.transposed() * second, Vector3.DOWN * 0.166)
		_hands[i].transform = Transform3D(second.transposed() * palm, Vector3.DOWN * 0.154)


func palm_centre() -> Vector3:
	var arm := _sleeves[0].transform * _elbows[0].transform * _hands[0].transform
	return arm * Vector3(0, -0.062, 0)


func _build_cloak_rest() -> void:
	for i in CLOAK_SIDES:
		_top_rest.append(Cloth.NECK[i] - Vector3.UP * HIP_Y)
		_spring_rest.append(Cloth.REST[i] - Vector3.UP * HIP_Y)
		_spring_pos.append(Vector3.ZERO)
		_spring_target.append(Vector3.ZERO)
		_spring_vel.append(Vector3.ZERO)


func _weave() -> void:
	Cloth.sew(self, fabric, cloak_color, under_color, casting, _dash)
