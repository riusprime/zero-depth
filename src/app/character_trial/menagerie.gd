extends Node3D
## Render-only, one articulated rig per summon. The simulation owns the root
## and hit timing. Stride and bank come from travel since the previous frame.
const Kind := preload("spirit_host.gd")
const Models := preload("spirit_models.gd")
const Rig := preload("spirit_rig.gd")
const STRIDE := 0.82
const FOX := Models.FOX
var body: Node3D
var jaw: Node3D
var head: Node3D
var wings: Array[Node3D] = []
var thighs: Array[Node3D] = []
var shins: Array[Node3D] = []
var paws: Array[Node3D] = []
var tails: Array[Node3D] = []
var fur: Color
var light: Color
var dark: Color
var kind := FOX
var _rig: Rig
var _phase := 0.0
var _pace := 0.0
var _bank := 0.0
var _bound := 0.0
var _prev_tick := -1
var _offset := 0.0
var _yaw := 0.0
var _size := 1.0


func build(species: int, index: int, forms: Dictionary = {}, writer: Object = null) -> void:
	# Match the player root between fixed ticks. Only the local joints are baked.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	kind = species
	_offset = index * 2.39
	_phase = _offset
	_assemble(forms, writer)


func _assemble(forms: Dictionary, writer: Object) -> void:
	if writer != null and forms.has(kind) and not forms[kind].is_empty():
		_rig = Rig.new()
		_rig.build(self, forms[kind], writer)
	else:
		Models.assemble(self)


func pose(
	at: Vector2, face: int, tick: int, recent: int, size_factor: float, leap := 0.0, ground := 0.0
) -> void:
	var target := SimPlane.to_3d(at, ground)
	var d := target - position
	d.y = 0.0
	var first := (
		_prev_tick < 0 or tick < _prev_tick or tick - _prev_tick > 8 or d.length_squared() > 6.25
	)
	var ticks := clampi(tick - _prev_tick, 0, 6)
	var delta := ticks / 60.0
	_prev_tick = tick
	var calm := ViewPrefs.reduced_motion
	var distance := 0.0 if first else d.length()
	var moving := distance > 0.002
	var aim := SimPlane.yaw_of(face)
	if moving and kind != Kind.MOTH:
		aim = atan2(-d.z, d.x)
	if first:
		_yaw = aim
		_size = size_factor
		_pace = 0.0
		_bound = 0.0
		_bank = 0.0
	if ticks > 0:
		var turn := angle_difference(_yaw, aim)
		# Moonwheel travels in a tight circle. Keep the thorax facing the
		# command direction so its wings don't spin with the contact path.
		var limit := delta * 2.45 if kind == Kind.MOTH else 0.39 * ticks
		_yaw += clampf(turn * (1.0 - exp(-delta * (17.0 if moving else 8.0))), -limit, limit)
		var speed := distance / maxf(delta, 0.001)
		_pace = lerpf(_pace, smoothstep(0.018, 0.92, speed), 1.0 - exp(-delta * 18))
		_bound = lerpf(_bound, smoothstep(4, 11, speed), 1.0 - exp(-delta * 16))
		_bank = lerpf(_bank, clampf(turn, -0.83, 0.83) * _pace, 1.0 - exp(-delta * 13))
		_size = lerpf(_size, size_factor, 1.0 - exp(-delta * 17))
		_phase += minf(
			distance * TAU / (STRIDE * _size), delta * (12.4 if kind == Kind.SENTINEL else 20.0)
		)
	position = target
	rotation.y = _yaw
	scale = Vector3.ONE * _size
	var time := tick / 60.0 + _offset
	var hit := 0.0 if calm else sin(PI * clampf((tick - recent + 1) / 12.0, 0.0, 1.0))
	var walk := 0.0 if calm else _pace
	var bank := 0.0 if calm else _bank
	if kind == Kind.SPIDER:
		_crawl(walk, bank, hit)
	elif kind == Kind.MOTH or kind == Kind.SHADE:
		_flight(time, walk, bank, hit, calm)
	else:
		_ground(time, walk, bank, hit, 0.0 if calm else leap, calm)
	if _rig != null:
		_rig.upload()
	if first and is_inside_tree():
		reset_physics_interpolation()


func _crawl(walk: float, bank: float, hit: float) -> void:
	body.position = Vector3(0, 0.288 + 0.021 * absf(sin(_phase)) * walk, 0)
	body.rotation = Vector3(-bank * 0.18, 0, -0.17 * hit)
	for j in wings.size():
		var s := 1.0 if j < 4 else -1.0
		var step := _phase + (j % 2) * PI + (0.0 if j < 4 else PI)
		wings[j].rotation.y = s * sin(step) * walk * 0.34
		wings[j].rotation.x = -s * maxf(0, cos(step)) * walk * 0.25


