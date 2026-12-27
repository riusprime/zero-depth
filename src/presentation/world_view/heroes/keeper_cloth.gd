extends RefCounted
## Broad shoulder diamond over a second, rotated set of points. The back is
## always lifted just enough for the inner layer to be legible from the camera.
const NECK := [
	Vector3(0.201, 0.731, 0),
	Vector3(0.143, 0.747, 0.14),
	Vector3(0, 0.782, 0.178),
	Vector3(-0.112, 0.792, 0.146),
	Vector3(-0.188, 0.793, 0),
	Vector3(-0.112, 0.792, -0.146),
	Vector3(0, 0.782, -0.178),
	Vector3(0.143, 0.747, -0.14)
]
# At rest the poncho is a single low diamond with both hands underneath.
# The shorter lining unfurls only on a cast or when the wind catches it.
const REST := [
	Vector3(0.302, 0.294, 0),
	Vector3(0.196, 0.395, 0.278),
	Vector3(0.0, 0.442, 0.477),
	Vector3(-0.233, 0.396, 0.25),
	Vector3(-0.412, 0.312, 0),
	Vector3(-0.233, 0.396, -0.25),
	Vector3(0.0, 0.442, -0.477),
	Vector3(0.196, 0.395, -0.278)
]
const INSIDE := [
	Vector3(.246, .265, 0),
	Vector3(.127, .366, .216),
	Vector3(-.052, .368, .355),
	Vector3(-.224, .29, .238),
	Vector3(-.351, .253, 0),
	Vector3(-.224, .29, -.238),
	Vector3(-.052, .368, -.355),
	Vector3(.127, .366, -.216)
]
const TIPS := [
	Vector3(0.331, 0.308, 0),
	Vector3(0.209, 0.398, 0.281),
	Vector3(0.016, 0.379, 0.491),
	Vector3(-0.281, 0.424, 0.251),
	Vector3(-0.528, 0.452, 0),
	Vector3(-0.281, 0.424, -0.251),
	Vector3(0.016, 0.379, -0.491),
	Vector3(0.209, 0.398, -0.281)
]
const LINING := [
	Vector3(0.239, 0.345, 0),
	Vector3(0.226, 0.202, 0.239),
	Vector3(-0.101, 0.327, 0.382),
	Vector3(-0.296, 0.163, 0.302),
	Vector3(-0.488, 0.229, 0),
	Vector3(-0.276, 0.161, -0.297),
	Vector3(-0.044, 0.329, -0.342),
	Vector3(0.225, 0.191, -0.231)
]


static func sew(actor, cage, dye: Color, under: Color, cast: float, dash: float) -> void:
	var opening: float = maxf(cast, maxf(0.45 * actor._walk, dash))
	var outer := []
	var inner := []
	var collar := []
	var shoulder := []
	var lit := ArtLayers.has(ArtLayers.ACTORS)
	for i in 8:
		var trail: float = [0.0, 0.14, 0.45, 0.83, 1.0, 0.83, 0.45, 0.14][i]
		var lift: float = [0.103, 0.198, 0.007, 0.0, 0, 0, 0, 0][i] * cast
		var wind := Vector3(-0.092, 0.085, 0) * (cast + 0.29 * dash) * trail
		var point: Vector3 = (
			cage.vertex(i, 0.74, REST[i].lerp(TIPS[i], opening)) + wind + Vector3.UP * lift
		)
		if i == 1:
			point.x += 0.037 * cast
		if lit:
			# One ridge per broad facet. It lifts when the casting hand
			# reaches and follows the original springs on a turn or dash.
			var ridge: Vector3 = NECK[i].lerp(point, 0.30 if i % 2 == 0 else 0.34)
			var slope := Vector3(ridge.x, 0, ridge.z).normalized()
			shoulder.append(ridge + slope * (0.027 if i % 2 == 0 else 0.002))
		outer.append(point)
		var lining: Vector3 = cage.vertex(i, 1.0, INSIDE[i].lerp(LINING[i], opening))
		lining += wind * 0.88 + Vector3.UP * lift * 0.071
		inner.append(lining)
		collar.append(NECK[i] * Vector3(0.78, 0.94, 0.78))
	for i in 8:
		var j := (i + 1) % 8
		var fold := dye.lerp(under, 0.483 if i % 2 == 0 else 0.206)
		cage.panel(collar[i], collar[j], inner[j], inner[i], fold.darkened(0.127 * (1.0 - opening)))
		var felt := dye.lerp(under, 0.217 if i in [1, 3, 5] else 0.0)
		if lit:
			var inside := felt * Color("#BEB8CB")
			cage.panel(NECK[i], NECK[j], shoulder[j], shoulder[i], inside)
			cage.panel(shoulder[i], shoulder[j], outer[j], outer[i], felt)
		else:
			cage.panel(NECK[i], NECK[j], outer[j], outer[i], felt)
	# The rune rests on the long, lower facet. Extend that plane to neck
	# height so the new shoulder ridge doesn't clip the top of its glyph.
	var nape: Vector3 = NECK[4]
	if lit:
		nape = (shoulder[4] - outer[4] * 0.30) / 0.70
	cage.end(actor, nape, outer[4])
