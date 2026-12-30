extends RefCounted
## A lapidary scarab. The abdomen spins on its own axle, while the six feet
## close against the neck. Two engraved rails independently carry elements.

const PropRig := preload("../prop_vat.gd")
const Cut := preload("../biome_foes/carving.gd")
const KEY := "rune_beetle"
const BOUNDS := AABB(Vector3(-0.49, -0.5, -0.44), Vector3(1, 1, 0.88))
const JADE := Color("#159A70")
const CELADON := Color("#73D589")
const PINE := Color("#075C53")
const PETROL := Color("#11303D")
const MARBLE := Color("#62AF76")
const BRASS := Color("#E6A434")
const CROWN := Color("#FFDB7C")
const O := Vector3.ZERO
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(model: PropRig) -> void:
	var roll := model.control(80, true)
	var tuck := model.control(33)
	var flare := model.control(25)
	var step := model.control(48, true)
	var axle := model.pivot("Roll", roll, SoloVat.turn(Z, -TAU))
	var core := Cut.new()
	core.bulb(O, Vector3(0.242, 0.192, 0.175), PETROL, 10)
	# Ribbed lap joints show through between the two polished wing cases.
	for i in 4:
		var x := 0.124 - 0.086 * i
		var r := sqrt(1.0 - pow(x / 0.25, 2))
		core.loop(X * x, Y * 0.19 * r, Z * 0.178 * r, 0.016, PINE, 10)
	for side: int in [-1, 1]:
		var pin := Vector3(0.095, 0.154, side * 0.022)
		var hinge := model.pivot(
			"Wing%d" % (side + 1),
			flare,
			SoloVat.turn(X, -0.49 * side, SoloVat.at(pin), SoloVat.at(-pin)),
			axle
		)
		_shell(model, hinge, side)
		for index in 3:
			_foot(model, side, index, tuck, step)
	model.piece(core, axle)
	var halo := Cut.new()
	halo.loop(O, X * 0.244, Y * 0.204, 0.012, BRASS, 14)
	var points := [
		Vector3(0.104, 0.204, 0),
		Vector3(-0.018, 0.214, 0.062),
		Vector3(-0.151, 0.185, 0),
		Vector3(-0.018, 0.214, -0.062)
	]
	var stone := Vector3(-0.02, 0.274, 0)
	for i in 4:
		halo.tri(points[i], points[(i + 1) % 4], stone, O, BRASS if i % 2 else CROWN)
	model.piece(halo, axle, Color.BLUE)
	_head(model, tuck)


static func _shell(model: PropRig, hinge: int, side: float) -> void:
	var plates := Cut.new()
	var engrave := Cut.new()
	var bands := [
		Vector3(-0.252, 0.027, 0.023),
		Vector3(-0.18, 0.152, 0.138),
		Vector3(-0.057, 0.201, 0.215),
		Vector3(0.088, 0.185, 0.207),
		Vector3(0.163, 0.119, 0.148),
		Vector3(0.194, 0.047, 0.071)
	]
	var previous := []
	var groove := O
	for i in bands.size():
		var v: Vector3 = bands[i]
		var line := []
		for j in 8:
			var a := (0.055 + float(j) * 0.119) * PI
			var point := Vector3(v.x, v.z * cos(a), side * v.y * sin(a))
			line.append(point)
			if j == (2 if i in [1, 4] else 1):
				var top := point + Vector3(0, 0.009, side * 0.003)
				if i > 0:
					engrave.taper(groove, top, 0.015, 0.015, CROWN)
				groove = top
		line.append(Vector3(v.x, -v.z * 0.55, side * 0.014))
		line.append(Vector3(v.x, v.z * 0.55, side * 0.014))
		if i > 0:
			for j in line.size():
				var n := (j + 1) % line.size()
				var hue: Color = [MARBLE, JADE, JADE, PINE, PINE, JADE, PINE, PETROL, PETROL, BRASS][j]
				if i == 4:
					hue = CELADON if j < 3 else MARBLE
				plates.quad(previous[j], line[j], line[n], previous[n], O, hue)
		if i == 0 or i == bands.size() - 1:
			plates.cap(line, O, PINE)
		previous = line
	model.piece(plates, hinge)
	model.piece(engrave, hinge, Color.RED if side > 0.0 else Color.GREEN)


static func _head(model: PropRig, tuck: int) -> void:
	var anchor := model.pivot("Hood", tuck, SoloVat.slide(Vector3(-0.067, -0.024, 0)))
	var neck := Cut.new()
	var eyes := Cut.new()
	neck.bulb(Vector3(0.219, 0.026, 0), Vector3(0.099, 0.124, 0.152), PINE, 8)
	neck.bulb(Vector3(0.218, 0.074, 0), Vector3(0.105, 0.092, 0.14), JADE, 8)
	for s: float in [-1, 1]:
		var a := Vector3(0.248, 0.002, s * 0.105)
		var b := Vector3(0.334, 0.02, s * 0.141)
		var tip := Vector3(0.399, 0.105, s * 0.077)
		neck.taper(a, b, 0.036, 0.043, PINE)
		neck.taper(b, tip, 0.043, 0.003, CELADON)
		eyes.bulb(Vector3(0.294, 0.07, s * 0.091), Vector3(0.018, 0.019, 0.023), CROWN, 6)
	model.piece(neck, anchor)
	model.piece(eyes, anchor, Color.BLUE)


static func _foot(model: PropRig, side: float, index: int, tuck: int, step: int) -> void:
	var x := 1.0 - index
	var base := Vector3(0.122 * x, -0.014, side * 0.094)
	var upper := Vector3(0.068 * x, 0.018, side * (0.172 - 0.023 * absf(x)))
	var toe := Vector3(0.101 * x, -0.195, side * 0.23)
	var phase := PI if (index + int(side > 0.0)) % 2 == 0 else 0.0
	var hip := model.pivot("Hip%d%d" % [index, int(side + 1)], step, _stride.bind(base, phase))
	var fold := model.pivot(
		"Fold", tuck, SoloVat.turn(Y, -side * (1.33 if index < 2 else -1.33)), hip
	)
	var shin := model.pivot(
		"Knee", tuck, SoloVat.turn(X, 0.85 * side, SoloVat.at(upper), SoloVat.at(-upper)), fold
	)
	var casing := Cut.new()
	casing.taper(O, upper, 0.021, 0.036, PETROL)
	casing.taper(upper * 0.5, upper, 0.042, 0.026, MARBLE)
	model.piece(casing, fold)
	var leg := Cut.new()
	var ankle := upper.lerp(toe, 0.46) + Z * 0.03 * side
	leg.taper(upper, ankle, 0.029, 0.037, JADE)
	leg.taper(ankle, toe, 0.037, 0.003, PINE)
	model.piece(leg, shin)


static func _stride(v: Array, at: Vector3, phase: float) -> Transform3D:
	var a: float = v[0] * TAU + phase
	return Transform3D(Basis(Y, 0.21 * sin(a)), at + Y * (0.015 - 0.015 * cos(a)))
