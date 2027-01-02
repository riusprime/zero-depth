extends RefCounted
## Low-resolution garment cage. Indices run from the centre front (+X) round
## the right shoulder (+Z) to the back. Anchor, fold and free hem share a seam.
## The two live rows are integrated in the non-rotating player frame so a turn
## carries real momentum. Extra detail is bound to the rows by its sew weight.
const N := 8
const HIP := Vector3.UP * 0.42
const H := 1.0 / 120.0
const FALL := Vector3.DOWN * 1.85
const MAX_LAG := 0.208
const BACKSTOP := 0.037
const GROUND := 0.035
const MASS := [0.56, 0.72, 0.87, 0.98, 1.0, 0.98, 0.87, 0.72]

var top: Array[Vector3] = []
var hem: Array[Vector3] = []
var frame := Transform3D.IDENTITY
var _mid := PackedVector3Array()
var _rate := PackedVector3Array()
var _goal := PackedVector3Array()
var _radial := PackedVector3Array()
var _bend := PackedVector3Array()
var _contact := PackedVector3Array()
var _st := SurfaceTool.new()
var _pattern: Array[Vector3] = []
var _ready := false
var _floor := 0.0


func _init() -> void:
	top.resize(N)
	hem.resize(N)
	_mid.resize(N)
	_goal.resize(N)
	_rate.resize(N)
	_radial.resize(N)
	_bend.resize(N)
	_contact.resize(N)


func reset() -> void:
	_ready = false


func step(actor, dt: float, accel: Vector3) -> void:
	var xf: Transform3D = actor._cloak_frame()
	var target: Array[Vector3] = actor._spring_target
	var point: Array[Vector3] = actor._spring_pos
	var velocity: Array[Vector3] = actor._spring_vel
	var calm := ViewPrefs.reduced_motion
	var response := 0.35 if calm else 1.0
	var wind: Vector3 = -actor._vel_s * (1.03 + actor._dash) - accel * 0.26
	wind = wind.limit_length(64.0) * response
	var n := ceili(dt / H)
	var h := dt / n
	for i in N:
		var rest: Vector3 = actor._spring_rest[i]
		var normal := Vector3(rest.x, 0, rest.z).normalized()
		_radial[i] = xf.basis * normal
		# A collapsed skirt can put its rest pose below ground. Bound the target
		# first so the floor and maximum travel constraints can both be satisfied.
		target[i].y = maxf(GROUND, target[i].y)
		_goal[i] = (xf * actor._top_rest[i]).lerp(target[i], 0.5)
		if not _ready:
			_mid[i] = _goal[i]
			_rate[i] = Vector3.ZERO
	_ready = true
	for sub in n:
		# Couple offsets, never absolute coordinates, to retain intentional points.
		for i in N:
			var j := (i + 1) % N
			_bend[i] = (point[i - 1] - target[i - 1] + point[j] - target[j]) * 0.5
		for i in N:
			var offset := point[i] - target[i]
			var flex := _mid[i] - _goal[i]
			var mass: float = MASS[i]
			var force := (wind + FALL) * mass
			var edge := (_bend[i] - offset) * 47.0
			var tension := (flex * 2.0 - offset) * 32.0
			velocity[i] += (force + edge + tension - offset * 122.0 - velocity[i] * 11.6) * h
			_rate[i] += (force * 0.47 - flex * 171.0 - tension - _rate[i] * 16.0) * h
			point[i] += velocity[i] * h
			_mid[i] += _rate[i] * h
			var axis := _radial[i]
			var delta := point[i] - target[i]
			var into := delta.dot(axis)
			if into < -BACKSTOP:
				delta += axis * (-BACKSTOP - into)
				velocity[i] -= axis * minf(0, velocity[i].dot(axis))
			var rise := GROUND - target[i].y - delta.y
			if rise > 0.0:
				# Slide up the backstop. Vertical-only projection could push an
				# inclined panel back through the wearer when the hips roll.
				var tangent := Vector3.UP.slide(axis)
				delta += tangent * (rise / maxf(0.001, tangent.y))
				velocity[i].y = maxf(0, velocity[i].y)
			var limit := MAX_LAG * mass * (0.65 if calm else 1.0)
			if delta.length_squared() > limit * limit:
				delta = delta.limit_length(limit)
				velocity[i] *= 0.44
			point[i] = target[i] + delta
			var mid_offset := _mid[i] - _goal[i]
			mid_offset += axis * maxf(0.0, -0.5 * BACKSTOP - mid_offset.dot(axis))
			_mid[i] = _goal[i] + mid_offset.limit_length(limit * 0.48)


