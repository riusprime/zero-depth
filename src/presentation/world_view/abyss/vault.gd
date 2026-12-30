extends RefCounted
## Physical ruins in the shell. Ring, fracture, infall and free spin are
## separate animation axes so a hit never changes the phase of a stair.
const PropRig := preload("../prop_vat.gd")
const Stone := preload("heart_stone.gd")
const KEY := "abyss_vault"
const AROUND := 14
const BOUNDS := AABB(Vector3(-7, -4, -7), Vector3(14, 16, 14))
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(model: PropRig) -> void:
	var orbit := model.control(128, true)
	var broken := model.control(33)
	var draw := model.control(33)
	var spin := model.control(128, true)
	var turning := model.pivot("Firmament", orbit, _around)
	for i in AROUND:
		var theta := TAU * (i + 0.21) / AROUND
		var drift := model.pivot("Shell", broken, _break.bind(i, theta), turning)
		var pin := model.pivot("Plate", draw, _infall.bind(i), drift)
		var shield := Stone.new()
		var lip := Stone.new()
		shield.shield(i, Stone.BASALT.lerp(Stone.MICA, 0.3 + sin(i) * 0.25), false)
		lip.shield(i, Stone.LIP, true)
		model.piece(shield, pin)
		model.piece(lip, pin, Color("#B54DF7"))
	for i in 3:
		var travel := model.pivot("Island", orbit, _travel.bind(i))
		var sink := model.pivot("Stairs", draw, _sink.bind(i), travel)
		var piece := Stone.new()
		piece.ruin(i)
		model.piece(piece, sink)
	for i in 12:
		var place := model.pivot("Rubble", spin, _tumble.bind(i))
		var inward := model.pivot("Chip", draw, _infall.bind(21 + i), place)
		var chip := Stone.new()
		var h := 0.15 + 0.11 * sin(i * 5.28) + 0.045
		chip.flint(Vector3.ZERO, Vector3(h * 1.53, h, h * 0.82), i, Stone.MICA)
		model.piece(chip, inward)


static func _around(values: Array) -> Transform3D:
	return Transform3D(Basis(Z, TAU * float(values[0])), Vector3.ZERO)


static func _break(values: Array, i: int, theta: float) -> Transform3D:
	# Two ruptures. A few plates flake off early, the others lag.
	var u := float(values[0])
	var f := clampf((u - 0.09375 * (i % 4)) / 0.71875, 0.0, 1.0)
	var angle := theta + 0.15 * sin(3.43 * i) * f
	var radial := Vector3(cos(angle), sin(angle), 0.0)
	var distance_m := 1.88 + 0.11 * sin(i * 2.45) + (0.32 + sin(i) * 0.14) * f
	var center := radial * distance_m + Z * (0.47 * cos(i * 2.67) * (1.0 + f))
	var axis := Basis(Z, angle - PI * 0.5 + 0.71 * f * sin(1.11 * i))
	axis *= Basis(X, -0.47 + sin(3.7 * i) * f * 1.31)
	axis *= Basis(Y, 0.21 * cos(i) + 1.12 * f)
	axis *= Basis.from_scale(Vector3.ONE * (1.0 - f * (0.47 if i % 3 else 0.21)))
	return Transform3D(axis, center)


static func _infall(values: Array, i: int) -> Transform3D:
	var u := float(values[0])
	var bank := Basis(X, 0.47 * u) * Basis(Z, u * (1.3 + 0.46 * sin(i)))
	var drift := -Y * (u * (0.13 + 0.21 * cos(i))) - Z * (sin(i) * 0.35 * u)
	return Transform3D(bank, drift)


static func _travel(values: Array, i: int) -> Transform3D:
	var theta: float = TAU * float(values[0]) + [0.914, -0.63, 2.49][i]
	var z := 0.44 * sin(theta - 0.33)
	var up := Vector3(cos(theta) * 2.22, sin(theta) * 1.97, z)
	var turn := Basis(Z, sin(theta) * 0.11) * Basis(X, 0.38 + z * 0.23)
	turn *= Basis(Y, -0.32 + 0.46 * cos(theta))
	return Transform3D(turn, up)


static func _sink(values: Array, i: int) -> Transform3D:
	var u := float(values[0])
	return Transform3D(Basis(Z, u * (0.62 if i == 0 else -0.61)), -Y * u * 0.17)


static func _tumble(values: Array, i: int) -> Transform3D:
	var t := TAU * float(values[0])
	var a := i * 2.411 - t
	var radius := 2.27 + 0.57 * cos(i * 4.12)
	var position := Vector3(radius * cos(a), radius * sin(a) * 0.79, 0.81 * sin(i + t))
	return Transform3D(Basis(Z, 2.0 * t) * Basis(X, t + i * 0.76), position)
