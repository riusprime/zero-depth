extends RefCounted
## Cut stone and bronze relief in the gate's frame. Three separate concentric
## courses can retract without flattening the bevels or the faces of the seal.
const INK := Color("#201c32")
const BASALT := Color("#46425a")
const SLATE := Color("#5c5570")
const EDGE := Color("#756e80")
const BRASS := Color("#ac7950")
const LIGHT := Color("#d6aa73")
const PATINA := Color("#5e4249")
const GARNET := Color("#722135")
const TOP := AltarStage.MODEL_TOP
const AXIS := -PI * 0.25
const UP := Vector3.UP
const SIDE := Vector3(0.707107, 0, -0.707107)
const SEAL_R := 1.74

var _st := SurfaceTool.new()
var _stone := false


func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish() -> ArrayMesh:
	_st.index()
	return _st.commit()


static func material(metallic := 0.17) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.metallic = metallic
	m.roughness = 0.73
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_energy_multiplier = 0.18
	return m


static func radial(a: float) -> Vector3:
	return Vector3(cos(a), 0.0, sin(a))


static func socket(j: int) -> Vector3:
	return radial(AXIS + TAU * j / 6.0) * 2.229


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, out := UP) -> void:
	var normal := (b - a).cross(c - a)
	if normal.dot(out) < 0:
		normal = -normal
		var tmp := c
		c = b
		b = tmp
	_st.set_normal(normal.normalized())
	_st.set_color(tint.srgb_to_linear() if _stone else tint)
	_st.add_vertex(a)
	_st.add_vertex(c)
	_st.add_vertex(b)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dye: Color, out := UP) -> void:
	_tri(a, b, c, dye, out)
	_tri(a, c, d, dye, out)


## Turn a profile around the pedestal. Each profile point is (radius, elevation).
func _turn(center: Vector3, section: Array, tones: Array, count := 96) -> void:
	for i in count:
		var v := radial(TAU * i / count + AXIS)
		var w := radial(TAU * (i + 1) / count + AXIS)
		for j in tones.size():
			var p: Vector2 = section[j]
			var q: Vector2 = section[j + 1]
			var normal := UP * (q.x - p.x) + (v + w) * (p.y - q.y) * 0.5
			var a := center + UP * p.y
			var b := center + UP * q.y
			if p.x == 0:
				_tri(a, b + v * q.x, b + w * q.x, tones[j], normal)
			else:
				_quad(a + v * p.x, b + v * q.x, b + w * q.x, a + w * p.x, tones[j], normal)


## One voussoir. Tiny differences in length, wear and the bevel catch the light
## along each seam without randomising the silhouette between visits.
func _block(i: int, n: int, low: float, high: float, y: float, offset: float) -> void:
	var a := offset + TAU * i / n
	var b := offset + TAU * (i + 1) / n
	var w := 0.011 + 0.006 * sin(i * 5.2)
	var bevel := 0.027 + 0.006 * cos(i * 2.1)
	var tint: Color = BASALT.lerp(SLATE, 0.55 + 0.39 * sin(i * 2.4 + n))
	var lower := []
	var upper := []
	for k in 5:
		var t := k / 4.0
		lower.append(radial(lerpf(a + w / high, b - w / high, t)))
		upper.append(radial(lerpf(a + (w + bevel) / high, b - (w + bevel) / high, t)))
	var floor_y := UP * (y - bevel)
	var top_y := UP * (y - 0.002 + 0.0025 * cos(i * 6.72))
	for k in 4:
		var u: Vector3 = lower[k]
		var v: Vector3 = lower[k + 1]
		var s: Vector3 = upper[k]
		var t: Vector3 = upper[k + 1]
		var a0 := top_y + s * (low + bevel)
		var b0 := top_y + t * (low + bevel)
		var a1 := top_y + s * (high - bevel - _chip(i, k))
		var b1 := top_y + t * (high - bevel - _chip(i, k + 1))
		_quad(a0, b0, b1, a1, tint)
		_quad(a0, b0, floor_y + v * low, floor_y + u * low, EDGE.darkened(0.26))
		_quad(a1, b1, floor_y + v * high, floor_y + u * high, EDGE)
		if k == 0:
			_quad(a0, a1, floor_y + u * high, floor_y + u * low, EDGE)
		if k == 3:
			_quad(b0, b1, floor_y + v * high, floor_y + v * low, PATINA)


func _chip(i: int, k: int) -> float:
	var wear := maxf(0.0, sin(i * 18.47 + k * 4.82))
	return 0.046 * pow(wear, 7.0)


func course(index: int) -> ArrayMesh:
	_stone = true
	var tier := AltarStage.MODEL_STEPS[index]
	var r := tier.x
	var y := tier.y
	var inner := AltarStage.MODEL_STEPS[index - 1].x - 0.012 if index > 0 else 0.0
	_turn(
		Vector3.ZERO,
		[
			Vector2(inner, y - 0.032),
			Vector2(r - 0.014, y - 0.032),
			Vector2(r, y - 0.048),
			Vector2(r, y - 0.074),
			Vector2(r - 0.022, y - 0.088),
			Vector2(r - 0.022, 0)
		],
		[INK, BASALT, INK, EDGE.darkened(0.34), BASALT.darkened(0.4)]
	)
	if index == 0:
		_dial()
		return _finish()
	var count := 18 if index == 1 else 24
	for i in count:
		_block(i, count, inner + 0.022, r - 0.004, y, AXIS + PI / count)
	return _finish()


