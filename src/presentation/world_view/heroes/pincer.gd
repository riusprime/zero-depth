extends "res://src/presentation/world_view/engineer_avatar.gd"
## The Mason's basalt bracers open along mint seams. The caster lifts a
## keystone in the leading palm, then sets it on the next placement.
const Cut := preload("cut.gd")
const GREEN := Color("#294438")
const HEM := Color("#C79040")
const PINE := Color("#163939")
const MOSS := Color("#265049")
const INLAY := Color("#6FF9CB")
const STONE := Color("#35303A")
const CORNER := Color("#E0A449")
const BONE := Color("#F3E2CF")

var _keys: Array[MeshInstance3D] = []
var _plates: Array[MeshInstance3D] = []
var _digits: Array[MeshInstance3D] = []


func _tailor() -> void:
	_fit(0.103)
	hood.position = Vector3(0, 0.936 - HIP_Y, 0)
	_cowl()
	Cut.finish_cloth(self)
	_shawl()
	for i in 2:
		_arm_chain(i, 1.0 if i == 0 else -1.0)


func _cowl() -> void:
	Cut.cowl(
		self,
		[
			[
				Vector3(0.236, 0.125, 0),
				Vector3(0.232, 0.115, 0.092),
				Vector3(0.216, 0.08, 0.144),
				Vector3(0.209, 0.013, 0.18),
				Vector3(0.197, -0.074, 0.12),
				Vector3(0.187, -0.14, 0)
			],
			[
				Vector3(0.031, 0.262, 0),
				Vector3(0.028, 0.255, 0.091),
				Vector3(-0.027, 0.079, 0.311),
				Vector3(0.055, 0.005, 0.252),
				Vector3(0.04, -0.087, 0.151),
				Vector3(0.021, -0.129, 0)
			],
			[
				Vector3(-0.127, 0.242, 0),
				Vector3(-0.119, 0.222, 0.086),
				Vector3(-0.226, 0.079, 0.18),
				Vector3(-0.218, 0.0, 0.159),
				Vector3(-0.184, -0.058, 0.092),
				Vector3(-0.156, -0.092, 0)
			],
			[
				Vector3(-0.226, 0.125, 0),
				Vector3(-0.222, 0.105, 0.074),
				Vector3(-0.243, 0.056, 0.109),
				Vector3(-0.237, 0.018, 0.088),
				Vector3(-0.201, -0.036, 0.055),
				Vector3(-0.181, -0.059, 0)
			]
		],
		Vector3(0.203, 0.019, 0),
		Vector2(0.151, 0.062)
	)
	# Follow the changing slope of the brow rather than hovering above it.
	var step := Cut.new()
	for side: float in [-1, 1]:
		# Each point lies on one of the hood's actual triangles. Split the
		# inlay where it crosses a fold so it can't disappear behind the brow.
		_stripe(step, side, 0.0, 0.645, 0.42, 0.719)
		_stripe(step, side, 0.42, 0.645, 0.79, 0.719)
		_stripe(step, side, 0.64, 0.232, 0.79, 0.645)
		_stripe(step, side, 0.79, 0.232, 1.0, 0.308)
		_stripe(step, side, 1.0, 0.232, 1.55, 0.308)
		_stripe(step, side, 1.39, 0, 1.55, 0.232)
	var mark := step.attach(self, hood, "KeystoneMark")
	mark.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED


func _stripe(step: Cut, s: float, z: float, y: float, u: float, v: float) -> void:
	step.quad(_brow(z, y, s), _brow(z, v, s), _brow(u, v, s), _brow(u, y, s), Vector3.ZERO, HEM)


func _brow(z: float, t: float, side: float) -> Vector3:
	var a := Vector3(0.236, 0.125, 0)
	var b := Vector3(0.232, 0.115, 0.092)
	var c := Vector3(0.028, 0.255, 0.091)
	var d := Vector3(0.031, 0.262, 0)
	if z > 1:
		a = b
		d = c
		b = Vector3(0.216, 0.08, 0.144)
		c = Vector3(-0.027, 0.079, 0.311)
		z -= 1
	# Quads on the other side of the mirrored rim have the opposite diagonal.
	var at := a + (b - a) * z + (d - a) * t
	if side < 0:
		at += (a + c - b - d) * minf(z, t)
	elif z + t > 1.0:
		at = c + (d - c) * (1.0 - z) + (b - c) * (1.0 - t)
	return at * Vector3(1, 1, side) + Vector3(0.004, 0.006, 0)


