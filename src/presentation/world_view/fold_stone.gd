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


## Violet spines grow out of the stone. The pale tip is one continuous
## gradient on each facet, so even the smallest chips keep a shaded root.
func _spine(at: Vector3, axis: Basis, h: float, w: float, tip: Color) -> void:
	var shoulder := h * random.randf_range(0.42, 0.65)
	var root := PackedVector3Array()
	var belt := PackedVector3Array()
	var top := at + axis * (Y * h + X * w * random.randf_range(-0.49, 0.49))
	for i in 5:
		var theta := -TAU * i / 5.0
		var rim := Vector3(cos(theta), 0.0, sin(theta)) * w
		root.append(at + axis * (rim * 0.54))
		belt.append(at + axis * (rim + Y * shoulder))
	for i in 5:
		var j := (i + 1) % 5
		var dye := Color("#7743A5").lerp(tip, random.randf_range(0.04, 0.38))
		_paint(dye.darkened(0.39), 0.12, 0.34)
		_tri(root[i], root[j], belt[i])
		_paint(dye.darkened(0.18), 0.14, 0.43)
		_tri(root[j], belt[j], belt[i])
		var normal := (belt[j] - belt[i]).cross(top - belt[i])
		_tool.set_normal(normal.normalized())
		_paint(dye.lerp(tip, 0.21), 0.54, 0.42)
		_tool.add_vertex(belt[i])
		_paint(tip, random.randf_range(1.38, 1.94), 0.27)
		_tool.add_vertex(top)
		_paint(dye.lightened(0.06), 0.31, 0.46)
		_tool.add_vertex(belt[j])


## A luminous upright crystal and several shorter, splayed purple facets.
## Local +Z points into the room. Tail chips stay low and close to the foot.
func geode(at: Vector3, frame: Basis, h: float, tall := false) -> void:
	var radius := h * 0.213
	var rise := h * (1.36 if tall else 1.0)
	var rose := Color("#FF319C").lerp(PALE, random.randf_range(0.0, 0.21))
	var lean := frame * Basis(X, 0.13) * Basis(Z, random.randf_range(-0.15, 0.15))
	_spine(at, lean, rise * 1.37, radius * 1.23, rose)
	for i in 4:
		var sign_x := -1.0 if i % 2 == 0 else 1.0
		var delta := Vector3(sign_x * 0.85, 0.0, 0.27 if i < 2 else 1.0) * radius
		var tilt := random.randf_range(0.39, 0.76)
		var rot := frame * Basis(Z, -sign_x * tilt) * Basis(X, 0.19 if i < 2 else 0.62)
		var size := random.randf_range(0.66, 1.04) * (rise if i < 2 else h * 0.46)
		var dye := Color("#EC59C8") if i == 1 else Color("#BD52EE")
		_spine(at + frame * delta, rot, size, radius * (0.9 if i < 2 else 0.71), dye)
	for i in 4:
		var dx := (-1.0 if i % 2 == 0 else 1.0) * random.randf_range(0.48, 0.98)
		var pos := at + frame * Vector3(dx * h, 0.0, radius * random.randf_range(0.21, 1.22))
		var size := h * random.randf_range(0.27, 0.44)
		var dye := CUT if i != 1 else Color("#BC77AE")
		shard(pos, Vector3(size, size * 0.78, size), frame, dye, 0.27, 4)


