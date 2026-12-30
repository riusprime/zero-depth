extends RefCounted
## The boss seal at the end of a Void causeway. The frame uses the same side
## pivots as the carved doors. The four pairs of locks ride on the sinking slab,
## so the visible release follows the existing door press on either approach.

const Forge := preload("device_forge.gd")
const PropRig := preload("prop_vat.gd")
const Cut := preload("biome_foes/carving.gd")
const KEY := "void_clasps"
const BOUNDS := AABB(Vector3(-0.49, -0.07, -1.43), Vector3(0.98, 2.74, 2.86))
const SPEC := {
	"width": 2.8,
	"slab_h": 2.60,
	"faces": Vector2(-0.19, 0.19),
	"seal_front": Vector3(-0.356, 1.30, 0.245),
	"seal_back": Vector3(0.356, 1.30, 0.245),
	"bridge": Color("#393252")
}
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const ONYX := Color("#221C38")
const ROCK := Color("#443C66")
const BASALT := Color("#332A4D")
const LIP := Color("#9586B3")
const GOLD := Color("#F0BB79")
const COPPER := Color("#A46D47")
const VEIN := Color("#BF79FE")


static func architecture() -> Dictionary:
	var parts := {}
	var slab := Forge.new()
	var lintel := Forge.new()
	lintel.block(2.82 * Y, Vector3(0.84, 0.41, 4.12), BASALT)
	lintel.block(2.65 * Y, Vector3(0.89, 0.095, 4.19), ONYX)
	lintel.block(3.034 * Y, Vector3(0.94, 0.063, 4.22), LIP, Basis.IDENTITY, 0.24)
	for i in 7:
		var z := (i - 3) * 0.4
		var shade := BASALT.lightened(0.029 * ((i * 3) % 4))
		slab.block(Y * 1.30 + Z * z, Vector3(0.38, 2.60, 0.399), shade)
	for side: float in [-1.0, 1.0]:
		var post := Forge.new()
		_jamb(post, side)
		parts[&"jamb_n" if side < 0 else &"jamb_p"] = _part(post)
		_crown(lintel, side)
		_shield(slab, side)
	parts[&"slab"] = _part(slab)
	parts[&"lintel"] = _part(lintel)
	return {"parts": parts, "spec": SPEC}


static func _part(f: Forge) -> Dictionary:
	return {"mesh": f.finish(), "pivot": Vector3.ZERO, "material": null}


static func _jamb(f: Forge, side: float) -> void:
	var base := side * Z * 0.35
	f.block(base + 1.42 * Y, Vector3(0.86, 2.84, 0.70), ROCK)
	f.block(base + 0.32 * Y, Vector3(1.05, 0.64, 0.83), BASALT)
	f.block(base + 0.61 * Y, Vector3(1.10, 0.09, 0.84), LIP)
	f.block(base + 2.53 * Y, Vector3(1.00, 0.23, 0.83), ONYX)
	for sign_x: float in [-1.0, 1.0]:
		var at := base + sign_x * X * 0.455
		var rot := Basis(X, -0.095 * side)
		f.block(at + Y * 1.52, Vector3(0.22, 1.91, 0.34), BASALT, rot)
		f.block(at + Y * 1.57 + sign_x * X * 0.113, Vector3(0.05, 1.54, 0.058), LIP, rot)
		var pin := at + Y * 1.73 + sign_x * X * 0.132 + side * Z * 0.017
		f.block(pin, Vector3(0.16, 0.33, 0.33), COPPER, Basis(X, PI / 4.0), 0.61)
		f.oval(pin + sign_x * X * 0.085, 0.39, 0.114, VEIN, Y, 1.30)
		var root := base + side * Z * 0.28 + sign_x * X * 0.39
		var tip := root + side * 0.205 * Z + Y * (1.42 if side == sign_x else 1.12)
		f.pole(root, tip, 0.245, ROCK, 0.039)


