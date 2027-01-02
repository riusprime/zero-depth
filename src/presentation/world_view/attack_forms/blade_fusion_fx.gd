extends RefCounted
## Draw the active collision first, then optional highlights. No scene or particle
## instance is created during combat. Each silhouette is a folded or bevelled solid.

const KINDS := [
	&"iron_wake",
	&"counterweight",
	&"scissor_blades",
	&"blade_halo",
	&"undertow",
	&"outer_edge",
	&"harpoon",
	&"piston",
	&"backswing",
	&"fault_fan",
	&"crosscut",
	&"blade_stitch",
]

const STEEL := Color("#CAE5FF")
const BRASS := Color("#FFD27A")
const JADE := Color("#86F7DA")
const INK := Color("#181229", 0.76)


static func draw(fx, m: Dictionary) -> void:
	var age := float(m.span - m.left)
	var t := clampf(age / maxf(float(m.span), 1.0), 0.0, 1.0)
	var a := SimPlane.to_3d(m.a)
	var b := SimPlane.to_3d(m.b)
	var d := _unit(b - a)
	var r := float(m.radius)
	match m.kind:
		&"iron_wake", &"fault_fan":
			var p := a.lerp(b, t)
			var rise := minf(1.0, (1.0 - t) * 5.0)
			var size := 1.05 if m.kind == &"iron_wake" else 0.71
			if not fx._accent:
				fx._piece(&"breaker", p, _axes(d, size, size * rise, 1.93 * r), BRASS)
				if not fx._compact:
					var trail := p - d * size * 0.63
					fx._piece(
						&"breaker", trail, _axes(d, 0.66 * size, 0.35 * rise, r * 1.49), STEEL
					)
			else:
				_spark(fx, p, d, r, BRASS, t)
				if not fx._compact and not fx._still:
					var plume := _axes(d, minf(2.4, a.distance_to(p) + 0.45), 0.91 * rise, 2.44 * r)
					fx._piece(&"wake", p + Vector3.UP * 0.28, plume, Color(BRASS, 0.84 * rise))
					for j in 6:
						var u := fposmod(t * 3.0 + j * 0.618, 1.0)
						var side := (1.0 if j % 2 else -1.0) * r * (0.25 + 0.97 * u)
						var q := p + d.cross(Vector3.UP) * side - d * u * 1.35
						q.y = 0.16 + 3.4 * u * (1.0 - u) * rise
						var rotation := d.rotated(Vector3.UP, j + u * PI)
						var scale := (0.22 - 0.16 * u) * rise
						fx._piece(
							&"chip",
							q,
							_axes(rotation, scale, scale * 1.3, scale),
							BRASS if j % 3 else STEEL
						)
		&"counterweight":
			var fall := 1.0 if m.n != 0 else smoothstep(0.20, 0.68, t)
			var center := a + Vector3.UP * ((1.0 - fall) * 1.68 + 0.36)
			var scale := minf(1.0, float(m.left) / 6.0)
			if not fx._accent:
				var axis := d if fx._still else d.rotated(Vector3.UP, -fall * 1.8)
				fx._piece(&"weight", center, _axes(axis, scale, scale, scale), BRASS)
				if m.n == 0:
					_chain(fx, b + Vector3.UP * 0.38, center, 0.14)
			else:
				fx._light(a, d, r * 1.72, r * 1.72, INK, true)
				fx._light(a, d, r * 1.67, r * 1.67, Color(BRASS, 0.24 + 0.28 * fall))
				if m.n != 0:
					fx._spray(a, clampf(1.0 - float(m.left) / 9.0, 0.0, 1.0), 7, r, BRASS)
		&"scissor_blades":
			var p := a.lerp(b, t) + Vector3.UP * 0.43
			_crescent(fx, p, d, r * 2.8, 0.85, t, STEEL)
		&"blade_halo":
			var tangent := d.cross(Vector3.UP) * (-1.0 if m.n < 0 else 1.0)
			var p := b + Vector3.UP * (0.34 if m.n < 0 else 0.63)
			_crescent(fx, p, tangent, r * 2.85, 0.68, t, JADE)
		&"undertow", &"outer_edge", &"backswing":
			_sweep(fx, m, a, d, r, age, t)
		&"harpoon":
			var tip := b if int(m.target) >= 0 else a.lerp(b, t)
			a.y = 0.36
			tip.y = 0.42
			if not fx._accent:
				_chain(fx, a, tip, 0.15)
				fx._piece(&"barb", tip, _axes(d, 0.89, 1.1, 2.7 * r), BRASS)
			else:
				_spark(fx, tip, d, r, BRASS, t)
		&"piston":
			var l := 6.0 if age < 10.0 else 14.0
			var fade := clampf(1.0 - absf(age - l) / 6.4, 0.0, 1.0)
			var reach := (0.76 if age < 10.0 else 1.0) * (0.28 + fade * 0.72)
			_pierce(fx, a, a.lerp(b, reach), r, 0.30 if age < 10 else 0.56, STEEL, fade)
		&"crosscut":
			var strike := clampf((age - float(m.n) + 4.0) / 6.0, 0.0, 1.0)
			var p := a.lerp(b, strike) + Vector3.UP * (0.26 if m.n == 5 else 0.55)
			var size := maxf(0.12, 1.0 - maxf(0.0, age - float(m.n)) / 9.0)
			_crescent(fx, p, d, r * 3.25 * size, size, strike, BRASS)
			if fx._accent:
				_glint(fx, a, p, r, BRASS, size)
		&"blade_stitch":
			if m.n == 0:
				var height := 0.54 + (1.0 - smoothstep(0.0, 3.0, age)) * 0.78
				if not fx._accent:
					var tilt := _unit(-Vector3.UP + d * 0.24)
					fx._piece(&"needle", a + Vector3.UP * height, _axes(tilt, 1.18, 1, 1), JADE)
				else:
					_spark(fx, a, d, r, JADE, minf(age / 12.0, 1.0))
			else:
				_pierce(fx, a, b, r * 0.70, 0.39, JADE, 1.0 - t)


