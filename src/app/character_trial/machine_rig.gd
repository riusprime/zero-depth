extends Node3D
## Workshop form IDs stay stable in saves and replays. All marks are posed from
## the actual device. Its position, charge, routing and hit timing stay in the sim.

const Surface := preload("summon_surface.gd")
const SENTRY_BRIGHTNESS := 1.15
const SENTRY := preload("res://assets/models/summons/sentry.jpg")
const BASE_MESH := preload("res://assets/models/summons/sentry_base.res")
const AIM_MESH := preload("res://assets/models/summons/sentry_aim.res")
const Cut := preload("mason_cut.gd")
const Gear := preload("workshop.gd")
const FORM := Gear.Form
const Device := preload("res://src/sim/abilities/workshop_device.gd")
## The first four ticks of the 24-tick lock let the cross settle before firing.
const SHELL_FLIGHT := 20
const PULSE_EDGE := 0.79

var form: int
var carrier: Node3D
var axle: Node3D
var shell: Node3D
var _rig: Skeleton3D
var _glow: StandardMaterial3D
var _unit: Device
var _birth := -1
var _tick := -1
var _heading := 0.0
var _travel := 0.0
var _spin := 0.0
var _spring := 0.0
var _velocity := 0.0


func build(which: int) -> void:
	form = which
	match form:
		Gear.BASE:
			Surface.attach(self, "SentryFeet", BASE_MESH, SENTRY, SENTRY_BRIGHTNESS)
			var bearing := Cut.new()
			bearing.band(0.295, 0.449, 0.026, Cut.BASALT, 0, 16)
			bearing.finish(self, "Bearing")
			carrier = _joint(self, "Aim")
			axle = Surface.attach(carrier, "Sentry", AIM_MESH, SENTRY, SENTRY_BRIGHTNESS)
		FORM.PRESS:
			_sigil()
		FORM.SAW:
			_orb()
		FORM.PRISM:
			_prism()
		FORM.MINE:
			_mine()
		FORM.ROVER:
			_seeker()
		_:
			_launcher()


func _joint(parent: Node3D, label: String) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	parent.add_child(pivot)
	return pivot


func _mount(label: String, mesh: Mesh, paint: Texture2D, joints: Array, size: float) -> void:
	_rig = Skeleton3D.new()
	_rig.name = label
	add_child(_rig)
	carrier = _rig
	_rig.scale = Vector3.ONE * size
	var skin := Surface.attach(_rig, "Housing", mesh, paint, 1.08)
	Surface.bind(_rig, skin, joints)
	_glow = skin.material_override as StandardMaterial3D


func _sigil() -> void:
	_mount(
		"PulseSigil",
		preload("res://assets/models/summons/pulse.res"),
		preload("res://assets/models/summons/pulse.jpg"),
		["Seal", "Piston"],
		1.47
	)
	var pulse := Cut.new()
	pulse.orbit(Vector3.ZERO, Vector3.UP, PULSE_EDGE - 0.0325, 0.065, Cut.MINT, 1.4, 0, TAU, 16)
	for i in 8:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
		pulse.gem(arm * (PULSE_EDGE - 0.089), Vector3(0.062, 0.155, 0.062), Cut.FOAM, 0.65, 4)
	axle = pulse.finish(self, "PulseFront")
	axle.visible = false


func _orb() -> void:
	var Paint := preload("res://assets/models/summons/orb.jpg")
	axle = Surface.attach(self, "OrbAnchor", preload("res://assets/models/summons/orb.res"), Paint)
	axle.scale = Vector3.ONE * 1.12
	carrier = Surface.attach(
		self, "AstralOrb", preload("res://assets/models/summons/orb_gem.res"), Paint, 1.22
	)
	_glow = carrier.material_override as StandardMaterial3D


func _prism() -> void:
	var Paint := preload("res://assets/models/summons/prism.jpg")
	carrier = Surface.attach(
		self, "CrystalCradle", preload("res://assets/models/summons/prism.res"), Paint
	)
	carrier.scale = Vector3.ONE * 1.34
	axle = Surface.attach(
		carrier, "Refractor", preload("res://assets/models/summons/prism_gem.res"), Paint
	)
	_glow = axle.material_override as StandardMaterial3D


