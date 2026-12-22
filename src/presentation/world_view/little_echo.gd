class_name LittleEcho
extends Node3D
## A small hooded spirit. It borrows the hero's robe colors and travels with
## the avatar through portals without a walking rig or a simulation slot.

const SCREEN := Basis(Vector3.UP, PI / 4.0)
const RED := Color("#eb3a35")
const FOLD := Color("#9e1931")
const LIGHT := Color("#ff7850")

var cloth := StandardMaterial3D.new()
var lining := StandardMaterial3D.new()
var hood := Node3D.new()
var eyes := Node3D.new()
var _tails := Node3D.new()
var _source: PlayerAvatar
var _time := 0.0
var _lag := Vector3.ZERO
var _last := Vector3.ZERO


func _init(source: PlayerAvatar) -> void:
	name = "LittleEcho"
	_source = source
	hood.name = "Hood"
	eyes.name = "Eyes"
	add_child(hood)
	hood.add_child(eyes)
	add_child(_tails)
	cloth.albedo_color = PlayerAvatar.CLOAK_COLOR
	lining.albedo_color = PlayerAvatar.UNDER_COLOR
	_build_hood()
	_build_poncho()
	_build_scarf()


func _ready() -> void:
	_last = get_parent_node_3d().global_position
	_process(0.0)


func _process(delta: float) -> void:
	var here := get_parent_node_3d().global_position
	var step := here - _last
	_last = here
	var calm := ViewPrefs.reduced_motion
	if not visible or calm or step.length_squared() > 9.0:
		_lag = Vector3.ZERO
	else:
		_lag = (_lag - step).limit_length(0.48) * exp(-6.5 * delta)
	if not visible:
		return
	if is_instance_valid(_source):
		if cloth.albedo_color != _source.cloak_color:
			cloth.albedo_color = _source.cloak_color
		if lining.albedo_color != _source.under_color:
			lining.albedo_color = _source.under_color
	_time = 0.0 if calm else _time + delta
	var sway := sin(_time * 2.45)
	position = SCREEN * Vector3(-0.94, 0.94 + 0.057 * sway, -0.16) + _lag
	rotation.y = PI / 4.0 + 0.33 + 0.08 * sway
	hood.rotation = Vector3(-0.36 + 0.04 * sway, 0.0, -0.09 + 0.075 * sin(_time * 1.65))
	var blink := absf(fmod(_time, 4.35) - 3.9)
	eyes.scale.y = lerpf(0.09, 1.0, smoothstep(0.0, 0.115, blink))
	_tails.rotation.z = 0.2 * sin(_time * 3.3) - _lag.x * 0.38
	_tails.rotation.y = 0.12 * sway + _lag.z * 0.35


## Half of a pointed hood, reflected around the face. The opening sits low
## to leave a large forehead, with a tucked-in edge around the dark mask.
func _build_hood() -> void:
	var rim := [
		Vector2(0, 0.176),
		Vector2(0.078, 0.145),
		Vector2(0.145, 0.089),
		Vector2(0.184, -0.008),
		Vector2(0.166, -0.085),
		Vector2(0.093, -0.13),
		Vector2(0, -0.146)
	]
	var opening := [
		Vector2(0, 0.087),
		Vector2(0.070, 0.064),
		Vector2(0.120, 0.026),
		Vector2(0.136, -0.031),
		Vector2(0.116, -0.085),
		Vector2(0.064, -0.11),
		Vector2(0, -0.124)
	]
	var shell := _surface()
	var trim := _surface()
	var face := _surface()
	var glow := _surface()
	eyes.position = Vector3(0, -0.03, 0.137)
	for side in [-1, 1]:
		var shades := (
			["#fffaf1", "#e7ebff", "#b3c9f5", "#9aa9db", "#888fc8", "#7979ae"]
			if side < 0
			else ["#fffef9", "#fff4df", "#ffdebe", "#dfc4c6", "#b0a5cc", "#8d86aa"]
		)
		for i in rim.size() - 1:
			var a := Vector3(side * rim[i].x, rim[i].y, 0.04)
			var b := Vector3(side * rim[i + 1].x, rim[i + 1].y, 0.04)
			var c := Vector3(side * opening[i + 1].x, opening[i + 1].y, 0.148)
			var d := Vector3(side * opening[i].x, opening[i].y, 0.148)
			var tint := Color(shades[i])
			_quad(shell, a, b, c, d, tint)
			var back := Vector3(-0.035, 0.018, -0.175)
			var e := a * 0.84 + back
			var f := b * 0.84 + back
			_quad(shell, e, f, b, a, tint.darkened(0.15))
			_triangle(shell, e, f, Vector3(-0.05, 0.04, -0.194), tint.darkened(0.32))
			var inset := Vector3(0, -0.004, -0.025)
			_quad(trim, d, c, c * 0.95 + inset, d * 0.95 + inset, tint.darkened(0.44))
			_triangle(
				face, d * 0.95 + inset, c * 0.95 + inset, Vector3(0, 0, 0.128), Color("#181c34")
			)
		_oval(glow, Vector3(side * 0.055, 0, 0), 0.024, 0.042, Color("#77edff"))
		_oval(glow, Vector3(side * 0.055, 0.015, 0.001), 0.016, 0.019, Color("#dbffff"))
		_oval(face, Vector3(side * 0.091, -0.067, 0.134), 0.018, 0.009, Color("#ef8580"))
	_finish(shell, hood, cloth)
	_finish(trim, hood, lining)
	_finish(face, hood)
	_finish(glow, eyes)


