extends RefCounted
## Every motion reads the same saved mark as its hit. The mesh pass preserves the
## attacking edge. A second budgeted pass adds spill, reflections and fragments.

const KINDS := [
	&"orrery",
	&"crownfall",
	&"starcrusher",
	&"prism_bloom",
	&"afterimage",
	&"relay_sigil",
	&"murmuration",
	&"comet_nest",
	&"twin_reap",
	&"riptide",
	&"fault_star",
	&"fireflies",
]

const GOLD := Color("#ffd086")
const ICE := Color("#65efff")
const VIOLET := Color("#bb92ff")
const MAGENTA := Color("#ff62bf")
const ORANGE := Color("#ff902f")
const GREEN := Color("#caff69")
const PEARL := Color("#fff9e4")
const DARK := Color("#0c092a", 0.75)
const SKY := Color("#43b4ff")
const FAN := [Color("#ff65ab"), Color("#ffde75"), Color("#65f9ff")]


static func _dir(path: Vector3) -> Vector3:
	return Vector3.RIGHT if path.length_squared() < 0.00001 else path.normalized()


static func _basis(d: Vector3, length: float, height: float, width: float) -> Basis:
	var x := _dir(d)
	var z := x.cross(Vector3.UP if absf(x.y) < 0.98 else Vector3.FORWARD).normalized()
	return Basis(x * length, z.cross(x) * height, z * width)


static func draw(fx, m: Dictionary) -> void:
	var age := float(m.span - m.left)
	var t := clampf(age / float(m.span), 0.0, 1.0)
	var fade := clampf(float(m.left) / 5.0, 0.025, 1.0)
	var a := SimPlane.to_3d(m.a)
	var b := SimPlane.to_3d(m.b)
	var d := _dir(b - a)
	var r := float(m.radius)
	match m.kind:
		&"orrery":
			_orbit(fx, m, a.lerp(b, t), t, fade)
		&"crownfall":
			_crown(fx, a, float(m.get("descent", age)), r, fade, m.get("wand", {}))
		&"starcrusher":
			_gravity(fx, a, t, r, fade)
		&"prism_bloom", &"fault_star":
			_splinter(fx, m, a, age, fade)
		&"afterimage":
			var since := age - float(m.n)
			if since < 0:
				return
			if m.has("wand"):
				_replay(fx, m, since, fade)
			else:
				_afterimage(fx, a, b, d, since, fade)
		&"relay_sigil":
			_relay(fx, a, b, d, r, age - float(m.n), fade)
		&"murmuration", &"twin_reap":
			if not m.has("wand") or age >= m.wand.delay:
				_wing(fx, m, d, t, fade)
		&"comet_nest":
			_comet(fx, a, b, d, age, r, fade)
		&"riptide":
			_tide(fx, a.lerp(b, t), d, r * 2.0, t)
		&"fireflies":
			_firefly(fx, m, a, b, age, fade)


static func _orbit(fx, m: Dictionary, p: Vector3, t: float, fade: float) -> void:
	var spin := 0.0 if fx._still else t * TAU * 2.0
	var d := Vector3.RIGHT.rotated(Vector3.UP, spin)
	var radius := 1.75 * minf(1.0, (t + 0.02) * 6.42)
	if m.target >= 0:
		radius = 1.75 * clampf(float(m.span - m.left) / 7.0, 0.01, 1.0)
	var moon := float(m.radius) / 0.52
	p.y = 0.41
	if not fx._accent:
		var rail := _basis(d, radius * 2, 0.77, radius * 2)
		fx._piece(&"astrolabe", p, rail, Color(GOLD, fade))
		for i in 2:
			var q := p + d * (radius if i == 0 else -radius)
			if i < m.points.size():
				q = SimPlane.to_3d(m.points[i], 0.57)
			fx._piece(
				&"votive",
				q,
				_basis(d, 0.77, 0.89, 0.77).scaled(Vector3.ONE * moon),
				ICE if i == 0 else SKY
			)
		return
	_spill(fx, p, d, radius, ICE, fade)
	if not fx._compact:
		fx._piece(
			&"astrolabe", p, _basis(d, radius * 1.6, 0.84, radius * 1.2).rotated(d, 0.48), PEARL
		)
		fx._piece(&"votive", p, _basis(d, 0.42, 0.65, 0.42), GOLD)
		for i in m.points.size():
			fx._spray(SimPlane.to_3d(m.points[i], 0.36), fmod(t * 3.0, 1.0), 4, 0.56, ICE)


