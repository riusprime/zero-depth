extends RefCounted
## The obsidian shapes share the crowd's bone grids. X/Z travel is a
## rendered leap toward a locked landing. Only VoidStrikes moves the actor.
const STALKER := WorldReader.KIND_VOID_STALKER
const KNIGHT := WorldReader.KIND_VOID_KNIGHT
const REGENT := WorldReader.KIND_FAULT_REGENT
const SENTRY := WorldReader.KIND_VOID_SENTRY
const RAY := WorldReader.KIND_VOID_RAY
const BLOOM := WorldReader.KIND_VOID_BLOOM
const WEAVER := WorldReader.KIND_VOID_WEAVER
const X := 0
const Z := 1
const BANK := 2
const PITCH := 3
const MASK := 4
const OPEN := 5
const RAISE := 6
const FIST := 7
const SPIN := 8
const RETRACT := 9
const LEG := 10
const LEGS := ["front_l", "front_r", "rear_l", "rear_r"]
const DRIVES := [
	[-9.0, 9.0, false],
	[-9.0, 9.0, false],
	[-0.28, 0.28, false],
	[-0.45, 0.45, false],
	[-0.59, 0.59, false],
	[-0.06, 0.49, false],
	[-0.38, 1.94, false],
	[0.001, 1.0, false],
	[0.0, TAU, true],
	[0.0, 1.0, false],
	[-1.85, 1.85, false],
	[-2.1, 2.1, false],
	[-1.85, 1.85, false],
	[-2.1, 2.1, false],
	[-1.85, 1.85, false],
	[-2.1, 2.1, false],
	[-1.85, 1.85, false],
	[-2.1, 2.1, false]
]
const SAMPLE_COUNT := [2, 2, 15, 23, 24, 17, 44, 2, 72, 2, 51, 61, 51, 61, 51, 61, 51, 61]
const R := Vector3.RIGHT
const U := Vector3.UP
const B := Vector3.BACK
const O := Vector3.ZERO

var landing := Vector2.ZERO
var last_facing := Vector2.ZERO
var yaw := 0.0
var _return := 0.0
var _bow := 0.0


static func rig(key: String, rows: Array) -> Dictionary:
	var grids := []
	for d in SAMPLE_COUNT.size():
		grids.append([[d, SAMPLE_COUNT[d]]])
	return SoloVat.rig(key, DRIVES, grids, rows, true)


