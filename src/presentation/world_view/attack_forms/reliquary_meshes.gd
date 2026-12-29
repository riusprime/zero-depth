extends "fusion_meshes.gd"
## Sculpted vapor, clock inlays and weighted fragments. Only the small wash
## below the object uses an additive surface. Every prominent edge has depth.

const ENAMEL := Color("#452775")
const AMETHYST := Color("#AB7BFF")
const SKY := Color("#54EBFF")
const GILT := Color("#FFE090")
const STEEL := Color("#424158")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const O := Vector3.ZERO

const FLAME := preload("salvo_burn.gdshader")
static var _flare: ShaderMaterial
static var _ash: ShaderMaterial


static func material_for(layer: StringName) -> Material:
	if layer == &"ember_crown":
		if _flare == null:
			_flare = ShaderMaterial.new()
			_flare.shader = FLAME
		return _flare
	if layer == &"smoke":
		if _ash == null:
			_ash = ShaderMaterial.new()
			_ash.shader = FLAME
			_ash.set_shader_parameter("ash", true)
		return _ash
	return matter()


func shape(id: StringName) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	match id:
		&"time_dial":
			_dial()
		&"time_arrow":
			_sweep()
		&"time_spur":
			_spur()
		&"brass_slug":
			_slug()
		&"ignition":
			_ignition()
		&"ember_crown":
			_crown()
		&"cinder_claw":
			_claw()
		&"scale":
			_scale()
		&"smoke":
			_smoke()
		_:
			return mesh(id)
	return _bake(id)


func _tube(
	a: Vector3,
	b: Vector3,
	r0: float,
	r1: float,
	color: Color,
	heat: float,
	facets := 6,
	flat := 1.0,
	ridge := 0.0,
	metallic := 0.14
) -> void:
	var axis := (b - a).normalized()
	var y := (Y if absf(axis.y) < 0.98 else X).slide(axis).normalized()
	var z := y.cross(axis)
	var mid := (a + b) * 0.5
	var last := y * flat
	for i in range(1, facets + 1):
		var angle := TAU * i / facets
		var n := (y * cos(angle) * flat + z * sin(angle)) * (1.0 + ridge * (i % 2))
		var ca := a + last * r0
		var cb := a + n * r0
		var cc := b + last * r1
		var cd := b + n * r1
		var hue := color.darkened(0.13) if i % 2 else color
		var uv := Vector2(heat, metallic)
		_tri(ca, cb, cc, mid, hue, uv)
		_tri(cc, cb, cd, mid, hue, uv)
		_tri(a, ca, cb, mid, color, uv)
		_tri(b, cc, cd, mid, color, uv)
		last = n


func _dial() -> void:
	# A broken chapter ring with twelve raised trapezoidal hour markers.
	for i in 12:
		var theta := TAU * i / 12.0
		var strong := i % 3 == 0
		var rim := PackedVector2Array()
		var inner := 0.69 if strong else 0.78
		for p: Vector2 in [
			Vector2(0.75, -0.084),
			Vector2(1.0, -0.027),
			Vector2(1.0, 0.029),
			Vector2(inner, 0.084),
		]:
			rim.append(p.rotated(theta))
		_slab(rim, 0, 0.82 if strong else 0.37, SKY if strong else AMETHYST, Vector2(0.92, 0.34))
		var a := theta + 0.026
		var b := theta + TAU / 12.0 - 0.026
		var ledge := PackedVector2Array()
		for q: Vector2 in [Vector2(0.46, a), Vector2(0.58, a), Vector2(0.58, b), Vector2(0.46, b)]:
			ledge.append(Vector2.from_angle(q.y) * q.x)
		_slab(ledge, 0.0, 0.66, ENAMEL, Vector2(0.24, 0.6))
	_tube(O, Y * 0.64, 0.16, 0.18, ENAMEL, 0.1, 8)
	_tube(Y * 0.64, Y, 0.12, 0.06, SKY, 1.03, 6)


func _sweep() -> void:
	# Height increases along the backwards arc toward the arrowhead.
	var p := X * 0.687
	for i in range(1, 17):
		var t := i / 16.0
		var next := X.rotated(Y, t * 3.92) * (0.672 + 0.019 * cos(PI * t)) + Y * t * 0.19
		_tube(p, next, 0.014 + 0.047 * t, 0.018 + 0.047 * t, SKY, 0.88, 4)
		p = next
	var dir := Y.cross(p).normalized()
	_tube(p - dir * 0.1, p + dir * 0.24, 0.17, 0.002, SKY, 1.22, 4, 0.57)
	_tube(-X * 0.19, X * 0.53, 0.075, 0.002, AMETHYST, 0.97, 4, 0.56)


