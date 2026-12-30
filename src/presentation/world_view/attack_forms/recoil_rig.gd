extends RefCounted
## Crossfire. The simulated muzzle is the origin. A sliding breech, a pair of
## hinged recoil arms and a brass sight fold back as the shot leaves the bore.

const PropRig := preload("../prop_vat.gd")
const Cut := preload("../biome_foes/carving.gd")
const KEY := "crossfire_barrel"
const BOUNDS := AABB(Vector3(-0.74, -0.38, -0.38), Vector3(0.9, 0.76, 0.76))
const INK := Color("#272237")
const DARK := Color("#443C54")
const IRON := Color("#70677F")
const STEEL := Color("#B5B1C9")
const COPPER := Color("#BF6A36")
const BRASS := Color("#F2AF65")
const LIP := Color("#FFE797")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(model: PropRig) -> void:
	var kick := model.control(3)
	var jaws := model.control(25)
	var rack := model.control(2)
	var mount := Cut.new()
	var at := Vector3(-0.292, -0.092, 0)
	mount.block(at, Vector3(0.29, 0.11, 0.191), 0.03, 0.014, DARK, STEEL)
	mount.block(at - Y * 0.048, Vector3(0.187, 0.048, 0.168), 0.027, 0.009, BRASS, LIP)
	mount.pin(at - Z * 0.136, at + Z * 0.136, 0.054, COPPER, 8)
	var group := model.pivot("Recoil", kick, SoloVat.slide(-X * 0.083))
	var bore := Cut.new()
	bore.pin(-X * 0.395, -X * 0.015, 0.086, IRON, 10)
	bore.pin(-X * 0.207, -X * 0.121, 0.097, STEEL, 10)
	bore.pin(-X * 0.082, Vector3.ZERO, 0.108, BRASS, 10)
	bore.pin(-X * 0.01, X * 0.003, 0.079, INK, 10)
	bore.pin(-X * 0.371, -X * 0.29, 0.105, DARK, 8)
	for i in 4:
		var axis := Y.rotated(X, i * PI * 0.5)
		bore.taper(axis * 0.079 - X * 0.222, axis * 0.086 - X * 0.069, 0.021, 0.009, IRON)
	model.piece(bore, group)
	var spark := Cut.new()
	spark.loop(X * 0.004, Y * 0.058, Z * 0.058, 0.011, LIP, 10)
	spark.loop(-X * 0.101, Y * 0.088, Z * 0.088, 0.009, LIP, 10)
	model.piece(spark, group, Color("#FF870D"))
	var bolt := model.pivot("Breech", rack, SoloVat.slide(-X * 0.053), group)
	var breech := Cut.new()
	breech.block(-X * 0.407, Vector3(0.162, 0.15, 0.17), 0.027, 0.015, IRON, STEEL)
	breech.pin(-X * 0.51, -X * 0.47, 0.061, BRASS, 8)
	breech.block(
		Vector3(-0.36, 0.088, 0), Vector3(0.086, 0.062, 0.049), 0.009, 0.007, COPPER, BRASS
	)
	model.piece(breech, bolt)
	for side: float in [-1, 1]:
		var origin := at + Z * 0.109 * side
		var hinge := model.pivot(
			"Latch%d" % int(side + 1), jaws, SoloVat.turn(Y, side * 0.77, SoloVat.at(origin))
		)
		var shield := Cut.new()
		shield.block(
			Vector3(-0.038, 0.084, 0),
			Vector3(0.181, 0.146, 0.043),
			0.011,
			0.006,
			COPPER,
			BRASS,
			Basis(Z, -0.22)
		)
		shield.pin(Vector3.ZERO, Z * 0.052 * side, 0.052, BRASS, 8)
		shield.pin(Z * 0.05 * side, Z * 0.058 * side, 0.033, DARK, 8)
		model.piece(shield, hinge)
	model.piece(mount)
