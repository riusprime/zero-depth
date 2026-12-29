extends "workbench.gd"
## Local +X is the prow. Closed, bevelled pieces share linear vertex colours with
## the ground strikes. The knees and gauntlets have their own axes in FoldMotion.
const GLASS := Color("#472767")
const ABYSS := Color("#291840")
const PLUM := Color("#59347B")
const GLINT := Color("#E69BFF")
const RIDGE := Color("#945CBA")
const PORCELAIN := Color("#E7D7FF")
const FIRE := Color("#FCBBFF")
const R := Vector3.RIGHT
const U := Vector3.UP
const B := Vector3.BACK
static var _fist: ArrayMesh


## The same stone comes out of the Knight's arms and down on the marked ground.
static func fist() -> ArrayMesh:
	if _fist == null:
		var cut := Cut.new()
		_block(cut)
		_fist = cut.mesh()
	return _fist


static func _block(cut: Cut) -> void:
	var rings := []
	for layer: Vector3 in [
		Vector3(-0.215, 0.201, 0.007),
		Vector3(-0.203, 0.215, 0.012),
		Vector3(0.202, 0.215, 0.012),
		Vector3(0.215, 0.201, 0.007)
	]:
		var ring := []
		for i in 4:
			var a := i * PI * 0.5
			ring.append(Vector3(layer.y, layer.x, layer.y - layer.z).rotated(U, a))
			ring.append(Vector3(layer.y, layer.x, layer.z - layer.y).rotated(U, a))
		rings.append(ring)
	for k in 3:
		var lower: Array = rings[k]
		var upper: Array = rings[k + 1]
		for i in 8:
			var j := (i + 1) % 8
			var dye := GLINT if k == 2 else RIDGE
			if k == 1 and i % 2 == 0:
				dye = GLASS if i % 4 == 0 else ABYSS
			cut.quad(lower[i], lower[j], upper[j], upper[i], Z, dye)
	cut.cap(rings.front(), Z, ABYSS)
	cut.cap(rings.back(), Z, PLUM)


## A chisel-cut spear, wide at the bend. The pale hairline is a real ridge.
func _lance(
	a: Vector3, bend: Vector3, point: Vector3, size: float, flat: float, dye: Color
) -> void:
	var axis := (point - a).normalized()
	var along := axis.cross(U if absf(axis.y) < 0.96 else B).normalized()
	var high := along.cross(axis).normalized() * flat
	var rings := []
	for part in [[a, 0.16], [bend, 1.0], [point, 0.005]]:
		var ring := []
		for edge: Vector2 in [
			Vector2(-0.07, 1), Vector2(0.07, 1), Vector2(1, 0), Vector2(0, -0.84), Vector2(-1, 0)
		]:
			ring.append(part[0] + (along * edge.x + high * edge.y) * size * part[1])
		rings.append(ring)
	for k in 2:
		var lo: Array = rings[k]
		var hi: Array = rings[k + 1]
		var inside := Cut.middle(lo).lerp(Cut.middle(hi), 0.5)
		for j in 5:
			var next := (j + 1) % 5
			var tone := dye if j in [1, 4] else dye.darkened(0.26)
			if k == 0:
				tone = tone.darkened(0.18)
			# The narrow ridge on the crest stays visible as the foe turns
			# its back. It follows the exact same joint as its two dark faces.
			if j == 0 and k == 1 and glow != null:
				glow.quad(lo[j], lo[next], hi[next], hi[j], inside, GLINT)
			else:
				solid.quad(lo[j], lo[next], hi[next], hi[j], inside, GLINT if j == 0 else tone)
	solid.cap(rings.front(), bend, ABYSS)
	solid.cap(rings.back(), bend, RIDGE)


func _mask(centre: Vector3, scale: float) -> void:
	# Like the heart, the mask is designed in chest space. Its own yaw
	# joint needs a model-space bind position on both the live rig and VAT.
	var chest: Vector3 = pieces[&"body"][0]
	joint(&"mask", chest + centre)
	solid.badge(-R * 0.045 * scale, 0.166 * scale, 0.305 * scale, ABYSS, 0.151 * scale)
	var edge := [
		Vector3(-0.056, 0.235, 0),
		Vector3(0, 0, 0.112),
		Vector3(0.039, -0.224, 0),
		Vector3(0, 0, -0.112)
	]
	var colours := [PORCELAIN, Color("#B09DCC"), Color("#C7B9E6"), Color("#FAF3FF")]
	for i in 4:
		var a: Vector3 = edge[i] * scale + R * 0.077 * scale
		var b: Vector3 = edge[(i + 1) % 4] * scale + R * 0.077 * scale
		solid.tri(a, b, R * 0.166 * scale, R * 0.062 * scale, colours[i])
		solid.tri(a, b, -R * 0.035 * scale, R * 0.062 * scale, RIDGE)


