extends RefCounted
## Slate steps, bronze cradles and a suspended moonstone. +Z faces the player.
## Socket lids and cards share a track until the two tablets lift off the trays.
const PropRig := preload("prop_vat.gd")
const Cut := preload("biome_foes/carving.gd")
const KEY := "fusion_altar"
const STONE := Color("#585361")
const FACE := Color("#736E7B")
const RIDGE := Color("#A6A1AE")
const INK := Color("#31293C")
const GOLD := Color("#D49B50")
const LIP := Color("#FFE3A0")
const AGED := Color("#875024")
const LENS := Color("#C7E9FF")
const FIRE := Color("#89DDFF")
const OUT := Vector3.BACK
const UP := Vector3.UP
const SIDE := Vector3.RIGHT
const O := Vector3.ZERO
const CROWN := Vector3(0, 0.48, -0.035)
const STEP := Vector3(0, 0.0, 0.362)
const BOUNDS := AABB(Vector3(-0.94, -0.08, -0.72), Vector3(1.88, 1.83, 1.44))


static func build(model: PropRig) -> void:
	var hinge := model.control(25)
	var bob := model.control(3)
	var spin := model.control(80, true)
	var merge := model.control(97)
	var base := Cut.new()
	_footing(base)
	_seat(base)
	for s: float in [-1, 1]:
		_socket(model, base, s, merge)
		_arm(model, base, s, hinge)
	model.piece(base)
	var front := Cut.new()
	_glyph(front, Vector3(0, 0.345, 0.251), 0.059, 0.053, false, LENS)
	model.piece(front, -1, FIRE)
	var slide := SoloVat.slide(UP * 0.095, Vector3(0, 1.031, -0.084))
	var rise := model.pivot("Rise", bob, slide)
	var drop := model.pivot("Set", merge, _descent, rise)
	var axis := model.pivot("Prism", spin, SoloVat.turn(UP, TAU), drop)
	var gem := Cut.new()
	gem.turn(
		[
			Vector4(-0.238, 0.002, 0.002, 0),
			Vector4(-0.027, 0.143, 0.143, 0),
			Vector4(0.001, 0.143, 0.143, 0),
			Vector4(0.242, 0.002, 0.002, 0)
		],
		[Color("#618AB5"), Color.WHITE, LENS],
		5
	)
	model.piece(gem, axis, Color("#80B9EB"))


static func _descent(v: Array) -> Transform3D:
	var t: float = v[0]
	var pulse := sin(PI * smoothstep(0.33, 0.62, t))
	var closed := smoothstep(0.58, 0.98, t)
	var size := 1.0 + 0.25 * pulse - 0.44 * closed
	return Transform3D(Basis.from_scale(Vector3.ONE * size), UP * (0.068 * pulse - 0.49 * closed))


static func _footing(c: Cut) -> void:
	c.block(UP * 0.05, Vector3(1.24, 0.1, 0.89), 0.147, 0.014, AGED, GOLD)
	c.block(UP * 0.151, Vector3(1.198, 0.157, 0.846), 0.138, 0.018, STONE, RIDGE)
	c.block(STEP + UP * 0.056, Vector3(0.466, 0.112, 0.308), 0.048, 0.01, STONE, RIDGE)
	c.block(STEP + UP * 0.154 - OUT * 0.077, Vector3(0.47, 0.088, 0.202), 0.026, 0.01, STONE, FACE)
	for s: float in [-1, 1]:
		c.block(
			Vector3(0.245 * s, 0.116, 0.328), Vector3(0.058, 0.232, 0.287), 0.011, 0.007, GOLD, LIP
		)


static func _seat(c: Cut) -> void:
	c.turn(
		[
			Vector4(-0.31, 0.322, 0.322, 0),
			Vector4(-0.256, 0.322, 0.322, 0),
			Vector4(-0.239, 0.304, 0.304, 0),
			Vector4(-0.064, 0.304, 0.304, 0),
			Vector4(-0.05, 0.281, 0.281, 0),
			Vector4(-0.012, 0.281, 0.281, 0),
			Vector4(0, 0.272, 0.272, 0)
		],
		[AGED, GOLD, STONE, RIDGE, FACE, FACE],
		8,
		1,
		CROWN
	)
	c.loop(CROWN + UP * 0.009, SIDE * 0.212, OUT * 0.212, 0.018, GOLD, 8)
	c.loop(CROWN + UP * 0.021, SIDE * 0.215, OUT * 0.215, 0.006, LIP, 8)
	for s: float in [-1, 1]:
		c.block(
			Vector3(0.151 * s, 0.325, 0.181),
			Vector3(0.056, 0.199, 0.086),
			0.009,
			0.007,
			GOLD,
			LIP,
			Basis(UP, s * PI * 0.25)
		)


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
	return Vector3(0.425 * side, 0.364, 0.171)


