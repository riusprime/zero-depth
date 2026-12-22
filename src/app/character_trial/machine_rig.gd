extends Node3D
## Workshop form IDs stay stable in saves and replays. All marks are posed from
## the actual device. Its position, charge, routing and hit timing stay in the sim.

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
var fins: Array[Node3D] = []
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
			_launcher(form == FORM.MORTAR)


func _joint(parent: Node3D, label: String) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	parent.add_child(pivot)
	return pivot


func _sigil() -> void:
	var seal := Cut.new()
	seal.ward_disc(0.126, 0.654)
	seal.mark(
		Vector3(-0.136, 0.178, 0),
		Vector3.RIGHT * 0.311,
		Vector3.BACK * 0.164,
		0.072,
		Cut.MINT,
		1.33
	)
	seal.gem(Vector3(-0.115, 0.173, 0), Vector3(0.065, 0.035, 0.065), Cut.GOLD, 0.41, 4)
	seal.finish(self, "PulseSigil")
	var glyph := Cut.new()
	for i in 4:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.5 * i + PI * 0.25)
		var p := arm * 0.824
		glyph.sweep(
			[p - arm * 0.153, p, p + arm * 0.19],
			[0.006, Vector2(0.091, 0.155), 0.003],
			Cut.BONE,
			0.04,
			4
		)
		glyph.gem(p + Vector3.UP * 0.088, Vector3(0.058, 0.088, 0.058), Cut.GOLD, 0.3, 4)
		glyph.gem(p + Vector3.UP * 0.154, Vector3(0.032, 0.049, 0.032), Cut.MINT, 0.86, 4)
		glyph.orbit(
			Vector3.ZERO, Vector3.UP, 0.813, 0.043, Cut.MINT, 0.84, i * PI * 0.5 - 0.62, 1.24, 5
		)
	carrier = glyph.finish(self, "FloatingInscription")
	var pulse := Cut.new()
	pulse.orbit(Vector3.ZERO, Vector3.UP, PULSE_EDGE - 0.0325, 0.065, Cut.MINT, 1.4, 0, TAU, 16)
	for i in 8:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
		pulse.gem(arm * (PULSE_EDGE - 0.089), Vector3(0.062, 0.155, 0.062), Cut.FOAM, 0.65, 4)
	axle = pulse.finish(self, "PulseFront")
	axle.visible = false


func _orb() -> void:
	var gate := Cut.new()
	gate.ward_disc(0.111, 0.46)
	gate.gem(Vector3.UP * 0.177, Vector3(0.136, 0.171, 0.136), Cut.MINT, 0.87, 4)
	gate.finish(self, "OrbAnchor")
	var ball := Cut.new()
	ball.sphere(0.371)
	carrier = ball.finish(self, "AstralOrb")


func _prism() -> void:
	var foot := Cut.new()
	foot.plinth()
	foot.finish(self, "PrismSeat")
	carrier = _joint(self, "Aim")
	var jaw := Cut.new()
	for side: float in [-1, 1]:
		var z := Vector3.BACK * side
		var b := z * 0.365 + Vector3.UP * 0.424
		var a := b + Vector3(0, 0.367, side * 0.05)
		var tip := a + Vector3(-0.085, 0.282, -side * 0.129)
		jaw.sweep([b, a, tip], [0.061, Vector2(0.135, 0.115), 0.01], Cut.BONE, 0, 5, Vector3.RIGHT)
		jaw.sweep([a, a.lerp(tip, 0.2)], [0.138, 0.114], Cut.GOLD, 0.07, 5, Vector3.RIGHT)
		jaw.gem(a + Vector3.RIGHT * 0.128, Vector3(0.038, 0.088, 0.058), Cut.MINT, 0.78, 4)
	jaw.finish(carrier, "CrystalCradle")
	var lens := Cut.new()
	var centre := Vector3.UP * 0.704
	lens.gem(centre, Vector3(0.228, 0.412, 0.228), Cut.TWILIGHT, 0.59, 5)
	lens.orbit(centre, Vector3.UP, 0.266, 0.043, Cut.GOLD, 0.4, 0, TAU, 6)
	lens.gem(centre + Vector3.UP * 0.463, Vector3(0.059, 0.107, 0.059), Cut.MINT, 0.81, 4)
	for i in 5:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		lens.gem(centre + arm * 0.233, Vector3(0.047, 0.132, 0.047), Cut.FOAM, 0.83, 4)
	axle = lens.finish(carrier, "Refractor")


