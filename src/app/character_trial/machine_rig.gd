extends Node3D
## A fixture owns one articulated assembly. The base follows the hit origin;
## recoil, suspension, flywheel and barrel motion stay local to it.
const Cut := preload("facet_mesh.gd")
const Gear := preload("workshop.gd")
const FORM := Gear.Form
const Device := preload("workshop_device.gd")
const STEEL := Color("#34374D")
const INK := Color("#171927")
const RUST := Color("#934129")
const BRASS := Color("#F7A644")
const COPPER := Color("#DB622C")
const IVORY := Color("#FFE3B7")
const POWER := Color("#6DFFE8")
const ARC := Color("#68DFFF")
var form: int
var carrier: Node3D
var axle: Node3D
var shell: Node3D
var wheels: Array[Node3D] = []
var fins: Array[Node3D] = []
var _unit: Device
var _birth := -1
var _tick := -1
var _heading := 0.0
var _roll := 0.0
var _spin := 0.0
var _spring := 0.0
var _velocity := 0.0


func build(which: int) -> void:
	form = which
	var base := Cut.new()
	if form == FORM.ROVER:
		_rover()
		return
	if form == FORM.MINE:
		_mine()
		return
	base.band(0.083, 0.462, 0.162, INK)
	base.band(0.164, 0.447, 0.051, BRASS, 0.19)
	base.band(0.242, 0.366, 0.148, STEEL)
	base.band(0.321, 0.29, 0.037, POWER, 1.2)
	base.band(0.348, 0.25, 0.042, COPPER)
	for i in 3:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0)
		base.sweep(
			[
				arm * 0.22 + Vector3.UP * 0.21,
				arm * 0.45 + Vector3.UP * 0.16,
				arm * 0.57 + Vector3.UP * 0.052
			],
			[0.116, Vector2(0.118, 0.165), Vector2(0.059, 0.115)],
			RUST,
			0.08,
			6
		)
		base.sweep(
			[
				arm * 0.30 + Vector3.UP * 0.284,
				arm * 0.447 + Vector3.UP * 0.25,
				arm * 0.58 + Vector3.UP * 0.115
			],
			[0.048, Vector2(0.052, 0.113), 0.025],
			COPPER,
			0.23,
			6
		)
	if form == FORM.PRESS:
		for s: float in [-1, 1]:
			var anchor := Vector3(0, 0.26, s * 0.376)
			base.sweep(
				[anchor, anchor + Vector3.UP * 0.712, anchor + Vector3(0, 0.83, -s * 0.119)],
				[0.097, 0.07, 0.087],
				IVORY
			)
			base.sweep([anchor, anchor + Vector3.UP * 0.25], [0.135, 0.109], COPPER)
			base.gem(anchor + Vector3.UP * 0.731, Vector3.ONE * 0.119, BRASS, 0.86)
		base.band(1.09, 0.276, 0.119, STEEL)
		base.band(1.161, 0.225, 0.061, BRASS)
		base.band(1.216, 0.138, 0.071, ARC, 1.41)
	base.finish(self, "Footing")
	match form:
		FORM.PRESS:
			_hammer()
		FORM.PRISM:
			_lens()
		FORM.SAW:
			_saw()
		_:
			_turret()


func _hammer() -> void:
	var head := Cut.new()
	head.band(-0.141, 0.312, 0.082, BRASS, 0.57)
	head.band(-0.054, 0.344, 0.097, STEEL)
	head.band(0.062, 0.302, 0.158, COPPER)
	head.band(0.152, 0.282, 0.053, IVORY)
	head.band(0.305, 0.102, 0.303, INK)
	for k in 6:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6)
		head.gem(dir * 0.3 + Vector3.UP * 0.05, Vector3(0.052, 0.091, 0.052), BRASS, 1.24, 4)
	carrier = head.finish(self, "Piston")


