extends RefCounted
## One surface per flight. All distances are in the same local frame as the
## dressed stone. +X climbs to the arena, and +Z is the right edge.
const FINISH := preload("crown_inlay.gdshader")
const RUNNER := preload("res://assets/textures/kit/crown_runner.png")
const SEAL := preload("res://assets/textures/kit/crown_landing.png")
const VELVET := 0.0
const RELIEF := 1.0
const BRONZE := 2.0
const RUNNER_HALF := 1.48
const FIRST_TREAD := -0.013
const PILE := 0.024
const SEAM := 0.009
const FACETS := 36

var _tool := SurfaceTool.new()
var _material := ShaderMaterial.new()
var _datum: float
var _center := Vector2.ZERO
var _size := Vector2.ONE


func _init(stone: Texture2D, datum: float) -> void:
	_datum = datum
	_material.shader = FINISH
	_material.set_shader_parameter("stone", stone)
	_material.set_shader_parameter("velvet", RUNNER)
	_material.set_shader_parameter("seal", SEAL)


func begin(crest: float, length: float) -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_center = Vector2(0, crest - length * 0.5)
	_size = Vector2(RUNNER_HALF * 2.0, length)


func finish(flight: Node3D) -> void:
	_tool.index()
	var panel := MeshInstance3D.new()
	panel.name = "Regalia"
	panel.mesh = _tool.commit()
	panel.material_override = _material
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.position.y = _datum
	flight.add_child(panel)


## Each tread has a flat run, a rolled nose and a shadow at the join. The
## central fabric spans the paving joints. UVs continue through the folds.
func tread(at: float, depth: float, height: float, rise: float) -> void:
	var high := height + PILE
	var x := at + depth * 0.5
	var path := [
		Vector3(x, high - SEAM, 0),
		Vector3(x - 0.045, high, 0),
		Vector3(x - depth + 0.048, high, 0),
		Vector3(x - depth + 0.022, high - 0.003, 0),
		Vector3(x - depth, high - SEAM - rise, 0)
	]
	_cloth(path, [0.48, 0.76, 1.05, 1.24, 0.48])
	# Bevelled brass nosings catch light on either side of the folded cloth.
	# Keep them on the stone shoulders so each tread reads at game zoom.
	for side: int in [-1, 1]:
		var inner := Vector3(x - depth + 0.085, height + 0.006, (RUNNER_HALF + 0.035) * side)
		var pin := inner + Vector3.BACK * 0.24 * side
		var tip := pin + Vector3.BACK * side * 0.57
		_trim(inner, pin, Vector3.RIGHT * 0.022)
		_trim(pin, tip, Vector3.RIGHT * 0.014)
		_lozenge(pin, 0.073, 0.108, 0.023, BRONZE)
		_lozenge(tip, 0.029, 0.128, 0.012, BRONZE)


func _cloth(path: Array, fold: Array) -> void:
	var edge := Vector3.BACK * (RUNNER_HALF - 0.034)
	var hem := Vector3.BACK * RUNNER_HALF
	var drop := Vector3.DOWN * 0.065
	for i in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var s: float = fold[i - 1]
		var t: float = fold[i]
		_strip(a, b, -edge, edge, VELVET, s, t)
		_strip(a, b, edge, hem + drop, VELVET, s, t)
		_strip(a, b, -hem + drop, -edge, VELVET, s, t)


## Carry the runner across the landing and into the next flight. Its
## hem and the cut edges of the stone stay visible around the inset.
func landing(x: float, start: float, end: float, drop: float, flight: int) -> void:
	var head := FIRST_TREAD + PILE - SEAM
	_cloth(
		[
			Vector3(start, head - drop, 0),
			Vector3(start - 0.10, -0.018, 0),
			Vector3(end + 0.10, -0.018, 0),
			Vector3(end, head, 0)
		],
		[0.48, 0.96, 0.96, 0.48]
	)
	_dial(x, [0.91, 0.64, 0.83][flight])
	for side: int in [-1, 1]:
		var at := Vector3(x, -0.053, (RUNNER_HALF + 0.68) * side)
		_setting(at)
		for tip: int in [-1, 1]:
			_lozenge(at + Vector3.RIGHT * tip * 0.92, 0.096, 0.055, 0.025, BRONZE)


## Set a second, narrow garnet into the paving on either side of the cloth.
## Two angled metal faces enclose the jewel and shade its perimeter.
func _setting(p: Vector3) -> void:
	var along := Vector3.RIGHT * 0.74
	var across := Vector3.BACK * 0.202
	var tips := [along, across, -along, -across]
	var lip := Vector3.UP * 0.035
	for i in 4:
		var a: Vector3 = tips[i]
		var b: Vector3 = tips[(i + 1) % 4]
		var s := p + a * 0.70 + lip
		var t := p + b * 0.70 + lip
		var glint := 1.24 if i % 3 == 0 else 0.67
		_face(p + a, p + b, s, BRONZE, 0.24, 0.24, glint)
		_face(s, p + b, t, BRONZE, glint, 0.24, glint)
	_center = Vector2(p.z, p.x)
	_size = Vector2(1.95, 4.54)
	_lozenge(p + lip, 0.74 * 0.70, 0.202 * 0.70, 0.031, RELIEF)


