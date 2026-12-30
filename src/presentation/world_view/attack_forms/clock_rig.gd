extends RefCounted
## A gauntlet for Second Hand, back of hand up and thumb along +Z.
## The four fingers articulate in sequence from the knuckle through the tip.

const PropRig := preload("../prop_vat.gd")
const Cut := preload("../biome_foes/carving.gd")
const KEY := "spectral_gauntlet"
const BOUNDS := AABB(Vector3(-0.88, -0.91, -0.9), Vector3(1.93, 1.91, 1.8))
const INK := Color("#392062")
const PALM := Color("#64389D")
const PLATE := Color("#A16CF0")
const LIGHT := Color("#DCC1FF")
const SKY := Color("#78E5FF")
const FROST := Color("#DBF9FF")
const O := Vector3.ZERO
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(model: PropRig) -> void:
	var curl := model.control(33)
	var fan := model.control(17)
	var wheel := model.control(64, true)
	var bend := model.control(33)
	var wrist := model.pivot("Wrist", bend, SoloVat.turn(Z, 0.83))
	var glove := Cut.new()
	var rings := []
	for v: Vector4 in [
		Vector4(-0.57, 0.136, 0.085, 0.083),
		Vector4(-0.39, 0.165, 0.105, 0.059),
		Vector4(-0.24, 0.226, 0.133, 0.018),
		Vector4(-0.038, 0.268, 0.144, 0.003),
		Vector4(0.13, 0.251, 0.102, -0.007),
		Vector4(0.172, 0.186, 0.066, -0.018)
	]:
		var ring := []
		for i in 10:
			var a := TAU * i / 10.0
			ring.append(Vector3(v.x, v.w + cos(a) * v.z, sin(a) * v.y - 0.01))
		rings.append(ring)
	glove.shell(rings, [INK, PALM, PALM, PLATE, PALM], LIGHT)
	for j in 4:
		var hand_z := (1.5 - j) * 0.123 - 0.009
		var mcp := Vector3(0.099 + [0.026, 0.045, 0.026, -0.024][j], -0.002, hand_z)
		var pin := Vector3(-0.276, 0.119, hand_z * 0.68)
		glove.taper(pin, mcp + Y * 0.089, 0.02, 0.041, LIGHT if j == 0 else PLATE, 0.4)
		_digit(model, wrist, curl, fan, mcp, j)
	_digit(model, wrist, curl, fan, Vector3(-0.24, -0.01, 0.164), 4)
	model.piece(glove, wrist, Color("#50118B"))
	_cuff(model, wrist, wheel)


static func _digit(
	model: PropRig, wrist: int, curl: int, fan: int, mcp: Vector3, index: int
) -> void:
	var thumb := index == 4
	var opening: float = [-0.24, -0.072, 0.11, 0.32, -0.49][index]
	var length: float = [0.428, 0.477, 0.432, 0.342, 0.359][index]
	var girth: float = [0.071, 0.075, 0.07, 0.059, 0.084][index]
	var rest := Basis(Y, -0.83 if thumb else 0.0)
	var base := Transform3D(rest * Basis(Z, -0.08), mcp)
	var joint := model.pivot("Spread%d" % index, fan, SoloVat.turn(Y, opening, base), wrist)
	var step := O
	for j in 3:
		var l := length * float([0.457, 0.32, 0.223][j])
		var thick := girth * (1.0 - j * 0.178)
		var snap := -float([0.46, 1.04, 0.69][j]) * (0.76 if thumb else 1.0)
		var xf := Transform3D(Basis(Y, 0.48 if thumb and j == 1 else 0.0), step)
		joint = model.pivot("Joint%d" % j, curl, SoloVat.turn(Z, snap, xf), joint)
		var plate := Cut.new()
		var end := X * (l + thick * 0.1)
		plate.taper(-X * (thick * 0.31), end, thick, thick * (0.23 if j == 2 else 0.72), PLATE, 0.9)
		plate.taper(
			X * 0.006 + Y * thick * 0.73,
			end + Y * (0.26 * thick),
			thick * 0.62,
			thick * 0.08,
			LIGHT,
			0.42
		)
		plate.taper(-X * thick * 0.39, X * thick * 0.15, thick * 0.93, thick * 0.96, PALM)
		model.piece(plate, joint, Color("#7421BF"))
		step = X * l


static func _cuff(model: PropRig, wrist: int, wheel: int) -> void:
	var edge := Cut.new()
	var metal := Cut.new()
	for i in 2:
		var at := Vector3(-0.398 - 0.116 * i, 0.06 + 0.017 * i, 0)
		var up := Y * (0.155 + 0.026 * i)
		var side := Z * (0.219 + 0.029 * i)
		metal.loop(at, up, side, 0.044, INK, 12)
		edge.loop(at, up * 1.1, side * 1.1, 0.031, SKY, 12)
	var pin := Vector3(-0.105, 0.17, 0)
	metal.pin(pin - Y * 0.048, pin + Y * 0.012, 0.138, INK, 12)
	edge.loop(pin + Y * 0.017, X * 0.122, Z * 0.122, 0.014, SKY, 12)
	model.piece(metal, wrist)
	model.piece(edge, wrist, Color("#126BC8"))
	var time := model.pivot("Hand", wheel, SoloVat.turn(Y, TAU, SoloVat.at(pin + Y * 0.022)), wrist)
	var ticks := Cut.new()
	ticks.taper(O, X * 0.097, 0.021, 0.009, FROST)
	ticks.taper(O, -Z * 0.063, 0.021, 0.01, FROST)
	for i in 4:
		var dir := X.rotated(Y, i * PI * 0.5)
		ticks.taper(dir * 0.15, dir * 0.11, 0.01, 0.018, FROST)
	model.piece(ticks, time, Color("#77CFEA"))
