## Shared cut stone, ward marks and broken gold orbits for the Glyph Mason.
## The same stepped arch runs over the hood, gauntlets, plinths and familiars.
extends "res://src/app/character_trial/facet_mesh.gd"

const BASALT := Color("#35303A")
const SHADE := Color("#1C1825")
const PINE := Color("#193E39")
const JADE := Color("#31574D")
const BONE := Color("#F3E2CF")
const GOLD := Color("#E0A449")
const OCHRE := Color("#A86B2E")
const MINT := Color("#6FF9CB")
const FOAM := Color("#C7FFEB")
const BLUE := Color("#56DEFF")
const FIRE := Color("#FF6746")
const TWILIGHT := Color("#9C89FF")


func line(a: Vector3, b: Vector3, width: float, dye: Color, glow := 0.0) -> void:
	var r := width * 0.5
	var margin := a.direction_to(b) * r * 0.73
	sweep([a - margin, b + margin], [r, r], dye, glow, 4)


func mark(
	at: Vector3, up: Vector3, across: Vector3, width: float, dye := MINT, glow := 1.0
) -> void:
	for s: float in [-1, 1]:
		var edge := across * s
		var knee := at + 0.5 * (edge + up)
		line(at + edge, at + edge + up * 0.5, width, dye, glow)
		line(at + edge + up * 0.5, knee, width, dye, glow)
		line(knee, knee + 0.5 * up, width, dye, glow)
		line(knee + 0.5 * up, at + up, width, dye, glow)


func orbit(
	at: Vector3,
	normal: Vector3,
	radius: float,
	width: float,
	dye: Color,
	glow := 0.0,
	start := 0.0,
	span := TAU,
	n := 12
) -> void:
	var pole := normal.normalized()
	var axis := Vector3.RIGHT if absf(pole.x) < 0.96 else Vector3.UP
	var arm := axis.slide(pole).normalized()
	var path := []
	var sizes := []
	for i in n + 1:
		var ray := arm.rotated(pole, start + span * float(i) / n)
		path.append(at + radius * ray)
		var taper := 0.26 if span < TAU and (i == 0 or i == n) else 1.0
		sizes.append(Vector2(0.65, 1) * width * taper * 0.5)
	sweep(path, sizes, dye, glow, 4, pole)


## A bevelled floating keystone. The top has a gold shoulder and a mint inset.
func key(at: Vector3, radius: float, height: float, dye := BONE, n := 4) -> void:
	var h := Vector3.UP * height
	sweep(
		[at - h, at - h * 0.23, at + h * 0.21, at + h * 0.88],
		[radius * 0.12, radius, radius * 0.96, radius * 0.46],
		dye,
		0.0,
		n,
		Vector3.RIGHT
	)
	sweep(
		[at + 0.11 * h, at + 0.26 * h],
		[radius * 1.005, radius * 0.96],
		GOLD,
		0.08,
		n,
		Vector3.RIGHT
	)
	gem(at + h * 0.89, Vector3(radius * 0.37, height * 0.19, radius * 0.37), MINT, 0.8, n)


## Four separate cut stones support a floating focus. Open gaps keep the light visible.
func plinth(pedestal := 1.0) -> void:
	band(0.051, 0.453, 0.10, SHADE, 0, 8)
	band(0.112, 0.428, 0.053, OCHRE, 0.04, 8)
	band(0.16, 0.382, 0.092, PINE, 0.0, 8)
	band(0.214, 0.312, 0.032, MINT, 0.76, 8)
	band(0.236, 0.296, 0.041, BASALT, 0.0, 8)
	orbit(Vector3.UP * 0.26, Vector3.UP, 0.211, 0.033, GOLD, 0.22, 0, TAU, 8)
	for i in 4:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5)
		var a := arm * 0.462 + Vector3.UP * 0.023
		var b := arm * 0.412 + Vector3.UP * (0.214 * pedestal)
		var c := arm * 0.373 + Vector3.UP * (0.317 * pedestal)
		sweep([a, b], [Vector2(0.146, 0.165), Vector2(0.097, 0.137)], BASALT, 0, 4, arm)
		sweep([b, c], [Vector2(0.112, 0.155), Vector2(0.068, 0.084)], BONE, 0, 4, arm)
		sweep(
			[b, b + (c - b) * 0.25], [Vector2(0.119, 0.16), Vector2(0.11, 0.15)], GOLD, 0.09, 4, arm
		)
		gem(a + Vector3.UP * 0.105 + arm * 0.096, Vector3(0.035, 0.061, 0.035), MINT, 0.84, 4)


## A faceted sphere with latitude rings rather than a mechanical disc.
## Keep all parts in this mesh so the Splitter echo is an exact scaled copy.
func sphere(radius: float, glow := MINT) -> void:
	var rows := [-1.0, -0.83, -0.5, 0.0, 0.49, 0.82, 1.0]
	var colors := [PINE, Color("#12877E"), Color("#1BCFB0"), glow, FOAM, BONE]
	var prev := PackedVector3Array()
	var centre := Vector3.UP * 0.055 * radius
	for k in rows.size():
		var height: float = rows[k]
		var d := sqrt(maxf(0, 1 - height * height))
		var row := PackedVector3Array()
		for i in 10:
			var a := (i + 0.5 * (k % 2)) * TAU / 10.0
			row.append(centre + Vector3(cos(a) * d, height, -sin(a) * d) * radius)
		if k > 0:
			for i in 10:
				var j := (i + 1) % 10
				var tint: Color = colors[k - 1]
				var shade := 0.06 if (i + k) % 2 == 0 else 0.13
				face(prev[i], prev[j], row[i], tint, 0.54)
				face(row[i], prev[j], row[j], tint.darkened(shade), 0.43)
		prev = row
	var slant := Vector3(0.49, 1, 0.65).normalized()
	orbit(centre, slant, radius * 1.25, radius * 0.117, GOLD, 0.23, 0.31, PI * 1.51, 12)
	orbit(
		centre,
		Vector3(-0.2, 1, -0.74),
		radius * 1.36,
		radius * 0.064,
		FOAM,
		0.82,
		PI * 1.1,
		PI * 1.35,
		10
	)
	for s: float in [-1, 1]:
		var at := centre + Vector3(1, -0.49, 0).normalized() * radius * 1.25 * s
		gem(at, Vector3(0.12, 0.25, 0.12) * radius, BONE, 0.11, 4)
		gem(at, Vector3(0.17, 0.115, 0.17) * radius, GOLD, 0.22, 4)
	gem(centre + Vector3.UP * radius * 1.34, Vector3(0.105, 0.225, 0.105) * radius, glow, 1.05, 4)


func ward_disc(y: float, radius: float, shade := PINE) -> void:
	var p := Vector3.UP * y
	band(y - 0.056, radius, 0.108, BASALT, 0, 8)
	band(y, radius * 0.925, 0.037, shade, 0, 8)
	orbit(p + Vector3.UP * 0.017, Vector3.UP, radius * 0.946, 0.043, GOLD, 0.12, 0, TAU, 8)
	orbit(p + Vector3.UP * 0.027, Vector3.UP, radius * 0.604, 0.026, MINT, 0.87, 0, TAU, 4)
	for i in 4:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.5 * i)
		var along := arm.cross(Vector3.UP)
		var edge := p + arm * radius * 0.63 + Vector3.UP * 0.034
		mark(edge, arm * radius * 0.21, along * radius * 0.14, 0.037, GOLD, 0.34)
		gem(
			p + arm * radius * 0.525 + Vector3.UP * 0.034,
			Vector3(0.052, 0.036, 0.052),
			FOAM,
			0.82,
			4
		)
