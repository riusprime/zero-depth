extends RefCounted
## One immutable mesh per spell part. Metres for hits, unit radius for zones. The
## cast renderer supplies only transforms and a four-float clock to each copy.
## Draw translucent falloff first and bright crests last within each surface.

enum Form { LANCE, SHARDS, THORNS, STRIKE, FIRE, STATIC_RING, JUMP, CINDER }
enum Part { STILL, RIDGE, ICE, GLINT, HOOK, FLAME, EMBER, BOLT, CURRENT, COAL, BLOOD }

const SHADER := preload("spell_facets.gdshader")
const STEPS := 96
const UP := Vector3.UP
const RED := Color("fb1629")
const FROST := Color("337fff")
const VIOLET := Color("8665ff")

var _positions := PackedVector3Array()
var _colors := PackedColorArray()
var _parts := PackedVector2Array()
var _edge_gain := PackedVector2Array()
var _indices := PackedInt32Array()
var _part := Vector2.ZERO


func build(form: Form) -> ArrayMesh:
	match form:
		Form.LANCE:
			_lance()
		Form.SHARDS:
			_shards()
		Form.THORNS:
			_thorns()
		Form.STRIKE:
			_strike()
		Form.FIRE:
			_fire()
		Form.CINDER:
			_cinder()
		Form.JUMP:
			_jump()
		Form.STATIC_RING:
			_static_ring()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _positions
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _parts
	arrays[Mesh.ARRAY_TEX_UV2] = _edge_gain
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	# Keep ground colour below the raised impacts, icons and damage text.
	mat.render_priority = -4 if form in [Form.THORNS, Form.FIRE, Form.STATIC_RING] else 0
	mesh.surface_set_material(0, mat)
	return mesh


func _point(p: Vector3, c: Color, gain: float, edge := 0.0) -> void:
	_positions.append(p)
	_colors.append(c)
	_parts.append(_part)
	_edge_gain.append(Vector2(edge, gain))


func _quad() -> void:
	var j := _positions.size() - 4
	_indices.append_array(PackedInt32Array([j, j + 1, j + 2, j + 2, j + 1, j + 3]))


func _tip(a: Vector3, b: Vector3, c: Vector3, base: Color, end: Color, power := 1.0) -> void:
	var j := _positions.size()
	_point(a, base, 1.0)
	_point(b, base, 1.0)
	_point(c, end, power)
	_indices.append_array(PackedInt32Array([j, j + 1, j + 2]))


## A strip tapering from offset a to b. Edges are +/-1 on a soft ribbon,
## 0 on a solid facet. The fade is evaluated per fragment.
func _strip(
	start: Vector3, end: Vector3, a: Vector3, b: Vector3, color: Color, gain: float, soft := true
) -> void:
	var e := 1.0 if soft else 0.0
	_point(start - a, color, gain, -e)
	_point(start + a, color, gain, e)
	_point(end - b, color, gain, -e)
	_point(end + b, color, gain, e)
	_quad()


func _arc(r: float, width: float, tint: Color, gain: float, soft := true) -> void:
	var edge := 1.0 if soft else 0.0
	for k in STEPS + 1:
		var a := TAU * float(k) / STEPS
		var d := Vector3(cos(a), 0.0, sin(a))
		_part.y = a
		_point(d * (r - width), tint, gain, -edge)
		_point(d * (r + width), tint, gain, edge)
		if k > 0:
			_quad()


func _lance() -> void:
	_part = Vector2(Part.RIDGE, 0)
	var tail := Vector3.LEFT
	var crest := tail * 0.17
	for d: Vector3 in [UP, Vector3.BACK]:
		_strip(tail, crest, d * 0.045, d * 0.21, Color(FROST, 0.46), 2.2)
		_strip(crest, Vector3.ZERO, d * 0.21, d * 0.034, Color(FROST, 0.46), 2.2)
		var side := d.cross(tail)
		var edge := crest + side * 0.032
		_tip(tail, crest - d * 0.088, edge, Color("2460dd"), Color("6ebbff"), 2.0)
		_tip(tail, crest + d * 0.065, edge, Color("438dff"), Color("7cbdff"), 1.5)
		_tip(crest - d * 0.088, edge, Vector3.ZERO, FROST, Color("e4ffff"), 3.2)
		_tip(crest + d * 0.065, edge, Vector3.ZERO, Color("7bdaff"), Color.WHITE, 2.5)
		_strip(tail, crest, d * 0.006, d * 0.012, Color("76dfff"), 2.5, false)


