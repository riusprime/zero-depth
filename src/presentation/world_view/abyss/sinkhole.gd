extends RefCounted
## A permanent breach in the masonry of the occupied arena. These are the
## hand-cut lengths of the surviving blocks at floor level in metres. The
## short radial faces start at the foot of the target. Missing end stones
## reveal a second recessed course instead of a uniformly circular wall.
const Stone := preload("heart_stone.gd")
const LIP := [
	2.64,
	2.67,
	2.52,
	3.35,
	3.21,
	3.08,
	2.46,
	2.7,
	2.76,
	3.28,
	2.49,
	2.69,
	2.46,
	2.58,
	2.75,
	2.88,
	2.61,
	2.48,
	2.71,
	3.32,
	2.78,
	2.83,
	2.61,
	2.46,
	2.57,
	3.29,
	3.35,
	2.57,
	2.46,
	2.73,
	2.52,
	2.49,
]
const LOST := [2, 3, 4, 8, 14, 18, 19, 24, 25, 26]
const OUTER := 4.12
const CUT := 3.36
const ASH := Color("#321C47")
const SIDE := Color("#512A6D")
const LIP_COLOR := Color("#BD79F4")
const HOT := Color("#F7BEFF")
const MID := Color("#723F91")
const VEIN := Color("#B641F3")
const DARK := Color("#180B2A")
const Y := Vector3.UP


static func rim(i: int) -> Vector3:
	var t := TAU * i / LIP.size() + 0.045 * sin((i % LIP.size()) * 4.49)
	return Vector3(cos(t), 0.0, sin(t))


static func lining() -> ArrayMesh:
	var stone := Stone.new()
	for i in LIP.size():
		var a := rim(i)
		var b := rim(i + 1)
		var f := float(LIP[i])
		var g := float(LIP[(i + 1) % LIP.size()])
		var h := -0.022 - 0.11 * (0.5 + 0.5 * sin(i * 2.57))
		var low := -0.54 + 0.29 * sin(i * 0.76)
		if i in LOST:
			h -= 0.19
			low -= 0.216
		var broken := 0.078 if i in LOST else 0.012
		var start := a.lerp(b, broken)
		var end := a.lerp(b, 1.0 - broken)
		var foot := -2.91 - 1.29 * sin(i * 13.11)
		var split := -1.31 + 0.17 * sin(i * 1.97)
		var q0 := _wedge(start, end, f + 0.31, g + 0.16, foot, 0.45, 0.68)
		var reach := 0.28 + 0.16 * sin(i * 3.19)
		var q1 := _wedge(start, end, f - reach, g - 0.13, split, 0.28)
		var q2 := _wedge(start, end, f + 0.13, g + 0.09, low, 0.08)
		var q3 := _wedge(start, end, f, g, low + 0.092, 0.05)
		var q4 := _wedge(start, end, f, g, h - 0.041, 0.076)
		var q5 := _wedge(start, end, f + 0.037, g + 0.055, h, 0.037)
		stone.stitch(q0, q1, DARK, ASH)
		stone.stitch(q1, q2, SIDE, MID)
		stone.stitch(q2, q3, MID, VEIN if i in LOST else LIP_COLOR)
		stone.stitch(q3, q4, ASH, SIDE)
		stone.stitch(q4, q5, SIDE, HOT if i in LOST else LIP_COLOR)
		stone.cap(q5, Stone.middle(q2), ASH)
		stone.cap(q0, Stone.middle(q1), DARK)
		if i in [0, 7, 11, 12, 15, 17, 18, 19, 21, 22, 24, 27, 30]:
			var at := start.lerp(end, 0.43)
			var hang := at * (0.53 * f + 0.47 * g - 0.27)
			var span := 0.83 + 0.52 * cos(i * 2.92)
			var girth := 0.28 + 0.12 * sin(1.7 * i)
			var anchor := hang + Y * (h - 0.49 - 0.32 * span)
			var long := Vector3(girth, span, girth * 1.42)
			stone.flint(anchor, long, i + 37, MID)
			if i in [12, 15, 17, 21, 24, 30]:
				var tilt := Basis(Vector3.BACK, 0.31 * sin(i * 8.19))
				stone.slab(anchor - at * 0.16 + Y * 0.2, long * 0.44, tilt, SIDE)
				var point := anchor - Y * 0.41 * span
				stone.seed_crystal(point, 0.059, span * 0.47, VEIN)
		# Torn roots of the paving, visible below the overhangs. Lengths and
		# angles vary so this deeper course never draws a continuous ring.
		if i in [3, 10, 11, 14, 17, 18, 19, 21, 22, 24, 26, 27, 30]:
			var normal := start.lerp(end, 0.5).normalized()
			var length := 0.39 + 0.23 * cos(1.69 * i)
			var depth := 1.24 + 0.71 * sin(1.12 * i)
			var side := normal.cross(Y)
			var root := normal * (0.46 * f + 0.54 * g - 0.26) - Y * depth
			var turn := Basis(side, -0.22 + 0.48 * cos(i * 3.9))
			var local := turn * Basis(normal, Y, side)
			stone.slab(root, Vector3(0.68, length, 0.33), local, SIDE)
			if i in [11, 18, 21, 26]:
				var fang := root - normal * 0.27 - Y * (length * 0.48) + side * 0.09
				stone.flint(fang, Vector3(0.34, 0.72, 0.52), i + 81, MID)
		if i in LOST:
			var p := start.lerp(end, 0.47) * (f + 0.14)
			var size := Vector3(0.65, 0.48, 0.71)
			stone.flint(p + Y * (h - 0.145), size, i, SIDE)
			stone.seed_crystal(p + Y * (h - 0.52), 0.083, 0.59, VEIN)
	return stone.mesh()


static func _wedge(
	a: Vector3, b: Vector3, inner: float, next: float, h: float, slant: float, chip := 0.0
) -> Array:
	var back := OUTER - chip
	return [
		a * inner + Y * h,
		b * next + Y * (h - slant),
		b * back + Y * (h - slant * 0.23),
		a * back + Y * h,
	]