func _turret() -> void:
	var mortar := form == FORM.MORTAR
	var housing := Cut.new()
	housing.band(-0.173, 0.266, 0.19, STEEL)
	housing.sweep(
		[
			Vector3(-0.38, 0, 0),
			Vector3(-0.27, 0.044, 0),
			Vector3(0.046, 0.064, 0),
			Vector3(0.228, 0, 0)
		],
		[0.169, Vector2(0.236, 0.30), Vector2(0.219, 0.331), 0.204],
		COPPER,
		0.07,
		10
	)
	for side: float in [-1, 1]:
		var edge := Vector3.BACK * side
		housing.sweep(
			[edge * 0.24, edge * 0.324, edge * 0.358], [0.184, 0.192, 0.141], BRASS, 0.11, 9
		)
		housing.sweep([edge * 0.34, edge * 0.368], [0.111, 0.096], INK)
		housing.gem(edge * 0.365, Vector3(0.061, 0.107, 0.04), POWER, 1.49, 4)
	housing.sweep(
		[Vector3(-0.28, 0.21, 0), Vector3(-0.15, 0.262, 0), Vector3(0.08, 0.266, 0)],
		[0.066, 0.077, 0.036],
		STEEL
	)
	housing.gem(Vector3(-0.11, 0.323, 0), Vector3(0.119, 0.05, 0.031), ARC, 1.74, 4)
	carrier = housing.finish(self, "Turntable", Vector3.UP * 0.647)
	var barrel := Cut.new()
	var r := 0.219 if mortar else 0.111
	barrel.sweep(
		[Vector3.ZERO, Vector3.RIGHT * 0.33, Vector3.RIGHT * 0.719],
		[r * 1.12, r * 0.91, r],
		INK,
		0,
		12
	)
	for i in 4:
		var x := 0.261 + i * 0.102
		barrel.sweep(
			[Vector3.RIGHT * x, Vector3.RIGHT * (x + 0.052)],
			[r * 1.13, r * 1.07],
			RUST if i % 2 else IVORY,
			0.12,
			10
		)
	barrel.sweep(
		[Vector3.RIGHT * 0.633, Vector3.RIGHT * 0.69, Vector3.RIGHT * 0.797],
		[r * 1.12, r * 1.45, r * 1.33],
		BRASS,
		0.06,
		12
	)
	barrel.sweep([Vector3.RIGHT * 0.789, Vector3.RIGHT * 0.812], [r * 1.10, r * 1.03], STEEL)
	barrel.sweep(
		[Vector3.RIGHT * 0.80, Vector3.RIGHT * 0.825], [r * 0.78, r * 0.74], Color("#FF803C"), 1.71
	)
	axle = barrel.finish(carrier, "Barrel")
	if mortar:
		var round_mesh := Cut.new()
		round_mesh.sweep(
			[Vector3.LEFT * 0.22, Vector3.ZERO, Vector3.RIGHT * 0.125],
			[0.012, 0.148, 0.038],
			BRASS,
			1.86
		)
		shell = round_mesh.finish(self, "Projectile")
		shell.hide()


func _lens() -> void:
	var fork := Cut.new()
	fork.band(-0.24, 0.197, 0.373, STEEL)
	for s: float in [-1, 1]:
		var arc: Array = []
		for j in 9:
			var a := PI * j / 9.3
			arc.append(Vector3(-0.05 + 0.203 * sin(a), -0.384 * cos(a), s * 0.372 * sin(a)))
		fork.sweep(
			arc,
			[0.123, 0.102, 0.089, 0.073, 0.061, 0.064, 0.051, 0.034, 0.009],
			COPPER,
			0.28,
			7,
			Vector3.RIGHT
		)
		fork.gem(arc[5], Vector3(0.098, 0.09, 0.053), BRASS, 0.87)
	carrier = fork.finish(self, "Yoke", Vector3.UP * 0.762)
	var lens := Cut.new()
	lens.gem(Vector3.ZERO, Vector3(0.26, 0.391, 0.236), Color("#844BEE"), 0.54, 6)
	lens.band(0, 0.262, 0.053, POWER, 1.58, 6)
	lens.gem(Vector3.UP * 0.401, Vector3(0.084, 0.114, 0.084), POWER, 1.91, 5)
	axle = lens.finish(carrier, "Focus")


func _saw() -> void:
	var disk := Cut.new()
	disk.band(0, 0.724, 0.099, IVORY)
	disk.band(0.073, 0.644, 0.096, STEEL)
	disk.band(0.124, 0.49, 0.031, COPPER)
	disk.band(0.151, 0.244, 0.10, BRASS, 0.49)
	disk.band(0.213, 0.131, 0.051, ARC, 1.3, 6)
	for i in 15:
		var r := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 15)
		var d := r.rotated(Vector3.UP, PI / 2)
		disk.sweep(
			[r * 0.606 - d * 0.103, r * 0.797 - d * 0.04, r * 0.959 + d * 0.168],
			[Vector2(0.048, 0.135), Vector2(0.047, 0.121), 0.002],
			IVORY,
			0.19,
			5
		)
		disk.sweep(
			[r * 0.52 + Vector3.UP * 0.125, r * 0.663 + Vector3.UP * 0.127 + d * 0.078],
			[0.028, 0.009],
			BRASS,
			1.13,
			5
		)
	carrier = disk.finish(self, "Flywheel")