static func _crown(f: Forge, side: float) -> void:
	var at := 3.08 * Y
	for i in 3:
		var rise: float = [0.24, 0.12, 0.305][i]
		var p := at + side * Z * (0.57 + i * 0.56)
		f.block(p + 0.5 * rise * Y, Vector3(0.78, rise, 0.534), ROCK.darkened(0.09 * i))
	var crest := 1.79 * side * Z + Y * 3.28
	f.block(crest, Vector3(0.62, 0.49, 0.51), BASALT, Basis(X, -0.17 * side))
	f.block(crest + Y * 0.26, Vector3(0.59, 0.056, 0.5), LIP, Basis(X, -0.17 * side))
	var face := side * X * 0.455
	var gem := face + Y * 3.045
	f.block(gem, Vector3(0.22, 0.725, 0.725), ONYX, Basis(X, PI / 4.0))
	f.block(gem + face * 0.23, Vector3(0.092, 0.523, 0.523), LIP, Basis(X, PI / 4.0))
	f.block(gem + face * 0.285, Vector3(0.097, 0.443, 0.443), BASALT, Basis(X, PI / 4.0))
	f.oval(gem + face * 0.41, 0.52, 0.159, VEIN, Y, 0.94)
	for k: float in [-1, 1]:
		var peak := face + Z * k * 1.08 + Y * 2.92
		f.pole(peak - Z * k * 0.69, peak + Z * k * 0.58, 0.05, COPPER, 0.028, 0.63)
		f.block(peak + Z * k * 0.47, Vector3(0.095, 0.13, 0.13), GOLD, Basis(X, PI / 4.0), 0.61)
	if side > 0.0:
		f.block(Y * 3.18, Vector3(0.69, 0.42, 0.65), BASALT)
		f.oval(Y * 3.68, 0.52, 0.182, VEIN, Y, 1.67)


static func _shield(f: Forge, side: float) -> void:
	var at := X * side * 0.233 + Y * 1.30
	f.block(at, Vector3(0.144, 0.83, 0.83), COPPER, Basis(X, PI / 4.0), 0.58)
	f.disc(at + X * side * 0.064, 0.411, 0.065, LIP, X, 0.45)
	f.disc(at + X * side * 0.091, 0.347, 0.067, ONYX, X, 0.22)
	for k: float in [-1, 1]:
		f.block(at + k * Y * 1.24, Vector3(0.12, 0.103, 2.77), ONYX)
		f.block(at + k * Z * 1.353, Vector3(0.112, 2.53, 0.082), ROCK)
		var eye := at + Z * k * 0.819
		f.block(eye, Vector3(0.14, 0.167, 0.167), GOLD, Basis(X, PI / 4.0), 0.5)
		f.oval(eye + side * X * 0.080, 0.204, 0.053, VEIN, Y, 1.0)


static func build(model: PropRig) -> void:
	var drive := model.control(65)
	for y: float in [-1, 1]:
		for z: float in [-1, 1]:
			var plate := Cut.new()
			var streak := Cut.new()
			var v := Y * y
			var h := Z * z
			for x: float in [-1, 1]:
				var c := X * x * 0.252 + 1.30 * Y
				var turn := Basis(X, y * z * PI / 4.0)
				plate.block(
					c + 0.537 * (v + h), Vector3(0.133, 0.291, 1.02), 0.017, 0.018, ROCK, LIP, turn
				)
				plate.block(
					c + 0.847 * (v + h), Vector3(0.107, 0.42, 0.42), 0.020, 0.02, BASALT, LIP, turn
				)
				var inlay := c + X * x * 0.073
				plate.taper(
					inlay + 0.282 * v + 0.806 * h,
					inlay + 0.806 * v + 0.282 * h,
					0.052,
					0.044,
					COPPER
				)
				var line := inlay + X * x * 0.045
				streak.taper(
					line + 0.361 * v + 0.727 * h, line + 0.727 * v + 0.361 * h, 0.022, 0.017, ONYX
				)
				streak.block(
					inlay + 0.847 * (v + h),
					Vector3(0.058, 0.10, 0.10),
					0.007,
					0.009,
					BASALT,
					VEIN,
					turn
				)
			var joint := model.pivot("Lock", drive, _unclasp.bind(v, h))
			model.piece(plate, joint)
			model.piece(streak, joint, VEIN)


static func _unclasp(values: Array, v: Vector3, h: Vector3) -> Transform3D:
	var u := smoothstep(0.0, 0.345, float(values[0]))
	var offset := (v * 0.068 + h * 0.193) * u
	return Transform3D(Basis.IDENTITY, offset)


static func attach(slab: MeshInstance3D) -> MultiMeshInstance3D:
	var node := PropRig.draw_set(KEY, build, 1, BOUNDS)
	if ArtLayers.has(ArtLayers.ACTORS):
		VatLooks.Field.apply(node.material_override, &"void")
	slab.add_child(node)
	node.multimesh.visible_instance_count = 1
	return node


static func follow(node: MultiMeshInstance3D, open: float) -> void:
	var light := 0.42 + 0.74 * sin(minf(1.0, open * 3.0) * PI)
	PropRig.set_pose(node, 0, Transform3D.IDENTITY, Vector4(open, 0, 0, 0), light)