func _shawl() -> void:
	var wrap := Cut.new()
	for layer in 2:
		var rows := []
		for row: Vector4 in [
			Vector4(0.753, 0.183, 0.188, 0),
			Vector4(0.816, 0.217, 0.221, 0),
			Vector4(0.851, 0.192, 0.205, 0)
		]:
			var ring := Cut.section(row, 8, 0.82)
			for j in 8:
				var p: Vector3 = ring[j]
				var slope := -1.0 if layer == 0 else 1.0
				p.y += layer * 0.065 - maxf(0, p.x) * 0.29 + slope * p.z * 0.19
				ring[j] = p
			rows.append(ring)
		wrap.shell(rows, [PINE if layer == 0 else MOSS, PINE])
	wrap.badge(Vector3(0.238, 0.642, 0), 0.053, 0.058, HEM)
	wrap.badge(Vector3(0.251, 0.642, 0), 0.033, 0.039, CORNER)
	var scarf := wrap.attach(self, torso, "ShoulderWrap")
	var cloth := scarf.material_override as StandardMaterial3D
	cloth.emission_enabled = true
	cloth.emission = PINE
	cloth.emission_energy_multiplier = 0.28
	cloth.set_meta(&"rest", [PINE, 0.28])


func _arm_chain(i: int, side: float) -> void:
	var shoulder := _pivot(torso, Vector3(0, 0.633, side * 0.181), "Shoulder%d" % i)
	var elbow := _pivot(shoulder, Vector3.DOWN * LINK, "Elbow")
	var wrist := _pivot(elbow, Vector3.DOWN * FORE, "Wrist")
	sockets.append(shoulder)
	elbows.append(elbow)
	wrists.append(wrist)
	var sleeve := Cut.new()
	sleeve.turn(
		[
			Vector4(0.018, 0.052, 0.05, 0),
			Vector4(-0.15, 0.074, 0.068, 0),
			Vector4(-0.21, 0.053, 0.051, 0)
		],
		[Color("#202731"), PINE],
		8
	)
	sleeve.attach(self, shoulder, "Sleeve")
	var gauntlet := Cut.new()
	gauntlet.turn([Vector4(0.04, 0.06, 0.06, 0), Vector4(-0.17, 0.061, 0.061, 0)], [PINE], 8, 0.52)
	for y: float in [0.047, -0.028, -0.108]:
		gauntlet.turn(
			[Vector4(y, 0.072, 0.068, 0), Vector4(y - 0.012, 0.072, 0.068, 0)], [INLAY], 8, 0.5
		)
	var light := gauntlet.attach(self, elbow, "Seams")
	light.material_override.emission_enabled = true
	light.material_override.emission = INLAY
	light.material_override.emission_energy_multiplier = 0.12
	light.material_override.set_meta(&"rest", [INLAY, 0.12])
	for j in 3:
		var block := Cut.new()
		var height: float = [0.058, 0.073, 0.057][j]
		var rim := [Vector4(0, 0.094, 0.087, 0), Vector4(-height, 0.096, 0.091, 0)]
		block.turn(rim, [STONE if j == 1 else Color("#413A3D")], 8, 0.48)
		if j == 1:
			block.glyph(
				Vector3(0.098, -0.061, 0), Vector3.UP * 0.051, Vector3.BACK * 0.046, INLAY, 0.27
			)
			block.turn(
				[Vector4(-0.02, 0.015, 0.009, 0), Vector4(-0.047, 0.015, 0.009, 0)],
				[HEM],
				4,
				0.6,
				Vector3.BACK * 0.086 * side
			)
		else:
			var y := 0.004 if j == 0 else -height + 0.019
			var x := 0.062
			block.turn(
				[Vector4(y, 0.035, 0.03, x), Vector4(y - 0.025, 0.035, 0.03, x)],
				[CORNER],
				6,
				0.58,
				Vector3.BACK * side * 0.063
			)
		var plate := block.attach(self, elbow, "Gauntlet%d" % j)
		_plates.append(plate)
	_hand(wrist, side)
	var key := Cut.new()
	key.turn(
		[
			Vector4(-0.066, 0.008, 0.016, 0),
			Vector4(-0.019, 0.078, 0.09, 0),
			Vector4(0.061, 0.032, 0.039, 0)
		],
		[Color("#B7A698"), BONE],
		4
	)
	# The palm stone repeats the stepped arch on the cowl.
	for axis in 4:
		var forward := Vector3.RIGHT.rotated(Vector3.UP, PI * (axis * 0.5 + 0.25))
		var across := forward.cross(Vector3.UP)
		var base := forward * 0.065 - Vector3.UP * 0.019
		key.glyph(base, Vector3.UP * 0.057 - forward * 0.021, across * 0.028, HEM, 0.243)
	key.badge(Vector3(0, -0.051, 0), 0.028, 0.024, INLAY, 0.034)
	_keys.append(key.attach(self, torso, "Keystone%d" % i))


