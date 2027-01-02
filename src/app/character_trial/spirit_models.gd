extends RefCounted
## Model space is +X forward, feet at zero. Mesh pivots are at the real
## shoulder, hock, jaw, wing root and tail joints.
const Cut := preload("facet_mesh.gd")
const Kind := preload("spirit_host.gd")
const FOX := 6
const INK := Color("#172338")
const BONE := Color("#FFF3D1")
const GOLD := Color("#F7B654")
const FUR := [
	"#147A86",
	"#8153AA",
	"#4667C7",
	"#C97A32",
	"#512D8F",
	"#475EAE",
	"#E4D9C6",
	"#843EDD",
	"#BC194D"
]
const LIGHT := [
	"#50FFDB",
	"#F1ABFF",
	"#94FAFF",
	"#FFE79C",
	"#FA83FF",
	"#70F9FF",
	"#41E9FF",
	"#53FFFA",
	"#FFB633"
]
const DARK := [
	"#173858",
	"#3D2454",
	"#232E68",
	"#413344",
	"#291A52",
	"#283465",
	"#4A527C",
	"#2E1852",
	"#470E39"
]


static func assemble(r) -> void:
	r.fur = Color(FUR[r.kind])
	r.light = Color(LIGHT[r.kind])
	r.dark = Color(DARK[r.kind])
	match r.kind:
		Kind.SPIDER:
			_spider(r)
		Kind.MOTH:
			_moth(r)
		Kind.SHADE:
			_shade(r)
		Kind.SENTINEL:
			_sentinel(r)
		_:
			_animal(r)


