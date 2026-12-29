extends RefCounted
## A solid brass bolt. Tail fins release after clearing the launcher.
const PropRig := preload("../prop_vat.gd")
const Cut := preload("../biome_foes/carving.gd")
const KEY := "treasure_rocket"
const BOUNDS := AABB(Vector3(-0.49, -0.31, -0.31), Vector3(0.98, 0.62, 0.62))
const GOLD := Color("#F7AE2D")
const LAST := Color("#FFDB70")
const VERMILION := Color("#F9462D")
const CARMINE := Color("#981B38")
const IRON := Color("#3E303A")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(model: PropRig) -> void:
	var turn := model.control(56, true)
	var spread := model.control(25)
	var burn := model.control(5)
	var spin := model.pivot("Spin", turn, SoloVat.turn(X, TAU))
	var casing := Cut.new()
	casing.pin(-X * 0.148, X * 0.142, 0.076, GOLD, 8)
	casing.pin(-X * 0.199, -X * 0.102, 0.065, IRON, 8)
	casing.pin(-X * 0.163, -X * 0.128, 0.082, LAST, 8)
	casing.pin(X * 0.074, X * 0.129, 0.114, CARMINE, 8)
	casing.taper(X * 0.116, X * 0.327, 0.119, 0.004, VERMILION)
	casing.loop(X * 0.13, Z * 0.102, Y * 0.102, 0.012, LAST, 8)
	model.piece(casing, spin)
	var nozzle := model.pivot("Nozzle", burn, SoloVat.slide(-X * 0.04), spin)
	var flare := Cut.new()
	flare.taper(-X * 0.194, -X * 0.3, 0.063, 0.004, LAST)
	model.piece(flare, nozzle, Color("#FF900A"))
	for k in 4:
		var frame := Transform3D(Basis(X, k * PI * 0.5), -X * 0.05)
		var pin := model.pivot("Fin%d" % k, spread, SoloVat.turn(Z, -0.55, frame), spin)
		var fin := Cut.new()
		fin.shell(
			[
				[
					Vector3(-0.015, 0.022, -0.019),
					Vector3(-0.017, 0.091, -0.017),
					Vector3(-0.159, 0.131, -0.007),
					Vector3(-0.134, 0.026, -0.014)
				],
				[
					Vector3(-0.015, 0.022, 0.019),
					Vector3(-0.017, 0.091, 0.017),
					Vector3(-0.159, 0.131, 0.007),
					Vector3(-0.134, 0.026, 0.014)
				]
			],
			[VERMILION]
		)
		model.piece(fin, pin)
