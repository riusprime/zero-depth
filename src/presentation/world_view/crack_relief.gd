extends RefCounted
## A five-course masonry wall around one continuous fault. +X looks into
## the room. The builder is the source rig for both live and packed poses.
const PropRig := preload("prop_vat.gd")
const Cut := preload("biome_foes/carving.gd")
const KEY := "fractured_wall"
const BOUNDS := AABB(Vector3(-0.88, -0.63, -2.35), Vector3(3.92, 4.12, 4.7))
const SLATE := Color("#706C72")
const SEAM := Color("#90E1FA")
const LIP := Color("#F7ECCA")
const DARK := Color("#273949")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
# Wall coordinates along the passage face (z, height). Adjacent courses
# share exact end points, including the through split in the coping.
const BREAK := [
	Vector2(-0.16, 0),
	Vector2(-0.22, 0.18),
	Vector2(-0.07, 0.37),
	Vector2(-0.10, 0.54),
	Vector2(0.13, 0.72),
	Vector2(-0.04, 0.86),
	Vector2(0.09, 1.15),
	Vector2(0.28, 1.27),
	Vector2(-0.06, 1.48),
	Vector2(0.077, 1.83),
	Vector2(-0.16, 2.009),
	Vector2(0.045, 2.142),
	Vector2(-0.09, 2.46),
	Vector2(-0.27, 2.727),
	Vector2(-0.085, 2.82),
	Vector2(0.00, 3.0),
]
# The first and last stones straddle the other rows' vertical joints.
const OUTER := [0.49, 0.76, 0.34, 0.61, 0.44]
const LAPS := [0.41, 0.64, 0.39, 0.49, 0.67]
const SHADE := [0.89, 1.08, 0.94, 1.03, 0.86, 0.95, 1.14, 0.91, 1.04]
const SAMPLES := 209


static func build(model: PropRig, base := SLATE) -> void:
	var release := model.control(SAMPLES)
	for row in 5:
		for side: int in [-1, 1]:
			var width: float = OUTER[row] if side < 0 else LAPS[row]
			var edge := (1.5 - width) * side
			_block(model, release, side, row, edge, true, base)
			_block(model, release, side, row, edge, false, base)
	var throat := Cut.new()
	for i in BREAK.size() - 1:
		var a: Vector2 = BREAK[i]
		var b: Vector2 = BREAK[i + 1]
		var mid := Y * a.y + Z * a.x
		var tip := Y * b.y + Z * b.x
		var r := 0.033 if i in [3, 5, 6, 8, 11] else 0.021
		# Bring the mineral up to the chipped bevel so a steep camera still
		# sees the line. A broken vein runs over the coping in both directions.
		for s: float in [-1.0, 1.0]:
			throat.taper(mid + X * s * 0.451, tip + X * s * 0.451, r, 0.028, DARK)
	var lip := Y * 2.994
	var joint := lip - X * 0.11 + Z * 0.085
	throat.taper(lip - X * 0.45, joint, 0.034, 0.023, DARK)
	throat.taper(joint, lip + X * 0.45, 0.023, 0.031, DARK)
	throat.taper(joint, lip + X * 0.1 + Z * 0.33, 0.021, 0.005, DARK)
	var light := model.pivot("Vein", release, _extinguish)
	model.piece(throat, light, SEAM)


