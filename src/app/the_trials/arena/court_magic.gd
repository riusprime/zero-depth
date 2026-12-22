extends "res://src/presentation/world_view/attack_forms/astral_fragments.gd"
## Court magic uses the same pooled geometry as the Keeper's spells.
## The floor projection marks the actual area of influence, so moving water,
## thorns and vapor above it can stay low and clear of attack windups.

const TrialWorld := preload("../trial_world.gd")
const Arena := preload("../trial_arena.gd")
const Seal := preload("../turning_seal.gd")
const PROJECTOR := preload("intervention.gdshader")
const SURFACES := [&"blackout", &"flood", &"divide", &"echoing_steps", &"crowns_gaze"]
const SILVER := Color("#d7daff")
const GOLD := Color("#ffcd68")
const TEAL := Color("#54ffdb")
const TIDE := Color("#42bafe")
const CURSE := Color("#f24370")
const VIOLET := Color("#b17cff")
const DANGER := Color("#ff5938")
const GLOW := Color("#ffab54")
const PILLARS := 3

var _pool := MeshInstance3D.new()
var _floor_mat := ShaderMaterial.new()
var _phase := -1
var _kind := &""
var _veils: Array[MeshInstance3D] = []


func setup(centre: Vector2, radius: float) -> void:
	name = "Interventions"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (radius * 2.0)
	_floor_mat.shader = PROJECTOR
	_floor_mat.render_priority = -5
	_floor_mat.set_shader_parameter(&"radius", radius)
	_pool.mesh = plane
	_pool.material_override = _floor_mat
	_pool.position = SimPlane.to_3d(centre, 0.057)
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pool)
	_pool.hide()
	for i in PILLARS:
		var n := MeshInstance3D.new()
		var curtain := PlaneMesh.new()
		curtain.size = Vector2(1.0, 1.0)
		curtain.orientation = PlaneMesh.FACE_Z
		curtain.subdivide_width = 49
		curtain.subdivide_depth = 8
		n.mesh = curtain
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = preload("veil.gdshader")
		m.render_priority = -3
		n.material_override = m
		add_child(n)
		n.hide()
		_veils.append(n)


func sync(w: TrialWorld) -> void:
	begin(w.tick, w.player_pos())
	for n in _veils:
		n.hide()
	var arena := w.director.arena
	var combat := w.phase_number > 0 and not w.at_altars() and not w.choosing_card()
	_pool.visible = combat and arena.active and arena.kind in SURFACES
	if combat:
		_arrivals(w)
		if arena.active:
			_event(w, arena)
		elif w.seal.active:
			_hazard(w.seal)
	finish()


func _arrivals(w: TrialWorld) -> void:
	var director := w.director
	for i in director.marks.size():
		var p := SimPlane.to_3d(director.marks[i])
		var v := director.mark_fraction(i, w.combat_ticks)
		var marked := director.marked() and director.mark_kind(i) == director.star_kind
		var c := GOLD if marked else VIOLET
		var r := 1.56 if marked else 0.85
		var n := 16 if marked else 9
		patch(p, r * 1.3, c, 0.48 + 0.41 * v, i)
		glow(p + UP * 0.12, r * (0.25 + 0.22 * v), c, 0.75 * v, i)
		for j in n:
			var d := around(j * TAU / n + 2.0 * v)
			var pos := p + d * r * (0.93 - 0.61 * v)
			var h := (0.2 + 0.64 * variation(j + 5)) * v
			shard(pos, UP * h - d * v * 0.22, 0.065, c, j, Form.CRYSTAL, 1.52)
			fleck(pos + UP * (h + 0.41 * (1.0 - v)), UP * 0.14, 0.046, SILVER, j)


