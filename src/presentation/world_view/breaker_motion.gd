extends RefCounted
## World-space foot plants. Both the rig and audio advance from the same
## sampled positions. One step hands the weight to the opposite heel.
const STEP := .76
const LEFT := Vector3(.346, 0, -.573)
const RIGHT := Vector3(-.362, 0, .203)
const SOLES: Array[Vector3] = [LEFT, RIGHT]
const SUFFIX := ["l", "r"]

## Shoulder loading and contact keyframes in authored ticks. The same
## curve can be sampled at fractional progress during slow motion.
## Columns are frame, hip drop, shoulder load and drive.
const SLAM := [
	Vector4(0, 0, 0, 0),
	Vector4(10, .7, .12, 0),
	Vector4(20, .92, .4, 0),
	Vector4(31, .48, .79, 0),
	Vector4(43, .12, 1, 0),
	Vector4(50, .09, 1, 0),
	Vector4(54, .22, .97, .04),
	Vector4(56, .42, .78, .2),
	Vector4(58, .77, .44, .54),
	Vector4(59, .93, .22, .77),
	Vector4(60, 1, 0, 1)
]
const JAB := [
	Vector4(0, 0, 0, 0),
	Vector4(10, .32, .16, 0),
	Vector4(21, .71, .64, 0),
	Vector4(33, .85, 1, 0),
	Vector4(39, .82, 1, .02),
	Vector4(42, .6, .77, .22),
	Vector4(45, .47, .45, .5),
	Vector4(47, .37, .16, .86),
	Vector4(48, .34, 0, 1)
]
const RUSH := [
	Vector4(0, 0, 0, 0),
	Vector4(14, .47, .26, 0),
	Vector4(26, .67, .72, 0),
	Vector4(39, .89, 1, 0),
	Vector4(51, 1, 1, 0),
	Vector4(55, .91, .86, .28),
	Vector4(58, .73, .45, .68),
	Vector4(60, .62, 0, 1)
]

var phase := 0.0
var support := 0
var feet: Array[Vector3] = [LEFT, RIGHT]
var tilt: Array[float] = [0.0, 0.0]
var _at := Vector3.INF
var _yaw := 0.0
var _plants: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _start := Vector3.ZERO
var _pace := Vector3.RIGHT
var _state := -1


func sample(r: WorldReader, i: int) -> bool:
	var state := r.actor_state(i)
	return track(
		SimPlane.to_3d(r.actor_pos(i)),
		SimPlane.yaw_of(r.actor_facing(i)),
		state,
		r.actor_state_ticks(i),
		state == WorldReader.STATE_ACTIVE and r.breaker_charging(i)
	)


func track(at: Vector3, yaw: float, state: int, age: int, rushing: bool) -> bool:
	var basis := Basis(Vector3.UP, yaw)
	var reset := _at == Vector3.INF or _at.distance_to(at) > (1.8 if rushing else .86)
	reset = reset or _state == WorldReader.STATE_SPAWN
	if reset:
		support = 0
		phase = 0.0
		_at = at
		_yaw = yaw
		_pace = basis.x
		for k in 2:
			_plants[k] = at + basis * SOLES[k]
		_start = _plants[1]
	var distance := at.distance_to(_at)
	var turn := absf(angle_difference(_yaw, yaw))
	if distance > .001:
		_pace = (at - _at) / distance
	var landed := false
	if state == WorldReader.STATE_MOVE or rushing:
		phase += maxf(distance, turn * .51) / STEP
		if phase >= 1.0:
			phase = fmod(phase, 1.0)
			_start = _plants[support]
			support = 1 - support
			var stride := STEP * (.5 - phase)
			_plants[support] = at + basis.z * SOLES[support].z + _pace * stride
			landed = true
		# Heel, settle, foot passing the planted boot, push, opposite contact.
		var k := 1 - support
		var goal := at + basis.z * SOLES[k].z + _pace * STEP * .5
		var advance := smoothstep(.08, .98, phase)
		var rise := smoothstep(.07, .51, phase) * (1 - smoothstep(.54, 1.0, phase))
		_plants[k] = _start.lerp(goal, advance) + Vector3.UP * rise * .165
		tilt[support] = .045 * (1 - smoothstep(0, .18, phase))
		tilt[k] = rise * lerpf(-.36, .27, phase)
	elif state == WorldReader.STATE_WINDUP or state == WorldReader.STATE_RECOVER:
		var k := 1 - support
		if _state != state:
			_start = _plants[k]
		# Set the moving foot down before loading the shoulder. Keep the
		# rear sole fixed even as the upper body drives past it.
		var rear := -.29 if (basis.inverse() * (_plants[support] - at)).x > .0 else .29
		var stance := at + basis * Vector3(rear, 0, SOLES[k].z)
		_plants[k] = _start.lerp(stance, smoothstep(0, 10, age))
		tilt[k] = 0.0
		tilt[support] = 0.0
		if age >= 10:
			_start = _plants[k]
			phase = 0.0
	for k in 2:
		feet[k] = basis.inverse() * (_plants[k] - at)
	_at = at
	_yaw = yaw
	_state = state
	return landed