static func _crown(fx, p: Vector3, age: float, r: float, fade: float, wand: Dictionary) -> void:
	var u := clampf(age / 17.0, 0, 1)
	var since := age - 17.0
	var back := false
	if not wand.is_empty():
		for pulse: Vector2i in wand.pulses:
			if pulse.x <= age:
				since = age - pulse.x
		back = wand.rewind > 0 and age > wand.pulses[-1].x
	var hit := clampf(since / 19.0, 0, 1)
	var d := Vector3.RIGHT.rotated(Vector3.UP, 0.0 if fx._still else u * 1.65)
	if not fx._accent:
		var diameter := r * (0.62 + 0.26 * u) * fade
		var h := (1.0 - u * u) * (0.64 if fx._still else 2.24)
		var crown := _basis(d, diameter, 1.45 * fade, diameter)
		fx._piece(&"coronet", p + Vector3.UP * (h + 0.06), crown, GOLD)
		fx._piece(&"votive", p + Vector3.UP * (h + 0.55), _basis(d, 1.1, 1.29, 1.1), VIOLET)
		if back and since > 8.0:
			return
		var width := 2.0 * r * ((8.5 - since) / 8.0 if back else 1.0)
		fx._piece(
			&"astrolabe",
			p + Vector3.UP * 0.08,
			_basis(d, width, fade, width),
			Color(ICE if back else VIOLET, u)
		)
		return
	if not back:
		_spill(fx, p, d, r, VIOLET, 0.45 + hit)
		if since >= 0.0:
			fx._spray(p, hit, 12, r, MAGENTA)


static func _gravity(fx, p: Vector3, t: float, r: float, fade: float) -> void:
	var radius := r * (1.0 - 0.81 * smoothstep(0.0, 0.71, t))
	var size := (0.74 + t * 0.53) * fade
	var d := Vector3.RIGHT.rotated(Vector3.UP, 0.0 if fx._still else -t * 3.95)
	p.y = 0.47
	if not fx._accent:
		fx._piece(&"votive", p, _basis(d, size, size * 1.33, size), Color("#291554"))
		for k in 3 if fx._compact else 6:
			var arm := d.rotated(Vector3.UP, k * (TAU / 3 if fx._compact else TAU / 6))
			var at := p + arm * (radius * 0.68) + Vector3.UP * (0.13 if k % 2 else -0.05)
			fx._piece(
				&"facet_ray", at, _basis(-arm, radius * 0.88, 0.23 * fade, 0.32 * fade), MAGENTA
			)
		return
	_spill(fx, p, d, radius * 1.2, MAGENTA, fade)
	fx._piece(&"astrolabe", p, _basis(d, radius * 2, 1.0, radius * 1.6).rotated(d, 0.28), VIOLET)
	if t > 0.60:
		fx._spray(p, (t - 0.6) * 2.5, 10, r * 0.9, VIOLET)