func _event(w: TrialWorld, a: Arena) -> void:
	if _pool.visible:
		_projections(w, a)
	if a.is_curse():
		var origin := SimPlane.to_3d(a.throne, 2.64)
		glow(origin, 1.42, CURSE, 0.67)
		if a.age < 146:
			_crown(SimPlane.to_3d(w.player_pos(), 2.34), CURSE, 0.61)
			tether(
				origin,
				SimPlane.to_3d(w.player_pos(), 2.71),
				0.052,
				Color(CURSE, clampf(1.0 - a.age / 78.0, 0.0, 1.0))
			)
	match a.kind:
		&"hunt":
			var i := w.actors.index_of(a.leader_id)
			if i > 0:
				var p := SimPlane.to_3d(w.actors.pos(i))
				_crown(p + UP * 2.32, GOLD, 0.63)
				patch(p, 1.45, GOLD, 0.78)
		&"blackout":
			for j in a.lanterns.size():
				var p := SimPlane.to_3d(a.lanterns[j])
				var at := p + UP * (1.05 + 0.12 * sin(time * 2.2 + j))
				var r := 0.49
				glow(at, r, GOLD, 0.78, j)
				shard(at - UP * 0.38, UP * 0.81, 0.19, GOLD, j, Form.CRYSTAL, 2.65)
				for k in 4:
					var d := around(k * TAU * 0.25 + time * 0.65)
					shard(at + d * 0.25 - UP * 0.23, UP * 0.41 + d * 0.1, 0.048, GOLD, k)
					fleck(
						at + d * 0.44 + UP * sin(time * 2.0 + k) * 0.36, UP * 0.16, 0.043, GOLD, k
					)
		&"double_trouble":
			_bond(w, a)
		&"flood":
			if a.casting:
				_tide(a)
		&"divide":
			_barriers(a)
		&"echoing_steps":
			for j in a.prints.size():
				var u := a.print_fraction(j)
				var p := SimPlane.to_3d(a.prints[j])
				if a.print_striking(j):
					_strike(p, a.PRINT_RADIUS, float(a.age % a.PULSE) / a.PULSE)
				elif u < 1.0:
					_crown(p + UP * (1.9 - u * 1.55), CURSE, 0.49)
		&"crowns_gaze":
			if a.casting:
				_beam(a)
		&"tithe":
			_tithe(w, a)
	if a.guard_id >= 0:
		var i := w.actors.index_of(a.guard_id)
		if i > 0:
			_shield(SimPlane.to_3d(w.actors.pos(i)), w.actors.radius[i] + 0.21)


func _projections(w: TrialWorld, a: Arena) -> void:
	var m := _floor_mat
	if _phase != w.phase_number or _kind != a.kind:
		_phase = w.phase_number
		_kind = a.kind
		m.set_shader_parameter(&"event_id", SURFACES.find(a.kind))
		match a.kind:
			&"blackout":
				var lights := PackedVector2Array()
				for p in a.lanterns:
					lights.append(p - a.centre)
				m.set_shader_parameter(&"lights", lights)
				m.set_shader_parameter(&"width", a.LANTERN_RADIUS)
			&"divide":
				m.set_shader_parameter(&"half_gap", a.HALF_GATE)
				m.set_shader_parameter(&"width", a.HALF_WALL)
			&"flood":
				m.set_shader_parameter(&"half_gap", a.HALF_GAP)
				m.set_shader_parameter(&"width", a.HALF_TIDE)
			&"echoing_steps":
				m.set_shader_parameter(&"width", a.PRINT_RADIUS)
			&"crowns_gaze":
				m.set_shader_parameter(&"width", a.HALF_BEAM)
	m.set_shader_parameter(&"time", time * (0.19 if ViewPrefs.reduced_motion else 1.0))
	m.set_shader_parameter(&"axis", a.axis)
	m.set_shader_parameter(&"across", a.across)
	m.set_shader_parameter(&"warning", a.warning_fraction())
	m.set_shader_parameter(&"striking", a.striking())
	match a.kind:
		&"flood":
			_pool.visible = a.casting
			m.set_shader_parameter(&"gap", a.gap)
			m.set_shader_parameter(&"front", a.front)
		&"divide":
			m.set_shader_parameter(&"gates", a.gates)
			m.set_shader_parameter(&"future", a.next_gates)
		&"echoing_steps":
			_pool.visible = a.casting
			var points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			var ages := Vector3.ZERO
			for i in a.prints.size():
				points[i] = a.prints[i] - a.centre
				ages[i] = a.print_fraction(i)
				if ages[i] >= 1.0 and not a.print_striking(i):
					ages[i] = -1.0
			m.set_shader_parameter(&"stamps", a.prints.size())
			m.set_shader_parameter(&"prints", points)
			m.set_shader_parameter(&"ages", ages)
		&"crowns_gaze":
			_pool.visible = a.casting
			m.set_shader_parameter(&"gap", (a.throne - a.centre).dot(a.across))


func _crown(p: Vector3, c: Color, r: float) -> void:
	var side := Vector3(0.707107, 0, -0.707107)
	for i in range(-2, 3):
		var h := r * (1.0 if i == 0 else (0.61 if absi(i) == 1 else 0.83))
		var at := p + side * i * r * 0.32
		shard(at, UP * h + side * i * r * 0.12, r * 0.18, c, i, Form.CRYSTAL, 1.94)
	glow(p + UP * 0.18, r * 0.91, c, 0.52)


func _shield(p: Vector3, r: float) -> void:
	for i in 9:
		var d := around(i * TAU / 9.0 + time * 1.52)
		shard(p + d * r + UP * 0.25, UP * 1.07 + d * 0.06, 0.132, GOLD, i)
	glow(p + UP * 0.82, r + 0.21, GOLD, 0.27)