## A torn face has a tapering, recessed core with uneven dark banks.
func _fault(at: Vector3, frame: Basis, height: float, width: float) -> void:
	var elbow := random.randf_range(-0.14, 0.14)
	var points := [
		Vector2(0.17, 0.0),
		Vector2(-0.08, 0.18),
		Vector2(0.01, 0.39),
		Vector2(elbow, 0.53),
		Vector2(-0.06, 0.76),
		Vector2(0.04, 1.0)
	]
	var stone := PackedVector3Array()
	for i in points.size():
		var p: Vector2 = points[i]
		var at_y := at + frame * (X * (p.x * width) + Y * (p.y * height))
		var w := 0.017 if i in [0, 5] else random.randf_range(0.023, 0.061)
		var row := PackedVector3Array()
		for q: Vector2 in [
			Vector2(-1, 0), Vector2(-0.29, 0.024), Vector2(0.21, 0.021), Vector2(1, 0)
		]:
			row.append(at_y + frame * (X * (q.x * w) + Z * q.y))
		if i > 0:
			for k in 3:
				_paint(PALE if k == 1 else CUT, 1.34 if k == 1 else 0.18, 0.41)
				_tri(stone[k], stone[k + 1], row[k])
				_tri(stone[k + 1], row[k + 1], row[k])
		stone = row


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
				for side: int in [-1, 1]:
					var face := rot * Basis(Y, PI if side < 0 else 0.0)
					var foot := pos + Y * h * 0.5 - rot * Y * h * 0.5
					_fault(foot + face * Z * depth * 0.5, face, h - 0.05, span)
		for side: int in [-1, 1]:
			var size := minf(minf(span * 0.86, ext.y * 1.10), 0.85)
			var off := X * (span * random.randf_range(-0.18, 0.18))
			var base := pos + turn * (off + Z * side * (ext.y - size * 0.265))
			var rock := Vector3(size, h * random.randf_range(0.31, 0.86), size)
			var tilt := turn * Basis(X, side * random.randf_range(-0.10, 0.10))
			shard(base, rock, tilt, SLATE.lerp(CUT, 0.38), 0.17)
			var chips := side * size * 0.31
			shard(base + turn * (X * chips + Z * chips), rock * 0.42, turn, GLASS)
	# One fan on a visible corner. Bound the chips by the real footprint
	# even on the thin diagonal blockers in designed rooms.
	if height > 0.7 and ext.x > 0.41 and ext.y > 0.23:
		var side := 1.0 if (turn * Z).dot(X + Z) >= 0.0 else -1.0
		var face := turn * Basis(Y, PI if side < 0.0 else 0.0)
		var size := minf(0.56, minf(ext.x * 0.73, ext.y * 1.11))
		var off := random.randf_range(-0.38, 0.38) * ext.x
		var tall := height > 1.34 and ext.x > 0.78 and ext.y > 0.45
		geode(center + face * (X * off + Z * (ext.y - 0.015)), face, size, tall)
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
	pillar(-Y * 0.61, Vector3(3.55, 0.76, 2.8), Basis.IDENTITY, SLATE)
	for x in 4:
		for z in 3:
			var corner := x in [0, 3] and z in [0, 2]
			if corner and (x + z) % 3 == 2:
				continue
			var h := random.randf_range(0.12, 0.24)
			var slab := Vector3((x - 1.5) * 0.88, -0.225 + h * 0.5, (z - 1.0) * 0.91)
			var dye := SLATE.lerp(CUT, random.randf_range(0.2, 0.46))
			pillar(slab, Vector3(0.862, h, 0.889), Basis.IDENTITY, dye, 0.21)
	pillar(-Y * 2.65, Vector3(1.16, 4.93, 1.1), inverted, LAVA, 3.2)
	pillar(-Y * 5.41, Vector3(0.79, 0.21, 0.77), inverted, PALE, 3.4)
	for i in 12:
		var a := i * TAU / 12
		var foot := Vector3(cos(a) * 1.42, 0.0, sin(a) * 1.1)
		var h := random.randf_range(1.54, 5.86)
		var breadth := random.randf_range(0.44, 0.77)
		var dye := SLATE.lerp(GLASS, random.randf())
		pillar(foot - Y * (h * 0.5), Vector3(breadth, h, breadth), inverted, dye, 0.41)
		if i % 3 == 0:
			var end := foot - Y * (h + 0.38)
			pillar(end, Vector3(0.22, 0.58, 0.22), inverted, CUT, 0.47)
			pillar(end - Y * 0.39, Vector3(0.19, 0.05, 0.19), inverted, PALE, 2.7)
	shard(Vector3(-0.76, -0.26, 0.08), Vector3(1.97, 3.23, 1.9), inverted, SLATE, 0.43)
	var step := Vector3(1.84, -0.09, 0.0)
	for i in 20:
		var yaw := smoothstep(5.0, 13.0, float(i)) * PI * 0.48
		var frame := Basis(Y, yaw)
		if i not in [14, 15]:
			var loose := i > 15
			var drop := -Y * 0.52 + X * 0.23 if loose else Vector3.ZERO
			var rot := frame * Basis(X, -0.07 if loose else 0.0)
			pillar(step + drop, Vector3(0.39, 0.19, 1.18), rot, CUT, 0.49)
		step += frame.x * 0.383 - Y * 0.141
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


## A sheared boulder and a few of the pieces torn from its waist. The
## narrow core is a separate ring inside the rock, visible from every yaw.
func fracture() -> Array:
	var axis := Basis(Z, -0.31) * Basis(X, -0.45)
	var directions := PackedVector3Array()
	for i in 9:
		var theta := -TAU * i / 9
		var point := Vector3(cos(theta) * 1.13, 0.0, sin(theta))
		directions.append(point * random.randf_range(0.82, 1.22))
	var last := PackedVector3Array()
	var base := PackedVector3Array()
	for j in 7:
		var radius: float = [0.53, 0.86, 0.94, 0.965, 0.99, 0.89, 0.59][j]
		var y: float = [-1.56, -1.31, -0.80, -0.77, -0.73, -0.33, -0.13][j]
		var ring := PackedVector3Array()
		for i in directions.size():
			var p := directions[i] * radius
			if j in [2, 3, 4]:
				p.y = y + 0.072 * sin(4.0 * i) + 0.09 * p.x
			else:
				p.y = y + random.randf_range(-0.15, 0.15)
				p.x += random.randf_range(-0.15, 0.18)
			ring.append(axis * p)
		if j == 0:
			base = ring
		else:
			if j in [3, 4]:
				_paint(Color("#DC80FF"), 1.69, 0.33)
			else:
				_paint(SLATE.lerp(GLASS, 0.61 if j < 3 else 0.13), 0.11, 0.28 if j < 3 else 2.28)
			_join(last, ring)
		last = ring
	_paint(CUT, 0.19, 2.39)
	_caps(base, last)
	for i in 5:
		var theta := 4.65 * i
		var at := Vector3(cos(theta) * 1.57, -1.1 + sin(i * 3.1), sin(theta) * 1.18)
		var rot := Basis(X, PI + theta * 0.14)
		var size := Vector3(0.59, 0.68, 0.51) * random.randf_range(0.45, 1.34)
		_phase = 1.0 + i
		shard(at, size, rot, SLATE, 0.42, 5)
		_phase = 0.0
	return pack()


## A stationary local mesh per fragment. Grouping by cell lets the vertex shader
## carry every fragment for the whole floor in one draw.
func tide() -> Array:
	for i in 168:
		var dust := i >= 27
		var r := random.randf_range(0.018, 0.038) if dust else random.randf_range(0.083, 0.34)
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