static func _animal(r) -> void:
	var ram: bool = r.kind == Kind.RAM
	var cat: bool = r.kind == Kind.CAT
	var fox: bool = r.kind == FOX
	var coat: Color = r.fur
	var light: Color = r.light
	var dark: Color = r.dark
	var mane := coat.lightened(0.16)
	var chest := 0.29 if ram else (0.193 if cat else 0.228)
	var b := Cut.new()
	b.sweep(
		[
			Vector3(-0.49, 0.011, 0),
			Vector3(-0.34, 0.02, 0),
			Vector3(-0.14, 0.04, 0),
			Vector3(0.18, 0.045, 0),
			Vector3(0.33, 0.073, 0),
			Vector3(0.44, 0.12, 0)
		],
		[
			0.099,
			Vector2(0.188, 0.155),
			Vector2(0.147, 0.13),
			Vector2(chest, 0.187),
			Vector2(chest, 0.207),
			0.119
		],
		coat,
		0.10,
		10
	)
	b.sweep(
		[Vector3(0.18, 0.10, 0), Vector3(0.29, 0.176, 0), Vector3(0.38, 0.20, 0)],
		[0.21, 0.217, 0.143],
		mane
	)
	for side: float in [-1, 1]:
		# Broad ruff under the swept crest. Keep the legs free at full stride.
		var tuft := 0.118 if cat else 0.25
		var cheek := Vector3(0.284, 0.177, side * 0.145)
		for j in 3:
			var start := cheek + Vector3(-j * 0.068, 0.063 - j * 0.059, 0)
			var tip := start + Vector3(-tuft, 0.101 - 0.062 * j, side * (0.09 + 0.023 * j))
			b.sweep(
				[start, start.lerp(tip, 0.43) + Vector3.UP * 0.026, tip],
				[0.088, Vector2(0.084, 0.059), 0.003],
				mane.lerp(dark, j * 0.32),
				0.035,
				6
			)
		for i in 3:
			var pos := Vector3(0.32 - i * 0.099, 0.15 - i * 0.02, side * (0.17 - i * 0.01))
			b.sweep(
				[
					pos,
					pos + Vector3(-0.10, 0.077, side * 0.033),
					pos + Vector3(-tuft, 0.11, side * 0.068)
				],
				[0.073, Vector2(0.051, 0.044), 0.002],
				light if i == 0 else mane,
				0.6 if i == 0 else 0.0,
				5
			)
		b.sweep(
			[
				Vector3(-0.39, 0.03, side * 0.14),
				Vector3(-0.25, 0.10, side * 0.142),
				Vector3(-0.075, 0.075, side * 0.124)
			],
			[0.005, 0.030, 0.002],
			light,
			1.3,
			5
		)
	if r.kind == Kind.HOUND:
		for i in 5:
			var root := Vector3(0.35 - i * 0.102, 0.22, 0)
			b.sweep(
				[
					root,
					root + Vector3(-0.109, 0.152, 0),
					root + Vector3(-0.314, 0.208 - i * 0.021, 0)
				],
				[0.124, 0.08, 0.003],
				r.light if i % 2 == 0 else r.fur,
				0.36,
				6
			)
	_binding(b, Vector3(0.423, -0.035, 0), 0.85 if cat else 1.0)
	r.body = b.finish(r, "Spine", Vector3.UP * 0.49)
	if ram:
		var fleece := Cut.new()
		for i in 8:
			var a := TAU * i / 8
			fleece.gem(
				Vector3(0.22, 0.076 + cos(a) * 0.239, sin(a) * 0.202),
				Vector3(0.143, 0.14, 0.155),
				Color("#B29AE6"),
				0.08,
				7
			)
		fleece.finish(r.body, "Fleece")
	var h := Cut.new()
	h.sweep(
		[
			Vector3(-0.16, 0, 0),
			Vector3(0, 0.047, 0),
			Vector3(0.165, 0.03, 0),
			Vector3(0.245, -0.014, 0)
		],
		[0.13, Vector2(0.215, 0.22), Vector2(0.179, 0.192), Vector2(0.091, 0.116)],
		coat,
		0.14,
		10
	)
	h.sweep(
		[
			Vector3(0.126, -0.018, 0),
			Vector3(0.245, -0.042, 0),
			Vector3(0.352 if not cat else 0.293, -0.126 if ram else -0.035, 0)
		],
		[Vector2(0.129, 0.152), Vector2(0.098, 0.112), Vector2(0.061, 0.074)],
		BONE if fox or ram else mane
	)
	h.gem(
		Vector3(0.34 if not cat else 0.295, -0.138 if ram else -0.022, 0),
		Vector3(0.059, 0.058, 0.087),
		INK
	)
	for side: float in [-1, 1]:
		var ear := Vector3(0, 0.17, side * 0.128)
		if ram:
			var curve := []
			var diam := []
			for j in 15:
				var a := 0.38 + j * 0.387
				var radius := 0.239 - j * 0.009
				curve.append(
					Vector3(
						-0.027 + cos(a) * radius,
						0.065 + sin(a) * radius,
						side * (0.178 + j * 0.011)
					)
				)
				diam.append(0.093 - 0.085 * pow(float(j) / 14.0, 2.1))
			h.sweep(curve.slice(0, 9), diam.slice(0, 9), GOLD, 0.22, 8, Vector3.BACK)
			h.sweep(
				curve.slice(8),
				diam.slice(8).map(func(x): return x * 1.04),
				light,
				1.0,
				8,
				Vector3.BACK
			)
		else:
			var tip := (
				ear
				+ Vector3(
					-0.177 if not cat else -0.085,
					0.314 if fox else (0.132 if cat else 0.225),
					side * 0.095
				)
			)
			h.sweep(
				[ear, ear.lerp(tip, 0.45), tip],
				[Vector2(0.099, 0.099), Vector2(0.078, 0.069), 0.003],
				dark if fox else coat,
				0.0,
				6,
				Vector3.RIGHT
			)
			h.sweep(
				[
					ear + Vector3(0.071, 0.013, 0),
					ear.lerp(tip, 0.43) + Vector3.RIGHT * 0.068,
					tip + Vector3.RIGHT * 0.006
				],
				[0.032, 0.044, 0.002],
				light,
				0.78,
				5,
				Vector3.RIGHT
			)
		h.sweep(
			[
				Vector3(0.241, 0.063, side * 0.083),
				Vector3(0.18, 0.072, side * 0.156),
				Vector3(0.055, 0.133, side * 0.224)
			],
			[0.029, Vector2(0.073, 0.045), 0.004],
			INK
		)
		h.sweep(
			[
				Vector3(0.246, 0.054, side * 0.103),
				Vector3(0.2, 0.064, side * 0.166),
				Vector3(0.123, 0.105, side * 0.194)
			],
			[0.009, 0.037, 0.003],
			light,
			2.1,
			6
		)
		if cat:
			h.sweep(
				[Vector3(0.248, -0.078, side * 0.083), Vector3(0.298, -0.211, side * 0.078)],
				[0.044, 0.002],
				BONE,
				0.65
			)
	h.gem(Vector3(0.124, 0.213, 0), Vector3(0.083, 0.053, 0.055), light, 1.45, 4)
	r.head = h.finish(r.body, "Brow", Vector3(0.401, 0.172, 0))
	var jaw := Cut.new()
	jaw.sweep(
		[Vector3.ZERO, Vector3(0.105, -0.014, 0), Vector3(0.176, 0.016, 0)],
		[0.059, Vector2(0.047, 0.083), 0.028],
		dark
	)
	r.jaw = jaw.finish(r.head, "Jaw", Vector3(0.126, -0.157 if ram else -0.138, 0))
	for i in 4:
		var front := i < 2
		var side := 1.0 if i % 2 == 0 else -1.0
		_leg(
			r,
			i,
			Vector3(0.239 if front else -0.302, 0.005, side * 0.124),
			0.101 if front else 0.114
		)
	for i in 2 if fox else 1:
		_tail(
			r,
			i,
			0.29 if cat else (0.085 if ram else 0.199),
			0.044 if cat else (0.056 if ram else 0.102)
		)