func _bond(w: TrialWorld, a: Arena) -> void:
	if a.pair_ids.size() < 2:
		return
	var i := w.actors.index_of(a.pair_ids[0])
	var j := w.actors.index_of(a.pair_ids[1])
	if i < 1 or j < 1:
		return
	var head := SimPlane.to_3d(w.actors.pos(i), 1.6)
	var tail := SimPlane.to_3d(w.actors.pos(j), 1.6)
	if a.guard_id < 0:
		glow(head, 0.66, TEAL, 0.6)
		glow(tail, 0.66, TEAL, 0.6)
		return
	var hue := GOLD.lerp(CURSE, smoothstep(0.54, 1.0, head.distance_to(tail) / a.TETHER_LENGTH))
	tether(head, tail, 0.065, hue)
	for k in 9:
		var t := fposmod(time * 0.74 + k / 9.0, 1.0)
		var p := head.lerp(tail, t if a.guard_id == a.pair_ids[1] else 1.0 - t)
		fleck(p - UP * 0.11, UP * 0.22, 0.11, hue, k)


func _veil(index: int, a: Arena, start: float, end: float, water: bool) -> void:
	var span := end - start
	if span < 0.07:
		return
	var n := _veils[index]
	var mid := a.centre + a.across * ((start + end) * 0.5)
	if water:
		mid += a.axis * a.front
	var z := SimPlane.to_3d(a.axis)
	var height := 1.15 if water else 1.77
	var x := UP.cross(z)
	n.transform = Transform3D(Basis(x * span, UP * height, z), SimPlane.to_3d(mid, height * 0.5))
	var material := n.material_override as ShaderMaterial
	material.set_shader_parameter(&"span", span)
	material.set_shader_parameter(&"keeper", keeper)
	material.set_shader_parameter(&"time", time * (0.22 if ViewPrefs.reduced_motion else 1.0))
	material.set_shader_parameter(&"wave", water)
	material.set_shader_parameter(&"change", a.warning_fraction())
	n.show()


func _tide(a: Arena) -> void:
	var end := sqrt(maxf(0.0, a.radius * a.radius - a.front * a.front))
	var reach := end if a.striking() else a.radius
	for flip in [-1.0, 1.0]:
		var edge := a.gap + float(flip) * a.HALF_GAP
		for i in 12:
			var u := fposmod(time * 0.33 + float(i) / 12.0, 1.0)
			var pos := a.across * edge + a.axis * (u * 2.0 - 1.0) * a.radius
			if pos.length() < a.radius and pos.dot(a.axis) > a.front:
				var p := SimPlane.to_3d(a.centre + pos, 0.12)
				shard(p, UP * 0.24 + SimPlane.to_3d(a.axis) * 0.17, 0.092, TEAL, i)
	if not a.striking() or reach < 0.2:
		return
	_veil(0, a, -end, minf(end, a.gap - a.HALF_GAP), true)
	_veil(1, a, maxf(-end, a.gap + a.HALF_GAP), end, true)
	var n := maxi(9, roundi(reach * 6.0 * density))
	for i in n:
		var s := (2.0 * (i + 0.5) / n - 1.0) * reach
		if absf(s - a.gap) <= a.HALF_GAP:
			continue
		var point := a.centre + a.across * s + a.axis * a.front
		var u := fposmod(time * 1.95 + variation(i), 1.0)
		var up := 0.75 + 3.15 * u * (1.0 - u)
		var p := SimPlane.to_3d(point + a.axis * (0.78 * u), up)
		fleck(p, UP * (0.13 + variation(i) * 0.12), 0.06, SILVER, i)
		if i % 2 == 0:
			glow(p - UP * 0.65, 0.38, TIDE, 0.65, i)


func _barriers(a: Arena) -> void:
	_veil(0, a, -a.radius, a.gates.x - a.HALF_GATE, false)
	_veil(1, a, a.gates.x + a.HALF_GATE, a.gates.y - a.HALF_GATE, false)
	_veil(2, a, a.gates.y + a.HALF_GATE, a.radius, false)
	for j in 59:
		var t := (j - 29) * 0.50
		if minf(absf(t - a.gates.x), absf(t - a.gates.y)) < a.HALF_GATE:
			continue
		var p := SimPlane.to_3d(a.centre + a.across * t)
		var h := 0.25 + 0.6 * variation(j + 17)
		shard(p, UP * h, 0.21, VIOLET, j)
		var u := fposmod(time * 0.78 + variation(j), 1.0)
		fleck(p + UP * 1.55 * u, UP * 0.16, 0.053, Color(SILVER, 1.0 - u), j)
	for slot in [a.gates.x, a.gates.y]:
		for side in [-1, 1]:
			var edge := float(slot) + float(side) * a.HALF_GATE
			var foot := SimPlane.to_3d(a.centre + a.across * edge)
			var c := TEAL.lerp(DANGER, a.warning_fraction())
			shard(foot, UP * 1.73, 0.195, c)
			glow(foot + UP * 1.47, 0.42, c, 0.63)
			patch(foot, 1.02, c, 0.85)