func _heart(at: Vector3, s: float) -> void:
	solid.badge(at, 0.132 * s, 0.164 * s, ABYSS, 0.055 * s)
	solid.badge(at + R * 0.025 * s, 0.106 * s, 0.125 * s, RIDGE, 0.044 * s)
	glow.badge(at + R * 0.067 * s, 0.084 * s, 0.10 * s, FIRE, 0.068 * s)


func _joint_plate(from: Vector3, to: Vector3, r: float, shin := false) -> void:
	var axis := (to - from).normalized()
	var side := axis.cross(B).normalized()
	var edge := side.cross(axis).normalized()
	var rings := []
	for step: Vector2 in [Vector2(0, 0.61), Vector2(0.2, 1), Vector2(0.86, 0.57), Vector2(1, 0.44)]:
		var mid := from.lerp(to, step.x)
		var d := step.y * r
		rings.append([mid + side * d, mid + edge * d, mid - side * d, mid - edge * d])
	solid.shell(rings, [RIDGE, PLUM if shin else GLASS, ABYSS])


func _leg(tag: String, hip: Vector3, knee: Vector3, ankle: Vector3, toe: Vector3, r: float) -> void:
	joint(StringName("leg_" + tag), hip)
	_joint_plate(Z, knee - hip, r)
	# Absolute bind pivots are stored for the import contract. The shin inherits the knee.
	joint(StringName("shin_" + tag), knee)
	_joint_plate(Z, ankle - knee, r * 0.88, true)
	_lance(ankle - knee + U * 0.017, ankle.lerp(toe, 0.32) - knee, toe - knee, r * 0.47, 0.89, PLUM)


func void_stalker() -> void:
	joint(&"body", Vector3(0, 0.47, 0), true)
	solid.turn(
		[
			Vector4(-0.227, 0.051, 0.042, 0.144),
			Vector4(-0.075, 0.292, 0.195, 0.008),
			Vector4(0.062, 0.365, 0.217, -0.015),
			Vector4(0.174, 0.237, 0.114, -0.06)
		],
		[ABYSS, GLASS, PLUM],
		6
	)
	_lance(
		Vector3(0.256, 0.116, 0),
		Vector3(-0.066, 0.207, 0),
		Vector3(-0.492, 0.43, 0),
		0.153,
		1.0,
		PLUM
	)
	_heart(Vector3(0.284, -0.087, 0), 0.74)
	_mask(Vector3(0.284, 0.137, 0), 0.77)
	for s: float in [-1, 1]:
		var side := "l" if s < 0 else "r"
		joint(StringName("pauldron_" + side), Vector3(0.095, 0.55, s * 0.147), true)
		_lance(
			Vector3(0.234, -0.08, 0),
			Vector3(0.025, 0.07, 0.092 * s),
			Vector3(-0.431, 0.237, 0.19 * s),
			0.163,
			0.89,
			PLUM
		)
		for f: float in [-1, 1]:
			var tag := ("front_" if f == 1 else "rear_") + side
			_leg(
				tag,
				Vector3(f * 0.176, 0.475, s * 0.098),
				Vector3(f * 0.275, 0.352, s * 0.278),
				Vector3(f * 0.361, 0.112, s * 0.321),
				Vector3(f * 0.455, 0, s * 0.335),
				0.084
			)


func void_knight() -> void:
	joint(&"body", Vector3(0, 0.963, 0), true)
	solid.turn(
		[
			Vector4(-0.317, 0.035, 0.036, 0.084),
			Vector4(-0.052, 0.242, 0.286, 0),
			Vector4(0.163, 0.289, 0.434, -0.023),
			Vector4(0.293, 0.235, 0.247, -0.08)
		],
		[ABYSS, GLASS, PLUM],
		6
	)
	_lance(
		Vector3(0.151, 0.148, 0),
		Vector3(-0.141, 0.404, 0),
		Vector3(-0.59, 0.687, 0),
		0.241,
		0.92,
		PLUM
	)
	_heart(Vector3(0.232, -0.045, 0), 1.13)
	_mask(Vector3(0.233, 0.306, 0), 1.12)
	for s: float in [-1, 1]:
		var side := "l" if s < 0 else "r"
		joint(StringName("pauldron_" + side), Vector3(-0.009, 1.161, s * 0.267), true)
		_lance(
			Vector3(0.269, -0.13, -0.105 * s),
			Vector3(0, 0.083, 0.096 * s),
			Vector3(-0.432, 0.352, 0.32 * s),
			0.238,
			0.91,
			PLUM
		)
		joint(StringName("arm_" + side), Vector3(0, 1.114, s * 0.35))
		_joint_plate(Z, Vector3(0.03, -0.203, s * 0.188), 0.139)
		_lance(
			Vector3(0.024, -0.172, s * 0.163),
			Vector3(0.049, -0.24, s * 0.222),
			Vector3(0.178, -0.401, s * 0.394),
			0.128,
			1.1,
			PLUM
		)
		joint(StringName("fist_" + side), Vector3(0.22, 0.457, s * 0.795))
		_block(solid)
		_leg(
			side,
			Vector3(0, 0.824, s * 0.129),
			Vector3(0.089, 0.477, s * 0.204),
			Vector3(-0.008, 0.151, s * 0.295),
			Vector3(0.109, 0, s * 0.374),
			0.154
		)