## Project only the round central boss onto the dial. The bronze channel,
## folded edge and four facets of the jewel catch light independently.
func _dial(x: float, radius: float) -> void:
	var point := Vector3(x, -0.003, 0)
	_center = Vector2(0, x)
	_size = Vector2(6.1 * radius, 2.32 * radius)
	var a := Vector3.RIGHT * 1.14
	for i in FACETS:
		var angle := TAU * (i + 1) / FACETS
		var b := Vector3(cos(angle) * 1.14, 0, sin(angle))
		var l := point + a * radius
		var r := point + b * radius
		_face(point, l, r, RELIEF, 1.0, 0.93, 0.93)
		var lip := Vector3.UP * 0.011
		var s := l + a * 0.031 + lip
		var t := r + b * 0.031 + lip
		_face(l, r, s, BRONZE, 0.32, 0.32, 1.31)
		_face(s, r, t, BRONZE, 1.31, 0.32, 1.31)
		var u := l + a * 0.061 - Vector3.UP * 0.018
		var v := r + b * 0.061 - Vector3.UP * 0.018
		_face(s, t, u, BRONZE, 1.02, 1.02, 0.12)
		_face(u, t, v, BRONZE, 0.12, 1.02, 0.12)
		a = b
	_lozenge(point + Vector3.UP * 0.003, radius * 0.26, radius * 0.46, 0.012, RELIEF)


func curb(mid: Vector3, length: float) -> void:
	var d := Vector3.RIGHT * (length * 0.5 - 0.081)
	var p := mid + Vector3.UP * 0.006 - Vector3.BACK * signf(mid.z) * 0.067
	_trim(p + d, p - d, Vector3.BACK * 0.038)


func threshold(x: float, half: float) -> void:
	var p := Vector3(x, 0.005, 0)
	var end := Vector3.BACK * (half - 0.65)
	for side: int in [-1, 1]:
		var inner := p + Vector3.BACK * (0.526 * side)
		var shoulder := p + Vector3.BACK * (1.45 * side) + Vector3.RIGHT * 0.42
		var outer := p + side * end + Vector3.RIGHT * 0.42
		_trim(inner, shoulder, Vector3.RIGHT * 0.042)
		_trim(shoulder, outer, Vector3.RIGHT * 0.042)
		_lozenge(outer, 0.123, 0.224, 0.008, BRONZE)
	# Reuse the landing's centre cut and brass bezel at the upper sill.
	_center = Vector2(0, x - 0.017)
	_size = Vector2(8.67, 2.52)
	_lozenge(p + Vector3.UP * 0.0035, 0.325, 0.657, 0.006, RELIEF)


func _trim(a: Vector3, b: Vector3, width: Vector3) -> void:
	var side := width * 0.62
	var lip := Vector3.UP * 0.003
	_strip(a, b, -width, -side + lip, BRONZE, 0.37, 0.37)
	_strip(a, b, -side + lip, side + lip, BRONZE)
	_strip(a, b, side + lip, width, BRONZE, 1.13, 1.13)


func _lozenge(p: Vector3, x: float, z: float, height: float, kind: float) -> void:
	var a := Vector3.RIGHT * x
	var b := Vector3.BACK * z
	var rim := [p + a, p + b, p - a, p - b]
	var peak := p + Vector3.UP * height
	for i in 4:
		_face(rim[i], rim[(i + 1) % 4], peak, kind, 0.96, 0.96, 1.14)


func _strip(
	a: Vector3, b: Vector3, l: Vector3, r: Vector3, kind: float, lo := 1.0, hi := 1.0
) -> void:
	_face(a + l, a + r, b + l, kind, lo, lo, hi)
	_face(b + l, a + r, b + r, kind, hi, lo, hi)


func _face(a: Vector3, b: Vector3, c: Vector3, kind: float, u: float, v: float, w: float) -> void:
	var n := (b - a).cross(c - a).normalized()
	var back := n.y < 0.0
	_tool.set_normal(-n if back else n)
	_vertex(a, kind, u)
	_vertex(b if back else c, kind, v if back else w)
	_vertex(c if back else b, kind, w if back else v)


func _vertex(p: Vector3, kind: float, dye: float) -> void:
	var uv := (Vector2(p.z, p.x) - _center) / _size
	_tool.set_uv(Vector2(0.5 + uv.x, 0.5 - uv.y))
	_tool.set_uv2(Vector2(kind, dye))
	_tool.add_vertex(p)