static func _block(
	model: PropRig, drive: int, side: int, row: int, edge: float, inner: bool, base: Color
) -> void:
	var id := 4 * row + (2 if side < 0 else 0) + (0 if inner else 1)
	var first := 3 * row
	var bottom: float = BREAK[first].y + 0.008
	var top: float = BREAK[first + 3].y - 0.008
	var zone := PackedVector2Array()
	if inner:
		for i in 4:
			var fault: Vector2 = BREAK[first + i]
			# Some blocks have lost a corner. The two cuts leave a hairline
			# aperture on straight faces and a chipped hollow at each turn.
			var chip := 0.055 if (i == 1 and (row + side) % 3 == 0) else 0.0
			var z := fault.x + (0.034 + chip) * side
			zone.append(Vector2(z, clampf(fault.y, bottom, top)))
		zone.append(Vector2(edge - side * 0.008, top))
		zone.append(Vector2(edge - side * 0.008, bottom))
	else:
		var start := edge + side * 0.009
		var end := side * 1.505
		zone = PackedVector2Array(
			[
				Vector2(start + side * 0.035, bottom),
				Vector2(start, bottom + 0.038),
				Vector2(start, top),
				Vector2(end, top),
				Vector2(end, bottom),
			]
		)
	var coast := Vector3(
		0, 0.5 * (bottom + top), edge * 0.51 if inner else (1.5 * side + edge) * 0.5
	)
	var stone := Cut.new()
	var tint := base * float(SHADE[(id * 5 + row) % SHADE.size()])
	tint.a = 1.0
	var depth := 0.495 - (0.051 if row == 2 and inner else (id * 13 % 5) * 0.009)
	var bevel := 0.031 + (id % 4) * 0.006
	var core := []
	for s: float in [-1.0, 1.0]:
		var face := []
		var rim := []
		for pt: Vector2 in zone:
			var p := Vector3(0.0, pt.y, pt.x) - coast
			rim.append(p + s * (depth - bevel) * X)
			var near := p - p.normalized() * bevel
			face.append(near + s * depth * X)
		core.append(rim)
		stone.stitch(rim, face, tint.lerp(LIP, 0.12 + (0.09 if row == 4 else 0.0)))
		var ix := Geometry2D.triangulate_polygon(zone)
		for j in range(0, ix.size(), 3):
			var dye := tint.lightened((id * 13 + j) % 5 * 0.013)
			stone.tri(face[ix[j]], face[ix[j + 1]], face[ix[j + 2]], Vector3.ZERO, dye)
	stone.stitch(core[0], core[1], tint.darkened(0.071))
	var label := "Keystone" if inner else "Jamb"
	var op := _tumble.bind(coast, side, id, inner)
	var joint := model.pivot(label + str(id), drive, op)
	model.piece(stone, joint)


static func _extinguish(v: Array) -> Transform3D:
	var rest := smoothstep(0.0, 0.16, float(v[0]))
	return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (1.0 - 0.995 * rest)), -Y * 0.12 * rest)


static func _tumble(v: Array, from: Vector3, sign_z: int, id: int, inner: bool) -> Transform3D:
	var delay := (0.012 if inner else 0.084) + absf(from.y - 1.25) * 0.026 + (id % 3) * 0.008
	var u := clampf((float(v[0]) - delay) / (0.924 - delay), 0.0, 1.0)
	var knock := (1.0 - (1.0 - u) * (1.0 - u)) * smoothstep(0.0, 0.082, u)
	var weight := smoothstep(0.045, 0.94, u)
	var push := (0.82 if inner else 0.11) + 0.209 * (id * 3 % 5)
	var depth := from.x + push * knock
	var edge := sign_z * (1.16 + 0.082 * (id % 4))
	var retreat := from.z + (edge - from.z) * knock
	var rise := 0.14 + (id * 7 % 4) * 0.028
	var ground := lerpf(u, 1.0, smoothstep(0.86, 0.94, u))
	var fall := lerpf(from.y, rise, ground * ground)
	fall += (0.20 + 0.042 * (id % 3)) * 4.0 * ground * (1.0 - ground)
	var thud := smoothstep(0.93, 0.96, u) * (1.0 - smoothstep(0.96, 1.0, u))
	fall += 0.036 * thud
	var tumble := Basis(Z, -knock * (0.65 + float(id % 5) * 0.33))
	tumble = Basis(X, sign_z * (1.21 - (id % 3) * 0.47) * knock) * tumble
	var size := lerpf(1.0, 0.23 + float(id % 3) * 0.054, weight)
	return Transform3D(tumble.scaled(Vector3.ONE * size), Vector3(depth, fall, retreat))
