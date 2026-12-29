extends RefCounted
## Red glass die held in two blackened silver talons. Opposed faces add to
## seven. At the end of the throw the real rolled face points toward the lens.

const PropRig := preload("../prop_vat.gd")
const Cut := preload("../biome_foes/carving.gd")
const KEY := "cinder_die"
const BOUNDS := AABB(Vector3(-0.89, -0.89, -0.89), Vector3(1.78, 1.78, 1.78))
const INK := Color("#2D223F")
const VIOLET := Color("#664688")
const SILVER := Color("#B5A0DA")
const RED := Color("#D72642")
const ROSE := Color("#FF7762")
const WINE := Color("#801838")
const GOLD := Color("#FFE38D")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const O := Vector3.ZERO
const FACES := [Y, X, Z, -Z, -X, -Y]
const PIPS := [
	[Vector2(0, 0)],
	[Vector2(-1, -1), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)]
]


static func build(model: PropRig) -> void:
	var roll := model.control(72, true)
	var tilt := model.control(72, true)
	var open := model.control(33)
	var orbit := model.control(80, true)
	var a := model.pivot("Tumble", roll, SoloVat.turn(X, TAU))
	var b := model.pivot("Pitch", tilt, SoloVat.turn(Z, TAU), a)
	var glass := Cut.new()
	glass.block(O, Vector3.ONE * 0.464, 0.032, 0.025, RED, ROSE)
	var pips := Cut.new()
	for i in 6:
		var normal: Vector3 = FACES[i]
		var side := Y if absf(normal.y) < 0.01 else X
		var forward := normal.cross(side)
		for uv: Vector2 in PIPS[i]:
			var at := normal * 0.232 + 0.111 * (side * uv.x + forward * uv.y)
			var r := 0.056 if i == 0 else 0.041
			glass.taper(at, at + normal * 0.004, r * 1.29, r * 1.16, WINE)
			pips.taper(at + normal * 0.003, at + normal * 0.012, r, r * 0.92, GOLD)
	model.piece(glass, b, Color("#B50921"))
	model.piece(pips, b, Color("#FFB829"))
	var setting := model.pivot("Orbit", orbit, SoloVat.turn(Y, TAU))
	for side: float in [-1, 1]:
		var axis := model.pivot(
			"Claw%d" % int(side + 1),
			open,
			SoloVat.slide(X * side * 0.114, O, SoloVat.at(O)),
			setting
		)
		var claw := Cut.new()
		var heel := Vector3(0.138 * side, -0.195, -0.263 * side)
		var guard := Vector3(0.359 * side, 0.005, -0.146 * side)
		var scythe := Vector3(0.348 * side, 0.059, 0.159 * side)
		var point := Vector3(0.147 * side, 0.141, 0.327 * side)
		claw.taper(heel, guard, 0.007, 0.101, INK, 0.51)
		claw.taper(guard, scythe, 0.101, 0.068, VIOLET, 0.51)
		claw.taper(scythe, point, 0.068, 0.004, SILVER, 0.51)
		claw.taper(guard, Vector3(0.441 * side, -0.016, 0.14 * side), 0.073, 0.001, INK, 0.45)
		model.piece(claw, axis)


static func face_up(value: int) -> Basis:
	var axis: Vector3 = FACES[clampi(value, 1, 6) - 1]
	if axis == -Y:
		return Basis(X, PI)
	return Basis(Quaternion(axis, Y))
