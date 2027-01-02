extends "fusion_meshes.gd"
## Local meshes for forged ranged attacks. All jewellery is hollow so the cast and
## target remain visible through the inner rim, even when several tracks overlap.

const PARTS := [&"astrolabe", &"coronet", &"votive", &"facet_ray", &"scarab", &"sickle"]
const IVORY := Color("#fff4d8")
const BAND := Color("#cfa475")
const NIGHT := Color("#352a51")
const GLINT := Vector2(1.48, 0.29)
const METAL := Vector2(0.13, 0.84)


func build(part: StringName) -> ArrayMesh:
	if _cache.has(part):
		return _cache[part]
	match part:
		&"astrolabe":
			_bezel()
		&"coronet":
			_crown()
		&"votive":
			_jewel()
		&"facet_ray":
			_lance()
		&"scarab":
			_scarab()
		&"sickle":
			_sickle()
	return _bake(part)


static func _polar(a: float, r: float, h: float) -> Vector3:
	return Vector3(r * cos(a), h, r * sin(a))


## A segmented gilded orbit. Its open notches, raised studs and hot interior
## make rotation apparent without rotating a flat transparent texture.
func _bezel() -> void:
	for k in 28:
		var phase := TAU * k / 28.0
		var end := TAU * (k + (0.72 if k % 7 == 6 else 1.0)) / 28.0
		var a := _polar(phase, 0.5, 0)
		var b := _polar(end, 0.5, 0)
		var c := _polar(phase, 0.469, 0)
		var d := _polar(end, 0.469, 0)
		var e := _polar(phase, 0.485, 0.052)
		var f := _polar(end, 0.485, 0.052)
		var center := (a + d) * 0.5 + Vector3.UP * 0.018
		_tri(a, b, e, center, BAND, METAL)
		_tri(b, f, e, center, IVORY if k % 3 == 0 else BAND, METAL)
		_tri(c, d, e, center, IVORY, GLINT)
		_tri(e, d, f, center, IVORY, GLINT)
		_tri(a, b, c, center, NIGHT, METAL)
		_tri(c, b, d, center, NIGHT, METAL)
		if k % 7 == 0:
			var lozenge := PackedVector2Array(
				[Vector2(0.385, 0), Vector2(0.475, -0.05), Vector2(0.565, 0), Vector2(0.475, 0.05)]
			)
			_slab(_foot(lozenge, phase), -0.03, 0.105, IVORY, GLINT)


func _crown() -> void:
	for k in 8:
		var angle := k * TAU / 8.0
		var next := (k + 1) * TAU / 8.0
		var h := 0.83 if k % 2 == 0 else 0.61
		var a := _polar(angle, 0.34, 0.04)
		var b := _polar(next, 0.34, 0.04)
		var c := _polar(angle, 0.42, 0.31)
		var d := _polar(next, 0.42, 0.31)
		var tip := _polar((angle + next) * 0.5, 0.55, h)
		var spine := _polar((angle + next) * 0.5, 0.495, 0.32)
		var center := (a + b + c + d) * 0.21
		_tri(a, b, spine, center, NIGHT, METAL)
		_tri(a, c, spine, center, BRASS, METAL)
		_tri(b, d, spine, center, BAND, METAL)
		_tri(tip, spine, c, center, BRASS, METAL)
		_tri(tip, spine, d, center, IVORY, Vector2(0.64, 0.74))
		_tri(tip, c, d, center, NIGHT, METAL)
		var jewel := _polar((angle + next) * 0.5, 0.545, h * 0.72)
		_tri(jewel, tip, spine, center, Color.WHITE, GLINT)
		_tri(a, c, d, center, NIGHT, METAL)
		_tri(a, d, b, center, NIGHT, METAL)


