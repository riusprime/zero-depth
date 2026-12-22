extends "workbench.gd"
## Hanging Market. Rolled cloth, tassels, glazed stone and blown glass.
const CLAY := Color("#b34d33")
const SAFFRON := Color("#ef8f38")
const TEAL := Color("#1b8289")
const TURQUOISE := Color("#4cdecd")
const OXBLOOD := Color("#8d263e")
const INDIGO := Color("#3d5292")
const LINEN := Color("#ffe4aa")


func _trader(y: float, dyed: Color, scarf: Color) -> void:
	var p := Vector3(0, y, 0)
	(
		solid
		. turn(
			[
				Vector4(0, 0.237, 0.254, 0),
				Vector4(0.074, 0.24, 0.267, 0),
				Vector4(0.154, 0.179, 0.201, 0),
				Vector4(0.203, 0.181, 0.2, 0),
				Vector4(0.354, 0.213, 0.247, 0.016),
				Vector4(0.41, 0.182, 0.189, 0.028),
			],
			[scarf, dyed, BRASS, dyed, LINEN],
			10,
			0.71,
			p
		)
	)
	solid.bulb(p + Vector3(0.055, 0.489, 0), Vector3(0.174, 0.168, 0.178), SLATE)
	eyes(p + Vector3(0.191, 0.51, 0), 0.149)
	var wrap := p + Vector3(0.03, 0.595, 0)
	solid.bulb(wrap, Vector3(0.222, 0.129, 0.231), dyed)
	for i in 2:
		var across := Vector3(0.184, 0.061 - 0.12 * i, 0)
		var up := Vector3(0, 0, 0.198 - 0.02 * i)
		solid.loop(wrap + Vector3.UP * 0.049 * i, across, up, 0.055, LINEN if i == 0 else scarf)
	solid.badge(wrap + Vector3(0.242, 0.024, 0), 0.054, 0.089, LIP, 0.024)
	solid.badge(wrap + Vector3(0.26, 0.024, 0), 0.031, 0.056, dyed, 0.016)


func carpet_rider() -> void:
	joint(&"body", Z, true)
	_trader(0.378, OXBLOOD, SAFFRON)
	for s in [-1, 1]:
		var shoulder := Vector3(0, 0.704, 0.22 * s)
		var palm := Vector3(0.304, 0.462, 0.237 * s)
		solid.taper(shoulder, palm, 0.128, 0.079, OXBLOOD)
		solid.bulb(palm, Vector3.ONE * 0.09, SLATE, 8)
		solid.pin(palm, Vector3(0.403, 0.426, 0.257 * s), 0.036, BRASS)
		solid.bulb(Vector3(-0.109, 0.415, s * 0.173), Vector3(0.228, 0.115, 0.135), SLATE)
	joint(&"carpet", Vector3(0, 0.294, 0))
	var stitches := [-0.38, -0.34, -0.289, -0.248, 0.248, 0.289, 0.34, 0.38]
	var dyes := [LIP, OXBLOOD, LINEN, TEAL, LINEN, OXBLOOD, LIP]
	for i in dyes.size():
		var strips := []
		for x in [-0.618, -0.5, -0.209, 0.159, 0.35, 0.472]:
			var y: float = x * x * 0.47
			(
				strips
				. append(
					[
						Vector3(x, y, stitches[i]),
						Vector3(x, y, stitches[i + 1]),
						Vector3(x, y - 0.034, stitches[i + 1]),
						Vector3(x, y - 0.034, stitches[i]),
					]
				)
			)
		solid.shell(strips, [dyes[i]])
		solid.pin(
			Vector3(0.461, 0.138, stitches[i]),
			Vector3(0.461, 0.138, stitches[i + 1]),
			0.086,
			dyes[i]
		)
	for s in [-1, 1]:
		solid.pin(Vector3(0.461, 0.138, s * 0.378), Vector3(0.461, 0.138, s * 0.406), 0.069, BRASS)
		solid.pin(
			Vector3(0.461, 0.138, s * 0.403), Vector3(0.461, 0.138, s * 0.422), 0.033, OXBLOOD
		)
	joint(&"fringe", Vector3(-0.619, 0.459, 0))
	for i in 9:
		var z := (i - 4) * 0.084
		solid.taper(
			Vector3(0, 0, z), Vector3(-0.153, 0.069 - 0.054 * (i % 2), z), 0.017, 0.029, LIP
		)
	joint(&"scarf", Vector3(-0.115, 0.954, 0))
	solid.leaf(Z, Vector3(-0.583, 0.148, 0.133), 0.088, SAFFRON)
	solid.leaf(Z, Vector3(-0.504, 0.11, -0.068), 0.072, OXBLOOD)


func glassblower() -> void:
	joint(&"body", Z, true)
	_trader(0.314, TEAL, TURQUOISE)
	var tank := Vector3(-0.239, 0.609, 0)
	solid.bulb(tank, Vector3(0.176, 0.281, 0.197), CLAY)
	solid.pin(tank + Vector3.UP * 0.218, tank + Vector3.UP * 0.311, 0.116, BRASS)
	for s in [-1, 1]:
		var palm := Vector3(0.347, 0.674, s * 0.072)
		solid.taper(Vector3(0, 0.634, s * 0.18), palm, 0.119, 0.062, TEAL)
		solid.bulb(palm, Vector3.ONE * 0.076, SLATE)
		var side := Vector3(0.155, 0.868, s * 0.148)
		solid.leaf(side, side + Vector3(-0.22, 0.318, s * 0.113), 0.064, TURQUOISE)
	var globe := Vector3(0.599, 0.715, 0)
	solid.pin(Vector3(0.169, 0.731, 0), globe, 0.035, LIP)
	joint(&"glass", globe, true)
	# Opaque nested bands give the read of curved glass without transparency sorting.
	(
		solid
		. turn(
			[
				Vector4(-0.26, 0.084, 0.084, 0),
				Vector4(-0.193, 0.192, 0.192, 0),
				Vector4(-0.131, 0.236, 0.236, 0),
				Vector4(0.003, 0.27, 0.27, 0),
				Vector4(0.159, 0.215, 0.215, 0),
				Vector4(0.219, 0.159, 0.159, 0),
				Vector4(0.258, 0.066, 0.066, 0),
			],
			[TURQUOISE, TEAL, INDIGO, TEAL, TURQUOISE, LINEN],
			14
		)
	)
	for i in 9:
		var at := Vector3(0.248, -0.072, 0).rotated(Vector3.UP, TAU * i / 9)
		glow.bulb(at, Vector3.ONE * 0.029, Color.WHITE, 6)
	glow.bulb(Vector3(0.13, 0.187, 0.13), Vector3(0.059, 0.04, 0.055), Color.WHITE, 8)
	boots(0.377, 0.133, OXBLOOD, CLAY, BRASS)