## Each impact fan stays the same size even when the shaft spans the room.
func _shards() -> void:
	var spikes: Array[Vector3] = [
		Vector3(0.51, 0.12, -0.49),
		Vector3(0.62, 0.28, -0.29),
		Vector3(0.93, 0.22, -0.09),
		Vector3(0.66, 0.03, 0.22),
		Vector3(0.57, -0.06, 0.46),
		Vector3(0.46, 0.44, 0.01),
	]
	for k in spikes.size():
		var p := spikes[k]
		_part = Vector2(Part.ICE, k * 0.18)
		var side := p.cross(UP).normalized()
		var lid := side.cross(p).normalized()
		var at := p * 0.6
		var base := p * (0.37 if k % 2 == 0 else 0.04)
		_strip(base, p, UP * 0.125, UP * 0.026, Color(FROST, 0.49), 2.5)
		var ridge := at + lid * 0.048
		var left := at - side * 0.065
		var right := at + side * 0.068
		_tip(left, right, base, Color("193da8"), Color("5bc3ff"), 1.7)
		_tip(left, ridge, p, Color("2144df"), Color("3c76ff"), 1.9)
		_tip(right, ridge, p, Color("569aff"), Color("c2faff"), 2.5)
		_tip(at - lid * 0.04, left, p, Color("1137b6"), Color("4aafff"), 2.0)
		var chip := p * (1.17 + k % 3 * 0.15) - UP * 0.05
		_tip(chip + side * 0.043, chip - side * 0.032, chip + p * 0.18, FROST, Color.WHITE, 2.4)
	_glint(Vector3.ZERO, FROST, 0.21)


func _glint(center: Vector3, hue: Color, size: float) -> void:
	_part = Vector2(Part.GLINT, 0)
	for axis: Vector3 in [Vector3.BACK, Vector3.RIGHT, UP]:
		var d := axis * size
		var w := Vector3(d.z, d.x, d.y)
		_strip(center - d, center + d, w, w, Color(hue, 0.48), 3.1)
		_tip(center - w * 0.21, center + w * 0.21, center + d, Color.WHITE, hue, 2.0)
		_tip(center - w * 0.21, center + w * 0.21, center - d, Color.WHITE, hue, 2.0)


func _thorns() -> void:
	_part = Vector2(Part.BLOOD, 0)
	_arc(0.75, 0.25, Color("910a2b", 0.27), 1.0, false)
	for r: float in [0.5, 1.0]:
		_arc(r, 0.073, Color(RED, 0.44), 3.0)
		_arc(r, 0.018, RED, 3.6)
		_arc(r, 0.004 if r == 1.0 else 0.003, Color("ff8087"), 3.0, false)
	for k in 8:
		var a := TAU * (float(k) + 0.12) / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		var t := d.cross(UP)
		_part = Vector2(Part.HOOK, a)
		_hook(d * 0.85, t, d, 0.94)
		_hook(d * 0.85 - t * 0.101, t, d, 0.46)
		_hook(d * 0.78 + t * 0.046, t, d, 0.36)