func _build_poncho() -> void:
	var st := _surface()
	var hem := _surface()
	for i in 12:
		var a := Vector3(sin(i * TAU / 12), 0, cos(i * TAU / 12))
		var b := a.rotated(Vector3.UP, TAU / 12)
		var neck := Vector3.DOWN * 0.138
		var l := a * 0.152 + Vector3.DOWN * (0.32 if i % 2 == 0 else 0.286)
		var r := b * 0.152 + Vector3.DOWN * (0.32 if i % 2 == 1 else 0.286)
		var tint := Color("#ffe4cd") if a.x >= 0 else Color("#abb9e1")
		if i % 2 == 1:
			tint = tint.darkened(0.13)
		_quad(st, neck + a * 0.09, neck + b * 0.09, r, l, tint)
		_triangle(hem, l, r, Vector3.DOWN * 0.27, Color("#766993"))
	_finish(st, self, cloth)
	_finish(hem, self, lining)


func _build_scarf() -> void:
	var st := _surface()
	for i in 12:
		var a := Vector3(sin(i * TAU / 12), 0, cos(i * TAU / 12))
		var b := a.rotated(Vector3.UP, TAU / 12)
		var l := a * 0.135 + Vector3.DOWN * (0.172 + 0.054 * maxf(0, a.z))
		var r := b * 0.135 + Vector3.DOWN * (0.172 + 0.054 * maxf(0, b.z))
		var x := a * 0.148 + Vector3.DOWN * 0.107
		var y := b * 0.148 + Vector3.DOWN * 0.107
		_quad(st, x, y, r, l, RED if a.x > -0.75 else FOLD)
		_quad(st, x, y, y + Vector3.UP * 0.018, x + Vector3.UP * 0.018, LIGHT)
		_quad(st, l, r, r - Vector3.UP * 0.016, l - Vector3.UP * 0.016, FOLD)
	_finish(st, self)
	_tails.position = Vector3(-0.109, -0.117, 0)
	st = _surface()
	var fold := Vector3(-0.117, 0.03, -0.023)
	var edge := Vector3.DOWN * 0.061
	var tip := Vector3(-0.249, 0.022, -0.065)
	_quad(st, Vector3.ZERO, fold, fold + edge, edge, RED)
	_quad(st, fold, tip, tip + edge * 0.81, fold + edge, LIGHT)
	_quad(
		st, fold + edge, Vector3(-0.207, -0.09, -0.035), Vector3(-0.174, -0.129, -0.038), edge, FOLD
	)
	_finish(st, _tails)


static func _surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(st: SurfaceTool, parent: Node3D, mat := StandardMaterial3D.new()) -> void:
	var part := MeshInstance3D.new()
	part.mesh = st.commit()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


static func _oval(st: SurfaceTool, center: Vector3, w: float, h: float, color: Color) -> void:
	for i in 12:
		var a := i * TAU / 12
		var b := (i + 1) * TAU / 12
		_triangle(
			st,
			center,
			center + Vector3(w * cos(a), h * sin(a), 0),
			center + Vector3(w * cos(b), h * sin(b), 0),
			color
		)


static func _quad(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color
) -> void:
	_triangle(st, a, b, c, color)
	_triangle(st, a, c, d, color)


static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	st.set_color(color)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