## A small crescent and drop gem tie the pack to the caster's crown.
## Model this in the existing torso mesh to keep the joint and draw counts fixed.
static func _binding(mesh: Cut, at: Vector3, size: float) -> void:
	var path := []
	var widths := []
	for i in 9:
		var a := lerpf(-2.04, 2.04, i / 8.0)
		path.append(at + Vector3(0, -cos(a), sin(a)) * 0.093 * size)
		widths.append((0.004 + 0.027 * sin(PI * i / 8.0)) * size)
	mesh.sweep(path, widths, Color("#E7A449"), 0.12, 5, Vector3.RIGHT)
	mesh.gem(
		at + Vector3.DOWN * 0.143 * size,
		Vector3(0.038, 0.066, 0.042) * size,
		Color("#45CDFC"),
		0.85,
		4
	)


static func _leg(r, i: int, hip: Vector3, w: float) -> void:
	var upper := Cut.new()
	var lower := Cut.new()
	var sentry: bool = r.kind == Kind.SENTINEL
	upper.sweep(
		[Vector3.UP * 0.073, Vector3.ZERO, Vector3.DOWN * 0.18, Vector3.DOWN * 0.269],
		[0.052, w, w * 0.90, w * 0.54],
		r.fur,
		0.04,
		7,
		Vector3.RIGHT
	)
	lower.sweep(
		[Vector3.UP * 0.025, Vector3.DOWN * 0.11, Vector3.DOWN * 0.239],
		[w * 0.64, w * 0.56, w * 0.43],
		r.dark,
		0.06,
		7,
		Vector3.RIGHT
	)
	lower.band(-0.142, w * 0.67, 0.053, GOLD if sentry else r.light, 0.38, 7)
	lower.band(-0.165, w * 0.68, 0.015, r.dark, 0.02, 7)
	var paws := Cut.new()
	var pad := w * (1.15 if sentry else 0.81)
	paws.sweep(
		[Vector3(-0.056, 0, 0), Vector3(0.035, 0.006, 0), Vector3(pad * 1.53, -0.013, 0)],
		[0.047, Vector2(0.068, pad), Vector2(0.033, pad * 0.63)],
		r.dark if not sentry else r.fur,
		0.15,
		7
	)
	if sentry:
		paws.sweep(
			[Vector3(-0.09, -0.026, 0), Vector3(0.07, -0.026, 0), Vector3(0.222, -0.028, 0)],
			[Vector2(0.031, 0.109), Vector2(0.04, 0.162), Vector2(0.027, 0.104)],
			INK,
			0,
			6
		)
	var leg := upper.finish(r.body, "Hip%d" % i, hip)
	var knee := lower.finish(leg, "Knee", Vector3.DOWN * 0.257)
	r.thighs.append(leg)
	r.shins.append(knee)
	r.paws.append(paws.finish(knee, "Foot", Vector3.DOWN * 0.235))