## A ruby hook is a swept diamond with a hooked-back spine and a lit cutting edge.
func _hook(base: Vector3, t: Vector3, d: Vector3, scale: float) -> void:
	var turn := base + (UP * 0.42 - t * 0.024 + d * 0.028) * scale
	var neck := base + (UP * 0.77 + t * 0.034 + d * 0.033) * scale
	var point := base + (UP * 1.04 + t * 0.167 + d * 0.015) * scale
	var rows: Array[Vector3] = [base, turn, neck, point]
	var sizes: Array[float] = [0.081, 0.035, 0.015, 0.0]
	var dirs: Array[Vector3] = [-t, d * 0.73, t, -d * 0.73]
	var tints: Array[Color] = [Color("ad0924"), Color("540621"), Color("770921"), RED]
	for j in 3:
		for i in 4:
			var x := dirs[i] * scale
			var y := dirs[(i + 1) % 4] * scale
			var c := tints[i]
			var tip := c.lerp(Color("ee1633"), (j + 1) * 0.21)
			_point(rows[j] + x * sizes[j], c, 0.46 + j * 0.31)
			_point(rows[j] + y * sizes[j], c, 0.46 + j * 0.31)
			_point(rows[j + 1] + x * sizes[j + 1], tip, 0.82 + j * 0.38)
			_point(rows[j + 1] + y * sizes[j + 1], tip, 0.82 + j * 0.38)
			_quad()
		var edge := rows[j] - t * sizes[j] * scale
		var end := rows[j + 1] - t * sizes[j + 1] * scale
		_strip(edge, end, t * 0.056 * scale, t * 0.039 * scale, Color(RED, 0.6), 3.3)
		_strip(edge, end, t * 0.0048 * scale, t * 0.004 * scale, Color("ff786e"), 2.1 + j, false)
	_tip(neck - t * 0.022 * scale, neck + d * 0.008 * scale, point, RED, Color.WHITE, 4.5)


func _strike() -> void:
	# Facing the game camera. Reuse the same corners at branch joins so the
	# vertex shader can bend every stroke without detaching the thinner forks.
	var spine := PackedVector2Array(
		[
			Vector2.ZERO,
			Vector2(0.13, 0.81),
			Vector2(-0.15, 1.48),
			Vector2(0.30, 2.56),
			Vector2(-0.16, 3.19),
			Vector2(0.61, 4.71),
			Vector2(-0.19, 5.86),
			Vector2(0.06, 6.72),
			Vector2(-0.70, 7.59),
			Vector2(0.09, 9.16),
			Vector2(-0.19, 10.77),
			Vector2(0.26, 13.0),
		]
	)
	_part = Vector2(Part.BOLT, 0)
	_stroke(
		PackedVector2Array(
			[
				spine[4],
				Vector2(-0.62, 3.35),
				Vector2(-0.55, 3.68),
				Vector2(-1.0, 3.99),
				Vector2(-1.13, 4.33)
			]
		),
		0.24
	)
	_stroke(
		PackedVector2Array(
			[
				spine[6],
				Vector2(0.51, 5.33),
				Vector2(0.41, 5.00),
				Vector2(0.92, 4.63),
				Vector2(0.82, 4.28)
			]
		),
		0.28
	)
	_stroke(
		PackedVector2Array(
			[spine[8], Vector2(-1.06, 7.45), Vector2(-0.96, 7.00), Vector2(-1.42, 6.72)]
		),
		0.21
	)
	_stroke(spine, 1.0)
	_glint(UP * 0.81, VIOLET, 0.25)
	for k in 9:
		var a := TAU * float(k) / 9.0
		var d := Vector3(cos(a), 0, sin(a))
		var p := d * (0.40 + 0.15 * sin(7.7 * k)) + UP * (0.84 + 0.24 * cos(4.0 * k))
		_tip(UP * 0.76 - d * 0.05, UP * 0.81, p, Color("ddd6ff"), VIOLET, 2.2)


func _stroke(points: PackedVector2Array, width: float) -> void:
	var widths := [0.27, 0.123, 0.036]
	var tints: Array[Color] = [Color("5327ff", 0.59), Color("7252ff", 0.93), Color("dddfff")]
	for layer in 3:
		var w := float(widths[layer]) * width
		var e := 0.0 if layer == 2 else 1.0
		for i in points.size():
			var p := Vector3(points[i].x, points[i].y, 0.0)
			var scale := (
				(1.0 - 0.77 * i / points.size()) if width < 0.8 else (0.75 if i == 0 else 1.0)
			)
			var x := Vector3.RIGHT * w * scale
			_point(p - x, tints[layer], 3.0, -e)
			_point(p + x, tints[layer], 3.0, e)
			if i > 0:
				_quad()


func _static_ring() -> void:
	_part = Vector2(Part.CURRENT, 0)
	_arc(1.0, 0.093, Color("752aff", 0.34), 2.5)
	_arc(1.0, 0.034, VIOLET, 3.3)
	_arc(1.0, 0.0059, Color("e0b3ff"), 2.2, false)


