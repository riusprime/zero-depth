extends RefCounted
## Slate steps, bronze cradles and a suspended moonstone. +Z faces the player.
## Socket lids and cards share a track until the two tablets lift off the trays.
const PropRig := preload("prop_vat.gd")
const Cut := preload("biome_foes/carving.gd")
const KEY := "fusion_altar"
const CUTS := preload("res://assets/models/devices/fusion_altar.res")
const FACE := Color("#736E7B")
const GOLD := Color("#D49B50")
const LIP := Color("#FFE3A0")
const LENS := Color("#C7E9FF")
const FIRE := Color("#89DDFF")
const OUT := Vector3.BACK
const UP := Vector3.UP
const SIDE := Vector3.RIGHT
const O := Vector3.ZERO
const BOUNDS := AABB(Vector3(-0.94, -0.08, -0.72), Vector3(1.88, 1.83, 1.44))


static func build(model: PropRig) -> void:
	var hinge := model.control(25)
	var bob := model.control(3)
	var spin := model.control(80, true)
	var merge := model.control(97)
	var pieces: Dictionary = CUTS.get_meta(&"plates")
	model.plate(pieces[&"base"][1])
	for s: float in [-1, 1]:
		var arm: Array = pieces[&"arm_l" if s < 0 else &"arm_r"]
		var joint := model.pivot("ArmL" if s < 0 else "ArmR", hinge, _hinge.bind(arm[0], s))
		model.plate(arm[1], joint)
		_socket(model, s, merge)
	var front := Cut.new()
	_glyph(front, Vector3(-0.006, 0.329, 0.294), 0.048, 0.05, false, LENS)
	model.piece(front, -1, FIRE)
	var slide := SoloVat.slide(UP * 0.095, Vector3(0, 1.031, -0.084))
	var rise := model.pivot("Rise", bob, slide)
	var drop := model.pivot("Set", merge, _descent, rise)
	var axis := model.pivot("Prism", spin, SoloVat.turn(UP, TAU), drop)
	model.plate(pieces[&"prism"][1], axis, Color("#80B9EB"))


static func _descent(v: Array) -> Transform3D:
	var t: float = v[0]
	var pulse := sin(PI * smoothstep(0.33, 0.62, t))
	var closed := smoothstep(0.58, 0.98, t)
	var size := 1.0 + 0.25 * pulse - 0.44 * closed
	return Transform3D(Basis.from_scale(Vector3.ONE * size), UP * (0.068 * pulse - 0.49 * closed))


static func _glyph(c: Cut, at: Vector3, w: float, h: float, both: bool, color: Color) -> void:
	var a := at - SIDE * w
	var b := at + SIDE * w
	var top := at + UP * h
	var bottom := at - UP * h
	var centre := at + OUT * 0.019
	if not both:
		a += UP * h
		b += UP * h
	c.tri(a, b, bottom, centre, color.darkened(0.19))
	c.tri(bottom, b, centre, at, color)
	c.tri(bottom, centre, a, at, color.lightened(0.18))
	if both:
		c.tri(top, centre, b, at, color)
		c.tri(top, a, centre, at, color.lightened(0.31))
	else:
		c.tri(centre, a, b, bottom, color)


static func tray(side: float) -> Vector3:
	return Vector3(0.403 * side, 0.343, 0.151)


static func _socket(model: PropRig, s: float, track: int) -> void:
	# The moving tablet rests inside the raised frame of the imported socket.
	var card := Cut.new()
	card.block(O, Vector3(0.178, 0.021, 0.249), 0.011, 0.004, FACE, LIP)
	card.block(
		UP * 0.012, Vector3(0.084, 0.013, 0.084), 0.006, 0.003, GOLD, LIP, Basis(UP, PI * 0.25)
	)
	var index := model.pivot("TabletL" if s < 0 else "TabletR", track, _tablet.bind(s))
	model.piece(card, index, Color("#71421C"))


static func _tablet(v: Array, s: float) -> Transform3D:
	var t := smoothstep(0.015, 0.47, float(v[0]))
	var pos := (tray(s) + UP * 0.017).lerp(Vector3(0, 0.94, -0.045), t * t)
	pos.y += sin(PI * t) * 0.292
	var scale := (1.0 + 0.24 * sin(PI * t)) * (1.0 - 0.999 * smoothstep(0.71, 1.0, t))
	var tilt := Basis(SIDE, 0.39 + 0.74 * t) * Basis(OUT, -s * 0.71 * t)
	return Transform3D(tilt.scaled(Vector3.ONE * scale), pos)


static func _hinge(v: Array, foot: Vector3, s: float) -> Transform3D:
	return Transform3D(Basis(OUT, -s * (float(v[0]) * 0.82 - 0.04)), foot)