static func _tail(r, index: int, length: float, radius: float) -> void:
	var parent: Node3D = r.body
	for k in 3:
		var piece := Cut.new()
		var end := Vector3.LEFT * length
		var wide: float = radius * [0.81, 1.35, 1.04][k]
		piece.sweep(
			[Vector3.RIGHT * 0.028, end * 0.52, end],
			[wide * 0.78, wide, 0.002 if k == 2 else radius * 0.78],
			r.light if k == 2 else r.fur,
			0.93 if k == 2 else 0.11,
			7
		)
		if r.kind in [FOX, Kind.WOLF, Kind.HOUND] and k != 2:
			for side: float in [-1, 1]:
				var cut := Vector3(0.0, wide * 0.51, wide * side * 0.42)
				piece.sweep(
					[cut, end * 0.59 + cut * 1.3, end * 1.28 + cut + Vector3.UP * wide],
					[wide * 0.38, wide * 0.54, 0.002],
					r.fur.lerp(r.light, 0.22 + 0.14 * k),
					0.09,
					5
				)
		var start := Vector3(-0.40, 0.10, 0.072 * (1 - index * 2)) if k == 0 else end
		parent = piece.finish(parent, "Tail%d" % index, start)
		r.tails.append(parent)


static func _moth(r) -> void:
	var thorax := Cut.new()
	thorax.sweep(
		[
			Vector3(-0.49, 0.12, 0),
			Vector3(-0.14, 0, 0),
			Vector3(0.19, 0, 0),
			Vector3(0.32, 0.045, 0)
		],
		[0.012, 0.077, 0.118, 0.038],
		INK
	)
	thorax.gem(Vector3(0.075, 0.09, 0), Vector3(0.166, 0.123, 0.091), r.light, 1.8, 5)
	for side: float in [-1, 1]:
		thorax.sweep(
			[
				Vector3(0.241, 0.04, side * 0.04),
				Vector3(0.36, 0.129, side * 0.085),
				Vector3(0.425, 0.16, side * 0.205)
			],
			[0.026, 0.018, 0.003],
			GOLD,
			0.74,
			5
		)
	_binding(thorax, Vector3(0.226, -0.056, 0), 0.67)
	r.body = thorax.finish(r, "Thorax")
	for side: float in [-1, 1]:
		var wing := Cut.new()
		for back in 2:
			var shape := [
				Vector2(0, 0),
				Vector2(0.34, 0.18),
				Vector2(0.57, 0.57),
				Vector2(0.606, 0.911),
				Vector2(0.26, 0.822),
				Vector2(0.019, 0.726),
				Vector2(-0.13, 0.38)
			]
			var mid := Vector3(0.185, 0.123, side * 0.398)
			if back:
				shape = [
					Vector2(-0.05, 0),
					Vector2(-0.03, 0.66),
					Vector2(-0.204, 0.77),
					Vector2(-0.31, 0.56),
					Vector2(-0.774, 0.61),
					Vector2(-0.46, 0.326),
					Vector2(-0.26, 0.14)
				]
				mid = Vector3(-0.201, 0.057, side * 0.394)
			for k in shape.size():
				var a := Vector3(shape[k].x, 0.08 * shape[k].y, side * shape[k].y)
				var b := Vector3(shape[k - 1].x, 0.08 * shape[k - 1].y, side * shape[k - 1].y)
				var col: Color = r.fur.lerp(r.light, 0.10 + 0.12 * (k % 3))
				wing.face(mid, a, b, col, 0.35)
				wing.face(mid, b, a, col, 0.35)
				wing.sweep([a, b], [0.016, 0.01], r.light if k in [3, 4, 5] else r.dark, 0.54, 4)
				wing.sweep([mid, a], [0.018, 0.003], r.light, 0.63, 4)
			wing.gem(mid + Vector3.UP * 0.009, Vector3(0.116, 0.043, 0.155), r.dark, 0.1, 6)
			wing.gem(mid + Vector3.UP * 0.04, Vector3(0.049, 0.046, 0.094), BONE, 1.25, 4)
		r.wings.append(wing.finish(r.body, "Wing%d" % r.wings.size(), Vector3(0, 0, side * 0.055)))