static func _sweep(
	fx, m: Dictionary, a: Vector3, d: Vector3, r: float, age: float, t: float
) -> void:
	var rear: bool = m.kind == &"backswing"
	var draw_in: bool = m.kind == &"undertow"
	var radius := r * (0.50 + t * 0.50)
	var tone := BRASS
	if draw_in:
		var start := r
		if not m.points.is_empty():
			start = maxf(r, (m.a as Vector2).distance_to(m.points[0]))
		radius = lerpf(start, r, smoothstep(0.0, 11.0, age))
		tone = JADE
	elif rear:
		radius = r * 0.88
		tone = STEEL
	var n := 6 if fx._compact else 10
	var full := PI if rear else TAU
	var pieces := n / 2 if rear else n
	var offset := 0.0 if fx._still else (t - 0.5) * (0.58 if rear else 1.32)
	var size := minf(1.0, float(m.left) * 0.32)
	var width := radius * full / pieces * 1.08
	for i in pieces:
		var theta := ((i + 0.5) / pieces - 0.5) * full + offset
		var radial := d.rotated(Vector3.UP, theta)
		var center := a + radial * radius + Vector3.UP * (0.22 + 0.08 * (i % 2))
		if not fx._accent:
			var side := -radial if draw_in else radial
			fx._piece(&"sabre", center, _axes(side, 0.58 * size, 0.83 * size, width), tone)
		elif not fx._compact and i % 2 == 0:
			fx._light(center, radial, 0.64, width, Color(tone, 0.32 * size))
			if not fx._still:
				var tangent := Vector3.UP.cross(radial)
				var arc := _axes(tangent, width * 1.7, 0.71 * size, 0.93)
				arc.x += radial * width * 0.35
				fx._piece(&"wake", center, arc, Color(tone, 0.75 * size))


static func _crescent(
	fx, p: Vector3, d: Vector3, width: float, size: float, t: float, tone: Color
) -> void:
	if not fx._accent:
		var blades := _axes(d, size, size, width)
		blades.z.y += 0.14 * size
		fx._piece(&"sabre", p, blades, tone)
		return
	_spark(fx, p, d, width * 0.40, tone, t)
	if not fx._compact and not fx._still:
		var trail := _axes(d, size * (1.8 + 0.39 * sin(PI * t)), size, width)
		trail.z.y += 0.14 * size
		fx._piece(&"wake", p + d * size * 0.18, trail, Color(tone, 0.88))


static func _pierce(
	fx, a: Vector3, b: Vector3, r: float, y: float, tone: Color, strength: float
) -> void:
	var d := _unit(b - a)
	var center := a.lerp(b, 0.5) + Vector3.UP * y
	var length := maxf(a.distance_to(b), 0.24)
	var thick := maxf(0.05, r * strength * 2.8)
	if not fx._accent:
		fx._piece(&"needle", center, _axes(d, length, thick, thick), Color(tone, strength))
	else:
		_glint(fx, a, b, r, tone, strength)
		if not fx._compact and not fx._still:
			var tail := _axes(d, length, 0.78, r * 3.6)
			fx._piece(&"wake", b + Vector3.UP * y, tail, Color(tone, 0.92 * strength))


static func _chain(fx, a: Vector3, b: Vector3, thickness: float) -> void:
	var d := _unit(b - a)
	var length := a.distance_to(b)
	var n := clampi(ceili(length / 0.29), 1, 6 if fx._compact else 14)
	var link := _axes(d, maxf(0.12, length / n * 1.35), thickness * 1.7, thickness * 1.7)
	for i in n:
		var at := a.lerp(b, (i + 0.5) / n)
		fx._piece(&"clasp", at, link.rotated(d, PI * 0.5 * (i % 2)), BRASS)


static func _spark(fx, p: Vector3, d: Vector3, r: float, tone: Color, t: float) -> void:
	fx._light(p, d, 1.17 * r, 1.83 * r, INK, true)
	fx._light(p, d, 1.28 * r, 1.75 * r, Color(tone, 0.35))
	if not fx._compact:
		fx._spray(p, t, 3, 0.74, tone)


static func _glint(fx, a: Vector3, b: Vector3, r: float, tone: Color, strength: float) -> void:
	var p := a.lerp(b, 0.5)
	fx._light(p, _unit(b - a), a.distance_to(b), 1.72 * r, Color(tone, strength * 0.46))


static func _axes(d: Vector3, length: float, height: float, width: float) -> Basis:
	var up := Vector3.RIGHT if absf(d.y) > 0.97 else Vector3.UP
	var across := d.cross(up).normalized()
	return Basis(d * length, across.cross(d) * height, across * width)


static func _unit(d: Vector3) -> Vector3:
	return d.normalized() if d.length_squared() > 0.00001 else Vector3.RIGHT
