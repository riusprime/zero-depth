## Faceted hood, open crescent and divided violet over-robe for the Summoner.
extends "res://src/presentation/world_view/summoner_avatar.gd"

const Cut := preload("cut.gd")
const VELVET := Color("#512D58")
const SHADOW := Color("#371F40")
const SILK := Color("#633961")
const HEM_GOLD := Color("#E6A044")

var _bells: Array[Node3D] = []
var _cuffs: Array[Node3D] = []


func _tailor() -> void:
	hood.position = Vector3(0.016, EYE + 0.014 - HIP_Y, 0)
	_cowl()
	Cut.finish_cloth(self)
	_mantle()
	_fit(0.114)
	for s: float in [-1, 1]:
		_sleeve(s)
	moon = _halo().attach(self, torso, "Crescent")
	var gem := _diamond()
	stone = _jewel(gem, "Diamond")
	for i in 2:
		_echoes.append(_jewel(gem, "Echo%d" % i))


func _cowl() -> void:
	Cut.cowl(
		self,
		[
			[
				Vector3(0.239, 0.165, 0),
				Vector3(0.207, 0.052, 0.119),
				Vector3(0.18, -0.052, 0.14),
				Vector3(0.167, -0.117, 0.078),
				Vector3(0.17, -0.2, 0)
			],
			[
				Vector3(0.23, 0.18, 0),
				Vector3(0.214, 0.053, 0.131),
				Vector3(0.178, -0.06, 0.15),
				Vector3(0.162, -0.127, 0.076),
				Vector3(0.173, -0.213, 0)
			],
			[
				Vector3(-0.013, 0.371, 0),
				Vector3(0.024, 0.073, 0.193),
				Vector3(0.013, -0.026, 0.212),
				Vector3(0.017, -0.137, 0.118),
				Vector3(0.034, -0.19, 0)
			],
			[
				Vector3(-0.164, 0.134, 0),
				Vector3(-0.164, 0.053, 0.139),
				Vector3(-0.146, -0.062, 0.159),
				Vector3(-0.115, -0.135, 0.106),
				Vector3(-0.103, -0.166, 0)
			],
			[
				Vector3(-0.209, 0.069, 0),
				Vector3(-0.211, 0.027, 0.054),
				Vector3(-0.207, -0.025, 0.062),
				Vector3(-0.189, -0.091, 0.04),
				Vector3(-0.184, -0.106, 0)
			]
		],
		Vector3(0.166, -0.004, 0),
		Vector2(0.127, 0.05)
	)


func _mantle() -> void:
	var layers := Cut.new()
	layers.turn(
		[
			Vector4(0.47, 0.125, 0.148, 0),
			Vector4(0.682, 0.176, 0.194, 0),
			Vector4(0.763, 0.12, 0.131, 0)
		],
		[SHADOW, VELVET],
		8
	)
	var rings := []
	# A diamond capelet, with a single narrow gold inlay following its ridge.
	for row: Vector4 in [
		Vector4(0.625, 0.265, 0.298, 0.086),
		Vector4(0.649, 0.252, 0.293, 0.087),
		Vector4(0.661, 0.247, 0.286, 0.087),
		Vector4(0.775, 0.168, 0.185, 0.044),
		Vector4(0.794, 0.153, 0.162, 0.024)
	]:
		var ring := Cut.section(Vector4(row.x, row.y, row.z, 0), 8)
		for i in 8:
			ring[i].y -= row.w * (1.0 if i % 4 == 0 else (0.32 if i % 2 else 0.0))
		rings.append(ring)
	for i in range(1, rings.size()):
		var dye := cloak_color.darkened(0.18) if i == 1 or i == 4 else cloak_color
		if i == 3:
			layers.gather(rings[i], rings[i - 1], dye)
		else:
			layers.stitch(rings[i - 1], rings[i], Cut.GOLD if i == 2 else dye)
	layers.cap(rings[0], Vector3.UP, Cut.UNDER)
	layers.cap(rings[-1], Vector3.ZERO, cloak_color)
	layers.attach(self, torso, "VotiveMantle")


func _sleeve(s: float) -> void:
	var bell := _pivot(torso, Vector3(0, 0.631, 0.17 * s), "Invocation")
	_bells.append(bell)
	var silk := Cut.new()
	silk.turn(
		[
			Vector4(0.012, 0.05, 0.045, 0),
			Vector4(-0.134, 0.079, 0.071, 0),
			Vector4(-0.17, 0.085, 0.078, 0)
		],
		[VELVET, SILK],
		7
	)
	silk.attach(self, bell, "BellSleeve")
	var cuff := _pivot(bell, Vector3(0, -0.15, 0), "Elbow")
	_cuffs.append(cuff)
	var trim := Cut.new()
	trim.turn(
		[
			Vector4(0.032, 0.06, 0.058, 0),
			Vector4(-0.045, 0.077, 0.068, 0),
			Vector4(-0.071, 0.095, 0.08, 0),
			Vector4(-0.08, 0.09, 0.077, 0),
			Vector4(-0.124, 0.089, 0.076, 0),
			Vector4(-0.141, 0.078, 0.067, 0)
		],
		[VELVET, VELVET, SHADOW, HEM_GOLD, SHADOW],
		7
	)
	trim.attach(self, cuff, "VotiveCuff")
	var hand := _body_piece(cuff, Cut.glove(s), Vector3(0, -0.151, 0), Color.WHITE, true, "Palm")
	hand.material_override.vertex_color_is_srgb = true