func _launcher(star: bool) -> void:
	var foot := Cut.new()
	foot.plinth(1.15)
	foot.key(Vector3.UP * 0.354, 0.142, 0.104, Cut.JADE)
	foot.finish(self, "WardStone")
	carrier = _joint(self, "Aim")
	var focus := Cut.new()
	if star:
		_gate(focus)
	else:
		_dart(focus)
	axle = focus.finish(carrier, "StarGate" if star else "GlyphDart")
	if star:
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


func _gate(focus: Cut) -> void:
	var mouth := Vector3.RIGHT * 0.254
	focus.orbit(mouth, Vector3.RIGHT, 0.334, 0.086, Cut.GOLD, 0.13, 0, TAU, 8)
	focus.orbit(
		mouth + Vector3.RIGHT * 0.023, Vector3.RIGHT, 0.27, 0.043, Cut.MINT, 0.93, 0, TAU, 8
	)
	focus.orbit(Vector3.LEFT * 0.077, Vector3.RIGHT, 0.196, 0.059, Cut.BONE, 0, 0, TAU, 8)
	focus.sweep(
		[Vector3.LEFT * 0.319, Vector3.ZERO, Vector3.RIGHT * 0.43],
		[0.012, 0.144, 0.003],
		Cut.MINT,
		0.78,
		5
	)
	for i in 4:
		var ray := Vector3.UP.rotated(Vector3.RIGHT, i * PI * 0.5 + PI * 0.25)
		var centre := ray * 0.313 + mouth
		focus.sweep(
			[ray * 0.174 - Vector3.RIGHT * 0.16, centre, centre + Vector3.RIGHT * 0.177],
			[0.015, Vector2(0.086, 0.113), 0.002],
			Cut.BONE,
			0,
			4,
			ray
		)
		focus.sweep([centre - ray * 0.064, centre + ray * 0.112], [0.092, 0.048], Cut.GOLD, 0.11, 4)
		focus.gem(centre + ray * 0.111, Vector3.ONE * 0.05, Cut.MINT, 0.76, 4)


func _dart(focus: Cut) -> void:
	focus.sweep(
		[Vector3.LEFT * 0.328, Vector3.ZERO, Vector3.RIGHT * 0.524],
		[0.008, Vector2(0.223, 0.212), 0.002],
		Cut.JADE,
		0.03,
		4
	)
	focus.orbit(Vector3.LEFT * 0.062, Vector3.RIGHT, 0.281, 0.057, Cut.GOLD, 0.16, 0, TAU, 4)
	focus.sweep(
		[Vector3.RIGHT * 0.158, Vector3.RIGHT * 0.314, Vector3.RIGHT * 0.659],
		[0.112, 0.095, 0.002],
		Cut.MINT,
		1.2,
		4
	)
	for s: float in [-1, 1]:
		var v := Vector3.BACK * s
		var p := v * 0.232
		var n := p + Vector3(0.29, -0.022, -s * 0.095)
		focus.sweep(
			[p + Vector3(-0.444, 0.155, 0.168 * s), p, n],
			[0.002, Vector2(0.148, 0.102), 0.015],
			Cut.BONE,
			0,
			4
		)
		focus.sweep(
			[p, p.lerp(n, 0.17)], [Vector2(0.163, 0.109), Vector2(0.132, 0.09)], Cut.GOLD, 0.15, 4
		)
		focus.gem(p + v * 0.103, Vector3(0.091, 0.063, 0.032), Cut.MINT, 0.92, 4)
	focus.gem(Vector3.UP * 0.226, Vector3(0.135, 0.153, 0.099), Cut.MINT, 1.05, 4)


