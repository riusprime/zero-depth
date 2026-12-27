extends RefCounted
## Cut in the Keeper's local frame. Both meshes use the same seam endpoints.
## Opaque metal sits between cloth panels, with no transparent strip over the
## cloth to sparkle at a distance. The tip coordinates are relative to the hip.
const N := 16
const HIP := Vector3.UP * 0.42
const MANTLE := [
	Vector3(0.315, 0.505, 0),
	Vector3(0.252, 0.597, 0.201),
	Vector3(0.032, 0.530, 0.462),
	Vector3(-0.233, 0.605, 0.219),
	Vector3(-0.344, 0.553, 0)
]
var _cloth := SurfaceTool.new()
var _foil := SurfaceTool.new()
var _frame: Transform3D
var _fallen := false
var _edge: Color
var _gem: Color
var _lining: Color
var _face: Color
var _shadow: Color
var _fold: Color


func sew(view, top: Array[Vector3], mid: Array[Vector3], hem: Array[Vector3]) -> void:
	_frame = view._xf
	_fallen = view.style == &"fallen"
	var look: Dictionary = view._look
	_edge = look["trim"]
	_gem = look["trim_hot"]
	_lining = look["in"]
	_face = look["hi"]
	_shadow = look["lo"]
	_fold = look["mid"]
	_cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	_foil.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N:
		var j := (i + 1) % N
		var crease := 0.40 if (i % 4) in [0, 3] else 0.17
		var face := _fold.lerp(_shadow, crease)
		var lower := _fold.lerp(_shadow, 0.71 if i % 2 == 0 else 0.30)
		var tip: Vector3 = view._tooth(i, hem[i], hem[j])
		var centre := (mid[i] + mid[j]) * 0.5
		_panel(top[i], top[j], mid[j], mid[i], _lining, face)
		# Two cut edges share a common fold. Keep the hem stripe's width
		# in metres so it doesn't flare when the skirt is pulled by a dash.
		var size := 0.013 if _fallen else 0.021
		var a := hem[i].move_toward(mid[i], size)
		var b := hem[j].move_toward(mid[j], size)
		var p := tip.move_toward(centre, size)
		_tri(_cloth, mid[i], mid[j], p, face, face, lower)
		_tri(_cloth, mid[i], p, a, face, lower, lower)
		_tri(_cloth, mid[j], b, p, face, lower, lower)
		_band(a, p, tip, hem[i], _edge, _gem)
		_band(p, b, hem[j], tip, _edge, _gem)
	var seam := _mantle(view)
	_stole(seam, mid[0], hem[0])
	view._mesh.redraw(_cloth.commit_to_arrays())
	view._trim_mesh.redraw(_foil.commit_to_arrays())
	_cloth.clear()
	_foil.clear()


## Eight broad shoulder folds around a deep V-neck. The Fallen has swept
## points and cut-outs. The gold mantle has a scalloped edge and a folded lip.
func _mantle(view) -> Vector3:
	var neck: Array[Vector3] = []
	var tips: Array[Vector3] = []
	var slump: float = view.avatar.slump_amount()
	var reach: float = view.reach
	for i in 8:
		var k := mini(i, 8 - i)
		var tip: Vector3 = MANTLE[k] * Vector3(1, 1, 1 if i <= 4 else -1)
		var dir := Vector3(tip.x, 0, tip.z).normalized()
		var y := 0.403 - maxf(dir.x, 0.) * 0.12
		var y0 := y * (1.0 - 0.35 * slump)
		neck.append(_frame * (dir * 0.221 + Vector3.UP * y0))
		if _fallen:
			if k == 2:
				tip += Vector3(-0.013, -0.052, 0.036 * signf(tip.z))
			elif k in [1, 3]:
				tip += dir * 0.048 + Vector3.DOWN * 0.062
		elif k == 2:
			tip.y += 0.039
		var lift := (0.13 if i == 1 else (0.034 if i in [0, 2] else 0.0)) * reach
		tip.y += lift
		tip -= HIP
		tip.y *= 1.0 - 0.40 * slump
		tip.x -= 0.041 * reach if i == 1 else 0.0
		tips.append(_frame * tip)
	for i in 8:
		var j := (i + 1) % 8
		var high := (neck[i] + neck[j]) * 0.5
		var point := (tips[i] + tips[j]) * 0.5
		var dip := point.lerp(high, 0.27 if _fallen else -0.027)
		var dye := _face.lerp(_fold, 0.2 if i in [0, 2, 5, 7] else 0.04)
		var a := tips[i].move_toward(neck[i], 0.044)
		var b := tips[j].move_toward(neck[j], 0.044)
		var q := dip.move_toward(high, 0.044)
		_tri(_cloth, neck[i], neck[j], q, _shadow, _shadow, dye)
		_tri(_cloth, neck[i], q, a, _shadow, dye, dye)
		_tri(_cloth, neck[j], b, q, _shadow, dye, dye)
		_selvege(a, q, dip, tips[i])
		_selvege(q, b, tips[j], dip)
	# Ride the visible back fold, even when the shoulders slump.
	view.avatar._place_back_rune(_frame, neck[4], tips[4])
	return tips[0]


