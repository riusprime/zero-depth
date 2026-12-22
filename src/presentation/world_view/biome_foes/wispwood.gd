extends "workbench.gd"
## Wispwood. Branching silhouettes, split timber, a mantle of individual leaves.
const BARK := Color("#663936")
const CUT := Color("#ad6744")
const MOSS := Color("#467552")
const FERN := Color("#9cbf4f")
const PINE := Color("#1b4034")
const BERRY := Color("#cf3d40")
const LEAF := Color("#ecc657")


func rootbinder() -> void:
	joint(&"body", Z, true)
	(
		solid
		. turn(
			[
				Vector4(0.25, 0.3, 0.33, -0.07),
				Vector4(0.33, 0.31, 0.34, -0.05),
				Vector4(0.62, 0.18, 0.2, 0),
				Vector4(0.83, 0.26, 0.31, 0),
				Vector4(1.11, 0.19, 0.22, -0.04),
				Vector4(1.22, 0.23, 0.24, -0.06),
			],
			[CUT, BARK, CUT, BARK, CUT],
			10
		)
	)
	for i in 12:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12)
		var knot := Vector3(-0.02, 0.93, 0) + ray * 0.15
		solid.leaf(knot, knot + ray * 0.26 - Vector3.UP * 0.23, 0.126, [PINE, MOSS, FERN][i % 3])
		var twig := ray * 0.2 + Vector3(-0.06, 1.18, 0)
		var tip := twig + ray * 0.12 + Vector3.UP * (0.09 + 0.063 * (i % 3))
		solid.taper(twig - Vector3.UP * 0.12, tip, 0.065, 0.012, CUT)
		solid.leaf(twig, tip + ray * 0.14, 0.099, [MOSS, FERN, LEAF][i % 3])
	glow.bulb(Vector3(-0.06, 1.22, 0), Vector3(0.16, 0.118, 0.16), Color.WHITE)
	eyes(Vector3(0.172, 1.012, 0), 0.181)
	solid.badge(Vector3(0.233, 0.82, 0), 0.092, 0.16, LEAF, 0.04)
	for s in [-1, 1]:
		joint(&"left" if s < 0 else &"right", Vector3(0, 0.82, s * 0.24), true)
		var elbow := Vector3(-0.035, -0.214, s * 0.15)
		var wrist := Vector3(0.19, -0.28, s * 0.24)
		solid.taper(Z, elbow, 0.12, 0.075, BARK)
		solid.taper(elbow, wrist, 0.074, 0.125, CUT)
		solid.pin(wrist.lerp(elbow, 0.35), wrist.lerp(elbow, 0.2), 0.128, FERN)
		glow.bulb(wrist, Vector3(0.078, 0.078, 0.078), Color.WHITE, 7)
		for f in [-1, 0, 1]:
			var knuckle := wrist + Vector3(0.122, 0.01, f * 0.114)
			var tip := knuckle + Vector3(0.092, 0.145, f * 0.051)
			solid.taper(wrist, knuckle, 0.055, 0.043, BARK)
			solid.taper(knuckle, tip, 0.044, 0.004, IVORY)
	boots(0.38, 0.16, BARK, BARK, CUT)


## The nine positions match the thirty-three degree spaces of the sim's
## attack. The missing rear sector is the place to stand.
static func thorn_direction(i: int) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(33 * (i - 4)))


func thornback() -> void:
	joint(&"body", Z, true)
	solid.bulb(Vector3(-0.04, 0.32, 0), Vector3(0.43, 0.28, 0.415), BARK)
	solid.bulb(Vector3(0.32, 0.26, 0), Vector3(0.231, 0.17, 0.245), PINE)
	eyes(Vector3(0.52, 0.294, 0), 0.171)
	for s in [-1, 1]:
		var jaw := Vector3(0.36, 0.188, 0.154 * s)
		var joint_at := jaw + Vector3(0.182, -0.04, s * 0.067)
		solid.taper(jaw, joint_at, 0.087, 0.065, CUT)
		solid.taper(joint_at, Vector3(0.673, 0.21, 0.12 * s), 0.068, 0.005, IVORY)
	solid.bulb(Vector3(-0.05, 0.53, 0), Vector3(0.266, 0.18, 0.28), MOSS)
	glow.bulb(Vector3(-0.05, 0.67, 0), Vector3(0.122, 0.081, 0.122), Color.WHITE)
	# The open seam between the plates points down the safe corridor.
	for i in 9:
		var ray := thorn_direction(i)
		joint(StringName("spine%d" % i), Vector3(-0.04, 0.481, 0) + ray * 0.159)
		var seat := ray * 0.139 + Vector3.UP * 0.03
		solid.bulb(seat, Vector3(0.127, 0.137, 0.127), PINE if i % 2 else MOSS, 8)
		var tip := seat + ray * 0.192 + Vector3.UP * (0.302 if i % 2 else 0.243)
		solid.taper(seat, seat.lerp(tip, 0.51), 0.12, 0.082, BERRY)
		solid.taper(seat.lerp(tip, 0.51), tip, 0.082, 0.002, IVORY)
	_stride(3, 0.21, 0.23, 0.24)


func _stride(count: int, length: float, waist: float, hip: float) -> void:
	for pair in 2:
		joint(&"left_leg" if pair == 0 else &"right_leg", Vector3(0, hip, 0))
		for i in count:
			var s := 1.0 if (i + pair) % 2 else -1.0
			var x := lerpf(-length, length, i / float(count - 1))
			var knee := Vector3(x * 1.36, -0.037, s * (waist + 0.18))
			var foot := Vector3(x * 1.45, -hip + 0.012, s * (waist + 0.256))
			solid.taper(Vector3(x, 0, waist * s), knee, 0.079, 0.065, BARK)
			solid.taper(knee, foot, 0.065, 0.017, CUT)
			solid.bulb(knee, Vector3(0.092, 0.079, 0.092), MOSS, 7)