static func rows_for(kind: int, body: Node3D, joints: Dictionary) -> Array:
	var rows := [
		[X, -1, null, SoloVat.slide(R)],
		[Z, 0, null, SoloVat.slide(B)],
		[BANK, 1, null, SoloVat.turn(R)],
		[PITCH, 2, body, SoloVat.turn(B)],
	]
	var parents := {}
	for key: StringName in joints:
		var frame: Node3D = joints[key]
		var at := SoloVat.at(frame.position)
		var parent := 3
		var text := String(key)
		var side := -1.0 if text.ends_with("_l") or key == &"base" else 1.0
		if text.begins_with("wing_"):
			rows.append([LEG, parent, null, SoloVat.turn(U, -side, at)])
			rows.append([RAISE, rows.size() - 1, frame, SoloVat.turn(R, -side)])
		elif text.begins_with("tail_"):
			var idx := int(text.right(1))
			if idx > 0:
				var previous: Node3D = joints[StringName("tail_%d" % (idx - 1))]
				parent = int(parents[previous.name])
				at.origin -= parents[previous] as Vector3
				frame.reparent(previous, false)
			rows.append([LEG + 1 + idx, parent, frame, SoloVat.turn(U, 1.0, at)])
		elif text.begins_with("petal_"):
			var idx := int(text.right(1))
			var axis := frame.position.cross(U).normalized()
			var drive := RAISE if idx % 2 == 0 else LEG
			rows.append([SPIN, parent, null, SoloVat.turn(U)])
			rows.append([drive, rows.size() - 1, frame, SoloVat.turn(axis, -1.0, at)])
		elif key == &"bud":
			rows.append([OPEN, parent, null, SoloVat.slide(U * 0.6, frame.position)])
			rows.append([SPIN, rows.size() - 1, frame, SoloVat.turn(U, -1.0)])
		elif text.begins_with("socket_"):
			var extension := SoloVat.stretch_by(Vector3(1, 1, 0.28), B * 1.96, at)
			rows.append([OPEN, parent, frame, extension])
		elif text.begins_with("bow_"):
			rows.append([OPEN, parent, null, SoloVat.slide(B * side * 0.83, frame.position)])
			rows.append([RAISE, rows.size() - 1, frame, SoloVat.turn(R, side * 0.49)])
		elif text.begins_with("strut_") or text.begins_with("toe_"):
			var k := int(text.get_slice("_", 1))
			var tripod := (k + (1 if side < 0 else 0)) % 2
			var drive := LEG + 3 * tripod
			if text.begins_with("strut_"):
				rows.append([drive, parent, null, SoloVat.turn(U, side, at)])
				rows.append([drive + 1, rows.size() - 1, frame, SoloVat.turn(R, -side)])
			else:
				var upper: Node3D = joints[StringName(text.replace("toe_", "strut_"))]
				parent = int(parents[upper.name])
				at.origin -= parents[upper] as Vector3
				frame.reparent(upper, false)
				rows.append([drive + 2, parent, frame, SoloVat.turn(R, side, at)])
		elif key == &"top" or key == &"base":
			rows.append([OPEN, parent, null, SoloVat.slide(U * side * 0.41, frame.position)])
			rows.append([SPIN, rows.size() - 1, frame, SoloVat.turn(U, side)])
		elif key == &"core":
			rows.append([SPIN, parent, null, SoloVat.turn(U, -2.0, at)])
			rows.append(
				[OPEN, rows.size() - 1, frame, SoloVat.stretch_by(Vector3.ONE, Vector3.ONE)]
			)
		elif key == &"body":
			rows.append([PITCH, parent, frame, SoloVat.turn(B, 0.42, at)])
		elif key == &"mask":
			rows.append([MASK, parent, frame, SoloVat.turn(U, 1.0, at)])
		elif text.begins_with("pauldron_"):
			rows.append([OPEN, parent, frame, SoloVat.turn(R, -side, at)])
		elif text.begins_with("arm_"):
			rows.append([RAISE, parent, frame, SoloVat.turn(B, 1.0, at)])
		elif text.begins_with("fist_"):
			var arm: Node3D = joints[&"arm_l" if side < 0 else &"arm_r"]
			var origin := at.origin - (parents[arm] as Vector3)
			var folded := Vector3(-0.15, 0.27, -0.09 * side)
			rows.append([RETRACT, parents[arm.name], null, SoloVat.slide(folded, origin)])
			rows.append([RAISE, rows.size() - 1, null, SoloVat.turn(B, -0.76)])
			rows.append([FIST, rows.size() - 1, frame, SoloVat.stretch_by(O, Vector3.ONE)])
			frame.reparent(arm, false)
		elif text.begins_with("leg_") or text.begins_with("shin_"):
			var shin := text.begins_with("shin_")
			var tag := text.trim_prefix("leg_").trim_prefix("shin_")
			var which := LEGS.find(tag) if kind == STALKER else (0 if side < 0 else 1)
			var d := LEG + 2 * which
			if shin:
				var upper: Node3D = joints[StringName("leg_" + tag)]
				parent = int(parents[upper.name])
				at.origin -= parents[upper] as Vector3
				frame.reparent(upper, false)
				d += 1
			rows.append([d, parent, frame, SoloVat.turn(B, 1.0, at)])
		parents[frame] = frame.position
		parents[frame.name] = rows.size() - 1
	return rows


func sync(a, reader: WorldReader, i: int) -> void:
	var direction: Vector2 = a._facing
	if last_facing.length_squared() > 0.1:
		yaw = clampf(last_facing.angle_to(direction) * 0.65 + yaw, -0.48, 0.48)
	last_facing = direction
	landing = Vector2.ZERO
	if a.kind != STALKER or a._state != WorldReader.STATE_WINDUP:
		return
	var tell := reader.telegraph_cue(i)
	var delta: Vector2 = tell.get("center", reader.actor_pos(i)) - reader.actor_pos(i)
	landing = delta.rotated(-direction.angle())