func _launcher() -> void:
	_mount(
		"Trunnion",
		preload("res://assets/models/summons/mortar.res"),
		preload("res://assets/models/summons/mortar.jpg"),
		["Mount", "Bore"],
		1.43
	)
	var spark := Cut.new()
	spark.sweep(
		[Vector3.LEFT * 0.395, Vector3.ZERO, Vector3.RIGHT * 0.193],
		[0.002, 0.148, 0.003],
		Cut.FOAM,
		1.12,
		6
	)
	spark.orbit(Vector3.ZERO, Vector3.RIGHT, 0.153, 0.051, Cut.GOLD, 0.4, 0, TAU, 6)
	for j in 3:
		var ray := Vector3.UP.rotated(Vector3.RIGHT, j * TAU / 3)
		spark.gem(ray * 0.211, Vector3(0.086, 0.049, 0.049), Cut.MINT, 1.27, 4)
	shell = spark.finish(self, "FallingStar")
	shell.visible = false


func _mine() -> void:
	_mount(
		"MineSeal",
		preload("res://assets/models/summons/mine.res"),
		preload("res://assets/models/summons/mine.jpg"),
		["Hub", "Ember", "East", "WestA", "WestB"],
		1.14
	)


func _seeker() -> void:
	carrier = _joint(self, "SeekerStone")
	axle = Surface.attach(
		carrier,
		"Core",
		preload("res://assets/models/summons/seeker.res"),
		preload("res://assets/models/summons/seeker.jpg")
	)
	axle.scale = Vector3.ONE * 0.78
	_glow = axle.material_override as StandardMaterial3D


func tracks(u: Device) -> bool:
	return u == _unit


