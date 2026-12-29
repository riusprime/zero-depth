extends RefCounted
## The crown of a paver lies at local Y = 0. Its chipped corner separates
## from the parent block as the stone keels over. Tumbled arcades reuse
## the swinging keystone and the same two independent pose tracks.
const Stone := preload("heart_stone.gd")
const PropRig := preload("../prop_vat.gd")
const KEY := "abyss_paver"
const BOUNDS := AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
const TOP := Color("#352048")
const SHALE := Color("#3B2150")
const RIND := Color("#7A458F")
const SPLIT := Color("#923FFC")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(model: PropRig, arcade := false) -> void:
	var heel := model.control(48)
	var part := model.control(52)
	var joint := model.pivot("Keel", heel, _keel)
	var joint_b := model.pivot("Split", part, _break, joint)
	var body := Stone.new()
	var edge := Stone.new()
	var chip := Stone.new()
	if arcade:
		body.flint(Vector3(0, -0.16, 0), Vector3(1.37, 0.55, 0.88), 64, Stone.BASALT)
		body.slab(Y * 0.10, Vector3(1.24, 0.12, 0.68), Basis.IDENTITY, SHALE)
		body.arch(Y * 0.15 - Z * 0.13, 1)
		edge.slab(Vector3(0.0, 0.078, 0.344), Vector3(0.917, 0.017, 0.016))
		chip.stair(Vector3(0.37, 0.094, 0.23), 4, 1.0, 0.86)
	else:
		var rock := [
			Vector2(-0.49, -0.43),
			Vector2(-0.43, -0.49),
			Vector2(0.49, -0.49),
			Vector2(0.49, 0.12),
			Vector2(0.25, 0.25),
			Vector2(0.17, 0.49),
			Vector2(-0.49, 0.49),
		]
		var piece := [
			Vector2(0.49, 0.136), Vector2(0.46, 0.49), Vector2(0.186, 0.49), Vector2(0.269, 0.26)
		]
		_masonry(body, rock, 0.79, 0.028)
		_masonry(chip, piece, 0.48, 0.032)
		edge.slab(Vector3(0.02, -0.116, -0.488), Vector3(0.68, 0.028, 0.012), Basis.IDENTITY, RIND)
		for j in 2:
			var start: Vector2 = rock[3 + j]
			var end: Vector2 = rock[4 + j]
			var from := Vector3(start.x, -0.027, start.y)
			var to := Vector3(end.x, -0.031, end.y)
			edge.taper(from, to, 0.014, 0.014, RIND)
	model.piece(body, joint)
	model.piece(edge, joint, SPLIT)
	model.piece(chip, joint_b)


static func _masonry(body: Stone, points: Array, height: float, cut: float) -> void:
	var center := Vector3.ZERO
	for p: Vector2 in points:
		center += Vector3(p.x, 0, p.y)
	center /= points.size()
	var crown := []
	var lip := []
	var lower := []
	var base := []
	for p: Vector2 in points:
		var v := Vector3(p.x, 0, p.y)
		var inset := (center - v).normalized()
		crown.append(v + inset * cut)
		lip.append(v - Y * cut)
		lower.append(v - Y * (height * (0.84 + 0.08 * p.x)))
		base.append(v + inset * 0.12 - Y * height)
	body.stitch(base, lower, SHALE.darkened(0.31))
	body.stitch(lower, lip, SHALE)
	body.stitch(lip, crown, RIND)
	body.cap(crown, center - Y * 0.13, TOP)
	body.cap(base, center, Stone.SHADE)


static func _keel(values: Array) -> Transform3D:
	var u := float(values[0])
	var turn := Basis(X, -0.43 * u) * Basis(Z, 0.59 * u)
	return Transform3D(turn, Y * (0.084 * u))


static func _break(values: Array) -> Transform3D:
	var u := float(values[0])
	var turn := Basis(X, 0.67 * u) * Basis(Z, -0.54 * u)
	return Transform3D(turn, Vector3(0.34, 0.67, 0.12) * u)
