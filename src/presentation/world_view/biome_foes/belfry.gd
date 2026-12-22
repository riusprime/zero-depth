extends "workbench.gd"
## Bells and bell metal. The heavy clapper, two little handbells and a long
## shepherd's hook make readable silhouettes even from behind.
const PATINA := Color("#337179")
const VIOLET := Color("#7253a7")
const SILVER := Color("#c7cfe8")
const MAIL := Color("#514d64")
const CLOTH := Color("#403053")
const RED := Color("#bc433c")


func _bell(at: Vector3, size: float) -> void:
	var rings := []
	for p in [
		Vector2(0, 1),
		Vector2(0.13, 1.02),
		Vector2(0.24, 0.81),
		Vector2(0.38, 0.74),
		Vector2(0.98, 0.53),
		Vector2(1.13, 0.46),
		Vector2(1.29, 0.22),
	]:
		var radius: float = p.y * size
		var rim := Cut.section(Vector4(p.x * size, radius, radius, 0), 12)
		for j in rim.size():
			rim[j] += at
		rings.append(rim)
	solid.shell(rings, [LIP, BRASS, BRONZE, BRASS, LIP, BRASS])
	solid.bulb(at, Vector3.ONE * size * 0.28, NIGHT, 8)
	glow.badge(at + Vector3(size * 0.704, size * 0.57, 0), size * 0.2, size * 0.29, Color.WHITE)


func _habit(tint: Color) -> void:
	(
		solid
		. turn(
			[
				Vector4(0.19, 0.257, 0.307, -0.07),
				Vector4(0.24, 0.268, 0.315, -0.07),
				Vector4(0.291, 0.257, 0.302, -0.068),
				Vector4(0.66, 0.149, 0.171, 0),
				Vector4(0.728, 0.168, 0.198, 0),
				Vector4(0.94, 0.22, 0.321, 0),
				Vector4(1.024, 0.168, 0.204, 0),
			],
			[BRONZE, BRASS, tint, BRASS, tint, MAIL],
			12,
			0.78
		)
	)
	solid.badge(Vector3(0.214, 0.899, 0), 0.115, 0.168, LIP, 0.044)
	glow.badge(Vector3(0.256, 0.899, 0), 0.055, 0.102, Color.WHITE)
	for s in [-1, 1]:
		var edge := Vector3(0.018, 0.953, 0.232 * s)
		solid.bulb(edge, Vector3(0.17, 0.126, 0.163), BRONZE)
		solid.bulb(edge + Vector3.UP * 0.04, Vector3(0.185, 0.127, 0.171), BRASS)


func bell_keeper() -> void:
	joint(&"body", Z, true)
	_habit(PATINA)
	solid.bulb(Vector3(0, 1.13, 0), Vector3(0.193, 0.186, 0.2), SLATE)
	_bell(Vector3(0, 1.173, 0), 0.243)
	eyes(Vector3(0.156, 1.115, 0), 0.155)
	solid.loop(Vector3(0, 1.507, 0), Vector3.BACK * 0.088, Vector3.UP * 0.097, 0.024, LIP)
	for s in [-1, 1]:
		joint(&"left" if s < 0 else &"right", Vector3(0, 0.895, 0.288 * s), true)
		var palm := Vector3(0.196, -0.159, 0.197 * s)
		solid.taper(Z, palm, 0.093, 0.128, PATINA)
		solid.bulb(palm, Vector3.ONE * 0.1, MAIL, 8)
		var bell := palm + Vector3(0.102, -0.31, s * 0.041)
		solid.pin(bell + Vector3.UP * 0.19, bell + Vector3.UP * 0.421, 0.037, BRONZE)
		_bell(bell, 0.19)
	boots(0.31, 0.153, NIGHT, SLATE, BRASS)


func chain_wraith() -> void:
	joint(&"body", Z, true)
	_habit(CLOTH)
	(
		solid
		. turn(
			[
				Vector4(0.97, 0.189, 0.215, 0),
				Vector4(1.15, 0.249, 0.247, 0),
				Vector4(1.297, 0.203, 0.185, -0.035),
				Vector4(1.45, 0.058, 0.069, -0.166),
				Vector4(1.496, 0.008, 0.01, -0.307),
			],
			[SLATE, CLOTH, VIOLET, CLOTH],
			10
		)
	)
	eyes(Vector3(0.213, 1.124, 0))
	for i in 7:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0)
		var end := Vector3(-0.174, 0.019 + 0.053 * (i % 3), 0) + ray * 0.28
		solid.taper(Vector3(-0.05, 0.31, 0) + ray * 0.189, end, 0.138, 0.004, VIOLET, 0.55)
	# Wrist and chain are on separate pivots. The cast stretches the hook arm
	# while the trailing links rise out of the robe with the other hand.
	joint(&"left", Vector3(0, 0.91, -0.293))
	solid.taper(Z, Vector3(0.057, -0.346, -0.136), 0.121, 0.089, CLOTH)
	var chain := Vector3(-0.41, 0, -0.912)
	for i in 6:
		var p := Vector3(0.056, -0.34 - 0.084 * sin(i * 0.85), -0.123) + i * chain * 0.101
		var short := Vector3.UP if i % 2 else chain.cross(Vector3.UP)
		solid.loop(p, chain * 0.083, short * 0.047, 0.019, SILVER, 8)
	joint(&"right", Vector3(0, 0.91, 0.293), true)
	var wrist := Vector3(0.213, -0.169, 0.113)
	solid.taper(Z, wrist, 0.107, 0.094, VIOLET)
	solid.bulb(wrist, Vector3.ONE * 0.112, MAIL)
	solid.pin(wrist, wrist + Vector3.RIGHT * 0.127, 0.069, BRASS)
	var point := wrist + Vector3.RIGHT * 0.127
	for i in 8:
		var u := i / 7.0
		var t := -PI * 0.5 + u * PI * 1.48
		var end := (
			wrist + Vector3(0.183 + cos(t) * 0.226, 0.027 + 0.053 * cos(t), 0.201 + 0.201 * sin(t))
		)
		solid.taper(point, end, 0.063 - 0.006 * i, 0.057 - 0.006 * i, SILVER)
		point = end
	glow.bulb(wrist + Vector3(0.088, 0, 0), Vector3.ONE * 0.076, Color.WHITE)