static func _shade(r) -> void:
	var c := Cut.new()
	c.sweep(
		[
			Vector3(0, 0.33, 0),
			Vector3(0, 0.18, 0),
			Vector3(-0.046, -0.01, 0),
			Vector3(-0.18, -0.19, 0)
		],
		[0.023, 0.20, 0.265, 0.15],
		r.fur,
		0.30,
		9,
		Vector3.BACK
	)
	c.sweep(
		[Vector3(0.095, 0.03, 0), Vector3(0.222, 0.014, 0), Vector3(0.232, -0.071, 0)],
		[0.203, Vector2(0.151, 0.188), 0.077],
		INK,
		0,
		8,
		Vector3.BACK
	)
	c.gem(Vector3(0.16, -0.211, 0), Vector3(0.08, 0.14, 0.065), r.light, 1.1, 4)
	for side: float in [-1, 1]:
		c.sweep(
			[
				Vector3(0.236, 0.009, side * 0.033),
				Vector3(0.258, 0.04, side * 0.099),
				Vector3(0.213, 0.076, side * 0.143)
			],
			[0.009, 0.04, 0.006],
			r.light,
			2.1,
			5
		)
		c.sweep(
			[
				Vector3(0, 0.115, side * 0.135),
				Vector3(-0.107, 0.21, side * 0.19),
				Vector3(-0.3, 0.36, side * 0.232)
			],
			[0.091, 0.064, 0.003],
			r.light,
			0.67,
			6
		)
	c.sweep(
		[Vector3(0.21, 0.113, 0), Vector3(0.285, 0.026, 0), Vector3(0.266, -0.134, 0)],
		[0.032, Vector2(0.042, 0.078), 0.003],
		BONE,
		0.03,
		5
	)
	_binding(c, Vector3(0.188, -0.139, 0), 0.92)
	r.body = c.finish(r, "Cowl")
	for k in 3:
		var arm := Cut.new()
		var z := (k - 1) * 0.126
		arm.sweep(
			[
				Vector3.ZERO,
				Vector3(-0.25, -0.123, z * 0.58),
				Vector3(-0.48, -0.114, z * 0.98),
				Vector3(-0.75 - (0.22 if k == 1 else 0.0), 0.114, z * 1.35)
			],
			[0.099, Vector2(0.104, 0.077), 0.071, 0.003],
			r.light if k == 1 else r.fur,
			0.67,
			6
		)
		r.wings.append(arm.finish(r.body, "Ribbon%d" % k, Vector3(-0.098, -0.091, z)))


static func _sentinel(r) -> void:
	var core := Cut.new()
	core.sweep(
		[Vector3.DOWN * 0.17, Vector3.UP * 0.08, Vector3.UP * 0.244, Vector3.UP * 0.34],
		[0.113, Vector2(0.248, 0.375), Vector2(0.223, 0.361), 0.122],
		r.dark,
		0.1,
		8,
		Vector3.RIGHT
	)
	core.gem(Vector3(0.232, 0.076, 0), Vector3(0.11, 0.184, 0.147), GOLD, 0.45, 4)
	core.gem(Vector3(0.311, 0.076, 0), Vector3(0.072, 0.128, 0.082), Color("#59FFE3"), 1.7, 4)
	# Hinged cuirass, keystone and a heavy waist set the guardian apart from the beasts.
	core.band(-0.108, 0.242, 0.116, INK, 0.0, 8)
	core.band(-0.067, 0.248, 0.048, r.fur, 0.03, 8)
	for s: float in [-1, 1]:
		core.sweep(
			[
				Vector3(0.18, 0.29, 0.226 * s),
				Vector3(0.21, 0.118, 0.185 * s),
				Vector3(0.23, -0.031, 0.052 * s)
			],
			[0.064, 0.079, 0.046],
			r.fur,
			0.035,
			5
		)
	_binding(core, Vector3(0.282, -0.092, 0), 0.79)
	r.body = core.finish(r, "Heart", Vector3.UP * 0.49)
	var helm := Cut.new()
	helm.band(0.11, 0.208, 0.29, INK, 0.05, 8)
	helm.band(0.22, 0.265, 0.115, r.fur, 0.03, 8)
	helm.band(0.178, 0.263, 0.039, GOLD, 0.11, 8)
	helm.band(0.285, 0.197, 0.057, r.dark, 0.04, 8)
	helm.sweep(
		[Vector3(0.207, 0.144, -0.112), Vector3(0.226, 0.122, 0), Vector3(0.207, 0.144, 0.112)],
		[0.013, 0.031, 0.013],
		Color("#68EDFF"),
		1.5,
		6
	)
	for i in 5:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		helm.sweep(
			[
				ray * 0.166 + Vector3.UP * 0.241,
				ray * 0.21 + Vector3.UP * 0.314,
				ray * 0.227 + Vector3.UP * (0.462 if i == 0 else 0.37)
			],
			[0.077, 0.066, 0.003],
			GOLD if i == 0 else r.fur,
			0.05,
			5
		)
	helm.gem(Vector3(0.213, 0.238, 0), Vector3(0.082, 0.174, 0.093), GOLD, 0.41, 4)
	for side: float in [-1, 1]:
		helm.sweep(
			[
				Vector3(0.191, 0.098, side * 0.026),
				Vector3(0.184, 0.133, side * 0.097),
				Vector3(0.134, 0.15, side * 0.154)
			],
			[0.021, 0.036, 0.009],
			Color("#89FFF0"),
			1.84,
			5
		)
		helm.sweep(
			[
				Vector3(-0.04, 0.166, side * 0.15),
				Vector3(-0.093, 0.293, side * 0.283),
				Vector3(-0.068, 0.37, side * 0.319),
				Vector3(0.051, 0.432, side * 0.283)
			],
			[0.092, 0.075, 0.036, 0.002],
			GOLD,
			0.35,
			6
		)
		var fist := Cut.new()
		fist.gem(Vector3.ZERO, Vector3(0.241, 0.24, 0.201), r.fur, 0.1, 6)
		fist.band(-0.148, 0.116, 0.26, r.dark)
		fist.band(-0.226, 0.175, 0.057, r.light, 1.17, 8)
		fist.band(-0.393, 0.216, 0.291, r.fur, 0.05, 7)
		fist.band(-0.293, 0.227, 0.065, GOLD, 0.08, 7)
		fist.band(-0.547, 0.19, 0.068, INK, 0, 7)
		fist.gem(
			Vector3(0.04, -0.388, side * 0.202),
			Vector3(0.069, 0.085, 0.033),
			Color("#61DBFF"),
			0.64,
			4
		)
		fist.sweep(
			[Vector3(-0.138, 0.085, 0), Vector3(0.033, 0.091, 0), Vector3(0.19, 0.082, 0)],
			[0.114, Vector2(0.159, 0.224), 0.046],
			GOLD,
			0.02,
			5
		)
		fist.band(-0.493, 0.225, 0.092, GOLD, 0.072, 7)
		r.wings.append(
			fist.finish(r.body, "Gauntlet%d" % r.wings.size(), Vector3(0, 0.223, side * 0.463))
		)
		_leg(r, r.thighs.size(), Vector3(0, 0, side * 0.141), 0.128)
	r.head = helm.finish(r.body, "Crown", Vector3(0.035, 0.306, 0))


