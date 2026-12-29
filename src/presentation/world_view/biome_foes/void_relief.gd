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
const MESHES := {
	&"void_stalker": preload("res://assets/models/enemies/void_stalker.res"),
	&"void_knight": preload("res://assets/models/enemies/void_knight.res"),
	&"void_sentry": preload("res://assets/models/enemies/void_sentry.res"),
}
static var _fist: ArrayMesh


## Build a live rig only for the first bake or a non-batched actor. Each joint
## has a local origin, a dyed layer and/or an emissive layer for attack tells.
static func plates(key: StringName) -> Dictionary:
	var parts: Dictionary = MESHES[key].get_meta(&"plates")
	var rig := {}
	for name: StringName in parts:
		var data: Array = parts[name]
		var row := [data[0], null, null]
		for layer in [1, 2]:
			if data[layer] == null:
				continue
			var surface := ArrayMesh.new()
			surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data[layer])
			row[layer] = surface
		rig[name] = row
	if key == &"void_stalker":
		var heart := Cut.new()
		heart.badge(Vector3(0.324, -0.047, -0.007), 0.053, 0.07, FIRE, 0.044)
		rig[&"body"][2] = heart.mesh()
	return rig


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


func _regent_armor() -> void:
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
	_regent_armor()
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


## A four-sided, ridged carapace. Use real thickness, even where plates
## overlap, so a wing bank presents an edge rather than a paper silhouette.
static func _gem(
	cut: Cut, at: Vector3, a: Vector3, b: Vector3, crown: Vector3, tones: Array
) -> void:
	var edge := [at + a, at + b, at - a, at - b]
	for k in 4:
		var dye: Color = tones[k % tones.size()]
		cut.tri(edge[k], edge[(k + 1) % 4], at + crown, at, dye)
		cut.tri(edge[k], edge[(k + 1) % 4], at - crown, at, dye.darkened(0.27))


func void_ray() -> void:
	joint(&"body", Vector3.ZERO, true)
	# Keel and folded prow. The white face rides above a separate open jaw.
	_gem(solid, -R * 0.029, R * 0.51, B * 0.218, U * 0.142, [GLASS, ABYSS, PLUM, GLASS])
	_gem(
		solid,
		Vector3(0.074, 0.093, 0),
		R * 0.49 - U * 0.105,
		B * 0.221,
		U * 0.155,
		[PLUM, GLASS, GLASS, RIDGE.darkened(0.21)]
	)
	_gem(
		solid,
		Vector3(0.293, -0.084, 0),
		R * 0.269 - U * 0.067,
		B * 0.134,
		U * 0.064,
		[GLASS, ABYSS]
	)
	glow.badge(Vector3(0.435, -0.043, 0), 0.07, 0.064, FIRE, 0.067)
	joint(&"mask", Vector3(0.365, 0.099, 0))
	_gem(
		solid,
		Z,
		Vector3(0.239, -0.126, 0),
		B * 0.074,
		U * 0.079 + R * 0.04,
		[PORCELAIN, Color("#FCF7FF"), Color("#B5A7D7"), PORCELAIN]
	)
	for s: float in [-1, 1]:
		var arm := B * s
		joint(&"wing_l" if s < 0 else &"wing_r", arm * 0.114, true)
		var base := R * 0.33 - arm * 0.041 - U * 0.032
		var elbow := R * 0.28 + arm * 0.367 - U * 0.044
		var tip := -R * 0.315 + arm * 1.058 + U * 0.075
		var back := -R * 0.411 + arm * 0.416 - U * 0.028
		var rim := [base, elbow, tip, back, -R * 0.291 - arm * 0.05]
		var ridge := R * 0.074 + arm * 0.423 + U * 0.096
		var keel := ridge - U * 0.202
		var inner := (ridge + keel) * 0.5
		var colours := [GLASS, PLUM, Color("#643882"), GLASS, ABYSS]
		for k in rim.size():
			var next := (k + 1) % rim.size()
			solid.tri(rim[k], rim[next], ridge, inner, colours[k])
			solid.tri(rim[k], rim[next], keel, inner, ABYSS if k % 2 == 0 else GLASS)
		var arc := ridge + U * 0.005
		var fold := elbow.lerp(tip, 0.15) + U * 0.033
		var dark := [arc.lerp(base, 0.74), fold, arc.lerp(tip, 0.45), arc]
		solid.quad(dark[0], dark[1], dark[2], dark[3], inner, NIGHT)
		var center := Cut.middle(dark)
		for k in 4:
			glow.tri(
				center.lerp(dark[k], 0.78) + U * 0.009,
				center.lerp(dark[(k + 1) % 4], 0.78) + U * 0.009,
				center + U * 0.032,
				inner,
				FIRE
			)
	# Each segment rotates about the end of the last one.
	for k in 4:
		joint(StringName("tail_%d" % k), -R * (0.312 + k * 0.211) + U * (0.019 + 0.042 * k))
		var span := -R * (0.166 if k == 3 else 0.118) + U * (0.064 if k == 3 else 0.023)
		_gem(
			solid,
			span,
			span,
			B * (0.074 - k * 0.009),
			U * (0.087 - k * 0.012),
			[PLUM if k != 3 else RIDGE, GLASS, ABYSS, PLUM]
		)