func begin(actor) -> void:
	var xf: Transform3D = actor._cloak_frame()
	_pattern = actor._spring_rest
	frame = xf.translated_local(-HIP)
	var inv := frame.affine_inverse()
	_floor = 0.045 + 0.22 * actor._slump
	for i in N:
		top[i] = actor._top_rest[i] + HIP
		var lag: Vector3 = actor._spring_pos[i] - actor._spring_target[i]
		var p: Vector3 = inv * actor._spring_pos[i]
		p.y = maxf(_floor, p.y + Vector2(lag.x, lag.z).length_squared() * 1.55)
		hem[i] = p
		_bend[i] = inv.basis * (_mid[i] - _goal[i]) if _ready else Vector3.ZERO
	if actor.stride:
		_contact.fill(Vector3.ZERO)
		var lower: Transform3D = inv * actor._leg_root.transform
		for i in 2:
			var joint: Transform3D = (
				lower * actor.legs[i].transform * actor.stride.knees[i].transform
			)
			var foot: Transform3D = joint * actor.stride.ankles[i].transform
			_deflect(joint.origin, 0.091)
			_deflect(foot.origin + foot.basis.x * 0.049, 0.106)
		for i in N:
			hem[i] += _contact[i]
	actor.cloak.transform = frame
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Pin the neckline at zero. Let the cut determine how much of each free
## point follows the fold and how much follows the edge.
# Project the moving knees and boots into the garment's local space. Only
# the panels that overlap a joint move, so a step lifts one fold at a time.
func _deflect(p: Vector3, radius: float) -> void:
	var positive := 1.0 if p.z >= 0 else -1.0
	for k in [0, 1, 2, 3, 4]:
		var i: int = k if positive > 0 else -k
		var point := hem[i]
		var overlap := smoothstep(-radius, 0.02, p.y - point.y)
		if overlap <= 0.0:
			continue
		var push := _contact[i]
		if k < 2:
			push.x = maxf(push.x, overlap * (p.x + radius + 0.038 - point.x))
		elif k > 2:
			push.x = minf(push.x, overlap * (p.x - radius - 0.024 - point.x))
		if k >= 1 and k <= 3:
			var reach := absf(p.z) + radius - absf(point.z)
			push.z = positive * maxf(absf(push.z), reach * overlap)
		push.y = Vector2(push.x, push.z).length() * 0.29
		_contact[i] = push.limit_length(0.224)


func vertex(i: int, weight: float, rest: Vector3) -> Vector3:
	var t := clampf(weight, 0, 1)
	var curve := 4.0 * t * (1.0 - t)
	var offset := hem[i] - _rest(i)
	var p := rest + offset * t + (_bend[i] - offset * 0.5 + _contact[i] * 0.6) * curve
	p.y = maxf(p.y, _floor)
	return p


func _rest(i: int) -> Vector3:
	return _pattern[i] + HIP


func end(actor, nape: Vector3, tail: Vector3) -> void:
	actor._place_back_rune(actor._cloak_frame(), frame * nape, frame * tail)
	var mesh: ClothMesh = actor._cloak_mesh
	mesh.redraw(_st.commit_to_arrays())
	_st.clear()


## Keep the grain of each fold constant across the inlaid piping. Each
## triangle uses clockwise winding even on the mirrored half of a panel.
func triangle(
	a: Vector3, b: Vector3, c: Vector3, dye: Color, normal := Vector3.ZERO, tip := Color.TRANSPARENT
) -> void:
	var cross := (c - a).cross(b - a)
	if cross.length_squared() < 1e-14:
		return
	if normal == Vector3.ZERO:
		var centre := (a + b + c) / 3.0
		normal = cross.normalized()
		if normal.dot(Vector3(centre.x, 0, centre.z)) < 0:
			normal = -normal
	if normal.dot(cross) < 0:
		var p := b
		b = c
		c = p
	_st.set_normal(normal)
	_st.set_color(tip if tip.a > 0 else dye)
	_st.add_vertex(a)
	if tip.a > 0:
		_st.set_color(dye)
	_st.add_vertex(b)
	_st.add_vertex(c)


func panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dye: Color) -> void:
	var normal := (d - b).cross(c - a).normalized()
	var p := a + b + c + d
	if normal.dot(Vector3(p.x, 0, p.z)) < 0:
		normal = -normal
	triangle(a, b, d, dye, normal)
	triangle(b, c, d, dye, normal)


## Press two ridges into the middle of a panel, leaving every boundary
## intact. Both ridges ride the four animated corners. Shared piping and
## neighbouring pieces therefore stay sewn together during a turn.
func pleat(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dye: Color) -> void:
	var outward := (a + b + c + d) * Vector3(1, 0, 1)
	var span := minf(a.distance_to(d), b.distance_to(c))
	if span < 0.06 or not ArtLayers.has(ArtLayers.ACTORS):
		panel(a, b, c, d, dye)
		return
	var ridge := outward.normalized() * minf(0.018, span * 0.092)
	var l := a.lerp(b, 0.38).lerp(d.lerp(c, 0.38), 0.34) + ridge
	var r := a.lerp(b, 0.57).lerp(d.lerp(c, 0.57), 0.77) + ridge * 0.85
	var crest := dye.lightened(0.08)
	triangle(l, a, b, dye.darkened(0.3), Vector3.ZERO, dye)
	triangle(b, r, l, dye, Vector3.ZERO, dye.darkened(0.21))
	triangle(r, b, c, dye.darkened(0.11), Vector3.ZERO, crest)
	triangle(l, d, a, dye.darkened(0.13), Vector3.ZERO, dye)
	triangle(d, l, r, crest, Vector3.ZERO, dye.darkened(0.06))
	triangle(r, c, d, dye, Vector3.ZERO, crest)


func border(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dye: Color, gold: Color) -> void:
	var l := d.lerp(a, 0.049 / maxf(0.1, a.distance_to(d)))
	var r := c.lerp(b, 0.049 / maxf(0.1, b.distance_to(c)))
	var u := d.lerp(l, 0.66)
	var v := c.lerp(r, 0.66)
	pleat(a, b, r, l, dye)
	panel(l, r, v, u, gold)
	panel(u, v, c, d, dye.darkened(0.17))