static func _socket(model: PropRig, c: Cut, s: float, track: int) -> void:
	var pos := tray(s)
	var slot := Basis(SIDE, 0.39)
	c.block(
		Vector3(s * 0.425, 0.195, 0.059), Vector3(0.344, 0.252, 0.66), 0.069, 0.017, STONE, RIDGE
	)
	c.block(pos - slot.y * 0.068, Vector3(0.298, 0.092, 0.384), 0.051, 0.013, STONE, FACE, slot)
	c.block(pos - slot.y * 0.025, Vector3(0.246, 0.056, 0.324), 0.014, 0.008, GOLD, LIP, slot)
	c.block(pos, Vector3(0.207, 0.013, 0.28), 0.006, 0.003, INK, AGED, slot)
	for sign_x: float in [-1, 1]:
		c.block(
			pos + slot * Vector3(0.112 * sign_x, 0.007, 0),
			Vector3(0.021, 0.024, 0.31),
			0.004,
			0.002,
			GOLD,
			LIP,
			slot
		)
		c.block(
			pos + slot * Vector3(0, 0.007, 0.151 * sign_x),
			Vector3(0.206, 0.024, 0.021),
			0.004,
			0.002,
			GOLD,
			LIP,
			slot
		)
	var card := Cut.new()
	card.block(O, Vector3(0.186, 0.021, 0.26), 0.011, 0.004, FACE, LIP)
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


static func _arm(model: PropRig, base: Cut, s: float, hinge: int) -> void:
	var foot := Vector3(s * 0.409, 0.546, -0.213)
	base.block(foot - UP * 0.14, Vector3(0.245, 0.39, 0.278), 0.046, 0.016, STONE, FACE)
	base.pin(foot - OUT * 0.141, foot + OUT * 0.155, 0.115, AGED, 12, 0.076)
	base.pin(foot - OUT * 0.081, foot + OUT * 0.111, 0.121, GOLD, 12, 0.07)
	base.pin(foot + OUT * 0.126, foot + OUT * 0.177, 0.074, GOLD, 10)
	var arm := Cut.new()
	# Sections run from the flared bearing to the open prong around the gem.
	var lo := [
		Vector3(0.0, 0.0, 0.1),
		Vector3(0.105, 0.189, 0.104),
		Vector3(0.047, 0.396, 0.101),
		Vector3(-0.115, 0.536, 0.085),
		Vector3(-0.205, 0.62, 0.071),
		Vector3(-0.302, 0.706, 0.01)
	]
	var stone := []
	var strip := []
	for i in lo.size():
		var a: Vector3 = lo[i]
		var width: float = [0.087, 0.115, 0.104, 0.093, 0.074, 0.015][i]
		var centre := Vector3(a.x * s, a.y, 0)
		var u := SIDE * width
		var f := OUT * a.z
		stone.append(
			[
				centre + f + u * 0.76,
				centre + f * 0.83 + u,
				centre - f * 0.83 + u,
				centre - f + u * 0.76,
				centre - f - u * 0.76,
				centre - f * 0.83 - u,
				centre + f * 0.83 - u,
				centre + f - u * 0.76
			]
		)
		var line := centre + u * s * 0.37 + f
		var w := minf(0.022, width * 0.72)
		strip.append([line + SIDE * w, line + OUT * 0.018, line - SIDE * w, line - OUT * 0.015])
	arm.shell(stone, [STONE, STONE, FACE, AGED, GOLD])
	arm.shell(strip, [GOLD, GOLD, GOLD, LIP, LIP])
	var id := model.pivot("ArmL" if s < 0 else "ArmR", hinge, _hinge.bind(foot, s))
	model.piece(arm, id)


static func _hinge(v: Array, foot: Vector3, s: float) -> Transform3D:
	return Transform3D(Basis(OUT, -s * (float(v[0]) * 0.82 - 0.04)), foot)