func void_bloom() -> void:
	joint(&"body", Z, true)
	solid.turn(
		[
			Vector4(-0.385, 0.006, 0.006, 0),
			Vector4(-0.122, 0.156, 0.156, 0),
			Vector4(-0.038, 0.121, 0.121, 0),
			Vector4(0.06, 0.265, 0.265, 0),
			Vector4(0.141, 0.123, 0.123, 0)
		],
		[ABYSS, GLASS, PLUM, NIGHT],
		8
	)
	_gem(glow, U * 0.137, R * 0.122, B * 0.122, U * 0.122, [FIRE])
	for k in 4:
		var rim := R.rotated(U, k * PI / 2)
		glow.taper(rim * 0.102 - U * 0.068, rim * 0.167 - U * 0.128, 0.017, 0.009, GLINT)
		glow.taper(rim * 0.167 - U * 0.128, rim * 0.043 - U * 0.33, 0.009, 0.002, GLINT)
	joint(&"bud", U * 0.459)
	_gem(
		solid,
		Z,
		R * 0.154,
		B * 0.154,
		U * 0.267,
		[PORCELAIN, Color("#BFAEDA"), Color("#F7F1FF"), Color("#BD9EE2")]
	)
	# The outside petals open first. Each socket is an actual hinge along
	# the tangent of its own pentagon, not a scale around the flower centre.
	for k in 10:
		var tall := k % 2 == 0
		var dir := R.rotated(U, TAU * k / 10.0)
		var edge := dir.cross(U)
		var socket := dir * (0.068 if tall else 0.116) - U * 0.018
		joint(StringName("petal_%d" % k), socket, true)
		var arc := U * (0.352 if tall else 0.107) + dir * (0.219 if tall else 0.276)
		var tip := U * (0.698 if tall else 0.266) + dir * (0.228 if tall else 0.537)
		var section := edge * (0.153 if tall else 0.191)
		var norm := (U * arc.dot(dir) - dir * arc.y).normalized()
		var hi := arc + norm * 0.075
		var lo := arc - norm * 0.102
		var rim := [-dir * 0.048, arc + section, tip, arc - section]
		for j in 4:
			var m := (j + 1) % 4
			var dye: Color = [GLASS, PLUM, Color("#7A4A9D"), ABYSS][j]
			solid.tri(rim[j], rim[m], hi, arc, dye)
			solid.tri(rim[j], rim[m], lo, arc, ABYSS if j % 3 == 0 else GLASS)
		var start: Vector3 = rim[0]
		var lift := norm * 0.008
		var glint := hi.lerp(tip, 0.32 if tall else 0.18)
		var foot := hi.lerp(start, 0.64)
		for s: float in [-1, 1]:
			var lip := hi.lerp(arc + section * s, 0.17 if tall else 0.105)
			glow.tri(foot + lift, lip + lift, hi + norm * 0.019, arc, FIRE)
			glow.tri(glint + lift, lip + lift, hi + norm * 0.019, arc, GLINT)