func _selvege(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var l := a.lerp(d, 0.55)
	var r := b.lerp(c, 0.55)
	_band(a, b, r, l, _edge, _gem)
	_panel(l, r, c, d, _lining, _shadow)


## A narrow, weighted hanging panel echoes the visor and crown stone.
## It follows the front spring rather than intersecting the moving knees.
func _stole(start: Vector3, waist: Vector3, hem: Vector3) -> void:
	var side := _frame.basis.z
	var up := _frame.basis.y
	var out := _frame.basis.x
	var at := start + out * 0.023
	var centre := waist + out * 0.041
	var low := hem + out * 0.035
	var ribbon := Color("#321F4B") if _fallen else Color("#375769")
	var silk := Color("#71418A") if _fallen else Color("#75BFC1")
	var l := at - side * 0.072
	var r := at + side * 0.072
	var m := centre - side * 0.068
	var n := centre + side * 0.068
	var a := low - side * 0.054
	var b := low + side * 0.054
	var p := low - up * 0.068
	p.y = maxf(p.y, 0.026)
	_panel(l, r, n, m, _lining, ribbon)
	_panel(m, n, b, a, ribbon, silk)
	_tri(_cloth, a, b, p, silk, silk, ribbon)
	for s: float in [-1, 1]:
		var edge := side * s
		var u := at + edge * 0.072
		var v := centre + edge * 0.068
		var w := low + edge * 0.054
		_band(u, u + edge * 0.012, v + edge * 0.012, v, _edge, _gem)
		_band(v, v + edge * 0.012, w + edge * 0.012, w, _gem, _edge)
		_tri(_foil, w, w + edge * 0.012, p, _edge, _edge, _gem)
	var jewel := start + out * 0.045 + up * 0.031
	var outer := [
		jewel + up * 0.094, jewel + side * 0.069, jewel - up * 0.087, jewel - side * 0.069
	]
	var inner := []
	for v: Vector3 in outer:
		inner.append(jewel.lerp(v, 0.58) + out * 0.013)
	for j in 4:
		var k := (j + 1) % 4
		var color := _gem if j in [0, 3] else _edge
		_band(outer[j], outer[k], inner[k], inner[j], color, _edge)
		var core := Color("#EE488F") if _fallen else Color("#4DD5E5")
		_tri(_foil, inner[j], inner[k], jewel + out * 0.036, core, core, core.lightened(0.58))


func _band(a: Vector3, b: Vector3, c: Vector3, d: Vector3, hi: Color, lo: Color) -> void:
	_tri(_foil, a, b, d, hi, hi, lo)
	_tri(_foil, b, c, d, hi, lo, lo)


func _panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, hi: Color, lo: Color) -> void:
	_tri(_cloth, a, b, d, hi, hi, lo)
	_tri(_cloth, b, c, d, hi, lo, lo)


func _tri(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, x: Color, y: Color, z: Color
) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-12:
		return
	var axis := _frame.basis.y
	var radial := (a + b + c - _frame.origin * 3.0).slide(axis)
	if normal.dot(radial) < 0:
		normal = -normal
		var p := b
		b = c
		c = p
		var dye := y
		y = z
		z = dye
	st.set_normal(normal.normalized())
	st.set_color(x)
	st.add_vertex(a)
	st.set_color(y)
	st.add_vertex(b)
	st.set_color(z)
	st.add_vertex(c)