func pose(u: Device, tick: int, radius: float, landing_height := 0.0) -> void:
	var calm := ViewPrefs.reduced_motion
	var at := SimPlane.to_3d(u.pos)
	var travel := Vector2(position.x - at.x, position.z - at.z).length()
	if u != _unit:
		_unit = u
		_birth = tick
		_tick = tick
		_heading = -0.65
		_travel = 0.0
		_spin = 0.0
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
			or (form == FORM.MORTAR and u.landing - tick >= SHELL_FLIGHT)
		)
		_heading = lerp_angle(
			_heading, yaw, 1.0 if calm or elapsed == 0 or fired_now else 1.0 - exp(-0.38 * ticks)
		)
	if not calm:
		_travel = fposmod(_travel + travel / 0.39, TAU)
	# On a drive command the hit origin advances immediately. The seal
	# compresses into its new footprint and springs upright.
	var driven := 0.0 if calm else sin(PI * clampf((tick - u.driven) / 12.0, 0.0, 1.0))
	if form in [FORM.PRESS, FORM.MINE]:
		scale *= Vector3(1 + 0.085 * driven, 1.0 - 0.218 * driven, 1 + 0.085 * driven)
	var speed := 0.285 if hot else 0.133
	if not calm:
		_spin += speed * ticks * (u.direction if form == FORM.SAW else 1)
	match form:
		Gear.BASE:
			carrier.rotation.y = _heading
			carrier.position.y = 0.77 - 0.019 * hit
			axle.rotation.z = 0.03 * hit
			axle.position.x = -0.028 * hit
		FORM.MORTAR:
			var airborne := u.landing >= tick and u.landing - tick <= SHELL_FLIGHT
			var age := clampf(1.0 - float(u.landing - tick) / SHELL_FLIGHT, 0.0, 1.0)
			var kick := 1.0 - smoothstep(0.0, 0.40, age) if airborne and not calm else 0.0
			carrier.rotation.y = _heading
			var lock := clampf((u.landing - tick - SHELL_FLIGHT) / 4.0, 0.0, 1.0)
			var pin := Vector3(-0.1, 0.42, 0)
			var recoil := Vector3(-0.066, -0.064, 0) * kick
			var tilt := Basis(Vector3.BACK, 0.106 * kick - (0.0 if calm else 0.085 * lock))
			_rig.set_bone_pose(1, Transform3D(tilt, pin + recoil).translated_local(-pin))
			_glow.emission_energy_multiplier = 0.19 + 0.35 * kick
			shell.visible = airborne
			if shell.visible:
				var muzzle := Vector3(0.457, 1.24, 0).rotated(Vector3.UP, _heading)
				shell.position = (
					(
						muzzle.lerp(SimPlane.to_3d(dir, landing_height), age)
						+ Vector3.UP * 4 * age * (1 - age) * 2.46
					)
					/ scale
				)
				shell.rotation.y = _heading
				shell.rotation.z = atan2(
					9.84 * (1 - 2 * age) + landing_height - 1.24, maxf(0.15, dir.length() - 0.457)
				)
		FORM.PRESS:
			var ready := 1.0 - smoothstep(0.0, 9.0, u.next - tick)
			var press := (0.045 * ready - 0.068 * hit) if not calm else 0.0
			carrier.position.y = -0.01 * hit
			_rig.set_bone_pose_position(1, Vector3.UP * press)
			_glow.emission_energy_multiplier = 0.19 + 0.29 * hit
			# The final outline coincides with the damage radius, even with rack/area upgrades.
			axle.visible = tick >= u.fired and tick - u.fired <= 10
			if axle.visible:
				var p := 1.0 if calm else smoothstep(0, 10, tick - u.fired)
				var extent := lerpf(0.6, radius, p) / (PULSE_EDGE * scale.x)
				axle.scale = Vector3(extent, 0.085 + 1.32 * (1.0 - p), extent)
				axle.position.y = 0.172 - 0.103 * p
		FORM.SAW:
			carrier.position = SimPlane.to_3d(u.finish - u.pos, 0.432) / scale
			carrier.rotation.y = 0 if calm else _spin * 0.52
			carrier.rotation.z = 0 if calm else 0.34 * sin(_spin * 0.51)
			_glow.emission_energy_multiplier = 0.36 if calm else 0.48 + 0.17 * cos(_spin * 0.52)
			carrier.scale = Vector3.ONE * radius / scale
		FORM.PRISM:
			carrier.rotation.y = _heading
			axle.position.y = 0.68 + hit * 0.069 + (0.0 if calm else 0.021 * sin(_spin * 0.49))
			_glow.emission_energy_multiplier = 0.29 + 0.76 * hit
			axle.rotation.y = 0 if calm else _spin * 0.28
		FORM.MINE:
			var spread := 1.0 - smoothstep(0, 17, u.next - tick)
			carrier.position.y = 0.013 * spread
			var armed := spread if not calm else 1.0
			_rig.set_bone_pose_position(1, Vector3.UP * (0.092 * armed - 0.045))
			_glow.emission_energy_multiplier = 0.18 + 0.28 * spread
			for i in 3:
				var ray := Vector3.RIGHT.rotated(Vector3.UP, -i * TAU / 3)
				var pivot := ray * 0.18
				var hinge := Basis(ray.cross(Vector3.UP), 0.47 * (1.0 - armed))
				_rig.set_bone_pose(2 + i, Transform3D(hinge, pivot).translated_local(-pivot))
		FORM.ROVER:
			rotation.y = _heading
			for i in ticks:
				_velocity += -0.22 * _spring - 0.39 * _velocity
				_spring += _velocity
			if hit > 0.96 and ticks > 0 and not calm:
				_velocity = 0.019
			var wave := 0.0 if calm else sin(_travel)
			carrier.position.y = 0.51 + (0.0 if calm else _spring + wave * 0.038)
			carrier.rotation.z = 0.19 * hit - 0.051 * float(hot)
			carrier.rotation.x = 0.0 if calm else 0.089 * sin(_travel * 2.0) + _spring
			_glow.emission_energy_multiplier = 0.18 + 0.32 * hit
			axle.rotation.x = 0.0 if calm else _travel + tick * 0.013
