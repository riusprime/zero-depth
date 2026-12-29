extends RefCounted
## A common three-joint pose rotates procedural crystal, masonry and debris
## variants. Every projectile keeps its own coloured silhouette and hit size.
const Art := preload("abyss_art.gd")
const Stone := preload("heart_stone.gd")
const PropRig := preload("../prop_vat.gd")
const KEY := "abyss_relic"
const BOUNDS := AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
const LOOKS := [&"gold", &"pulse", &"spiral", &"column", &"arch", &"rock"]
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SCARLET := Color("#F7335E")
const CORAL := Color("#FF8759")
const FROST := Color("#FFF3DE")


static func build(model: PropRig, look: StringName = &"gold") -> void:
	var turn := model.control(112, true)
	var splay := model.control(17)
	var center := model.pivot("Spin", turn, _turn)
	var dark := Stone.new()
	var hot := Stone.new()
	var emission := Color("#FFA832") if look == &"gold" else Color("#FA3916")
	match look:
		&"gold":
			hot.seed_crystal(Vector3.ZERO, 0.346, 1.018, Stone.AMBER)
			dark.loop(Vector3.ZERO, X * 0.379, Z * 0.379, 0.045, Stone.SUN, 6)
		&"pulse":
			emission = Color("#A12AF8")
			hot.seed_crystal(Vector3.ZERO, 0.803, 2.74, Color("#B589FF"))
			dark.loop(Vector3.ZERO, X * 0.86, Z * 0.86, 0.076, Stone.LAVENDER, 6)
			for i in 3:
				var a := i * TAU / 3.0
				var d := Vector3(cos(a), 0.0, sin(a))
				dark.taper(d * 0.79 + Y * 0.15, Y * 1.41, 0.135, 0.031, FROST)
		&"spiral":
			hot.bulb(Vector3.ZERO, Vector3.ONE * 0.671, Color("#FFB890"), 10)
			dark.loop(Vector3.ZERO, X * 0.89, Y * 0.89, 0.093, FROST)
		&"arch":
			dark.arch(-Y * 0.31, 2)
			dark.stair(Vector3(0.35, -0.36, 0.13), 5, -1.0, 1.51)
			hot.taper(Vector3(-0.49, -0.39, 0.12), Vector3(0.49, -0.39, 0.12), 0.081, 0.064, CORAL)
		&"column":
			dark.block(
				Vector3.ZERO, Vector3(0.61, 1.14, 0.61), 0.065, 0.043, Stone.STONE, Stone.LAVENDER
			)
			for side: int in [-1, 1]:
				dark.slab(Y * side * 0.57, Vector3(0.84, 0.27, 0.84))
				hot.slab(Y * side * 0.47, Vector3(0.875, 0.09, 0.875), Basis.IDENTITY, CORAL)
		_:
			dark.flint(Vector3.ZERO, Vector3(1.41, 1.58, 1.66), 47, Stone.MICA)
			hot.loop(Vector3.ZERO, X * 0.74, (Z + Y * 0.12) * 0.81, 0.087, CORAL, 7)
	model.piece(dark, center)
	model.piece(hot, center, emission)
	for side: int in [-1, 1]:
		var split := model.pivot("Facet", splay, _expel.bind(side), center)
		var chip := Stone.new()
		var high := 0.41 if look != &"gold" else 0.21
		chip.seed_crystal(Vector3.ZERO, high * 0.29, high, FROST)
		model.piece(chip, split, emission)


static func _turn(values: Array) -> Transform3D:
	return Transform3D(Basis(Y, TAU * float(values[0])), Vector3.ZERO)


static func _expel(values: Array, side: int) -> Transform3D:
	var d := float(values[0])
	var delta := Vector3(side * (0.32 + d * 0.66), side * d * 0.34, d * 0.16)
	return Transform3D(Basis(Z, side * 0.23 * (1.0 + d)), delta)


static func mount(host: Node3D, look: StringName, slots: int, bounds: AABB) -> MultiMeshInstance3D:
	var set_id := "" if look == &"gold" else String(look)
	var node := PropRig.draw_set(KEY, build.bind(look), slots, bounds, set_id)
	node.name = String(look).to_pascal_case()
	node.cast_shadow = Art.OFF
	host.add_child(node)
	return node