func _animate(dt: float) -> void:
	super._animate(dt)
	moon.position.x += 0.101
	stone.position += Vector3(0.101, 0.052, 0)
	stone.scale *= Vector3(0.9, 1.36, 0.9)
	for i in _bells.size():
		var side := 2.0 * i - 1.0
		var sway := 0.0 if ViewPrefs.reduced_motion else sin(_t * 2.45 + side) * 0.022
		var cast := _lift * (0.9 + side * 0.1)
		_bells[i].rotation = Vector3(
			-side * (0.475 + 0.67 * cast + sway),
			-side * 0.14,
			-0.09 + cast * 0.92 + 0.44 * side * sin(_phase) * _walk - 0.48 * _dash
		)
		_cuffs[i].rotation = Vector3(
			0.274 * side, 0.28 * side * cast, 0.31 + cast * 0.79 + _walk * 0.22 + 0.77 * recall
		)


func _weave() -> void:
	var top := fabric.top
	var hem := fabric.hem
	var end: Array[Vector3] = []
	var waist: Array[Vector3] = []
	for i in CLOAK_SIDES:
		var s := Vector3(1 + 0.17 * _lift, 1, 1 + 0.37 * _lift)
		var p := hem[i] * s
		p.y += 0.036 * _lift
		if i % 2:
			p.x *= 1.15
			p.y += 0.016
		end.append(p)
		var mid := top[i].lerp(_spring_rest[i] + HIP, 0.47)
		waist.append(fabric.vertex(i, 0.47, mid))
		waist[i] *= Vector3(0.97, 1.0, 0.96 + 0.15 * _lift)
	for i in CLOAK_SIDES:
		var j := (i + 1) % CLOAK_SIDES
		# The two rear inlays pass through the waist. Subdivide the cloth
		# itself so the piping follows the fold in every pose.
		if i == 2 or i == 5:
			var side := 2 if i == 2 else 6
			var back := 3 if i == 2 else 5
			_seam(top[side], top[back], waist[back], waist[side])
			_seam(waist[side], waist[back], end[back], end[side])
			continue
		var dye := SHADOW if i == 7 or i == 0 else VELVET
		fabric.panel(top[i], top[j], waist[j], waist[i], dye.darkened(0.14))
		fabric.pleat(waist[i], waist[j], end[j], end[i], dye)
	for i in [1, 7]:
		var offset := Vector3.RIGHT * 0.006
		var a: Vector3 = top[0].lerp(top[i], 0.27) + offset
		var b: Vector3 = top[0].lerp(top[i], 0.56) + offset
		var c: Vector3 = end[0].lerp(end[i], 0.97) + offset
		var d: Vector3 = end[0].lerp(end[i], 0.48) + offset
		var p := a.lerp(b, 0.74)
		var q := d.lerp(c, 0.85)
		fabric.panel(a, p, q, d, VELVET)
		fabric.panel(p, b, c, q, HEM_GOLD)
	_stole(end[0])
	fabric.end(self, top[4], end[4])


func _seam(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var l := a.lerp(b, 0.756)
	var r := a.lerp(b, 0.807)
	var u := d.lerp(c, 0.756)
	var v := d.lerp(c, 0.807)
	fabric.pleat(a, l, u, d, VELVET)
	fabric.panel(l, r, v, u, HEM_GOLD)
	fabric.panel(r, b, c, v, VELVET)


func _stole(low: Vector3) -> void:
	var head := Vector3(0.139, 0.664, 0)
	var end := low + Vector3(0.041, 0.082, 0)
	var tip := end - Vector3.UP * 0.084
	var up := Vector3.UP * 0.042
	var right := Vector3.BACK
	for side: float in [-1, 1]:
		var edge := end + right * 0.065 * side
		var bevel := end + right * 0.034 * side
		var outer := head + right * 0.044 * side
		fabric.panel(head, outer, edge, end + up, cloak_color)
		fabric.triangle(end + up, edge, bevel, cloak_color)
		fabric.panel(edge, tip, end - up, bevel, cloak_color)
		fabric.triangle(end + up, bevel, end - up, HEM_GOLD)


func _halo() -> RefCounted:
	var ring := Cut.new()
	# Outer and inner edges are independent. The unbroken gold lip tapers to a point.
	for side: float in [-1, 1]:
		var previous := []
		for row: Vector4 in [
			Vector4(0, -0.293, 0, -0.19),
			Vector4(0.196, -0.23, 0.148, -0.147),
			Vector4(0.359, -0.10, 0.256, -0.087),
			Vector4(0.375, 0.084, 0.292, 0.071),
			Vector4(0.327, 0.179, 0.267, 0.168),
			Vector4(0.242, 0.323, 0.214, 0.311),
			Vector4(0.113, 0.415, 0.113, 0.415)
		]:
			var a := Vector3(0, row.y, row.x * side)
			var b := Vector3(0, row.w, row.z * side)
			var dx := Vector3.RIGHT * a.distance_to(b) * 0.51
			var shoulder := a.lerp(b, 0.62)
			var section := [
				a + dx,
				shoulder + dx * 1.09,
				b + dx * 0.61,
				b - dx * 0.61,
				shoulder - dx * 1.09,
				a - dx
			]
			if not previous.is_empty():
				var centre := Cut.middle(section).lerp(Cut.middle(previous), 0.5)
				for k in section.size():
					var j := (k + 1) % section.size()
					var dye := HEM_GOLD if k in [1, 2, 3] else cloak_color
					ring.quad(previous[k], previous[j], section[j], section[k], centre, dye)
			previous = section
	return ring
