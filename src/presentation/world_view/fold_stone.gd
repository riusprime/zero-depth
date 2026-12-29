extends "res://src/presentation/world_view/device_forge.gd"
## Worker-built geometry. Cover, suspended citadels and cut ledges share the same
## basalt and light leaks. UV.x stores emitted light, UV.y the polished fraction.
const BASALT := preload("fold_basalt.gdshader")
const LAVA := Color("#A749FF")
const CUT := Color("#7866A4")
const SLATE := Color("#433765")
const GLASS := Color("#2A194C")
const PALE := Color("#D8AFFF")

var random := RandomNumberGenerator.new()
var _phase := 0.0


func _init() -> void:
	super()
	random.seed = 31873


static func program(faded: bool) -> Shader:
	if not faded:
		return BASALT
	return FxTextures.shader(BASALT.code.replace("// COVER_FADE", "ALPHA = 0.3;"))


static func material(faded: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = program(faded)
	mat.set_shader_parameter(&"patina", STONE)
	return mat


## Skew an angular crown across a tilted waist. Every facet has its own normal,
## including the narrow glassy edge which catches the light from below.
func shard(at: Vector3, size: Vector3, turn: Basis, dye: Color, glow := 0.08, count := 6) -> void:
	var foot := PackedVector3Array()
	var bulge := PackedVector3Array()
	var lip := PackedVector3Array()
	var top := PackedVector3Array()
	var slope := random.randf_range(-0.2, 0.2)
	var lean := random.randf_range(-0.21, 0.21)
	var cut := random.randf_range(0.28, 0.68)
	var middle := random.randf_range(0.24, 0.65)
	for s in count:
		var theta := (-s + random.randf_range(-0.15, 0.15)) * TAU / count
		var point := Vector3(cos(theta), 0, sin(theta)) * random.randf_range(0.41, 0.53)
		var upper := Vector3(lean, 0.84 + slope * point.x, -lean * 0.4) + point * cut
		foot.append(at + turn * (size * (point * 0.7)))
		bulge.append(at + turn * (size * (point + Y * middle)))
		lip.append(at + turn * (size * (upper + point * 0.08 - Y * 0.035)))
		top.append(at + turn * (size * upper))
	_paint(dye, 0.04, 0.3)
	_join(foot, bulge)
	_paint(dye.lerp(CUT, 0.12), glow * 0.65, 0.64)
	_join(bulge, lip)
	_paint(dye.lerp(PALE, 0.61), glow + 0.25, 0.82)
	_join(lip, top)
	_paint(dye.lerp(CUT, 0.22), glow, 0.37)
	_caps(foot, top)


func _paint(dye: Color, glow: float, gloss: float) -> void:
	_tool.set_color(dye.srgb_to_linear())
	_tool.set_uv(Vector2(glow, -_phase if _phase > 0 else gloss))


## Four main faces and a thin chamfer. Cheaper than a fully beveled
## block for stairs and the distant inverted spires.
func pillar(at: Vector3, size: Vector3, turn: Basis, dye: Color, glow := 0.14) -> void:
	var foot := PackedVector3Array()
	var lip := PackedVector3Array()
	var top := PackedVector3Array()
	var cut := minf(0.05, minf(size.y * 0.22, minf(size.x, size.z) * 0.14))
	for dir: Vector3 in [X + Z, X - Z, -X - Z, -X + Z]:
		var radius := size * dir * 0.5
		foot.append(at + turn * (radius - Y * (size.y * 0.5)))
		lip.append(at + turn * (radius + Y * (size.y * 0.5 - cut)))
		top.append(at + turn * (radius - dir * cut + Y * (size.y * 0.5)))
	_paint(dye, glow * 0.22, 0.25)
	_join(foot, lip)
	_paint(dye.lerp(PALE, 0.67), glow * 1.3, 0.54)
	_join(lip, top)
	_paint(dye.lerp(CUT, 0.26), glow * 0.45, 0.44)
	_caps(foot, top)


## Two sheared halves of one column share a buried seam. Its crown has a
## warm side facing the fissure and a worn outer face facing the room.
func _split(pos: Vector3, size: Vector3, turn: Basis, dye: Color) -> void:
	var skew := random.randf_range(-0.09, 0.09)
	var drift := random.randf_range(-0.05, 0.05)
	var axis := 1.0 if random.randf() < 0.5 else -1.0
	var offset := PackedFloat32Array([-0.04, 0.10, -0.07, 0.03])
	var wide := PackedFloat32Array([0.025, 0.055, 0.033, 0.080])
	var height := PackedFloat32Array([0.00, 0.29 + skew, 0.56 - drift, 0.78 + skew * 0.89])
	for sign_x: float in [-1.0, 1.0]:
		var shoulder := random.randf_range(0.72 if sign_x != axis else 0.91, 1.0)
		var lower := PackedVector3Array()
		var foot := PackedVector3Array()
		for layer in 4:
			var half := wide[layer]
			var slab := offset[layer] * axis + drift
			var left := slab + half * sign_x
			var y := height[layer]
			var y_outer := shoulder if layer == 3 else y
			var span := 0.39 + skew * sign_x if layer == 3 else random.randf_range(0.44, 0.50)
			var far := 0.40 + drift * axis if layer == 3 else 0.47
			var ring := PackedVector3Array(
				[
					Vector3(span * sign_x, y_outer, sign_x * 0.25),
					Vector3(0.46 * sign_x, y_outer * 0.93, -sign_x * 0.24),
					Vector3(0.34 * sign_x, y_outer * 0.86, -sign_x * far),
					Vector3(left - sign_x * skew, y * 0.92, -sign_x * far),
					Vector3(left + sign_x * skew, y, sign_x * far),
					Vector3(0.34 * sign_x, y_outer, sign_x * far)
				]
			)
			for i in ring.size():
				ring[i] = pos + turn * (ring[i] * size)
			if layer == 0:
				foot = ring
			else:
				for i in ring.size():
					var j := (i + 1) % ring.size()
					if i == 3:
						_paint(Color("#9137FF"), 0.75 + 0.18 * layer, 0.4)
					else:
						_paint(dye.lerp(GLASS, 0.12 * layer), 0.06, 0.47)
					_tri(lower[i], lower[j], ring[i])
					_tri(lower[j], ring[j], ring[i])
			lower = ring
		var lip := lower.duplicate()
		for i in lip.size():
			var away := turn * (X * sign_x * size.x * 0.28 + Y * size.y * 0.83)
			lip[i] = lower[i].lerp(pos + away, 0.10) + Y * 0.028
		_paint(dye.lerp(PALE, 0.5), 0.24, 0.66)
		_join(lower, lip)
		_paint(dye.lerp(CUT, 0.4), 0.11, 0.41)
		_caps(foot, lip)
	var first := PackedVector3Array()
	var prev := PackedVector3Array()
	for layer in 4:
		var y := height[layer] * 0.915
		var half := wide[layer] * 1.19
		var shift := offset[layer] * axis + drift
		var core := PackedVector3Array()
		for dir: Vector3 in [X + Z, X - Z, -X - Z, -X + Z]:
			var x := shift + half * dir.x + skew * dir.z * 0.94
			var p := Vector3(x, y * (0.96 + 0.04 * dir.z), dir.z * (0.395 if layer == 3 else 0.442))
			core.append(pos + turn * (p * size))
		if layer == 0:
			first = core
		else:
			_paint(LAVA.lerp(PALE, 0.12 * layer), 1.8 + 0.42 * layer, 0.34)
			_join(prev, core)
		prev = core
	_paint(LAVA.lerp(PALE, 0.45), 2.45, 0.34)
	_caps(first, prev)
	if size.y >= 1.15:
		for i in 2:
			var side := 1.0 if i == 0 else -1.0
			var x := (drift + skew * side * 0.45) * size.x
			var at := pos + turn * (X * x + Z * (size.z * side * 0.16)) + Y * size.y * 0.915
			var scale_m := minf(0.17, size.y * 0.09) * (1.0 if i == 0 else 0.60)
			_phase = 1.0 + random.randf_range(0.0, TAU)
			shard(at, Vector3.ONE * scale_m, turn * Basis(X, -0.5 * side), CUT, 1.23, 5)
			_phase = 0.0


## A different silhouette for each real collision footprint. The cut blocks
## fill the footprint. A tilted coursing and chipped apron break their outline.
func obstacle(wall: Array) -> Array:
	var center := SimPlane.to_3d(wall[0])
	var ext: Vector2 = wall[1]
	var height := StageDresser.cover_top(wall[4], wall[5], StageDresser.SLAB_HEIGHT)
	if wall[5] > 0.0:
		height = minf(height, wall[5])
	var turn := Basis(Y, wall[2])
	if ext.y > ext.x:
		ext = Vector2(ext.y, ext.x)
		turn *= Basis(Y, PI * 0.5)
	var count := maxi(1, roundi(ext.x * 2.0 / random.randf_range(1.0, 1.65)))
	var span := 2.0 * ext.x / count
	var seam := random.randi_range(0, count - 1)
	var raw := random.randf() < 0.28 and ext.y > 0.53
	var split := random.randf() < 0.42 and ext.y > 0.28 and height > 0.80
	for col in count:
		var x := (col + 0.5) * span - ext.x
		var pos := center + turn * X * x
		var h := height * (1.0 if col == seam else random.randf_range(0.56, 0.92))
		var depth := ext.y * random.randf_range(1.62, 1.99)
		var dye := SLATE.lerp(CUT, random.randf_range(0.0, 0.4))
		if split and col == seam:
			_split(pos, Vector3(span, h, depth), turn, dye)
		elif raw:
			pillar(pos + Y * h * 0.2, Vector3(span, h * 0.4, depth), turn, GLASS)
			shard(pos, Vector3(span, h * 1.06, depth), turn, dye, 0.18)
		else:
			var rot := turn * Basis(X, random.randf_range(-0.078, 0.078))
			pillar(pos + Y * h * 0.5, Vector3(span * 0.98, h, depth), rot, dye, 0.25)
			if col == seam and h > 1.0:
				# A stepped sliver of underlying light in the fractured face.
				for side: int in [-1, 1]:
					var anchor := pos + Y * h * 0.49
					var inner := anchor + rot * (X * span * 0.16 + Z * depth * 0.5 * side)
					pillar(inner, Vector3(0.042, h * 0.67, 0.04), rot, LAVA, 2.4)
					pillar(
						inner + Y * 0.13 - rot * X * 0.11,
						Vector3(0.21, 0.045, 0.04),
						rot,
						PALE,
						0.81
					)
		for side: int in [-1, 1]:
			var size := minf(minf(span * 0.86, ext.y * 1.10), 0.85)
			var off := X * (span * random.randf_range(-0.18, 0.18))
			var base := pos + turn * (off + Z * side * (ext.y - size * 0.265))
			var rock := Vector3(size, h * random.randf_range(0.31, 0.86), size)
			var tilt := turn * Basis(X, side * random.randf_range(-0.10, 0.10))
			shard(base, rock, tilt, SLATE.lerp(CUT, 0.38), 0.17)
			var chips := side * size * 0.31
			shard(base + turn * (X * chips + Z * chips), rock * 0.42, turn, GLASS)
	return pack()


## Tumble broken basalt off the underside. The ledge's highest vertex stays
## below the real ground. Normalized x span is one metre.
func ledge() -> Array:
	pillar(-Y * 0.47, Vector3(1.02, 0.93, 0.84), Basis.IDENTITY, SLATE)
	var inverted := Basis(X, PI)
	shard(-Y * 0.45, Vector3(1.18, 1.74, 0.89), inverted, GLASS, 0.44)
	shard(X * 0.31 - Y * 0.24 + Z * 0.33, Vector3(0.44, 1.43, 0.54), inverted, SLATE)
	pillar(-X * 0.26 - Y * 0.69 + Z * 0.32, Vector3(0.32, 1.13, 0.38), inverted, CUT)
	pillar(-X * 0.068 - Y * 0.71 + Z * 0.397, Vector3(0.043, 0.57, 0.043), inverted, LAVA, 4.1)
	return pack()


## A group detached from the rim. Its apex and all drifting chips are
## deliberately beneath the playable surface, even on the tallest scale.
func driftstone() -> Array:
	var down := Basis(X, PI + 0.1) * Basis(Z, -0.21)
	shard(-Y * 0.25, Vector3(1.86, 4.93, 1.65), down, GLASS, 0.27, 5)
	shard(-X * 0.47 - Y * 1.38, Vector3(1.58, 2.92, 1.65), down * Basis(X, 0.34), SLATE, 0.52, 5)
	shard(X * 0.57 - Y * 1.12, Vector3(1.14, 4.35, 1.09), down * Basis(Z, 0.37), SLATE, 0.41, 5)
	pillar(-Y * 1.54 - Z * 0.28, Vector3(1.07, 2.65, 1.25), down, GLASS, 0.29)
	pillar(-Y * 1.47 + X * 0.72, Vector3(0.13, 1.92, 0.46), down, LAVA, 4.3)
	for i in 5:
		var theta := TAU * i / 5
		var point := Vector3(cos(theta) * 1.68, random.randf_range(-4.3, -1.02), sin(theta) * 1.39)
		var rot := Basis(Y, theta) * Basis(X, PI * 0.7)
		var size := Vector3(0.42, 0.79, 0.46) * random.randf_range(0.56, 1.45)
		_phase = 1.0 + i
		shard(point, size, rot, SLATE, 0.61, 4)
		_phase = 0.0
	return pack()


## A broad, tapered veil of light behind a handful of hanging columns.
func updraft() -> Array:
	var foot := PackedVector3Array()
	for layer: Vector2 in [
		Vector2(1.32, -8.0), Vector2(1.68, -5.9), Vector2(1.3, -2.0), Vector2(0.62, 0)
	]:
		var crown := PackedVector3Array()
		for i in 12:
			var a := -TAU * i / 12
			crown.append(Vector3(cos(a) * layer.x, layer.y, sin(a) * layer.x))
		if not foot.is_empty():
			_join(foot, crown)
		foot = crown
	return pack()


## Remains of the inverted city, complete with broken stairways suspended
## above the lower spires. A luminous breach sits in the middle.
func city() -> Array:
	var inverted := Basis(X, PI)
	pillar(-Y * 0.5, Vector3(3.55, 0.76, 2.8), Basis.IDENTITY, SLATE)
	pillar(-Y * 2.65, Vector3(1.16, 4.93, 1.1), inverted, LAVA, 3.2)
	pillar(-Y * 5.41, Vector3(0.79, 0.21, 0.77), inverted, PALE, 3.4)
	for i in 12:
		var a := i * TAU / 12
		var foot := Vector3(cos(a) * 1.42, 0.0, sin(a) * 1.1)
		var h := random.randf_range(1.54, 6.84)
		var breadth := random.randf_range(0.44, 0.77)
		var dye := SLATE.lerp(GLASS, random.randf())
		pillar(foot - Y * (h * 0.5), Vector3(breadth, h, breadth), inverted, dye, 0.41)
		if i % 3 == 0:
			var end := foot - Y * (h + 0.38)
			pillar(end, Vector3(0.22, 0.58, 0.22), inverted, CUT, 0.47)
			pillar(end - Y * 0.39, Vector3(0.19, 0.05, 0.19), inverted, PALE, 2.7)
	shard(Vector3(-0.76, -0.26, 0.08), Vector3(1.97, 3.23, 1.9), inverted, SLATE, 0.43)
	for i in 19:
		if i == 14:
			continue
		var yaw := smoothstep(7.0, 12.0, float(i)) * PI * 0.48
		var corner := Vector3(1.84, -0.09, 0.0)
		var step := Vector3(minf(i, 9) * 0.36, -i * 0.145, -maxf(i - 9, 0) * 0.4)
		var drop := -Y * 0.56 + X * 0.3 if i > 14 else Vector3.ZERO
		pillar(corner + step + drop, Vector3(0.43, 0.22, 1.27), Basis(Y, yaw), SLATE, 0.48)
	return pack()


func island() -> Array:
	shard(Vector3.ZERO, Vector3(1.97, 3.38, 2.04), Basis(X, PI), SLATE, 0.74)
	shard(-X * 0.54, Vector3(0.86, 2.21, 0.97), Basis(X, PI + 0.21), GLASS, 0.31)
	shard(Z * 0.47, Vector3(0.73, 1.61, 0.81), Basis(X, PI - 0.16), CUT, 0.21)
	pillar(X * 0.36 - Y * 0.4, Vector3(0.61, 1.62, 0.46), Basis.IDENTITY, GLASS, 0.32)
	pillar(X * 0.33 + Z * 0.3 - Y * 0.4, Vector3(0.1, 1.35, 0.1), Basis.IDENTITY, LAVA, 3.3)
	return pack()


## Floating fractured columns. Tall slivers in the far field break up the
## rounded silhouettes of the larger rafts, with a bright horizon at each cut.
func spire() -> Array:
	var down := Basis(X, PI)
	var turn := down * Basis(Z, -0.07)
	pillar(-Y * 2.8, Vector3(1.1, 5.64, 0.95), turn, GLASS, 0.39)
	pillar(Y * 0.04, Vector3(1.09, 0.074, 0.96), turn, PALE, 1.4)
	pillar(Y * 0.41, Vector3(1.07, 0.57, 0.91), Basis(Z, 0.14), SLATE, 0.52)
	pillar(-Y * 2.14 + X * 0.58, Vector3(0.38, 5.02, 0.37), down, SLATE, 0.45)
	shard(-Y * 0.37 - Z * 0.29, Vector3(1.54, 4.36, 1.32), down, GLASS, 0.25, 4)
	pillar(-Y * 3.21 + X * 0.77, Vector3(0.081, 2.45, 0.082), turn, LAVA, 3.9)
	return pack()


func fracture() -> Array:
	var turn := Basis(X, PI - 0.37) * Basis(Z, 0.17)
	shard(-Y * 0.2, Vector3(2.51, 2.03, 1.76), turn, GLASS, 0.16, 5)
	shard(-Y * 0.56 + X * 0.71, Vector3(1.13, 1.85, 1.47), turn, SLATE, 0.38, 5)
	shard(-Y * 0.85 - X * 1.02, Vector3(0.93, 1.34, 0.91), turn, SLATE, 0.57, 5)
	shard(X * 0.08 + Y * 0.26, Vector3(1.74, 0.94, 1.63), turn, CUT, 0.22, 4)
	shard(-Y * 1.01 + X * 1.58, Vector3(0.49, 0.73, 0.58), turn, SLATE, 0.11, 5)
	shard(-Y * 1.33 - X * 1.53, Vector3(0.21, 0.31, 0.32), turn, LAVA, 1.4, 4)
	return pack()


## A stationary local mesh per fragment. Grouping by cell lets the vertex shader
## carry every fragment for the whole floor in one draw.
func tide() -> Array:
	for i in 168:
		var dust := i >= 34
		var r := random.randf_range(0.016, 0.041) if dust else random.randf_range(0.09, 0.46)
		_tool.set_color(Color.WHITE)
		_tool.set_uv(Vector2(random.randf(), float(dust)))
		var top := Y * random.randf_range(0.76, 2.1) * r
		var bottom := -Y * 0.31 * r + X * 0.43 * r
		var rim := PackedVector3Array()
		for k in 4:
			rim.append(X.rotated(Y, k * PI * 0.5) * random.randf_range(0.76, 1.0) * r)
		for k in 4:
			var j := (k + 1) % 4
			_tri(rim[k], rim[j], top)
			_tri(rim[j], rim[k], bottom)
	return pack()