static func _spider(r) -> void:
	var shell := Cut.new()
	shell.gem(Vector3(-0.13, 0.123, 0), Vector3(0.39, 0.302, 0.321), r.fur, 0.26, 9)
	shell.gem(Vector3(-0.141, 0.344, 0), Vector3(0.217, 0.116, 0.16), r.light, 1.3, 5)
	shell.gem(Vector3(0.21, 0.031, 0), Vector3(0.234, 0.197, 0.228), r.dark, 0.1, 8)
	for s: float in [-1, 1]:
		shell.gem(Vector3(0.36, 0.088, s * 0.081), Vector3(0.077, 0.076, 0.059), r.light, 1.8, 6)
		shell.sweep(
			[
				Vector3(0.29, -0.005, s * 0.081),
				Vector3(0.434, -0.079, s * 0.091),
				Vector3(0.433, -0.17, s * 0.046)
			],
			[0.063, 0.042, 0.005],
			BONE,
			0.18,
			6
		)
	_binding(shell, Vector3(0.146, 0.276, 0), 0.89)
	for side: float in [-1, 1]:
		shell.gem(
			Vector3(-0.24, 0.311, 0.134 * side),
			Vector3(0.095, 0.169, 0.103),
			r.fur.lerp(r.dark, 0.37),
			0.10,
			4
		)
	r.body = shell.finish(r, "Brood")
	for side: float in [-1, 1]:
		for i in 4:
			var root := Vector3(0.16 - 0.11 * i, 0.018, side * 0.125)
			var knee := Vector3((1.5 - i) * 0.167, 0.201, side * 0.286)
			var end := Vector3(knee.x * 1.41, -0.30, side * (0.47 - 0.031 * absf(1.5 - i)))
			var leg := Cut.new()
			leg.sweep(
				[Vector3.ZERO, knee, knee.lerp(end, 0.41), end],
				[0.054, 0.081, 0.052, 0.007],
				r.fur,
				0.15,
				6
			)
			leg.gem(knee, Vector3.ONE * 0.078, r.light, 0.65, 5)
			r.wings.append(leg.finish(r.body, "Stride%d" % r.wings.size(), root))