func _flight(time: float, walk: float, bank: float, hit: float, calm: bool) -> void:
	var moth := kind == Kind.MOTH
	var beat := time * 10.8 + sin(time * 2.44) * 0.43
	var lift := 0.0 if calm else sin(time * 3.47) * 0.069 - cos(beat) * 0.042
	body.position = Vector3(0, 0.87 + lift + walk * 0.08 - hit * 0.12, 0)
	body.rotation = Vector3(-bank * 0.66, 0, -0.18 * walk - 0.21 * hit)
	for i in wings.size():
		if moth:
			var side := 1.0 if i == 0 else -1.0
			wings[i].rotation.x = (
				side * (0.17 if calm else 0.19 + sin(beat) * 0.69 + sin(2 * beat) * 0.085)
			)
			wings[i].rotation.y = side * (0.18 * walk + 0.07 * cos(beat) * float(not calm))
		else:
			wings[i].rotation.y = 0.0 if calm else sin(time * 5.7 + i * 0.72) * 0.198 - bank * 0.42
			wings[i].rotation.z = 0.0 if calm else 0.126 * sin(time * 6.92 + i) + 0.25 * walk


func _ground(t: float, walk: float, bank: float, hit: float, leap: float, calm: bool) -> void:
	var giant := kind == Kind.SENTINEL
	var crouch := 0.048 if kind == Kind.CAT else 0.0
	var breath := 0.0 if calm else sin(3.47 * t) * 0.009
	# A fast chase becomes a bound. The front pair extends on landing,
	# the rear pair tucks under the body, with a shorter contact phase.
	var sprint := 0.0 if giant or calm else _bound
	var rise := lerpf(sin(_phase) * sin(_phase) * 0.024, 0.051 * (1.0 - cos(_phase)), sprint) * walk
	body.position = Vector3(hit * 0.054, 0.468 + breath + rise - crouch - hit * 0.043 + leap, 0)
	body.rotation = Vector3(
		-0.174 * bank, 0, -0.12 * hit + (0.028 + 0.092 * sprint) * walk * sin(_phase)
	)
	head.rotation.z = breath * 2.45 - 0.245 * hit - 0.056 * walk
	if kind == Kind.RAM:
		head.rotation.z -= walk * 0.39
	if jaw:
		jaw.rotation.z = -hit * 0.54 - walk * 0.069
	for i in tails.size():
		var side := 1 if i < 3 else -1
		var sway := 0.0 if calm else sin(t * 5.7 - i % 3 * 0.62 + side * 0.55) * 0.175
		tails[i].rotation.y = side * 0.27 * float(tails.size() > 3) + sway - bank * 0.41
		tails[i].rotation.z = (0.16 if i % 3 == 0 else -0.36) + walk * 0.12 + sway * 0.44
	for i in wings.size():
		wings[i].rotation.z = 0.24 + walk * cos(_phase + i * PI) * 0.30 + hit * 1.16
		wings[i].rotation.x = 0.12 * (1 - 2 * i)
	var pose_basis := body.transform
	var to_body := pose_basis.affine_inverse()
	for i in thighs.size():
		var diagonal := i == 1 or i == 2
		var trot := 0.5 if diagonal else 0.0
		var chase := (0.76 if i < 2 else 0.04) + 0.091 * (i % 2)
		if i == 0:
			chase -= 1.0
		var phase := fposmod(_phase / TAU + lerpf(trot, chase, sprint), 1.0)
		var swing := clampf(phase * 2 - 1, 0, 1)
		var lift := sin(swing * PI) * walk
		# A linear stance moves the planted paw backwards relative to
		# the hip. The paw only lifts on the recovery half of a stride.
		var step := (
			STRIDE * 0.25 * walk * (1.0 - 4.0 * minf(phase, 0.5) + 2.0 * smoothstep(0, 1, swing))
		)
		step += 0.041 * sprint * cos(phase * TAU)
		var thigh := thighs[i]
		var knee := shins[i]
		var hip := pose_basis * thigh.position
		var goal := Vector3(thigh.position.x + step, 0.063 + 0.133 * lift + leap, hip.z)
		var foot := to_body * goal - thigh.position
		var reach := clampf(Vector2(foot.x, foot.y).length(), 0.054, 0.491)
		var bend := 1.0 if i >= 2 or giant else -1.0
		var a := 0.257
		var b := 0.235
		var offset := acos(clampf((a * a + reach * reach - b * b) / (2 * a * reach), -1, 1))
		thigh.rotation.z = atan2(foot.x, -foot.y) + bend * offset
		knee.rotation.z = -bend * acos(clampf((reach * reach - a * a - b * b) / (2 * a * b), -1, 1))
		paws[i].rotation.z = -thigh.rotation.z - knee.rotation.z - body.rotation.z + lift * 0.17
