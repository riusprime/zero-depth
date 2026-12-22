extends RefCounted
## A stride is measured on the game plane. The support foot belongs to the floor
## until toe-off, independent of changes in pelvis height or facing.
const Cut := preload("cut.gd")
const ANKLE := 0.109
const REST := 0.132
const SOLE_FRONT := 0.158
const SOLE_BACK := 0.074

var brace_depth := 0.04
var step_out := 0.0
var ankles: Array[Node3D] = []
var planted := [false, false]
var knees: Array[Node3D] = []
var _thighs: Array[MeshInstance3D] = []
var _shins: Array[MeshInstance3D] = []
var _footprints := [Vector3.ZERO, Vector3.ZERO]
var _foot_yaw := [0.0, 0.0]
var _last := Vector3.ZERO
var _tick := -1
var _period := 1.0
var _contact := 0.5
var _half := 0.0
var _travel := 0.0
var _stance := 0.0
var _direction := Vector3.RIGHT
var _moving := 0.0


func build(actor, width: float, leather: Color, cuff: Color) -> void:
	_stance = width
	var boot := Cut.new()
	(
		boot
		. turn(
			[
				Vector4(0, 0.116, 0.078, 0.042),
				Vector4(0.048, 0.116, 0.078, 0.042),
				Vector4(0.107, 0.075, 0.067, 0.0),
				Vector4(0.151, 0.062, 0.058, 0.0),
			],
			[leather.darkened(0.24), leather, leather.darkened(0.12)],
			8,
			0.45
		)
	)
	boot.turn([Vector4(0.129, 0.074, 0.071, 0), Vector4(0.174, 0.079, 0.074, 0)], [cuff], 8, 0.4)
	var shoe := boot.mesh()
	var thigh := Cut.new()
	var shin := Cut.new()
	thigh.turn(
		[Vector4(-1.07, 0.068, 0.063, 0), Vector4(0.13, 0.079, 0.068, 0)],
		[Color("#262633")],
		8,
		0.55
	)
	shin.turn(
		[Vector4(-1.03, 0.055, 0.049, 0), Vector4(0.065, 0.067, 0.061, 0)],
		[Color("#2D2C38")],
		8,
		0.55
	)
	var upper := thigh.mesh()
	var lower := shin.mesh()
	for i in 2:
		var hip: Node3D = actor.legs[i]
		hip.name = "Hip%d" % i
		for old in hip.get_children():
			old.free()
		hip.scale = Vector3.ONE
		hip.position.z = (-1.0 if i == 0 else 1.0) * REST
		var knee := _joint(hip, "Knee")
		var ankle := _joint(knee, "Ankle")
		knees.append(knee)
		ankles.append(ankle)
		_thighs.append(_piece(actor, hip, upper, "Thigh"))
		_shins.append(_piece(actor, knee, lower, "Shin"))
		_piece(actor, ankle, shoe, "Gaiter").position.y = -ANKLE


func _joint(parent: Node3D, label: String) -> Node3D:
	var joint := Node3D.new()
	joint.name = label
	parent.add_child(joint)
	return joint


func _piece(actor, parent: Node3D, shape: Mesh, label: String) -> MeshInstance3D:
	var piece: MeshInstance3D = actor._body_piece(
		parent, shape, Vector3.ZERO, Color.WHITE, true, label
	)
	piece.material_override.vertex_color_is_srgb = true
	return piece


## Walks have double support. Above a jog, lengthen the airborne part instead
## of dragging the toes farther past the hip. Never stride through a teleport.
func sample(actor, dt: float) -> float:
	var at := Vector3(actor._last_pos.x, 0, -actor._last_pos.y)
	var speed: float = actor._vel.length()
	var dist := _last.distance_to(at)
	if _tick < 0 or actor._last_tick < _tick or (dist > 0.0 and speed == 0.0):
		planted.fill(false)
		_travel = 0.0
		_moving = 0.0
		dist = 0.0
	if _tick != actor._last_tick:
		_last = at
		_tick = actor._last_tick
		if not actor._dashing and not actor._dead and speed > 0.02:
			_period = clampf(0.57 + speed * 0.192, 0.58, 2.12)
			_contact = lerpf(0.55, 0.235, smoothstep(0.4, 6.4, speed))
			_half = minf(0.217, _period * _contact * 0.5)
			_travel = fposmod(_travel + dist / (_period * actor.scale.x), 1.0)
	var stepping := 0.0 if actor._dashing or actor._dead else smoothstep(0.0, 0.65, speed)
	_moving = move_toward(_moving, stepping, dt * (10.0 if stepping > _moving else 7.0))
	if dt > 0.0 and stepping < 0.02:
		planted.fill(false)
	# Opposite arm reaches forward at heel strike, hips rise halfway through stance.
	return TAU * (_travel + 0.25 + 0.125 - _contact * 0.5)


