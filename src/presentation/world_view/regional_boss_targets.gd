extends RefCounted
## Low mechanical targets with separate moving parts. One mesh per rigid
## component is shared by all the matching props in this encounter.
const Forge := preload("res://src/presentation/world_view/device_forge.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const OAK := Color("#663d26")
const BRASS := Color("#c37c35")
const HONEY := Color("#f0b857")
const BARK := Color("#552e21")
const FERN := Color("#67933d")
const POD := Color("#e88b44")
const GREEN := Color("#cefe77")
const IRON := Color("#34313c")
const DARK := Color("#1e2732")
const MOSS := Color("#3d703b")
const PALE := Color("#ffe4a0")
const SILK := Color("#2a9c90")
const ROSE := Color("#ad4437")
const THREAD := Color("#ce9e5e")


static func pieces(id: StringName) -> Dictionary:
	var ground := Forge.new()
	var action := Forge.new()
	var light := Forge.new()
	match id:
		&"graftheart":
			_seed(ground, action, light)
		&"tollmaster":
			_chime(ground, action, light)
		&"silk_leviathan":
			_anchor(ground, action, light)
	return {"base": ground.finish(), "moving": action.finish(), "glow": light.finish()}


## Cargo only appears over the simulation's committed landing points.
static func bundle() -> ArrayMesh:
	var crate := Forge.new()
	for i in 4:
		crate.block(Y * (i * 0.19 - 0.276), Vector3(0.82, 0.192, 0.85), OAK.lightened(0.042 * i))
	for side: float in [-1, 1]:
		crate.block(Z * 0.249 * side, Vector3(0.874, 0.814, 0.104), SILK)
		crate.block(X * 0.238 * side, Vector3(0.092, 0.834, 0.892), THREAD)
		crate.block(Z * 0.435 * side, Vector3(0.271, 0.258, 0.044), ROSE, Basis(Z, PI * 0.25))
	crate.disc(Y * 0.425, 0.139, 0.068, HONEY, Y, 0.4, 0.13)
	return crate.finish()


## Closed pods open their sepals outward and lift the luminous heart.
static func _seed(f: Forge, petal: Forge, core: Forge) -> void:
	f.lathe(Vector3.ZERO, [[0, 0.44], [0.12, 0.37], [0.26, 0.21], [0.31, 0.24]], BARK, Y, 9)
	for i in 7:
		var a := i * TAU / 7.0
		var b := X.rotated(Y, a)
		var knee := b * 0.422 + Y * 0.129
		f.pole(b * 0.107 + Y * 0.254, knee, 0.11, OAK, 0.069)
		f.pole(knee, b.rotated(Y, 0.42) * 0.66 + Y * 0.025, 0.071, BARK, 0.014)
		f.oval(knee + Y * 0.043, 0.419, 0.081, FERN, (b + Y * 0.44).normalized())
	# The sepal's local hinge lies just outside the seed. Local +Y is the closed pose.
	petal.lathe(Vector3.ZERO, [[0, 0.079], [0.28, 0.132], [0.47, 0.091], [0.69, 0.004]], MOSS, Y, 6)
	petal.oval(X * 0.074 + Y * 0.364, 0.581, 0.066, FERN, (Y - X * 0.14).normalized())
	petal.oval(-X * 0.114 + Y * 0.35, 0.519, 0.064, POD, Y)
	petal.pole(Vector3(0.107, 0.32, 0), Vector3(0.195, 0.518, 0), 0.041, HONEY, 0.002)
	core.oval(Vector3.ZERO, 0.71, 0.246, GREEN, Y, 0.73)
	for i in 3:
		var arm := X.rotated(Y, i * TAU / 3)
		core.oval(arm * 0.212, 0.49, 0.058, PALE, (Y - arm * 0.17).normalized(), 0.67)


## Resonant bronze plate. The raised tongue sinks flush against its
## foundation when struck. Keep the centre below the player's boots.
static func _chime(f: Forge, tongue: Forge, light: Forge) -> void:
	f.lathe(Vector3.ZERO, [[0, 0.942], [0.041, 0.904], [0.058, 0.836]], IRON, Y, 24, 0.43)
	f.disc(Y * 0.059, 0.835, 0.014, BRASS, Y, 0.49)
	f.disc(Y * 0.067, 0.762, 0.012, DARK, Y, 0.61)
	for i in 16:
		var dir := X.rotated(Y, TAU * i / 16)
		f.disc(dir * 0.868 + Y * 0.055, 0.033, 0.039, HONEY, Y, 0.56)
		if i % 2 == 0:
			light.pole(dir * 0.637 + Y * 0.108, dir * 0.736 + Y * 0.108, 0.024, PALE, 0.032)
	tongue.lathe(Vector3.ZERO, [[0, 0.615], [0.04, 0.578], [0.062, 0.571]], BRASS, Y, 24, 0.51)
	tongue.disc(Y * 0.059, 0.486, 0.012, IRON, Y, 0.43)
	tongue.disc(Y * 0.068, 0.379, 0.01, BRASS, Y, 0.51)
	tongue.disc(Y * 0.073, 0.318, 0.012, IRON, Y, 0.51)
	light.lathe(Y * 0.16, [[0, 0.139], [0.023, 0.139], [0.086, 0.096]], PALE, Y, 12, 0.3, 1.3)
	for i in 8:
		var v := X.rotated(Y, i * TAU / 8)
		light.oval(v * 0.426 + Y * 0.159, 0.163, 0.034, HONEY, v, 1.38)


## A winch planted on an octagonal shoe. Ribbon tails follow the physical
## wind direction while the drum takes in the line.
static func _anchor(f: Forge, pennant: Forge, light: Forge) -> void:
	f.lathe(Vector3.ZERO, [[0, 0.461], [0.092, 0.49], [0.177, 0.394]], DARK, Y, 8, 0.33)
	f.disc(Y * 0.189, 0.40, 0.061, BRASS, Y, 0.41)
	f.disc(Y * 0.316, 0.317, 0.24, OAK)
	f.disc(Y * 0.443, 0.315, 0.052, SILK)
	f.disc(Y * 0.556, 0.182, 0.252, IRON, Y, 0.44)
	for i in 4:
		f.disc(Y * (0.483 + i * 0.052), 0.234, 0.044, THREAD)
		var dir := X.rotated(Y, i * PI / 2)
		f.disc(dir * 0.356 + Y * 0.211, 0.035, 0.056, HONEY, Y, 0.43)
	f.disc(Y * 0.709, 0.269, 0.069, BRASS, Y, 0.4)
	f.disc(Y * 0.797, 0.079, 0.146, IRON, Y, 0.58)
	pennant.pole(Y * 0.816, Y * 1.257, 0.034, BRASS, 0.031, 0.42)
	pennant.disc(Y * 1.275, 0.051, 0.068, HONEY, Y, 0.51)
	for side: float in [-1, 1]:
		var a := Y * (1.07 + 0.056 * side)
		var b := a + Vector3(0.347, 0.024 * side, side * 0.046)
		var c := b + Vector3(0.332 + 0.108 * side, -0.121 + 0.082 * side, 0.046)
		var dye := SILK if side > 0.0 else ROSE
		pennant.block(a.lerp(b, 0.5), Vector3(0.362, 0.13, 0.046), dye, Basis(Y, -0.133 * side))
		var tail := (c - b).normalized()
		pennant.block(
			b.lerp(c, 0.5),
			Vector3(b.distance_to(c) + 0.04, 0.12, 0.031),
			dye,
			Basis(Z, atan2(tail.y, tail.x))
		)
		pennant.block(a + X * 0.092, Vector3(0.049, 0.13, 0.064), PALE)
	light.disc(Y * 0.774, 0.161, 0.046, PALE, Y, 0.16, 1.2)
	light.oval(Y * 1.372, 0.283, 0.095, PALE, Y, 1.15)