func _dial() -> void:
	# Sink a weathered metal casting between heavy blocks. There is no decal
	# or floating ring above the surface. The rim has a lip and an inner bevel.
	_turn(
		Vector3.ZERO,
		[
			Vector2(0, TOP + 0.002),
			Vector2(SEAL_R, TOP + 0.002),
			Vector2(1.758, TOP - 0.006),
			Vector2(1.771, TOP - 0.006),
			Vector2(1.796, TOP + 0.013),
			Vector2(1.828, TOP + 0.015),
			Vector2(1.875, TOP - 0.014)
		],
		[INK, PATINA, INK, PATINA, BRASS, BRASS.darkened(0.28)]
	)
	for i in 12:
		_block(i, 12, 1.874, 2.575, TOP, AXIS + PI / 12)
	for i in 6:
		_bezel(i)


func _bezel(i: int) -> void:
	var at := socket(i) + UP * TOP
	_turn(
		at,
		[
			Vector2(0.110, 0.001),
			Vector2(0.145, 0.015),
			Vector2(0.172, 0.016),
			Vector2(0.201, 0.007),
			Vector2(0.229, -0.005)
		],
		[INK, BRASS, PATINA, INK],
		12
	)
	for k in 4:
		var dir := radial(AXIS + PI * 0.25 + k * PI * 0.5)
		var side := dir.cross(UP)
		var base := at + dir * 0.207
		var lip := at + dir * 0.109 + UP * 0.016
		var ridge := at + dir * 0.153 + UP * 0.021
		for s: float in [-1, 1]:
			var edge := base + side * s * 0.034
			var tip := lip + side * s * 0.017
			_quad(edge, tip, lip, ridge, BRASS if s > 0 else BRASS.darkened(0.28))
			_tri(edge, ridge, base, PATINA)


## Uneven triangular facets and a dark table catch the violet light as
## each pylon wakes, leaving the colour of the surrounding stone intact.
func garnet() -> ArrayMesh:
	var table := []
	var girdle := []
	for i in 8:
		table.append(radial(TAU * (i + 0.5) / 8) * 0.065 + UP * 0.119)
		girdle.append(radial(TAU * i / 8) * 0.117 + UP * (0.026 + 0.006 * sin(i * 3.2)))
	for i in 8:
		var j := (i + 1) % 8
		var dye := Color("#53192f").lerp(Color("#9a3052"), 0.46 + 0.4 * cos(i * 3.1))
		_tri(table[i], table[j], UP * 0.119, Color("#6a233e"))
		_tri(girdle[i], girdle[j], table[i], dye)
		_tri(table[i], table[j], girdle[j], Color("#321535"))
		var edge := radial(TAU * (i + 0.5) / 8)
		_quad(girdle[i], girdle[j], girdle[j] - UP * 0.034, girdle[i] - UP * 0.034, INK, edge)
	return _finish()


## Light inside the recess of each jewel, shared by its pylon.
func channels(side: int) -> ArrayMesh:
	for j in 3:
		var at := socket((side * 3 + j + 5) % 6) + UP * TOP
		_turn(at, [Vector2(0.113, 0.013), Vector2(0.131, 0.012)], [Color.WHITE], 12)
	return _finish()


## The pylon sockets face into the room, edge-on to the camera. Two side
## settings repeat the jewel and let the switch read from the stairs.
func bindings() -> ArrayMesh:
	_collar(0.82, 0.46, 0.34)
	_collar(2.10, 0.282, 0.195)
	for s: float in [-1, 1]:
		var face := Vector3.RIGHT * s
		var middle := face * 0.353 + UP * 1.53
		_shield(middle, s, 0.558, 0.239, INK)
		_shield(middle + face * 0.018, s, 0.504, 0.19, BRASS)
		_shield(middle + face * 0.034, s, 0.389, 0.138, INK)
		_shield(face * 0.493 + UP * 0.826, s, 0.166, 0.17, BRASS)
		_shield(face * 0.509 + UP * 0.826, s, 0.105, 0.119, GARNET)
	return _finish()


func pylon_crystals() -> ArrayMesh:
	for side: float in [-1, 1]:
		_shield(Vector3(side * 0.413, 1.53, 0), side, 0.304, 0.11, Color.WHITE)
	return _finish()


func _shield(mid: Vector3, side: float, length: float, width: float, tint: Color) -> void:
	var face := Vector3.RIGHT * side
	var a := (UP - face * 0.17) * length
	var b := Vector3.BACK * width
	var corners := [mid + a, mid + b, mid - a, mid - b]
	for j in 4:
		var col := tint.lightened(0.24) if j == 0 else tint.darkened(j * 0.10)
		_tri(corners[j], corners[(j + 1) % 4], mid + face * 0.043, col, face)


func _collar(y: float, across: float, depth: float) -> void:
	var profile := [
		Vector2(0.83, 0.062),
		Vector2(1.0, 0.055),
		Vector2(1.05, 0.013),
		Vector2(1.05, -0.024),
		Vector2(0.98, -0.065),
		Vector2(0.95, -0.088)
	]
	var inks := [BRASS, LIGHT, PATINA, BRASS, INK]
	for k in 8:
		var a := PI * (k + 0.5) / 4
		var b := PI * (k + 1.5) / 4
		var u := Vector3(
			clampf(cos(a) * 1.72, -1, 1) * across, 0, clampf(sin(a) * 1.72, -1, 1) * depth
		)
		var v := Vector3(
			clampf(cos(b) * 1.72, -1, 1) * across, 0, clampf(sin(b) * 1.72, -1, 1) * depth
		)
		for j in inks.size():
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[j + 1]
			var top := UP * (y + p.y)
			var bottom := UP * (y + q.y)
			var normal := UP * (q.x - p.x) + (u + v) * (p.y - q.y)
			_quad(top + u * p.x, top + v * p.x, bottom + v * q.x, bottom + u * q.x, inks[j], normal)
