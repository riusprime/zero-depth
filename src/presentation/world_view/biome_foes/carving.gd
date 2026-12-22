extends "res://src/presentation/world_view/heroes/cut.gd"
## Closed, flat-shaded solids. The same geometry can be a rig part or a baked horde plate.


## Vertex tint in linear space for the shared VAT and live materials.
func tri(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, dye: Color) -> void:
	super.tri(a, b, c, inside, dye.srgb_to_linear())


func bulb(at: Vector3, r: Vector3, dye: Color, sides := 10) -> void:
	turn(
		[
			Vector4(-r.y, r.x * 0.32, r.z * 0.32, 0),
			Vector4(-r.y * 0.58, r.x * 0.83, r.z * 0.83, 0),
			Vector4(0, r.x, r.z, 0),
			Vector4(r.y * 0.58, r.x * 0.83, r.z * 0.83, 0),
			Vector4(r.y, r.x * 0.32, r.z * 0.32, 0),
		],
		[dye],
		sides,
		1.0,
		at
	)


## A branch, leaf, fang or hook. A flattened cross-section makes a raised vein on a leaf.
func taper(a: Vector3, b: Vector3, r: float, end: float, dye: Color, flat := 1.0) -> void:
	var axis := (b - a).normalized()
	var along := Vector3.UP if absf(axis.y) < 0.98 else Vector3.RIGHT
	var edge := axis.cross(along).normalized()
	var face := axis.cross(edge) * flat
	var rings := [[], []]
	for i in 6:
		var t := TAU * i / 6.0
		var d := edge * cos(t) + face * sin(t)
		rings[0].append(a + d * r)
		rings[1].append(b + d * end)
	shell(rings, [dye])


func leaf(base: Vector3, end: Vector3, width: float, dye: Color) -> void:
	var mid := base.lerp(end, 0.42) + Vector3.UP * width * 0.4
	taper(base, mid, 0.012, width, dye.darkened(0.12), 0.32)
	taper(mid, end, width, 0.001, dye, 0.32)


## A torus in the plane spanned by u and v. Also used for oval chain links.
func loop(at: Vector3, u: Vector3, v: Vector3, r: float, dye: Color, sides := 12) -> void:
	var front := u.cross(v).normalized() * r
	var prev := []
	for i in sides + 1:
		var angle := TAU * i / sides
		var spoke := u * cos(angle) + v * sin(angle)
		var d := spoke.normalized() * r
		var p := at + spoke
		var ring := [p + d, p + front, p - d, p - front]
		if i > 0:
			stitch(prev, ring, dye)
		prev = ring