func _mine() -> void:
	var foot := Cut.new()
	foot.ward_disc(0.108, 0.445, Cut.SHADE)
	foot.finish(self, "MineSeal")
	var heart := Cut.new()
	heart.gem(Vector3.ZERO, Vector3(0.139, 0.239, 0.139), Cut.FIRE, 1.21, 5)
	heart.orbit(Vector3.ZERO, Vector3.UP, 0.167, 0.048, Cut.GOLD, 0.28, 0, TAU, 5)
	carrier = heart.finish(self, "Ember")
	for i in 5:
		var pivot := _joint(self, "Petal%d" % i)
		var angle := i * TAU / 5
		pivot.position = Vector3(0.181, 0.156, 0).rotated(Vector3.UP, angle)
		pivot.rotation.y = angle
		var bud := Cut.new()
		var base := Vector3.RIGHT * 0.131
		var end := Vector3(0.422, 0.029, 0)
		bud.sweep(
			[Vector3.LEFT * 0.05, base, end], [0.023, Vector2(0.098, 0.175), 0.005], Cut.BONE, 0, 4
		)
		bud.sweep(
			[base, base.lerp(end, 0.17)],
			[Vector2(0.108, 0.186), Vector2(0.09, 0.153)],
			Cut.GOLD,
			0.07,
			4
		)
		bud.gem(Vector3(0.171, 0.099, 0), Vector3(0.091, 0.04, 0.047), Cut.FIRE, 0.54, 4)
		bud.finish(pivot, "SealLeaf")
		fins.append(pivot)


