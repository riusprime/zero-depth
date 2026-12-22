extends RefCounted
## Each drive is baked independently. Two samples suffice for translations and
## scale. Turns use denser grids. The same row functions pose the non-VAT rig.
const Forest := preload("wispwood.gd")
const PITCH := 0
const BANK := 1
const STEP := 2
const LIFT_L := 3
const LIFT_R := 4
const TOOL_L := 5
const TOOL_R := 6
const OPEN := 7
const THRUST := 8
const INFLATE := 9
const DRIVES := [
	[-0.2, 0.21, false],
	[-0.26, 0.34, false],
	[-1.0, 1.0, false],
	[0.0, 0.09, false],
	[0.0, 0.09, false],
	[-1.28, 1.49, false],
	[-1.28, 1.49, false],
	[-0.78, 0.78, false],
	[0.0, 0.31, false],
	[0.03, 1.05, false],
]
const SAMPLES := [13, 17, 25, 2, 2, 49, 49, 33, 2, 2]


static func rig(key: String, rows: Array) -> Dictionary:
	var grids := []
	for d in SAMPLES.size():
		grids.append([[d, SAMPLES[d]]])
	return SoloVat.rig(key, DRIVES, grids, rows, true)


## A null frame is the first of two transforms on a single pivot, e.g.
## a swing on Y then a lift on Z. Only the second inherits the first.
static func rows_for(kind: int, body: Node3D, joints: Dictionary) -> Array:
	var rows := [
		[BANK, -1, null, SoloVat.turn(Vector3.RIGHT)],
		[PITCH, 0, body, SoloVat.turn(Vector3.BACK)],
	]
	var crawler := (
		kind
		in [WorldReader.KIND_THORNBACK, WorldReader.KIND_CARPET_RIDER, WorldReader.KIND_ROOTBINDER]
	)
	for key: StringName in joints:
		var frame: Node3D = joints[key]
		var at := SoloVat.at(frame.position)
		var parent := 1
		var left := key == &"left" or key == &"left_leg" or key == &"back_right_leg"
		var side := -1.0 if left else 1.0
		match key:
			&"left_leg", &"right_leg", &"back_left_leg", &"back_right_leg":
				var lift := SoloVat.slide(Vector3.UP, frame.position)
				rows.append([LIFT_L if left else LIFT_R, parent, null, lift])
				var step := SoloVat.turn(Vector3.BACK, side * 0.452)
				if crawler:
					step = SoloVat.slide(Vector3.RIGHT * side * 0.144)
				rows.append([STEP, rows.size() - 1, frame, step])
			&"left", &"right":
				var axis := Vector3.RIGHT if kind == WorldReader.KIND_ROOTBINDER else Vector3.UP
				var yaw := SoloVat.turn(axis, -side, at)
				if kind == WorldReader.KIND_CHAIN_WRAITH:
					yaw = SoloVat.slide(Vector3.RIGHT if not left else Vector3.ZERO, frame.position)
					rows.append([THRUST, parent, null, yaw])
					if not left:
						rows.append([OPEN, rows.size() - 1, null, SoloVat.turn(Vector3.UP)])
				else:
					rows.append([OPEN, parent, null, yaw])
				rows.append(
					[TOOL_L if left else TOOL_R, rows.size() - 1, frame, SoloVat.turn(Vector3.BACK)]
				)
			&"head":
				rows.append([OPEN, parent, frame, SoloVat.turn(Vector3.BACK, 1.0, at)])
			&"tail":
				# Keep the long, curled tip clear of the floor when its legs crouch.
				var twist := Transform3D(Basis(Vector3.RIGHT, 0.21), Vector3.ZERO)
				rows.append([TOOL_R, parent, frame, SoloVat.turn(Vector3.UP, 1.0, at, twist)])
			&"arm_left", &"arm_right":
				# Counterbalance the rider when the carpet banks under its feet.
				rows.append([BANK, parent, frame, SoloVat.turn(Vector3.RIGHT, -1.08, at)])
			&"bellow_left", &"bellow_right":
				var fold := SoloVat.stretch_by(Vector3(1, 1, 0.81), Vector3.BACK, at)
				rows.append([THRUST, parent, frame, fold])
			&"carpet":
				rows.append([TOOL_L, parent, frame, SoloVat.turn(Vector3.BACK, 1.0, at)])
			&"fringe":
				rows.append([TOOL_R, parent, frame, SoloVat.turn(Vector3.BACK, 1.0, at)])
			&"scarf":
				rows.append([OPEN, parent, frame, SoloVat.turn(Vector3.UP, 1.0, at)])
			&"glass":
				var scale := SoloVat.stretch_by(Vector3.ZERO, Vector3.ONE, at)
				rows.append([INFLATE, parent, frame, scale])
			_ when String(key).begins_with("spine"):
				var ray := Forest.thorn_direction(String(key).trim_prefix("spine").to_int())
				var axis := Vector3.UP.cross(ray)
				rows.append([TOOL_L, parent, frame, SoloVat.turn(axis, 1.0, at)])
	return rows


static func apply(rows: Array, drives: PackedFloat32Array) -> void:
	var local := Transform3D.IDENTITY
	for row: Array in rows:
		local *= (row[3] as Callable).call([drives[row[0]]])
		if row[2] != null:
			(row[2] as Node3D).transform = local
			local = Transform3D.IDENTITY