func _hand(wrist: Node3D, side: float) -> void:
	var palm := Cut.new()
	palm.turn(
		[
			Vector4(0.017, 0.043, 0.047, 0),
			Vector4(-0.041, 0.047, 0.054, 0.003),
			Vector4(-0.059, 0.031, 0.049, 0.011)
		],
		[Color("#312A34"), Color("#2A232E")],
		7,
		0.57
	)
	palm.pin(
		Vector3(0.024, -0.017, -0.033 * side),
		Vector3(0.063, -0.059, -0.047 * side),
		0.02,
		Color("#332C36"),
		5,
		0.06
	)
	palm.attach(self, wrist, "Palm")
	var hand := Cut.new()
	for i in 4:
		var z := (i - 1.5) * 0.024
		var point := Vector3(0, -0.037 + absf(z) * 0.25, z)
		hand.pin(Vector3(0, 0.005, z), point, 0.015, Color("#2B242E"), 5, 0.06)
		hand.pin(point, point + Vector3(0.013, -0.021, z * 0.11), 0.014, Color("#362D3A"), 5, 0.06)
	_digits.append(hand.attach(self, wrist, "Digits", Vector3(0.012, -0.048, 0)))


func _animate(_dt: float) -> void:
	var calm := ViewPrefs.reduced_motion
	var strength := 0.35 if calm else 1.0
	var wind := _beat(gesture, 0.0, 0.24, 0.3, 0.59) * strength
	_extension = maxf(_beat(gesture, 0.23, 0.74, 1.42, 2.21), 0.67 * channel) * strength
	hood.rotation.z += -0.12 * wind + 0.064 * _extension
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var lead := (side == cast_side) if _in_combat else i == 1
		var reach := _extension * (1.0 if lead else 0.63)
		var beat := _beat(gesture, 0.56, 0.86, 1.12, 1.57) * strength
		var set_down := _beat(gesture, 1.19, 1.48, 1.6, 2.03) * strength
		var sway := sin(_phase) * _walk * side
		sockets[i].position.z = side * (0.181 + 0.024 * reach)
		sockets[i].rotation = Vector3(
			-side * (0.389 + 0.124 * reach),
			0,
			0.04 + 0.46 * sway - 0.44 * _dash - 0.17 * wind + reach * 0.21 + 0.44 * set_down
		)
		elbows[i].rotation = Vector3(
			side * (0.149 + 0.27 * reach), 0, 0.08 + 1.56 * reach - 0.23 * set_down
		)
		wrists[i].rotation = Vector3(
			-side * 0.12 * reach, side * 1.12 * beat, -0.39 * reach + 0.12 * set_down
		)
		_digits[i].rotation.z = 0.932 - 0.806 * reach
		_digits[i].scale.x = 1.0 - 0.17 * reach
		for j in 3:
			var part := _plates[3 * i + j]
			part.position.y = [0.036, -0.034, -0.119][j] + (1 - j) * 0.013 * beat
			part.rotation.y = side * (j - 1) * 0.145 * beat
		var gem := _keys[i]
		var light := _beat(gesture, 0.33, 0.68, 1.33, 1.62)
		if _in_combat:
			light = maxf(light, channel * 0.69)
		var was_lit := gem.visible
		gem.visible = light > 0.01 and lead and not _dead
		if gem.visible:
			var palm: Transform3D = sockets[i].transform * elbows[i].transform * wrists[i].transform
			gem.position = palm * (Vector3.DOWN * 0.05) + Vector3.UP * (0.162 + light * 0.062)
			gem.position.x += 0.16 * set_down
			gem.rotation.y = PI * 0.25 if calm else PI * 0.25 + 0.485 * sin(_t * 2.91)
			gem.scale = Vector3.ONE * light
			if not was_lit and gem.is_inside_tree():
				gem.reset_physics_interpolation()


func _build_cloak_rest() -> void:
	_cut(
		[
			Vector3(0.143, 0.701, 0),
			Vector3(0.103, 0.697, 0.101),
			Vector3(0, 0.709, 0.145),
			Vector3(-0.141, 0.71, 0.139),
			Vector3(-0.159, 0.71, 0)
		],
		[
			Vector3(0.199, 0.34, 0),
			Vector3(0.177, 0.23, 0.176),
			Vector3(0, 0.224, 0.23),
			Vector3(-0.174, 0.226, 0.183),
			Vector3(-0.218, 0.235, 0)
		]
	)