func pose(a, dt: float) -> void:
	var d: PackedFloat32Array = a._drives
	var amt := 0.35 if ViewPrefs.reduced_motion else 1.0
	var wave := sin(float(a._t) * 3.2) * amt
	var speed: float = a._walk
	var wind: float = a._wind
	var brace := smoothstep(0.0, 0.54, wind)
	var contact: float = a.strike_swing()
	var recoil: float = a._rebound
	var bank: float = a._bank
	var lean: float = a._lean
	var gait: float = a._stride
	yaw = move_toward(yaw, 0, dt * 3.0)
	d[MASK] = yaw + 0.074 * wave
	d[BANK] = 0.058 * bank * amt
	d[PITCH] = (-0.047 * lean + 0.015 * wave) * amt
	d[FIST] = 1.0
	var lift := 0.0
	match int(a.kind):
		STALKER:
			var leap := smoothstep(0.65, 1.0, wind)
			var arc := 4 * leap * (1.0 - leap)
			var sink := -0.098 * brace * (1.0 - leap) - 0.066 * contact
			sink += 0.008 * wave - 0.01 * speed
			d[X] = landing.x * leap
			d[Z] = -landing.y * leap  # SimPlane maps positive Y toward negative Z.
			d[OPEN] = 0.035 + 0.26 * brace + 0.135 * arc + 0.02 * wave
			d[PITCH] = -0.079 * brace + 0.11 * arc - 0.086 * contact
			lift = sink + 0.53 * arc * amt
			# Alternating diagonal support. Solve both links against the planted toe
			# as the chest lowers. This keeps the legs inside their own reach.
			for n in 4:
				var phase: float = gait + (PI if n in [0, 3] else 0.0)
				var front := 1.0 if n < 2 else -1.0
				var stride := speed * (1 - brace) * amt
				var dx := 0.128 * sin(phase) * stride + front * 0.07 * arc
				var dy := -sink + 0.088 * maxf(0, cos(phase)) * stride + arc * 0.112
				_foot(d, n, front, dx, dy)
		KNIGHT, REGENT:
			lift = 0.22 + 0.043 * wave + 0.158 * brace - 0.135 * contact
			d[OPEN] = 0.078 + 0.368 * brace - 0.067 * contact + 0.025 * wave
			d[PITCH] += 0.087 * brace - 0.20 * contact + 0.043 * recoil
			d[RAISE] = 1.78 * brace - 0.28 * contact + wave * 0.039
			var missing := smoothstep(0.39, 0.55, wind)
			if a._state == WorldReader.STATE_ACTIVE:
				missing = 1
			elif a._state == WorldReader.STATE_RECOVER:
				missing = _return
			if a.kind == REGENT:
				# The regent commands its slabs with both hands. The gold
				# gauntlets stay attached as the crown bows after release.
				missing = 0.0
				var kneel := 0.0
				if a._state == WorldReader.STATE_RECOVER and a._beat == WorldReader.ELITE_ABILITY:
					kneel = 1.0
				_bow = move_toward(_bow, kneel, dt * 4.5)
				lift += 0.12 + 0.14 * brace - 0.275 * _bow
				d[PITCH] -= 0.189 * _bow
				d[RAISE] = 0.11 + 1.61 * brace - 0.24 * _bow
				if a._beat != WorldReader.ELITE_ABILITY:
					d[RAISE] = 0.16 + 0.53 * brace + 0.49 * contact
			_return = maxf(0.0, missing - dt * 3.9)
			d[FIST] = maxf(0.001, 1.0 - missing)
			d[RETRACT] = missing
			for n in 2:
				var swing := sin(gait + PI * n) * speed * 0.24 * amt
				d[LEG + 2 * n] = -0.18 * lean + swing + 0.12 * brace + wave * 0.029
				d[LEG + 2 * n + 1] = -0.24 * brace + minf(0, swing) - 0.06
		RAY:
			var diving: bool = a._state == WorldReader.STATE_ACTIVE
			var sweep := 1.0 if diving else smoothstep(0.42, 0.99, wind)
			var flap := sin(float(a._wave_phase) + gait * 0.1) * (1.0 - sweep) * amt
			d[LEG] = sweep * 0.91 + 0.09 * speed
			d[RAISE] = 0.085 + 0.22 * flap + (0.32 if diving else brace * 0.91)
			d[PITCH] += 0.149 * brace - 0.205 * contact - 0.026 * flap
			d[BANK] = 0.214 * bank * amt
			d[MASK] *= 0.35
			for k in 4:
				d[LEG + 1 + k] = (
					sin(float(a._wave_phase) * 1.36 - k * 0.74) * 0.148 * amt * (1.0 - sweep)
				)
			lift = 0.69 + 0.071 * wave + 0.18 * brace - 0.17 * contact
		BLOOM:
			var flower := smoothstep(0.25, 0.96, wind)
			d[SPIN] = float(a._t) * 0.51 * amt + 0.41 * flower
			d[RAISE] = -0.024 + 0.025 * wave + 0.86 * flower + 0.19 * contact
			d[LEG] = -0.071 + 0.059 * wave + brace * 0.493 - 0.068 * contact
			d[OPEN] = 0.055 + 0.039 * wave + 0.37 * flower - 0.08 * contact
			lift = 0.557 + 0.051 * wave + 0.056 * flower - 0.112 * contact
		WEAVER:
			var draw := smoothstep(0.0, 0.64, wind)
			d[RAISE] = 0.123 + 0.088 * wave + 0.427 * draw - 0.35 * contact
			d[OPEN] = 0.036 + 0.024 * wave + 0.418 * draw - 0.023 * contact
			d[PITCH] += 0.096 * draw - 0.15 * contact
			for k in 2:
				var stroke := gait + PI * k
				var stride := speed * (1.0 - draw) * amt
				var height := maxf(0.0, sin(stroke)) * stride
				var drive := LEG + 3 * k
				d[drive] = cos(stroke) * stride * 0.216
				d[drive + 1] = height * 0.226 + 0.118 * draw - 0.081 * contact
				d[drive + 2] = height * 0.24 + 0.207 * draw - 0.119 * contact
			lift = 0.017 + speed * 0.013 + 0.009 * wave - 0.053 * draw + 0.034 * contact
		SENTRY:
			d[OPEN] = 0.033 + 0.359 * brace + 0.022 * wave - 0.034 * contact
			d[SPIN] = (float(a._t) * (0.25 if ViewPrefs.reduced_motion else 1.06)) + brace * 1.7
			d[BANK] = 0.19 * bank * amt
			d[PITCH] += -0.14 * lean * amt + 0.081 * contact
			lift = 0.50 + 0.063 * wave + 0.14 * brace - 0.096 * contact
	a._lift = (float(a._rise) - 1.0) * (float(a._height) + 0.25) + lift
	a._glow = (1.62 + 0.23 * wave) * AvatarBase.tell_glow(wind, a._t, ViewPrefs.reduced_motion)
	a._drives = d


static func _foot(d: PackedFloat32Array, n: int, side: float, dx: float, dy: float) -> void:
	const THIGH := Vector2(0.099, -0.123)
	const SHIN := Vector2(0.180, -0.352)
	var goal := THIGH + SHIN + Vector2(dx * side, dy)
	var length := clampf(goal.length(), 0.244, THIGH.length() + SHIN.length() - 0.0001)
	var hip := (
		goal.angle()
		+ acos(
			clampf(
				(
					(THIGH.length_squared() + length * length - SHIN.length_squared())
					/ (2 * length * THIGH.length())
				),
				-1,
				1
			)
		)
	)
	var bend := (
		(Vector2.from_angle(goal.angle()) * length - Vector2.from_angle(hip) * THIGH.length())
		. angle()
	)
	d[LEG + 2 * n] = (hip - THIGH.angle()) * side
	d[LEG + 2 * n + 1] = (bend - SHIN.angle()) * side - d[LEG + 2 * n]
