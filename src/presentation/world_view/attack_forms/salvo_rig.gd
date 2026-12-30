extends RefCounted
## Treasure Fleet. Brass-bound chest with a working hinge. The two outer
## mortars cant out as their spring bed lifts through the lid.

const PropRig := preload("../prop_vat.gd")
const Cut := preload("../biome_foes/carving.gd")
const KEY := "salvo_casket"
const BOUNDS := AABB(Vector3(-0.8, -0.45, -0.72), Vector3(1.48, 1.24, 1.44))
const OAK := Color("#9C4222")
const CEDAR := Color("#D57636")
const DARK := Color("#53202A")
const BLACK := Color("#392336")
const GOLD := Color("#F7AF35")
const BRONZE := Color("#AE541F")
const EDGE := Color("#FFE29E")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(model: PropRig) -> void:
	var hinge := model.control(40)
	var deploy := model.control(3)
	var split := model.control(25)
	var kick := model.control(3)
	var chest := Cut.new()
	chest.block(Vector3(0, -0.104, 0), Vector3(0.41, 0.202, 0.702), 0.038, 0.012, OAK, CEDAR)
	chest.block(-Y * 0.187, Vector3(0.442, 0.052, 0.75), 0.04, 0.011, BRONZE, GOLD)
	chest.block(-Y * 0.014, Vector3(0.442, 0.057, 0.75), 0.04, 0.011, GOLD, EDGE)
	chest.block(Y * 0.016, Vector3(0.371, 0.02, 0.669), 0.024, 0.004, BLACK, DARK)
	chest.block(
		Vector3(0.228, -0.047, 0),
		Vector3(0.07, 0.104, 0.113),
		0.017,
		0.009,
		GOLD,
		EDGE,
		Basis(X, PI * 0.25)
	)
	chest.pin(Vector3(0.258, -0.046, 0), Vector3(0.269, -0.046, 0), 0.024, BLACK, 6)
	var foot := Vector3(-0.2, 0.022, 0)
	var lid := model.pivot("Lid", hinge, SoloVat.turn(Z, 1.99, SoloVat.at(foot), SoloVat.at(-foot)))
	var arch := Cut.new()
	arch.block(Y * 0.046, Vector3(0.42, 0.041, 0.721), 0.036, 0.009, GOLD, EDGE)
	arch.block(Y * 0.114, Vector3(0.393, 0.113, 0.68), 0.049, 0.025, OAK, CEDAR)
	for s: float in [-1, 1]:
		var edge := Z * s * 0.28
		chest.block(edge - Y * 0.097, Vector3(0.431, 0.162, 0.054), 0.011, 0.009, GOLD, EDGE)
		arch.block(edge + Y * 0.109, Vector3(0.427, 0.148, 0.059), 0.009, 0.009, GOLD, EDGE)
		chest.pin(foot + Z * s * 0.17, foot + Z * s * 0.322, 0.036, GOLD, 8)
	model.piece(arch, lid)
	model.piece(chest)
	var bed := model.pivot("Elevator", deploy, SoloVat.slide(Y * 0.175, -Y * 0.143))
	var launch := model.pivot("Kick", kick, SoloVat.slide(-Y * 0.053), bed)
	for k in 3:
		var at := Vector3(0.036 if k == 1 else -0.014, 0, (k - 1) * 0.194)
		var cant := model.pivot(
			"Cant%d" % k, split, SoloVat.turn(X, (k - 1) * 0.33, SoloVat.at(at)), launch
		)
		var tube := Cut.new()
		tube.pin(Vector3.ZERO, Y * 0.179, 0.08, BRONZE, 8)
		tube.pin(Y * 0.126, Y * 0.192, 0.093, GOLD, 8)
		tube.pin(Y * 0.17, Y * 0.196, 0.062, BLACK, 8)
		model.piece(tube, cant)
		var lamp := Cut.new()
		lamp.loop(Y * 0.191, X * 0.077, Z * 0.077, 0.011, EDGE, 8)
		model.piece(lamp, cant, Color("#FF8C13"))