func _mine() -> void:
	var core := Cut.new()
	core.band(0.113, 0.458, 0.192, STEEL)
	core.band(0.206, 0.417, 0.077, COPPER)
	core.band(0.251, 0.231, 0.068, BRASS)
	core.finish(self, "Case")
	var cap := Cut.new()
	cap.band(0, 0.18, 0.104, INK)
	cap.gem(Vector3.UP * 0.062, Vector3(0.146, 0.063, 0.146), Color("#FF4938"), 2.44)
	carrier = cap.finish(self, "Fuse")
	for j in 6:
		var step := Node3D.new()
		add_child(step)
		step.rotation.y = j * TAU / 6
		var fin := Cut.new()
		fin.sweep(
			[Vector3.ZERO, Vector3(0.16, 0, 0), Vector3(0.307, 0.115, 0)],
			[Vector2(0.064, 0.127), Vector2(0.103, 0.082), 0.002],
			BRASS,
			0.086,
			5
		)
		fins.append(fin.finish(step, "Tooth", Vector3(0.321, 0.155, 0)))


func _rover() -> void:
	var hull := Cut.new()
	hull.sweep(
		[
			Vector3(-0.54, 0.06, 0),
			Vector3(-0.267, 0.138, 0),
			Vector3(0.173, 0.082, 0),
			Vector3(0.43, 0, 0)
		],
		[0.124, Vector2(0.245, 0.282), Vector2(0.26, 0.329), 0.188],
		COPPER,
		0.064,
		9
	)
	hull.sweep(
		[Vector3(-0.41, 0.235, 0), Vector3(-0.243, 0.323, 0), Vector3(0.093, 0.30, 0)],
		[0.096, Vector2(0.085, 0.141), 0.057],
		BRASS
	)
	for s: float in [-1, 1]:
		var z := s * 0.361
		hull.sweep(
			[Vector3(-0.53, 0, z), Vector3(-0.308, 0, z), Vector3(0.28, 0, z), Vector3(0.48, 0, z)],
			[0.054, Vector2(0.181, 0.119), Vector2(0.177, 0.119), 0.048],
			STEEL
		)
		hull.gem(Vector3(0.31, 0.155, z * 0.57), Vector3(0.11, 0.099, 0.089), POWER, 1.76)
		for j in 3:
			var wheel := Cut.new()
			wheel.sweep(
				[
					Vector3.BACK * (-0.059 * s),
					Vector3.BACK * (0.133 * s),
					Vector3.BACK * (0.149 * s)
				],
				[0.169, 0.169, 0.131],
				INK
			)
			wheel.sweep(
				[Vector3.BACK * (s * 0.14), Vector3.BACK * (s * 0.164)], [0.098, 0.082], BRASS
			)
			wheel.gem(Vector3(0.052, 0, s * 0.164), Vector3.ONE * 0.023, IVORY, 0.33)
			wheels.append(
				wheel.finish(self, "Tread%d" % wheels.size(), Vector3(-0.314 + 0.309 * j, 0.174, z))
			)
	carrier = hull.finish(self, "Suspension", Vector3.UP * 0.253)
	var auger := Cut.new()
	auger.sweep(
		[Vector3.ZERO, Vector3.RIGHT * 0.13, Vector3.RIGHT * 0.595], [0.176, 0.224, 0.006], IVORY
	)
	var spiral: Array = []
	var widths: Array = []
	for j in 26:
		var t := j / 25.0
		spiral.append(
			(
				Vector3(0.114 + t * 0.46, 0, 0)
				+ Vector3.UP.rotated(Vector3.RIGHT, t * 14.6) * (1.0 - t) * 0.209
			)
		)
		widths.append(0.048 * (1.0 - t) + 0.006)
	auger.sweep(spiral, widths, BRASS, 0.44, 6, Vector3.RIGHT)
	axle = auger.finish(carrier, "Auger", Vector3(0.341, 0.027, 0))