## Faceted prisms refract from the actual first beam contact. The lance's mineral
## fault erupts from below and fans out over six independently clipped segments.
static func _splinter(fx, m: Dictionary, p: Vector3, age: float, fade: float) -> void:
	var fault: bool = m.kind == &"fault_star"
	var peak := 6.0 if fault else 2.0
	var rise := 0.23 + 0.77 * smoothstep(0.0, peak, age)
	var col := ORANGE if fault else ICE
	if not fx._accent:
		var s := (1.1 if fault else 0.77) * fade
		fx._piece(&"votive", p + Vector3.UP * 0.59, _basis(Vector3.RIGHT, s, s * 1.45, s), col)
	else:
		_spill(fx, p, Vector3.RIGHT, 1.1, col, fade)
		if age >= peak:
			fx._spray(p, (age - peak) / (float(m.span) - peak), 8, 1.86, col)
	for k in m.points.size():
		var tip := SimPlane.to_3d(m.points[k])
		var axis := tip - p
		var length := axis.length() * rise
		if length < 0.03:
			continue
		var d := axis.normalized()
		var tint: Color = (GOLD if k % 2 == 0 else ORANGE) if fault else FAN[k % 3]
		if not fx._accent:
			var scale := (0.59 if fault else 0.31 * float(m.radius) / 0.32) * fade
			var direction := d + Vector3.UP * (0.25 if fault else 0.0)
			var q := p + d * length * 0.5 + Vector3.UP * (0.4 if fault else 0.58)
			fx._piece(&"facet_ray", q, _basis(direction, length, scale, scale), tint)
		elif not fx._compact:
			fx._light(p + d * length * 0.5, d, length * 1.2, 0.67, Color(tint, fade * 0.67))
			var gleam := p + d * length * 0.89 + Vector3.UP * 0.49
			fx._piece(&"spark", gleam, _basis(d, 0.67, 0.2, 0.2), PEARL)


## Replay from the original tip. One facet per recorded leg instead of a
## straight line across bounces. Draw a single travelling glint per path.
static func _replay(fx, m: Dictionary, age: float, fade: float) -> void:
	var points: PackedVector2Array = m.points
	var widths: PackedFloat32Array = m.wand.widths
	var hit := age >= 17.0
	var left := INF
	if not hit:
		left = 0.0
		for j in widths.size():
			left += points[j].distance_to(points[j + 1])
		left *= 0.07 + age * 0.025
	for j in range(widths.size() - 1, -1, -1):
		var start := SimPlane.to_3d(points[j + 1], 0.55)
		var delta := SimPlane.to_3d(points[j], 0.55) - start
		var span := minf(delta.length(), left)
		var d := _dir(delta)
		var width := widths[j] * fade * (1.6 if hit else 0.48)
		if not fx._accent:
			fx._piece(
				&"facet_ray",
				start + d * span * 0.5,
				_basis(d, span, width, width),
				ICE if hit else VIOLET
			)
		left -= span
		if left <= 0.001 or j == 0:
			if fx._accent:
				var tip := start + d * span
				fx._piece(
					&"astrolabe",
					tip,
					_basis(d, 0.92, 0.65, 0.92).rotated(d.cross(Vector3.UP), PI * 0.5),
					ICE
				)
				if hit and not fx._compact:
					fx._spray(tip, (age - 17.0) / 13.0, 8, 1.27, VIOLET)
			break


static func _afterimage(fx, a: Vector3, b: Vector3, d: Vector3, age: float, fade: float) -> void:
	var dist := maxf(0.04, a.distance_to(b))
	var hit := age >= 17.0
	var span := dist * (1.0 if hit else (0.07 + age * 0.025))
	var p := a + d * span * 0.5 + Vector3.UP * 0.55
	var stripe := d.cross(Vector3.UP) * (0.09 if hit else 0.24)
	if not fx._accent:
		var size := (0.38 if hit else 0.14) * fade
		for side in [-1, 1]:
			fx._piece(
				&"facet_ray",
				p + stripe * float(side),
				_basis(d, span, size, size),
				VIOLET if side > 0 else ICE
			)
	else:
		var q := a + d * span
		q.y = 0.56
		fx._piece(
			&"astrolabe", q, _basis(d, 0.92, 0.65, 0.92).rotated(d.cross(Vector3.UP), PI * 0.5), ICE
		)
		if hit:
			fx._light(p, d, dist, 0.62, Color(ICE, fade * 0.79))
			fx._spray(q, (age - 17.0) / 13.0, 8, 1.27, VIOLET)