func _seeker() -> void:
	var body := Cut.new()
	body.sweep(
		[Vector3.LEFT * 0.451, Vector3.LEFT * 0.05, Vector3.RIGHT * 0.359],
		[0.012, Vector2(0.252, 0.256), 0.047],
		Cut.JADE,
		0.03,
		6
	)
	body.gem(Vector3.UP * 0.198, Vector3(0.182, 0.159, 0.148), Cut.BONE, 0.03, 4)
	body.gem(Vector3(0.151, 0.21, 0), Vector3(0.136, 0.112, 0.098), Cut.MINT, 1.06, 4)
	body.gem(Vector3(0.324, 0.008, 0), Vector3(0.132, 0.121, 0.117), Cut.FOAM, 0.78, 5)
	carrier = body.finish(self, "SeekerStone")
	var seal := Cut.new()
	seal.orbit(Vector3.ZERO, Vector3.RIGHT, 0.231, 0.061, Cut.GOLD, 0.11, 0, TAU, 6)
	for i in 3:
		var ray := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 3.0)
		seal.gem(ray * 0.231, Vector3(0.066, 0.061, 0.066), Cut.MINT, 0.88, 4)
	axle = seal.finish(carrier, "GuidingSeal", Vector3.RIGHT * 0.161)
	for s: float in [-1, 1]:
		var wing := Cut.new()
		wing.sweep(
			[Vector3(-0.44, 0.126, 0.163 * s), Vector3.ZERO, Vector3(0.31, 0, 0.022 * s)],
			[0.008, Vector2(0.145, 0.091), 0.004],
			Cut.BONE,
			0,
			4
		)
		wing.gem(Vector3(0, 0.087, 0), Vector3(0.149, 0.094, 0.081), Cut.GOLD, 0.2, 4)
		wing.gem(Vector3(0.125, 0.044, 0), Vector3(0.113, 0.054, 0.053), Cut.MINT, 0.72, 4)
		fins.append(wing.finish(carrier, "Wing", Vector3(-0.067, 0, 0.329 * s)))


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
		_travel = fposmod(_travel + travel / 0.169, TAU)
	# On a drive command the hit origin advances immediately. The seal
	# compresses into its new footprint and springs upright.
	var driven := 0.0 if calm else sin(PI * clampf((tick - u.driven) / 12.0, 0.0, 1.0))
	if form in [FORM.PRESS, FORM.MINE]:
		scale *= Vector3(1 + 0.085 * driven, 1.0 - 0.218 * driven, 1 + 0.085 * driven)
	var speed := 0.285 if hot else 0.133
	if not calm:
		_spin += speed * ticks * (u.direction if form == FORM.SAW else 1)
	match form:
		Gear.BASE, FORM.MORTAR:
			var cannon := form == FORM.MORTAR
			var airborne := u.landing >= tick and u.landing - tick <= SHELL_FLIGHT
			var age := clampf(1.0 - float(u.landing - tick) / SHELL_FLIGHT, 0.0, 1.0)
			var kick := (
				1.0 - smoothstep(0.0, 0.40, age)
				if cannon and airborne
				else (0.0 if cannon else hit)
			)
			if calm:
				kick = 0.0
			carrier.rotation.y = _heading
			carrier.position.y = 0.72 - (1.0 - raised) * 0.23 - kick * 0.046
			axle.rotation.z = (0.89 if cannon else 0.015) + kick * 0.176
			axle.position = -axle.transform.basis.x * kick * 0.171
			if cannon:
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
						9.84 * (1 - 2 * age) + landing_height - 1.24,
						maxf(0.15, dir.length() - 0.457)
					)
		FORM.PRESS:
			var ready := 1.0 - smoothstep(0.0, 9.0, u.next - tick)
			carrier.position.y = 0.166 + 0.126 * (1.0 - hit) * raised + ready * 0.063
			carrier.rotation.y = 0.0 if calm else _spin * 0.126
			# The final outline coincides with the damage radius, even with rack/area upgrades.
			axle.visible = tick >= u.fired and tick - u.fired <= 10
			if axle.visible:
				var p := 1.0 if calm else smoothstep(0, 10, tick - u.fired)
				var extent := lerpf(0.6, radius, p) / (PULSE_EDGE * scale.x)
				axle.scale = Vector3(extent, 0.085 + 1.32 * (1.0 - p), extent)
				axle.position.y = 0.172 - 0.103 * p
		FORM.SAW:
			carrier.position = SimPlane.to_3d(u.finish - u.pos, 0.432) / scale
			carrier.rotation.y = 0 if calm else _spin
			carrier.scale = Vector3.ONE * radius / scale
		FORM.PRISM:
			carrier.rotation.y = _heading
			axle.position.y = 0.033 + hit * 0.083
			axle.rotation.y = 0 if calm else _spin * 0.28
		FORM.MINE:
			var spread := 1.0 - smoothstep(0, 17, u.next - tick)
			carrier.position.y = 0.182 + 0.217 * spread
			carrier.rotation.y = 0.0 if calm else _spin * 0.19
			for fin in fins:
				fin.rotation.z = 1.26 * (1.0 - spread) + 0.055
		FORM.ROVER:
			rotation.y = _heading
			for i in ticks:
				_velocity += -0.22 * _spring - 0.39 * _velocity
				_spring += _velocity
			if hit > 0.96 and ticks > 0 and not calm:
				_velocity = 0.019
			var wave := 0.0 if calm else sin(_travel)
			carrier.position.y = 0.397 + (0.0 if calm else _spring + wave * 0.038)
			carrier.rotation.z = 0.19 * hit - 0.051 * float(hot)
			for i in fins.size():
				var side := 2.0 * i - 1.0
				fins[i].rotation.z = 0.14 * side * wave - 0.33 * hit
				fins[i].position.y = 0.071 * wave * side
			axle.rotation.x = 0.0 if calm else _travel + _spin * 0.27