## A heavier, crowned body on the Knight's pivots. A fan of broken gold
## pillars catches the light from behind as the mask turns and bows.
func fault_regent() -> void:
	void_knight()
	solid = pieces[&"mask"][1]
	glow = Cut.new()
	pieces[&"mask"][2] = glow
	for i in 7:
		var step := (i - 3) * 0.39
		var spread := B * sin(step) + U * cos(step)
		var base := -R * 0.14 + spread * 0.138
		var tip := base + spread * (0.48 if i % 2 == 0 else 0.63)
		_lance(base, base + spread * 0.25, tip, 0.105, 0.66, BRASS)
		glow.badge(tip + spread * 0.06, 0.029, 0.044, LIP, 0.034)
	solid.loop(-R * 0.18, U * 0.41, B * 0.41, 0.022, LIP, 12)
	for s: float in [-1, 1]:
		var key := &"pauldron_l" if s < 0 else &"pauldron_r"
		solid = pieces[key][1]
		glow = pieces[key][2]
		for j in 3:
			var pin := Vector3(-0.15, 0.07, s * 0.18) - U * 0.112 * j
			var reach := pin + Vector3(-0.33, 0.22, s * 0.44)
			var tip := reach + Vector3(-0.44, 0.29 - j * 0.23, s * (0.144 - j * 0.06))
			_lance(pin, reach, tip, 0.147, 0.88, BRASS if j == 0 else PLUM)
		glow.badge(Vector3(0.165, 0.04, s * 0.147), 0.102, 0.103, PORCELAIN, 0.044)
		var fist_key := &"fist_l" if s < 0 else &"fist_r"
		solid = pieces[fist_key][1]
		solid.badge(R * 0.22, 0.158, 0.159, BRASS, 0.022)
		solid.badge(R * 0.244, 0.079, 0.082, LIP, 0.014)
		_leg_guard(fist_key)


func _leg_guard(fist_key: StringName) -> void:
	var key := &"shin_l" if fist_key == &"fist_l" else &"shin_r"
	solid = pieces[key][1]
	solid.badge(R * 0.079, 0.12, 0.164, BRASS, 0.06)


func void_sentry() -> void:
	joint(&"core", Vector3(0, 0.44, 0), true)
	solid.badge(Z, 0.055, 0.068, PORCELAIN, 0.055)
	glow.badge(Z, 0.101, 0.096, Color.WHITE, 0.103)
	for s: float in [-1, 1]:
		joint(&"top" if s > 0 else &"base", Vector3(0, 0.44 + s * 0.104, 0), true)
		var lip := Cut.section(Vector4(0, 0.223, 0.223, 0), 4)
		var outer := Cut.section(Vector4(0.012 * s, 0.228, 0.228, 0), 4)
		var inner := Cut.section(Vector4(0, 0.184, 0.184, 0), 4)
		var inset := Cut.section(Vector4(0.018 * s, 0.17, 0.17, 0), 4)
		var tip := Vector3(0, s * 0.336, 0)
		var mid := tip * 0.2
		for i in 4:
			var j := (i + 1) % 4
			var tone: Color = [RIDGE, GLASS, PLUM, RIDGE.lightened(0.18)][i]
			solid.tri(outer[i], outer[j], tip, mid, tone)
			glow.quad(lip[i], lip[j], outer[j], outer[i], mid, GLINT)
			solid.quad(lip[i], lip[j], inner[j], inner[i], mid, RIDGE)
			var inside: Vector3 = (inner[i] + inner[j]) * 0.56 + U * s * 0.015
			glow.quad(inner[i], inner[j], inset[j], inset[i], inside, FIRE)
		solid.cap(inset, mid, ABYSS)