## Mirrored stellar cut. A narrow table above eight deep, alternating facets.
func _jewel() -> void:
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var x := _polar(a, 0.5, 0)
		var y := _polar(b, 0.5, 0)
		var l := _polar(a + 0.24, 0.235, 0.31)
		var r := _polar(b + 0.24, 0.235, 0.31)
		var tint := Color("#bbbdef") if k % 2 == 0 else IVORY
		_tri(x, y, l, Vector3.ZERO, tint, Vector2(0.52, 0.31))
		_tri(y, l, r, Vector3.ZERO, Color.WHITE, GLINT)
		_tri(x, y, Vector3.DOWN * 0.63, Vector3.ZERO, tint.darkened(0.18), METAL)
		_tri(l, r, Vector3.UP * 0.46, Vector3.ZERO, Color.WHITE, GLINT)


## A six-sided spindle with an interior ridge and a long tapered point.
func _lance() -> void:
	for k in 6:
		var a := TAU * k / 6.0
		var b := TAU * (k + 1) / 6.0
		var x := Vector3(-0.26, cos(a) * 0.45, sin(a) * 0.47)
		var y := Vector3(-0.26, cos(b) * 0.45, sin(b) * 0.47)
		var ridge := Vector3(0.12, cos(a + 0.31) * 0.32, sin(a + 0.31) * 0.32)
		var next := Vector3(0.12, cos(b + 0.31) * 0.32, sin(b + 0.31) * 0.32)
		var uv := GLINT if k % 3 == 0 else Vector2(0.46, 0.48)
		_tri(Vector3.LEFT * 0.5, y, x, Vector3.ZERO, Color("#8592c9"), METAL)
		_tri(x, y, ridge, Vector3.ZERO, IVORY, uv)
		_tri(y, next, ridge, Vector3.ZERO, Color.WHITE, GLINT)
		_tri(ridge, next, Vector3.RIGHT * 0.5, Vector3.ZERO, Color.WHITE, uv)


func _scarab() -> void:
	_slab(_bar(-0.37, 0.25, -0.125, 0.125), -0.085, 0.15, BAND, METAL, 0.32)
	var tail := PackedVector2Array(
		[Vector2(-0.53, 0), Vector2(-0.25, -0.155), Vector2(-0.05, 0), Vector2(-0.25, 0.155)]
	)
	_slab(tail, -0.11, 0.19, Color.WHITE, Vector2(2.05, 0.18))
	var head := _round(6, 0.18)
	for k in head.size():
		head[k] += Vector2(0.28, 0)
	_slab(head, -0.12, 0.23, NIGHT, METAL, 0.4)
	for side: int in [-1, 1]:
		var z := 0.10 * side
		_slab(_bar(0.285, 0.38, z - 0.035, z + 0.035), 0.19, 0.25, IVORY, GLINT)


## Two folded flukes with a bright hooked edge. A single surface even at close range.
func _sickle() -> void:
	for side: int in [-1, 1]:
		var a := 0.0 if side == 1 else PI
		for i in 10:
			var u := float(i) / 10.0
			var v := float(i + 1) / 10.0
			var left := _polar(a + 2.38 * u, 0.38 + 0.13 * u, 0.02)
			var right := _polar(a + 2.38 * v, 0.38 + 0.13 * v, 0.02)
			var heel := _polar(a + 2.38 * u, 0.14 + 0.37 * u, 0.0)
			var next := _polar(a + 2.38 * v, 0.14 + 0.37 * v, 0.0)
			var ridge := left.lerp(heel, 0.22) + Vector3.UP * (0.14 * (1.0 - u))
			var tip := right.lerp(next, 0.22) + Vector3.UP * (0.14 * (1.0 - v))
			var mid := (left + next) * 0.5
			_tri(left, right, ridge, mid, Color.WHITE, GLINT)
			_tri(ridge, tip, right, mid, IVORY, GLINT)
			_tri(heel, next, ridge, mid, Color("#8092cd"), METAL)
			_tri(ridge, tip, next, mid, Color("#c9d6ff"), METAL)
	_slab(_round(6, 0.21), -0.07, 0.14, BAND, METAL)
	_slab(_round(5, 0.13), 0.12, 0.25, Color.WHITE, GLINT)