func void_weaver() -> void:
	var chest := Vector3(-0.02, 0.508, 0)
	joint(&"body", chest, true)
	solid.turn(
		[
			Vector4(-0.337, 0.023, 0.021, 0.152),
			Vector4(-0.112, 0.328, 0.321, 0.016),
			Vector4(0.134, 0.321, 0.343, -0.02),
			Vector4(0.233, 0.188, 0.223, -0.075)
		],
		[ABYSS, GLASS, PLUM],
		8
	)
	solid.bulb(Vector3(0.102, 0.168, 0), Vector3(0.202, 0.2, 0.205), NIGHT, 7)
	_heart(Vector3(0.323, -0.12, 0), 0.96)
	joint(&"mask", chest + R * 0.083 + U * 0.288)
	_gem(solid, Z, Vector3(0.307, -0.077, 0), B * 0.294, U * 0.172, [PLUM, GLASS, RIDGE, PLUM])
	_gem(
		solid,
		R * 0.162 + U * 0.061,
		Vector3(0.18, -0.161, 0),
		B * 0.07,
		U * 0.055 + R * 0.063,
		[PORCELAIN, Color("#B5A7D7"), PORCELAIN, Color("#FFF3FF")]
	)
	for s: float in [-1, 1]:
		var side := "l" if s < 0 else "r"
		var out := B * s
		# A telescoping scapula keeps the bows attached through the full draw.
		joint(StringName("socket_" + side), chest + U * 0.11 + out * 0.18)
		solid.taper(-out * 0.014, out * 0.392, 0.086, 0.046, ABYSS)
		solid.taper(out * 0.315, out * 0.452, 0.054, 0.047, RIDGE)
		solid.taper(out * 0.343, out * 0.422, 0.062, 0.064, PLUM)
		joint(StringName("bow_" + side), chest + U * 0.11 + out * 0.292, true)
		_bow(out)
		for k in 3:
			var front := 1.0 - k
			var hip := chest + out * (0.18 if k != 1 else 0.245) + R * (0.205 * front) - U * 0.036
			var elbow := hip + out * (0.21 + 0.065 * (k % 2)) + R * 0.213 * front - U * 0.103
			var knee := elbow + out * 0.071 + R * 0.064 * front + U * 0.053
			var foot := knee + out * (0.219 - 0.045 * front) + R * 0.212 * front
			foot.y = 0.012
			joint(StringName("strut_%d_%s" % [k, side]), hip)
			solid.taper(Z, elbow - hip, 0.062, 0.039, GLASS)
			solid.taper(elbow - hip, knee - hip, 0.042, 0.065, PLUM)
			joint(StringName("toe_%d_%s" % [k, side]), knee)
			_lance(U * 0.039, (foot - knee) * 0.149, foot - knee, 0.068, 0.79, GLASS)


func _bow(out: Vector3) -> void:
	# The horn and its shaft taper along the same bend. A gemstone sits in
	# the socket, facing both the hero and the overhead camera.
	var hub := out * 0.423 + U * 0.11 + R * 0.036
	var mid := out * 0.201 + U * 0.112
	solid.taper(Z, mid, 0.047, 0.081, GLASS)
	solid.taper(mid, hub, 0.081, 0.054, PLUM)
	var rows := []
	for slice: Vector4 in [
		Vector4(0.548, -0.061, 0.008, 0.008),
		Vector4(0.419, 0.159, 0.142, 0.091),
		Vector4(0.321, 0.317, 0.094, 0.06),
		Vector4(0.229, 0.442, 0.057, 0.041),
		Vector4(0.111, 0.573, 0.031, 0.021),
		Vector4(0.001, 0.666, 0.002, 0.003)
	]:
		var at := slice.x * out + U * slice.y + R * 0.042
		var rim := (out * 0.82 + U * 0.572) * slice.z
		rows.append([at + rim, at + R * slice.w, at - rim, at - R * slice.w])
	solid.shell(rows, [ABYSS, GLASS, PLUM, PLUM, RIDGE], Color("#784E93"))
	var crest := hub + R * 0.103 + U * 0.011
	var axis := out * 0.059 - U * 0.095
	var crosswise := U * 0.046 + out * 0.068
	_gem(solid, crest, axis * 1.34, crosswise * 1.32, R * 0.041, [NIGHT])
	_gem(glow, crest + R * 0.031, axis, crosswise, R * 0.036, [GLINT, FIRE])