func pose(actor) -> void:
	var local: Transform3D = actor._leg_root.transform
	var strength := _moving
	var dash: float = actor._dash
	var down: float = actor._slump
	var action: float = maxf(actor._brace, actor._lunge)
	var intensity: float = (1.0 - maxf(dash, action)) * (1.0 - down)
	var calm := ViewPrefs.reduced_motion
	var weight := strength * intensity
	var motion: Vector3 = local.basis.inverse() * Vector3(actor._vel.x, 0, -actor._vel.y)
	if motion.length_squared() >= 0.001:
		_direction = motion.normalized()
	var direction := _direction
	var shift: float = actor._leg_yaw + actor._spin
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var u := fposmod(_travel + i * 0.5, 1.0)
		var v := clampf((u - _contact) / (1.0 - _contact), 0.0, 1.0)
		var height := sin(v * PI)
		var travel := _half * (2.0 * smoothstep(0.0, 1.0, v) - 1.0)
		if u < _contact:
			travel = _half * (1.0 - 2.0 * u / _contact)
		var width: float = lerpf(_stance, 0.102, strength) + 0.065 * actor._brace
		var foot := Vector3(
			-s * (brace_depth * (1.0 - strength) + 0.228 * actor._lunge), 0, s * width
		)
		foot += direction * travel * weight
		foot.x += 0.277 * down - (0.105 + 0.169 * s) * dash
		foot.z += s * 0.051 * down
		foot.y = ANKLE + height * weight * (0.105 if calm else 0.141)
		foot.y += dash * (0.071 + s * 0.051) + down * 0.015
		if step_out > 0.0:
			# The roster casting gesture takes two small steps and retraces them.
			var step := smoothstep(0.42 * i, 0.58 + 0.42 * i, step_out)
			foot.x -= s * 0.18 * step
			foot.z += s * 0.018 * step
			foot.y += 0.054 * sin(PI * step)
		var toe := sin(v * TAU) * -0.41 * weight - dash * (0.25 + 0.25 * s)
		var yaw := -0.11 * s
		var ground := u < _contact and intensity > 0.94 and motion.length() > 0.2
		if ground:
			if not planted[i]:
				_footprints[i] = _last + local.basis * foot * actor.scale.x
				_foot_yaw[i] = shift + yaw
			var fixed: Vector3 = local.basis.inverse() * (_footprints[i] - _last) / actor.scale.x
			# Release through sharp reversals before the ankles can cross.
			if fixed.z * s > 0.055 and absf(fixed.x) < 0.26 and absf(fixed.z) < 0.33:
				foot = fixed
				yaw = clampf(wrapf(_foot_yaw[i] - shift, -PI, PI), -0.5, 0.5)
			else:
				ground = false
		planted[i] = ground
		# Enforce clearance beneath the lowest heel or toe even at maximum pitch.
		var sole := sin(toe) * (SOLE_BACK if toe >= 0.0 else -SOLE_FRONT)
		foot.y = maxf(foot.y, ANKLE * cos(toe) + sole)
		foot.y -= local.origin.y
		var foot_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, toe)
		_solve(i, actor.legs[i], foot, foot_basis)


func _solve(i: int, hip: Node3D, ankle: Vector3, basis: Basis) -> void:
	var ray := ankle - hip.position
	var length := maxf(ray.length(), 0.001)
	var axis := ray / length
	var knee_forward := Vector3.RIGHT.slide(axis).normalized()
	var bend := sqrt(maxf(0.0004, 0.165 * 0.165 - length * length * 0.25))
	var upper := ray * 0.5 + knee_forward * bend
	var lower := ray - upper
	var knee := knees[i]
	var thigh := Basis(Quaternion(Vector3.DOWN, upper.normalized()))
	var shin := Basis(Quaternion(Vector3.DOWN, lower.normalized()))
	hip.basis = thigh
	_thighs[i].scale.y = upper.length()
	knee.transform = Transform3D(thigh.transposed() * shin, thigh.transposed() * upper)
	_shins[i].scale.y = lower.length()
	ankles[i].transform = Transform3D(shin.transposed() * basis, shin.transposed() * lower)