static func _relay(
	fx, a: Vector3, p: Vector3, d: Vector3, r: float, since: float, fade: float
) -> void:
	var t := clampf(since / 14.0, 0, 1)
	var path := d.rotated(Vector3.UP, 0.0 if fx._still else (t - 1.0) * 1.75)
	var outer := r * (0.55 + 1.45 * smoothstep(-8.0, 1.0, since))
	if not fx._accent:
		fx._piece(&"astrolabe", p + Vector3.UP * 0.09, _basis(path, outer, fade, outer), PEARL)
		fx._piece(
			&"seal",
			p + Vector3.UP * 0.08,
			_basis(path, outer * 0.58, 0.36 * fade, outer * 0.58),
			GOLD
		)
		return
	_spill(fx, p, d, outer * 0.62, GOLD, fade)
	if since >= 0:
		fx._spray(p, t, 14, r * 0.93, GOLD)
	else:
		var handoff := a.lerp(p, clampf(1.0 + since / 11.0, 0, 1))
		fx._piece(&"votive", handoff + Vector3.UP * 0.5, _basis(d, 0.45, 0.64, 0.45), GOLD)


static func _wing(fx, m: Dictionary, d: Vector3, t: float, fade: float) -> void:
	var p := SimPlane.to_3d(m.a, 0.52)
	if m.points.size() >= 2:
		p = SimPlane.to_3d(m.points[1], 0.58)
		var delta := p - SimPlane.to_3d(m.points[0], 0.58)
		if delta.length_squared() > 0.00001:
			d = delta.normalized()
	var blade: bool = m.kind == &"twin_reap"
	var size := float(m.radius) / 0.47 if m.has("wand") else 1.0
	var col := MAGENTA if blade else VIOLET
	var flank := d.cross(Vector3.UP) * float(m.n)
	var spin := 0.0 if fx._still else t * 7.3 * float(m.n)
	if not fx._accent:
		if blade:
			var b := _basis(d.rotated(Vector3.UP, spin), 1.37, 1.55, 1.37)
			fx._piece(&"sickle", p, b.rotated(d, 0.21).scaled(Vector3.ONE * size), col)
		else:
			var pitch := 0.17 if fx._still else sin(t * TAU * 1.5) * 0.45
			for j in 3:
				var arm := p + (flank * (0.18 * j) - d * (0.14 * j)) * size
				var aim := _dir(d - flank * (0.24 + j * 0.18))
				var shape := _basis(aim, 1.42 - j * 0.18, 0.43, 0.42)
				fx._piece(
					&"feather",
					arm,
					shape.rotated(d, pitch).scaled(Vector3.ONE * size),
					PEARL if j == 0 else col
				)
		return
	_spill(fx, p, d, 0.79, col, fade)
	if fx._compact:
		return
	if not fx._still:
		var wake := _basis(d, 2.1, 0.93, 1.24 if blade else 0.89)
		wake.x += flank * 0.37
		fx._piece(&"wake", p, wake.rotated(d, sin(spin) * 0.32), Color(col, fade * 0.78))
	for k in 6:
		var u := float(k + 1) / 7.0
		var tail := p - d * (1.8 * u) - flank * (u * u * 0.55)
		tail.y += sin(u * TAU + spin) * 0.19
		var s := (1.0 - u) * 0.24
		fx._piece(&"spark", tail, _basis(d, s * 3.0, s, s), Color(col, fade))