func pose(u: Device, tick: int, radius: float) -> void:
	var calm := ViewPrefs.reduced_motion
	var at := SimPlane.to_3d(u.pos)
	var travel := position.distance_to(at)
	if u != _unit:
		_unit = u
		_birth = tick
		_tick = tick
		_heading = -0.65
		_roll = 0.0
		_spring = 0.0
		_velocity = 0.0
		travel = 0.0
	var ticks := clampi(tick - _tick, 0, 5)
	_tick = tick
	var elapsed := tick - _birth
	var raised := 1.0 if calm else smoothstep(0, 11, elapsed)
	scale = Vector3.ONE * (0.61 + raised * 0.39)
	position = at
	var hot := u.surge_until > tick
	var hit := 0.0 if calm else 1.0 - smoothstep(0, 11, tick - u.fired)
	var dir := u.end - u.pos if form == FORM.ROVER else u.finish - u.pos
	if dir.length_squared() > 0.0001:
		var yaw := SimPlane.yaw_of(Kin.angle_of(dir))
		var fired_now := (
			(form == Gear.BASE and tick == u.fired)
			or (form == FORM.MORTAR and u.landing - tick == 24)
		)
		_heading = lerp_angle(
			_heading, yaw, 1.0 if calm or elapsed == 0 or fired_now else 1.0 - exp(-0.38 * ticks)
		)
	if not calm:
		_roll += travel / 0.169
	# On a drive command the hit origin advances immediately. The chassis
	# compresses into its new footprint and springs upright.
	var driven := 0.0 if calm else sin(PI * clampf((tick - u.driven) / 12.0, 0.0, 1.0))
	if form in [FORM.PRESS, FORM.MINE]:
		scale *= Vector3(1 + 0.085 * driven, 1.0 - 0.218 * driven, 1 + 0.085 * driven)
	var speed := 0.47 if hot else 0.228
	if not calm:
		_spin += speed * ticks * (u.direction if form == FORM.SAW else 1)
	match form:
		Gear.BASE, FORM.MORTAR:
			var cannon := form == FORM.MORTAR
			var age := clampf(1.0 - (u.landing - tick) / 24.0, 0.0, 1.0)
			var kick := (
				1.0 - smoothstep(0.0, 0.40, age)
				if cannon and u.landing >= 0
				else (0.0 if cannon else hit)
			)
			if calm:
				kick = 0.0
			carrier.rotation.y = _heading
			carrier.position.y = 0.647 - (1.0 - raised) * 0.23 - kick * 0.046
			axle.rotation.z = (0.89 if cannon else 0.015) + kick * 0.176
			axle.position = -axle.transform.basis.x * kick * 0.171
			if cannon:
				shell.visible = u.landing >= 0
				if shell.visible:
					var muzzle := Vector3(0.457, 1.24, 0).rotated(Vector3.UP, _heading)
					shell.position = (
						muzzle.lerp(SimPlane.to_3d(dir), age)
						+ Vector3.UP * 4 * age * (1 - age) * 2.46
					)
					shell.rotation.y = _heading
					shell.rotation.z = atan2(
						9.84 * (1 - 2 * age) - 1.24, maxf(0.15, dir.length() - 0.457)
					)
		FORM.PRESS:
			var ready := 1.0 - smoothstep(0.0, 9.0, u.next - tick)
			carrier.position.y = 0.55 + 0.287 * (1.0 - hit) * raised + ready * 0.053
		FORM.SAW:
			carrier.position = SimPlane.to_3d(u.finish - u.pos, 0.432) / scale
			carrier.rotation.y = _spin
			carrier.scale = Vector3.ONE * radius
		FORM.PRISM:
			carrier.rotation.y = _heading
			axle.position.y = 0.033 + hit * 0.083
			axle.rotation.y = _spin * 0.28
		FORM.MINE:
			var spread := 1.0 - smoothstep(0, 17, u.next - tick)
			carrier.position.y = 0.181 + 0.217 * spread
			for fin in fins:
				fin.rotation.z = 0.97 * (1.0 - spread) - 0.25
		FORM.ROVER:
			rotation.y = _heading
			for i in ticks:
				_velocity += (-0.22 * _spring - 0.39 * _velocity)
				_spring += _velocity
			if hit > 0.96 and ticks > 0 and not calm:
				_velocity = 0.019
			carrier.position.y = 0.252 + (0.0 if calm else _spring)
			carrier.rotation.z = 0.19 * hit - 0.051 * float(hot)
			for wheel in wheels:
				wheel.rotation.z = -_roll
			axle.rotation.x = _spin * 1.77