static func _keys(frames: Array, t: float) -> Vector4:
	var before: Vector4 = frames[0]
	for k in range(1, frames.size()):
		var after: Vector4 = frames[k]
		if t <= after.x:
			return before.lerp(after, clampf((t - before.x) / (after.x - before.x), 0, 1))
		before = after
	return before


func pose(a: EliteAvatar, ability: bool, calm: bool, inhale: float) -> void:
	var walking := a._state == WorldReader.STATE_MOVE
	var driving := a._charging and a._state == WorldReader.STATE_ACTIVE
	var amount := a._walk if walking or driving else 0.0
	var side := 1.0 if support == 1 else -1.0
	var hips := side * amount * (1 - 2 * smoothstep(.04, .92, phase))
	var arms := side * amount * (1 - 2 * smoothstep(.23, 1.0, phase))
	var settle := smoothstep(0, .19, phase) * (1 - smoothstep(.21, .58, phase))
	var push := smoothstep(.48, .78, phase) * (1 - smoothstep(.78, 1.0, phase))
	var curve := RUSH if a._charging else (SLAM if ability else JAB)
	var frame := Vector4.ZERO
	if a._state == WorldReader.STATE_WINDUP:
		frame = _keys(curve, a._progress * (60 if ability else 48))
	elif a._state == WorldReader.STATE_ACTIVE or a._state == WorldReader.STATE_RECOVER:
		var tail := maxf(a._strike_s - a._strike_end_s, .0) if a._strike_end_s >= 0 else .0
		var follow := 0.0 if calm else sin(PI * clampf(tail / .25, 0, 1)) * .105
		var hold := maxf(a._snap, a._slump if a._vulnerable else .0)
		frame = (curve.back() as Vector4) * hold
		frame.w += follow
	var drop := frame.y
	var wind := frame.z
	var hit := frame.w
	var turn := .1 * hips
	var pitch := .0
	var arm := .0
	var elbow := .0
	var off := .0
	var drive := 0.0
	if a._charging:
		var brace := wind + hit
		turn += -.46 * brace
		pitch = -.26 * brace - .12 * hit
		arm = .81 * brace
		elbow = .88 * brace
		off = -.42 * brace
	elif ability:
		turn += -.26 * wind + .29 * hit
		pitch = .17 * wind - .31 * hit
		arm = 1.98 * wind + .23 * hit
		elbow = .24 * wind + .12 * drop - .19 * hit
		off = .68 * wind - .34 * hit
	else:
		turn += -.34 * wind + .47 * hit
		# The jab lane extends 2.3 m. Shift from the hips and drop the
		# shoulder so the glove crosses that edge at the Keeper's height.
		drive = .214 * hit
		pitch = .055 * wind - .34 * hit
		arm = -.64 * wind + 1.06 * hit
		elbow = .85 * wind + .12 * hit
		off = .53 * wind - .5 * hit
	var spine: Node3D = a.parts.body
	var dip := -.135 * drop - .16 * drive + (.033 * push - .055 * settle) * amount
	var rest: Vector3 = a._rest.body
	spine.rotation = Vector3(.052 * hips - .048 * hit, turn, pitch + .012 * inhale)
	spine.position = (
		rest
		+ (
			Vector3(.126 * hit - .075 * wind + drive, dip + .01 * inhale, hips * .068)
			/ a._model_scale
		)
	)
	a.parts.arm_r.rotation = Vector3(-.17 * wind, .085 * hit, arm - .19 * arms)
	a.parts.elbow_r.rotation.z = elbow + .052 * arms
	a.parts.arm_l.rotation.z = off + .23 * arms
	a.parts.elbow_l.rotation.z = .19 * wind + .28 * hit - .08 * arms
	a.parts.head.rotation = Vector3(.0, -turn * .56, -.55 * pitch - .15 * hit)
	a.parts.back_slab.rotation.z = -.04 * wind + .07 * hit
	for k in 2:
		_leg(a, k, dip, hips, drive)


## The boot and shin are a single weighted segment. Compensate for the
## thigh rotation at the knee so a settled sole remains flat on the floor.
func _leg(a: EliteAvatar, k: int, dip: float, hips: float, drive: float) -> void:
	var thigh_key := "leg_" + str(SUFFIX[k])
	var knee_key := "knee_" + str(SUFFIX[k])
	var thigh: Node3D = a.parts[thigh_key]
	var knee: Node3D = a.parts[knee_key]
	var hip: Vector3 = a._rest[thigh_key]
	var shin: Vector3 = a._rest[knee_key]
	var offset: Vector3 = (feet[k] - SOLES[k]) / a._model_scale
	var pitch: float = tilt[k]
	var flex := clampf(offset.x * .91 - dip * 1.3, -.77, .84)
	thigh.rotation = Vector3(-offset.z * .57, .08 * hips, flex)
	var lean := drive * .68 / a._model_scale
	thigh.position = hip + Vector3(.31 * offset.x + lean, dip * .64, .29 * offset.z)
	var sole: Vector3 = SOLES[k] / a._model_scale
	var boot := Basis(Vector3.BACK, pitch)
	var target := sole + offset - boot * (sole - hip - shin)
	knee.basis = thigh.basis.inverse() * boot
	knee.position = thigh.basis.inverse() * (target - thigh.position)