func _fire() -> void:
	_part = Vector2(Part.COAL, 0)
	_arc(0.956, 0.16, Color("d22203", 0.21), 1.8)
	_arc(1.0, 0.082, Color("ff4500", 0.4), 2.3)
	_arc(1.0, 0.022, Color("ff6900"), 2.8)
	_arc(1.0, 0.0045, Color("ffb632"), 3.3, false)
	for cluster in 5:
		var a := TAU * float(cluster) / 5.0 + 0.21 * sin(cluster * 4.8)
		for j in range(-4, 5):
			var phase := cluster * 4.57 + j * 7.03
			var angle := a + j * 0.075
			var d := Vector3(cos(angle), 0.0, sin(angle))
			var h := (0.79 - 0.147 * absf(j)) * (0.81 + 0.25 * sin(phase * 2.0))
			var at := d * (0.96 + 0.029 * cos(phase * 9.0))
			_flame(at, d.cross(UP), h, phase)
	for k in 49:
		var a := float(k) * 2.4
		var d := Vector3(cos(a), 0.0, sin(a))
		var p := d * (0.975 + 0.066 * sin(a * 2.2)) + UP * 0.04
		var w := d.cross(UP) * 0.012
		_part = Vector2(Part.EMBER, a)
		_tip(p - w, p + w, p + UP * 0.129 + w, Color("ff720b"), Color("fff392"), 3.3)


func _flame(at: Vector3, along: Vector3, h: float, phase: float) -> void:
	_part = Vector2(Part.FLAME, phase)
	var w := along * (0.027 + 0.071 * h)
	var p := at + UP * h
	var knee := at + UP * (h * 0.43) - w * 0.08
	var point := p + w * (0.5 + 0.73 * sin(phase))
	_strip(at, point, w * 1.87, w * 0.44, Color("ff4604", 0.47), 3.0)
	_tip(at - w, at + w, point, Color("ff950a"), Color("fa3401"), 1.45)
	_tip(at - w, knee + w * 0.52, point, Color("ff5f01"), Color("ff7e03"), 2.6)
	_tip(at - w * 0.6, at + w * 0.84, knee + UP * (0.28 * h), Color("fff25d"), Color("ff920a"), 2.6)


## A jump connects two actual hit positions. Its thinner kinked line leaves
## damage numbers at the landing point legible under the main forks.
func _jump() -> void:
	var line := PackedVector3Array(
		[
			Vector3.ZERO,
			Vector3(0.23, 0.035, 0.026),
			Vector3(0.34, -0.072, 0.012),
			Vector3(0.57, 0.095, -0.029),
			Vector3(0.69, 0.021, 0.018),
			Vector3.RIGHT,
		]
	)
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		for axis: Vector3 in [UP, Vector3.BACK]:
			_strip(a, b, axis * 0.065, axis * 0.065, Color("713aff", 0.31), 1.8)
			_strip(a, b, axis * 0.013, axis * 0.013, Color("ccaeff", 0.68), 2.3, false)


## During a full storm the larger pack fireball would shine through the
## Keeper's hood. Keep a small, directional core above the converging strikes.
func _cinder() -> void:
	var fire := Color("ff5404")
	var sun := Color("ffe28a")
	var nose := Vector3.RIGHT * 0.172
	var heel := Vector3.LEFT * 0.174
	for axis: Vector3 in [UP, Vector3.BACK]:
		_strip(heel, nose, axis * 0.32, axis * 0.21, Color(fire, 0.33), 2.8)
	for i in 7:
		var a := TAU * float(i) / 7.0
		var b := TAU * float(i + 1) / 7.0
		var first := Vector3(0, sin(a), cos(a)) * 0.14
		var second := Vector3(0, sin(b), cos(b)) * 0.14
		_tip(first, second, nose, Color("ffac31"), sun, 3.2)
		_tip(first, second, heel, Color("ffe66a"), fire, 2.9)
		var tail := Vector3.LEFT * (0.53 + 0.28 * sin(i * 5.2)) + UP * 0.066
		_tip(first, first * 0.54, tail + first * 0.34, fire, Color(fire, 0.0), 2.6)
		_tip(first * 0.94, first * 0.65, tail * 0.76, sun, Color(fire, 0.38), 2.6)