func _beam(a: Arena) -> void:
	var start := SimPlane.to_3d(a.throne, 0.47)
	var end := SimPlane.to_3d(a.beam_end, 0.47)
	if a.striking():
		tether(start, end, 0.13, GLOW, 18)
		tether(start, end, 0.11, CURSE, 2)
		tether(start, end, 0.1, GOLD, 42)
	var scatter := 0.94 - a.warning_fraction() * 0.68
	for i in 34:
		var u := fposmod(time * (0.52 if a.striking() else 0.21) + i / 34.0, 1.0)
		var p := start.lerp(end, u) + around(i * 2.4) * scatter
		var v := SimPlane.to_3d(a.axis) * 0.48
		fleck(p + UP * (0.31 * sin(i * 0.2 + time * 3.7)), v, 0.06, GLOW, i)


func _tithe(w: TrialWorld, a: Arena) -> void:
	for i in a.spirits.size():
		var p := a.spirits[i]
		var at := SimPlane.to_3d(p, 0.95 + 0.15 * sin(time * 4.6))
		var d := SimPlane.to_3d((a.throne - p).normalized())
		patch(SimPlane.to_3d(p), a.PICKUP_RADIUS, TEAL, 0.73, i)
		glow(at, 0.67, TEAL, 0.76, i)
		shard(at - UP * 0.38, UP * 0.77, 0.23, TEAL, i, Form.CRYSTAL, 2.45)
		for j in 13:
			var off := around(j * 2.4 + time * 3.0) * 0.22
			fleck(at + off - d * j * 0.12, d * 0.16, 0.072, Color(TEAL, 1.0 - j * 0.067), j)
	if a.blast_tick >= 0 and w.tick - a.blast_tick < 26:
		var u := (w.tick - a.blast_tick) / 26.0
		var p := SimPlane.to_3d(a.blast_pos)
		spray(p, a.BLAST_RADIUS, u, TEAL, a.blast_tick, 42)
		patch(p, a.BLAST_RADIUS * (1.0 - (1.0 - u) * (1.0 - u)), TEAL, 0.64 * (1.0 - u))


func _strike(p: Vector3, r: float, age: float) -> void:
	spray(p, r, age, GLOW, 13, 17)
	for i in 9:
		var d := around(i * 2.39996)
		var at := p + d * r * (0.19 + 0.63 * variation(i))
		var h := (0.64 + 0.96 * variation(i + 11)) * (1.0 - age * 0.64)
		shard(at, (UP + d * 0.52) * h, 0.17, DANGER, i, Form.THORN, 2.35)
		flame(at, h, 0.31, 0.74, i)


## Ordinary hazard bursts rise from the same footprint the sim tests.
func _hazard(s: Seal) -> void:
	if s.pattern == s.STARFALL:
		for d in [Vector2.ZERO, s.axis, -s.axis, s.across, -s.across]:
			var p := s.origin + (d as Vector2) * s.STAR_SPACING
			if p.length() > s.radius + s.STAR_RADIUS:
				continue
			var point := SimPlane.to_3d(s.centre + p)
			if s.striking():
				_strike(point, s.STAR_RADIUS, float(s.age - s.impact_tick()) / s.BURST)
			elif s.age < s.impact_tick():
				var h := (1.0 - s.warning_fraction()) * 7.0 + 0.24
				var tip := point + UP * h
				shard(tip + UP * 1.12, -UP * 1.12, 0.31, DANGER, 0, Form.CRYSTAL, 1.62)
				glow(tip + UP * 0.35, 0.46, GLOW, 0.36)
				for k in 5:
					var v := around(k * TAU / 5 + time * 2.4)
					var plume := tip + UP * 0.73 + v * 0.16
					flame(plume, 0.54 + 0.69 * variation(k), 0.17, 0.91, k)
					fleck(plume + UP + v * 0.19, UP * 0.21, 0.043, GLOW, k)
		return
	if not s.striking():
		return
	for i in 85:
		var p: Vector2
		match s.pattern:
			s.SWEEP:
				p = s.axis * s.position_m() + s.across * ((i - 42) * 0.36)
			s.ORBIT:
				p = Vector2.from_angle(i * 2.39996) * s.rings[i % 2]
			s.LANES:
				p = (
					s.axis * (variation(i) - 0.5) * 30
					+ s.across * (s.lane_offset() + (i % 9 - 4) * s.LANE_PITCH)
				)
		if p.length() > s.radius or s.safe(s.centre + p):
			continue
		var at := SimPlane.to_3d(s.centre + p)
		var h := 0.4 + 0.57 * variation(i + 3)
		flame(at, h, 0.24, 0.86, i)
		fleck(at + UP * h, UP * 0.28, 0.046, GLOW, i)