static func _comet(
	fx, a: Vector3, b: Vector3, d: Vector3, age: float, r: float, fade: float
) -> void:
	var t := clampf((age - 15.0) / 19.0, 0.0, 1.0)
	var q := a.lerp(b, t)
	var size := minf(1.0, 0.32 + age * 0.052) * fade * r / 1.68
	var turn := 0.0 if fx._still else age * 0.24
	q.y = (1.0 - t * t) * (0.85 if fx._still else 1.94) + 0.25
	if not fx._accent:
		fx._piece(&"votive", q, _basis(d.rotated(Vector3.UP, turn), size, size, size), ORANGE)
		for i in 3:
			var axis := d.rotated(Vector3.UP, turn + TAU * i / 3.0)
			var p := q + axis * size * 0.72
			fx._piece(&"votive", p, _basis(axis, 0.34, 0.41, 0.34), GOLD)
		return
	_spill(fx, q, d, size + 0.26, ORANGE, fade)
	if age > 34.0:
		fx._spray(b, (age - 34.0) / 12.0, 11, r, ORANGE)
	elif t > 0.0:
		var trail := _dir(-d + Vector3.UP * t)
		for i in 1 if fx._compact else 3:
			var side := trail.rotated(d, i * 0.25)
			var tail := 1.65 + float(i) * 0.32
			fx._piece(&"facet_ray", q + side * tail * 0.53, _basis(side, tail, 0.32, 0.49), GOLD)


static func _tide(fx, p: Vector3, d: Vector3, width: float, t: float) -> void:
	var flank := d.cross(Vector3.UP)
	if not fx._accent:
		var b := _basis(d, 1.3, 0.96, width)
		fx._piece(&"crest", p, b, ICE)
		if not fx._compact:
			fx._piece(&"crest", p - d * 0.69, _basis(d, 0.87, 0.56, width * 0.84), SKY)
		return
	fx._light(p, d, 1.61, width * 0.85, Color(SKY, 0.73))
	if fx._compact:
		return
	if not fx._still:
		var foam := _basis(d, 2.35 + t * 0.7, 1.23, width)
		fx._piece(&"wake", p + Vector3.UP * 0.27, foam, Color(ICE, 0.85))
	for k in 13:
		var u := 0.5 if fx._still else fmod(t * 3.0 + float(k) * 0.618, 1.0)
		var side := (float(k) / 12.0 - 0.5) * width
		var spray := p + flank * side - d * (u + 0.31)
		spray.y = 0.51 + 3.6 * u * (1.0 - u)
		fx._piece(&"chip", spray, _basis(-d, 0.16, 0.18, 0.16), PEARL if k % 2 == 0 else ICE)


static func _firefly(fx, m: Dictionary, a: Vector3, b: Vector3, age: float, fade: float) -> void:
	var u := minf(1.0, age / 14.0)
	if age >= 14 and not m.points.is_empty():
		a = b
		b = SimPlane.to_3d(m.points[0])
		u = minf(1.0, (age - 14.0) / 8.0)
	var d := _dir(b - a)
	var p := a.lerp(b, u)
	p.y = 0.54 + 2.4 * u * (1.0 - u)
	if not fx._accent:
		fx._piece(&"scarab", p, _basis(d, 0.74, 0.81, 0.74), GREEN)
		var stroke := 0.52 if fx._still else 0.41 + sin(age * 1.36) * 0.33
		for side: int in [-1, 1]:
			var arm := d.cross(Vector3.UP) * side
			var q := p + arm * (0.3 - stroke * 0.08) + Vector3.UP * (0.21 * stroke)
			var shape := _basis(_dir(arm - d * 0.7), 0.67, 0.12, 0.37)
			fx._piece(&"leaf", q, shape.rotated(d, stroke * side), PEARL)
		return
	_spill(fx, p, d, 0.76, GREEN, fade)
	if not fx._compact:
		if not fx._still:
			fx._piece(&"wake", p, _basis(d, 1.21, 0.58, 0.67), Color(GREEN, fade * 0.68))
		fx._spray(p - d * 0.42, u * 0.57, 5, 0.76, GREEN)


static func _spill(fx, p: Vector3, d: Vector3, r: float, col: Color, strength: float) -> void:
	fx._light(p, d, r * 1.63, r * 1.48, DARK, true)
	fx._light(p, d, r * 1.93, r * 1.74, Color(col, 0.59 * strength))