func _spur() -> void:
	for i in 6:
		var d := X.rotated(Y, i * TAU / 6.0)
		var b := d * 0.74
		var a := b + Y * 0.062
		_tube(a, b + Y * 0.35, 0.076, 0.12, ENAMEL, 0.34, 5)
		_tube(b + Y * 0.33, d + Y * 0.88, 0.105, 0.009, AMETHYST, 1.12, 4)
		_tube(d * 0.68 + Y * 0.16, d * 0.78 + Y * 0.66, 0.034, 0.003, SKY, 1.18, 4)


func _slug() -> void:
	_tube(-X * 0.36, X * 0.26, 0.42, 0.54, GILT, 0.66, 8)
	_tube(X * 0.244, X * 0.5, 0.54, 0.053, Color.WHITE, 2.98, 8)
	_tube(-X * 0.51, -X * 0.31, 0.34, 0.47, STEEL, 0.09, 8, 1, 0, 0.75)


func _ignition() -> void:
	_tube(O, X * 0.29, 0.26, 0.89, Color("#FFF397"), 1.23, 8)
	_tube(X * 0.28, X, 0.91, 0.002, Color("#FFC44E"), 1.33, 8)
	for i in 5:
		var d := Y.rotated(X, TAU * i / 5.0)
		_tube(
			X * 0.13 + d * 0.32,
			X * (0.56 + 0.22 * (i % 2)) + d * 1.33,
			0.26,
			0.003,
			Color("#FF6E1A"),
			0.81,
			5
		)


func _crown() -> void:
	# Curl the pressure lip back over a darker underside, broken in eight
	# scallops. Warm facets stay inside the true blast radius.
	for i in 8:
		var t := TAU * i / 8.0
		var previous := []
		for j in 5:
			var u := float(j) / 4.0
			var h := (0.17 + 0.57 * sin(PI * u)) * (0.71 + 0.28 * cos(7.43 * i))
			var axis := X.rotated(Y, t + (u * 0.91 + 0.045) * TAU / 8.0)
			var line := [
				axis * 0.45,
				axis * 0.77 + Y * h * 0.69,
				axis * 0.88 + Y * h,
				axis * 0.992 + Y * h * 0.73,
				axis,
			]
			if j > 0:
				for k in 4:
					var hue: Color = [Color("#AC3917"), Color("#FF8310"), GILT, Color("#FF6025")][k]
					var uv := Vector2([0.3, 0.83, 1.48, 0.67][k], 0.0)
					var mid := axis * 0.88 + Y * (h * 0.22)
					_tri(previous[k], previous[k + 1], line[k], mid, hue, uv)
					_tri(line[k], previous[k + 1], line[k + 1], mid, hue, uv)
			previous = line


func _claw() -> void:
	var heel := Vector3(-0.49, -0.01, 0)
	var joint := Vector3(-0.087, 0.87, 0.1)
	var tip := Vector3(0.48, 0.32, 0)
	_tube(heel, joint, 0.43, 0.29, STEEL, 0.03, 5, 0.57, 0.0, 0.62)
	_tube(joint, tip, 0.29, 0.007, Color("#AB8EEA"), 0.22, 5, 0.63)
	_tube(heel + X * 0.18, joint - Y * 0.21, 0.14, 0.089, Color("#FF1F46"), 1.42, 5)
	_tube(joint - Y * 0.21, tip + X * 0.01, 0.09, 0.006, Color("#FF8150"), 1.28, 4)


func _scale() -> void:
	_slab(
		PackedVector2Array(
			[
				Vector2(-0.46, -0.013),
				Vector2(-0.27, -0.51),
				Vector2(0.27, -0.44),
				Vector2(0.49, 0.12),
				Vector2(0.03, 0.51),
				Vector2(-0.28, 0.37)
			]
		),
		0,
		0.46,
		Color.WHITE,
		Vector2(0.43, 0.25),
		0.28,
		Vector2(-0.28, -0.03)
	)


func _smoke() -> void:
	_tube(-X * 0.48, X * 0.03, 0.17, 0.39, Color("#BEB5BD"), 0.02, 7, 0.93, 0.27)
	_tube(X * 0.02, X * 0.55, 0.39, 0.12, Color("#CFC2BB"), 0.04, 7, 0.93, 0.27)