func _trimmed(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var l := d.lerp(a, 0.037)
	var r := c.lerp(b, 0.037)
	fabric.pleat(a, b, r, l, GREEN)
	fabric.panel(l, r, c, d, HEM)


func _weave() -> void:
	var top := fabric.top
	var hem := fabric.hem
	# Split pine tabard. Its two gold steps echo the cowl.
	for s: int in [-1, 1]:
		var inner := top[0] + Vector3(0.013, 0, s * 0.009)
		var foot := hem[0] + Vector3(0.021, 0, s * 0.046)
		# Multiple short, vertical risers. The inlay tracks the same hem
		# vertices through turns without coplanar faces on the dyed panels.
		var path: Array[Vector3] = [foot]
		var fractions := [0.0, 0.30, 0.30, 0.62, 0.62, 1.0]
		for k in range(1, 5):
			var p := foot.lerp(hem[s], fractions[k])
			p.y = lerpf(foot.y, hem[s].y, [0.0, 0.0, 0.47, 0.47, 1.0][k])
			path.append(p)
		path.append(hem[s])
		var push := Vector3.RIGHT * 0.006
		for k in 5:
			var a := inner.lerp(top[s], fractions[k])
			var b := inner.lerp(top[s], fractions[k + 1])
			var c := path[k + 1]
			var d := path[k]
			if k % 2:
				fabric.triangle(a, c, d, GREEN)
			else:
				fabric.panel(a, b, c, d, GREEN)
			var edge := (c - d).normalized()
			var trim := Vector3.UP * 0.017 if k % 2 == 0 else Vector3(0, 0, s * 0.016)
			d += push - edge * 0.006
			c += push + edge * 0.006
			fabric.panel(d, c, c + trim, d + trim, HEM)
		var strip := Vector3(0, 0, 0.014 * s)
		fabric.panel(inner + push, inner + strip + push, foot + strip + push, foot + push, HEM)
		# Two tails part over a dark lining at the rear. The lower edge
		# and the piping share vertices with the green cloth on both sides.
		var back := 3 * s
		var selvedge := top[4].lerp(top[back], 0.114)
		var corner := hem[4].lerp(hem[back], 0.245) + Vector3.DOWN * 0.018
		var lap := selvedge.lerp(top[back], 0.113)
		var base := corner.lerp(hem[back], 0.122)
		fabric.panel(top[4], selvedge, corner, hem[4] + Vector3.DOWN * 0.018, Cut.NIGHT)
		fabric.panel(selvedge, lap, base, corner, HEM)
		_trimmed(lap, top[back], hem[back], base)
		_trimmed(top[back], top[2 * s], hem[2 * s], hem[back])
		_trimmed(top[2 * s], top[s], hem[s], hem[2 * s])
	# Two short mantles fall over the arms. The lower one parts at the pin.
	var neck := [
		Vector3(0.152, 0.754, 0),
		Vector3(0.121, 0.753, 0.119),
		Vector3(0, 0.755, 0.161),
		Vector3(-0.125, 0.768, 0.121),
		Vector3(-0.166, 0.762, 0)
	]
	var mantle := [
		Vector3(0.238, 0.621, 0),
		Vector3(0.19, 0.584, 0.184),
		Vector3(0, 0.602, 0.325),
		Vector3(-0.183, 0.584, 0.184),
		Vector3(-0.25, 0.554, 0)
	]
	var lower := [
		Vector3(0.237, 0.624, 0),
		Vector3(0.179, 0.485, 0.171),
		Vector3(0, 0.548, 0.268),
		Vector3(-0.158, 0.553, 0.156),
		Vector3(-0.23, 0.482, 0)
	]
	for s: int in [-1, 1]:
		var flip := Vector3(1, 1, s)
		for i in 4:
			var j := i + 1
			var a: Vector3 = neck[i] * flip
			var b: Vector3 = neck[j] * flip
			var c := fabric.vertex(j * s, 0.22, mantle[j] * flip)
			var d := fabric.vertex(i * s, 0.22, mantle[i] * flip)
			var e := fabric.vertex(j * s, 0.36, lower[j] * flip)
			var f := fabric.vertex(i * s, 0.36, lower[i] * flip)
			fabric.border(a, b, c, d, BONE, HEM)
			fabric.panel(
				a * Vector3(0.97, 0.965, 0.98),
				b * Vector3(0.97, 0.965, 0.98),
				e,
				f,
				BONE.darkened(0.19)
			)
	fabric.end(self, neck[4], fabric.vertex(4, 0.22, mantle[4]))
