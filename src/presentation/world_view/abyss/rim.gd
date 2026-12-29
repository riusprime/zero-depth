extends RefCounted
## One twelfth of the broken basalt ring, instanced around the sim radius.
## Every tooth and the cluster above it move together on the same VAT track.
const Stone := preload("heart_stone.gd")
const PropRig := preload("../prop_vat.gd")
const KEY := "abyss_rim"
const SECTORS := 12
const TEETH := 5
const RADIUS := 13.0
const BOUNDS := AABB(Vector3(-16, -5, -16), Vector3(32, 7, 32))
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(model: PropRig) -> void:
	var lift := model.control(49)
	for i in TEETH:
		var theta := (i + 0.5) * TAU / (TEETH * SECTORS)
		var pin := model.pivot("Rim", lift, _rise.bind(i, theta))
		var stack := Stone.new()
		var high := 0.07 + 0.11 * sin(1.7 * i)
		stack.slab(Vector3(0, high - 0.39, 0), Vector3(1.408, 0.77, 0.84))
		stack.block(Y * high, Vector3(1.363, 0.198, 0.82), 0.044, 0.039, Stone.STONE, Stone.LIP)
		stack.flint(Vector3(0.0, -0.91, -0.025), Vector3(1.73, 2.71, 0.98), i, Stone.BASALT)
		stack.flint(Vector3(0.34, -1.20, 0.18), Vector3(0.64, 1.41, 0.61), i + 12)
		if i == 2:
			stack.slab(Vector3(-0.02, high + 0.058, 0.02), Vector3(0.98, 0.28, 0.63))
		model.piece(stack, pin)
		var light := Stone.new()
		if i in [1, 4]:
			var h := 1.14 if i == 1 else 0.53
			light.seed_crystal(Vector3(-0.12, high + h * 0.5, 0.087), 0.136, h, Stone.PINK)
			light.seed_crystal(Vector3(0.09, high + h * 0.27, 0.055), 0.084, h * 0.62, Stone.LIP)
			if i == 1:
				light.seed_crystal(
					Vector3(-0.33, high + h * 0.22, 0.03), 0.098, h * 0.51, Stone.LIP
				)
				light.seed_crystal(
					Vector3(-0.42, high + h * 0.11, -0.09), 0.061, h * 0.32, Stone.PINK
				)
		light.slab(Vector3(0.0, high + 0.012, -0.425), Vector3(1.120, 0.034, 0.034))
		light.seed_crystal(Vector3(0.58, -0.947, 0.22), 0.094, 1.06, Stone.MICA)
		model.piece(light, pin, Color("#B643E3"))


static func _rise(values: Array, i: int, theta: float) -> Transform3D:
	var u := smoothstep(0.032 * i, 0.86 + 0.032 * i, float(values[0]))
	var base := Basis(Y, theta)
	var radius := RADIUS + 0.43 + 0.58 * (1.0 - u)
	return Transform3D(base, base * Z * radius - Y * (1.0 - u) * 1.54)
