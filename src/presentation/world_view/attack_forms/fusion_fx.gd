extends RefCounted
## Forge effects are submitted through AttackFormCanvas, including its mesh cap, threat
## dimming, pooled uploads and culling. First reserve the gameplay silhouettes across ALL
## lanes. Disposable arcs and dust are admitted afterwards with the remaining budget.

const MESH := preload("fusion_meshes.gd")
const BladeGeometry := preload("blade_fusion_meshes.gd")
const BladeEffects := preload("blade_fusion_fx.gd")
const RangedGeometry := preload("ranged_fusion_meshes.gd")
const RangedEffects := preload("ranged_fusion_fx.gd")
const ICE := Color("#67D9FF")
const FIRE := Color("#FF6B27")
const ASH := Color("#534857")
const SHADOW := Color("#080818", 0.9)
const LIGHT := Color("#BCF9FF")
const CAP := 320
const SHARED := [&"glow", &"shade", &"spark", &"chip", &"wake"]
const LAYERS := {
	&"fusion_live_rail": [&"rail", &"arc"],
	&"fusion_harvest_moon": [&"mine", &"teeth", &"plume"],
	&"fusion_event_horizon": [&"glass", &"plume"],
	&"fusion_earthbreaker": [&"seam", &"stone"],
	&"fusion_ice_mill": [&"teeth", &"crystal"],
	&"fusion_return_stroke": [&"spike", &"crest"],
	&"fusion_calving_tide": [&"crystal", &"plume"],
	&"fusion_seal_of_ruin": [&"seal", &"plume"],
	&"fusion_storm_roost": [&"feather", &"arc"],
	&"fusion_furnace_choir": [&"heart", &"leaf", &"plume"],
	&"fusion_sunwheel": [&"teeth", &"heart", &"plume"],
	&"fusion_briar_tide": [&"thorn"],
	&"fusion_thunderhead": [&"cloud", &"arc"],
	&"fusion_glass_lance": [&"icicle"],
	&"fusion_iron_wake": [&"breaker"],
	&"fusion_counterweight": [&"weight", &"clasp"],
	&"fusion_scissor_blades": [&"sabre"],
	&"fusion_blade_halo": [&"sabre"],
	&"fusion_undertow": [&"sabre"],
	&"fusion_outer_edge": [&"sabre"],
	&"fusion_harpoon": [&"barb", &"clasp"],
	&"fusion_piston": [&"needle"],
	&"fusion_backswing": [&"sabre"],
	&"fusion_fault_fan": [&"breaker"],
	&"fusion_crosscut": [&"sabre"],
	&"fusion_blade_stitch": [&"needle"],
	&"fusion_orrery": [&"astrolabe", &"votive"],
	&"fusion_crownfall": [&"coronet", &"votive", &"astrolabe"],
	&"fusion_starcrusher": [&"votive", &"facet_ray", &"astrolabe"],
	&"fusion_prism_bloom": [&"votive", &"facet_ray"],
	&"fusion_afterimage": [&"facet_ray", &"astrolabe"],
	&"fusion_relay_sigil": [&"astrolabe", &"seal", &"votive"],
	&"fusion_murmuration": [&"feather"],
	&"fusion_comet_nest": [&"votive", &"facet_ray"],
	&"fusion_twin_reap": [&"sickle"],
	&"fusion_riptide": [&"crest"],
	&"fusion_fault_star": [&"votive", &"facet_ray"],
	&"fusion_fireflies": [&"scarab", &"leaf"],
}

var _host: AttackFormCanvas
var _pools := {}
var _prepared := {}
var _low := false
var _still := false
var _compact := false
var _accent := false
var _left := 0
var _focus := 0.0
var _size := 1.0
var _gain := 1.0
var _retired := {}


## Allocate only the acquired recipe's pools while the shrine responds, or during a continued
## floor's first sync. No extra pools for ordinary runs, no mesh construction on the first hit.
func prepare(host: AttackFormCanvas, reader: WorldReader) -> void:
	for k in reader.fusion_count():
		var id := reader.fusion_id(k)
		if _prepared.has(id):
			continue
		_host = host
		if _prepared.is_empty():
			for layer: StringName in SHARED:
				_pool(layer)
		for layer: StringName in LAYERS.get(id, []):
			_pool(layer)
		_prepared[id] = true
		_host = null


## The flight simulation samples projectiles before movement. Align visuals to their
## post-movement positions without mutating any borrowed mark or holding a sim column.
func aligned(reader: WorldReader) -> Array[Dictionary]:
	if reader is LatchedReader:
		_retired = (reader as LatchedReader).swallowed
	elif not _retired.is_empty():
		_retired = {}
	var marks := reader.fusion_effects()
	var changed := false
	for i in marks.size():
		var m := marks[i]
		if m.left <= 0 or m.kind not in [&"ember_ball", &"well"]:
			continue
		var ids := reader.projectile_ids_column()
		var pi := ids.bsearch(m.target)
		if not changed:
			marks = marks.duplicate()
			changed = true
		var current := m.duplicate()
		if pi < ids.size() and ids[pi] == m.target and not _retired.has(m.target):
			current.a = reader.projectile_pos(pi)
			current.b = current.a - reader.projectile_vel(pi)
		else:
			current.left = 0
		marks[i] = current
	return marks


func draw(host: AttackFormCanvas, marks: Array[Dictionary]) -> void:
	_size = host.budget.spell_scale
	if _size < 0.01:
		return
	_focus = host.budget.absorption
	_gain = host.budget.spell_gain
	_host = host
	_low = ViewPrefs.effects_density == "low"
	_still = ViewPrefs.reduced_motion
	_left = host.mesh_cap() * 2 / 3
	_compact = marks.size() >= 12 or _low or host.budget.threats >= 8
	for pass_index in 2:
		_accent = pass_index == 1
		for m in marks:
			if _left <= 0:
				break
			if m.left <= 0 or m.kind in [&"flight", &"rune_front", &"flock", &"choir_release"]:
				continue
			if _host._off_screen((m.a + m.b) * 0.5, (m.b as Vector2).distance_to(m.a) + 2.5):
				continue
			if m.kind in RangedEffects.KINDS:
				RangedEffects.draw(self, m)
				continue
			if m.kind in BladeEffects.KINDS:
				BladeEffects.draw(self, m)
				continue
			match m.kind:
				&"rail", &"rail_pulse":
					_rail(m)
				&"rail_arc":
					_link(m)
				&"crack", &"eruption":
					_crack(m)
				&"moon", &"moon_link":
					_mine(m)
				&"moon_burst":
					_burst(m, FIRE)
				&"spike":
					_spike(m)
				&"crest":
					_crest(m)
				&"well":
					_well(m)
				&"swallow":
					_swallow(m)
				&"shard":
					_shard(m)
				&"eclipse":
					_burst(m, Color("#B478FF"))
				&"fin", &"surge", &"ice_break":
					_calving(m)
				&"seal", &"rune_gather":
					_seal(m)
				&"seal_break":
					_burst(m, FIRE)
				&"inward":
					_inward(m)
				&"mill", &"mill_lift", &"mill_return":
					_mill(m)
				&"ice_sparks":
					if _accent:
						_spray(SimPlane.to_3d(m.a, 0.53), _phase(m), 4, 0.84, ICE)
				&"feather", &"feather_call":
					_feather(m)
				&"fork":
					_fork(m)
				&"offering":
					_offering(m)
				&"choir", &"ember_ball":
					_choir(m)
				&"sunwheel":
					_sunwheel(m)
				&"briar_bud", &"briar_bloom":
					_briar(m)
				&"thunderhead", &"thunderbolt":
					_storm(m)
				&"glass_lance", &"splinter":
					_glass_lance(m)
				&"choir_burst":
					_burst(m, FIRE)
	_host = null


## Warmup and the live renderer must resolve a layer using the same builder.
static func geometry(layer: StringName) -> ArrayMesh:
	if layer in BladeGeometry.PARTS:
		return BladeGeometry.new().build(layer)
	if layer in RangedGeometry.PARTS:
		return RangedGeometry.new().build(layer)
	return MESH.new().mesh(layer)


func _pool(layer: StringName) -> AttackFormPool:
	if _pools.has(layer):
		return _pools[layer]
	var mat: Material = MESH.matter()
	var mesh: Mesh
	if layer in [&"shade", &"glow", &"wake"]:
		mesh = MESH.wake() if layer == &"wake" else MESH.feather()
		mat = MESH.shadow() if layer == &"shade" else AttackFormMeshes.glow()
	else:
		mesh = geometry(layer)
	var pool := AttackFormPool.new(StringName("Forged_" + String(layer)), mesh, mat, CAP)
	_host.add_child(pool)
	_pools[layer] = pool
	return pool


func _piece(layer: StringName, p: Vector3, basis: Basis, tint: Color) -> void:
	if _left <= 0:
		return
	if _gain < 1.0:
		# Opaque forged facets use alpha for their pulse, not their coverage.
		tint.a *= _gain
		tint = tint.darkened(0.52 * (1.0 - _gain))
		match layer:
			&"rail", &"arc", &"seam":
				# Adjacent pieces must still meet at the endpoints of the path.
				basis.y *= _size
				basis.z *= _size
			_:
				basis = basis.scaled(Vector3.ONE * _size)
	if _host._put_in(_pool(layer), Transform3D(basis, p), tint):
		_left -= 1


## Local X travels the path, preserving roll on the ground. Keep a second axis for steep arcs.
static func _axis(dir: Vector3, length: float, height: float, width: float) -> Basis:
	var x := dir.normalized()
	var up := Vector3.UP if absf(x.y) < 0.99 else Vector3.FORWARD
	var z := x.cross(up).normalized()
	return Basis(x * length, z.cross(x) * height, z * width)


func _light(p: Vector3, dir: Vector3, x: float, z: float, c: Color, shade := false) -> void:
	p.y = 0.048 if shade else 0.053
	_piece(&"shade" if shade else &"glow", p, _axis(dir, x, 1, z), c)


static func _wobble(i: int) -> float:
	return sin(41.717 * i + 0.497) * 0.5 + 0.5


static func _ease(value: float) -> float:
	var t := clampf(value, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Raise linked, bevelled pieces along actual bends and wall-clipped endpoints. The
## conductor ignites from the firing end and sinks in place as the two-second window ends.
func _rail(m: Dictionary) -> void:
	var pulse: bool = m.kind == &"rail_pulse"
	var points: PackedVector2Array = m.points
	var age := float(m.span - m.left)
	var sink := _ease(float(m.left) / (14.0 if pulse else 17.0))
	var dist := 0.0
	var head := -1.0
	if _accent and pulse and not _still and not _compact:
		var length := 0.0
		for k in range(1, points.size()):
			length += points[k - 1].distance_to(points[k])
		head = length * _phase(m)
	for k in range(1, points.size()):
		var a := SimPlane.to_3d(points[k - 1])
		var b := SimPlane.to_3d(points[k])
		var d := a.distance_to(b)
		var count := maxi(1, ceili(d / (1.3 if _compact else 0.88)))
		var dir := (b - a).normalized()
		var step := d / count
		if d < 0.003:
			continue
		for j in count:
			var p := a + dir * (step * (j + 0.5))
			var phase := dist * 1.86 - age * (0.0 if _still else 0.14)
			var wave := 0.5 + 0.5 * cos(phase)
			var rise := 1.0 if _still or pulse else 0.4 + _ease((age - dist * 0.55) / 5.0) * 0.6
			var h := (0.23 + (0.15 if pulse else 0.04 * wave)) * rise * sink
			var width := 0.34 * (0.72 if _compact else 1.0) * (0.42 + 0.58 * sink)
			if not _accent:
				var tint := Color(Color.WHITE, (1.0 if pulse else 0.22 + 0.54 * wave) * sink)
				_piece(&"rail", p, _axis(dir, step, h, width), tint)
			elif step > 0.19:
				_rail_detail(p, dir, step, h, wave, pulse, j + int(age / 3))
				if dist <= head and head < dist + step:
					var contact := p + dir * (head - dist - step * 0.5) + Vector3.UP * h
					_piece(&"spark", contact, _axis(dir, 0.53, 0.24, 0.33), Color.WHITE)
					_spray(contact, 0.23 + _phase(m) * 0.39, 5, 0.65, LIGHT)
			dist += step


func _rail_detail(
	p: Vector3, dir: Vector3, step: float, h: float, wave: float, pulse: bool, seed_index: int
) -> void:
	if _compact and wave < 0.68 and not pulse:
		return
	var gain := minf(1, h * 5)
	_light(p, dir, step * 1.36, 0.39, Color(SHADOW, 0.66 * gain), true)
	_light(
		p, dir, step * 1.6, 0.76 if pulse else 0.53, Color(ICE, (0.19 if pulse else 0.11) * gain)
	)
	if _still or (wave < 0.88 and not pulse):
		return
	var x := p + Vector3.UP * h
	var glint := _wobble(seed_index)
	if pulse and glint < 0.39:
		return
	var lift := (0.34 if pulse else 0.21) * gain * (0.45 + glint)
	var side := dir.cross(Vector3.UP) * (_wobble(seed_index + 12) - 0.5)
	var tip := x + Vector3.UP * lift + side * 0.27 + dir * step * (glint - 0.69)
	var jaw := x + dir * step * 0.25 + Vector3.UP * lift * 0.38 - side * 0.21
	_stroke(x - dir * step * 0.39, tip, 0.035)
	_stroke(tip, jaw, 0.032)
	_stroke(jaw, x + dir * step * 0.51, 0.023)


func _stroke(a: Vector3, b: Vector3, width: float) -> void:
	var d := a.distance_to(b)
	if d > 0.003:
		_piece(&"arc", (a + b) * 0.5, _axis(b - a, d, width, width), Color.WHITE)


## Angular three-dimensional branches running from conductor height to the victim's chest.
func _link(m: Dictionary) -> void:
	var a := SimPlane.to_3d(m.a, 0.23)
	var b := SimPlane.to_3d(m.b, 0.7)
	var t := 1.0 - float(m.left) / float(m.span)
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP)
	if _accent:
		if not _compact:
			_spray(b, t, 4, 0.45, LIGHT)
		return
	var count := 3 if _compact else 6
	var prev := a
	for n in range(1, count + 1):
		var u := float(n) / count
		var point := a.lerp(b, u)
		var delta := 0 if _still else int(t * 3)
		var push := side * (_wobble(n + delta) - 0.5) * 0.48
		point += (push + Vector3.UP * (0.13 + _wobble(n + 51) * 0.21)) * sin(u * PI)
		_stroke(prev, point, 0.12 * (1.0 - t) + 0.015)
		prev = point


## The inner channel never leaves the hit strip. Layered plates pitch away from the molten
## centre and kick free during the finisher. A second eruption restarts the motion locally.
func _crack(m: Dictionary) -> void:
	var burst: bool = m.kind == &"eruption"
	var a := SimPlane.to_3d(m.a)
	var b := SimPlane.to_3d(m.b)
	var dir := (b - a).normalized()
	var right := dir.cross(Vector3.UP)
	var distance := a.distance_to(b)
	var count := maxi(2, ceili(distance / (0.74 if _compact else 0.49)))
	var step := distance / count
	var phase := 1.0 - float(m.left) / float(m.span)
	var age := int(m.span - m.left)
	var fade := _ease(float(m.left) / (10.0 if burst else 28.0))
	var prev := a
	for n in count:
		var t := float(n + 1) / count
		var k := n + roundi((a.x + a.z) * 32)
		var bend := (_wobble(k) - 0.5) * 0.32 if n < count - 1 else 0.0
		var q := a.lerp(b, t) + right * bend
		var p := (prev + q) * 0.5
		var span := q.distance_to(prev)
		var stagger := _wobble(k + 101) * 0.1
		var lift := sin(_ease((phase - stagger) * 1.38) * PI) if burst else 0.0
		if _still:
			lift = 0.35 if burst else 0.0
		var growing := 1.0 if burst or _still else 0.32 + 0.68 * _ease((age - t * 5.0) / 6.0)
		var strength := fade * growing
		var width := (0.60 if burst else 0.42) * float(m.radius) * strength
		if not _accent:
			var size := _axis(q - prev, span, (0.1 + 0.24 * lift) * strength, width)
			_piece(&"seam", p, size, Color(Color.WHITE, (1.0 if burst else 0.28) * strength))
			for side: float in [-1, 1]:
				var roll := _wobble(k + (0 if side > 0 else 31))
				var r := float(m.radius) * (0.22 + 0.37 * roll + 0.26 * lift)
				var spot := p + right * side * (r + 0.06) + dir * step * (roll - 0.55) * 0.5
				var high := (k + (1 if side > 0 else 0)) % 3 == 0
				var surge := (0.41 + 0.41 * roll) if high else 0.05 + 0.19 * roll
				var h := strength * (0.12 + 0.17 * roll + lift * surge)
				var shape := _axis(dir * side, step * (0.63 + roll * 0.31), h, r * 0.88)
				_piece(&"stone", spot, shape, Color(Color.WHITE, (0.32 + lift) * strength))
		else:
			if n % 2 == 0:
				_light(p, dir, step * 2.2, m.radius + 0.23, Color(SHADOW, strength), true)
				var opacity := (0.25 + 0.4 * lift) * strength
				_light(p, dir, step * 1.8, m.radius + 0.14, Color(FIRE, opacity))
			if burst and n % (4 if _compact else 2) == 1:
				_spray(p, phase, 6, 1.14, FIRE)
		prev = q


## Face-lit fragments follow a ballistic arc and lose size on descent. Never a random draw.
func _spray(center: Vector3, t: float, count: int, reach: float, tint: Color) -> void:
	if _still or _low:
		return
	for k in count:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * k + center.z * 2.1)
		var scale := (0.28 + 0.72 * _wobble(k)) * reach
		var p := center + dir * (t * scale)
		p.y += (4 * t * (1.0 - t) + 0.1) * (0.46 + scale)
		var length := scale * (1.0 - t) * 0.56
		var axis := dir + Vector3.UP * (1.0 - t * 2) * 4
		var b := _axis(axis, length, length * 0.48, length * 0.36)
		var stone := tint == FIRE and k % 2 == 0
		_piece(&"chip" if stone else &"spark", p, b, ASH if stone else tint.srgb_to_linear())


static func _phase(m: Dictionary) -> float:
	return 1.0 - float(m.left) / float(m.span)


static func _travel(m: Dictionary) -> Vector3:
	var t := _phase(m)
	return SimPlane.to_3d((m.a as Vector2).lerp(m.b, t))


static func _dir(m: Dictionary) -> Vector3:
	var d := SimPlane.to_3d(m.b - m.a)
	return d.normalized() if d.length_squared() > 0.00001 else Vector3.RIGHT


func _mine(m: Dictionary) -> void:
	var age := float(m.span - m.left)
	var primed: bool = m.kind == &"moon_link"
	var t := _phase(m)
	var p := SimPlane.to_3d(m.a)
	var gain := 1.0 if primed else minf(_ease((age + 2.0) / 8.0), _ease(float(m.left) / 24.0))
	var phase := 0.0 if _still else age * (0.32 if primed else 0.039)
	var pulse := 1.0 if primed else (0.43 + 0.19 * cos(phase * 2.1))
	var dir := Vector3.RIGHT.rotated(Vector3.UP, phase)
	var size := (1.01 if primed else 0.83) * gain
	var tone := Color(Color.WHITE, gain * pulse)
	if not _accent:
		_piece(&"mine", p, _axis(Vector3.RIGHT, size, size * 0.54, size), tone)
		var rotor := p + Vector3.UP * 0.11
		var steel := Color(Color("#FFD58C"), pulse)
		_piece(&"teeth", rotor, _axis(dir, size * 1.24, size * 0.26, size * 1.24), steel)
		if primed and m.a != m.b:
			var q := SimPlane.to_3d((m.b as Vector2).lerp(m.a, t), 0.22 + 0.44 * sin(PI * t))
			var aim := -_dir(m)
			_piece(&"spark", q, _axis(aim, 0.71, 0.19, 0.19), Color("#FFB765"))
		return
	_light(p, dir, size * 0.78, size * 0.78, Color(SHADOW, gain), true)
	_light(p, dir, size, size, Color(FIRE, pulse * gain * 0.49))


## A crown made of individual tapered facets, venting up and outward. Leaving the center
## empty keeps the hit body's silhouette legible through the shock.
func _burst(m: Dictionary, tint: Color) -> void:
	var center := SimPlane.to_3d(m.a)
	var t := _phase(m)
	var fade := _ease(1.0 - t)
	var radius := float(m.radius) * (0.4 + _ease(t * 2.0) * 0.6)
	var rise := 0.3 if _still else sin(PI * _ease(minf(1, (t + 0.17) * 1.04)))
	var strength := fade * (0.4 + 0.6 * rise)
	if _accent:
		_spray(center, t, 6 if _compact else 13, radius, tint)
		return
	_light(center, Vector3.RIGHT, radius * 1.3, radius * 1.3, Color(tint, strength * 0.62))
	var count := 5 if _compact else 9
	var color := tint.srgb_to_linear()
	for k in count:
		var u := TAU * float(k) / count
		var dir := Vector3.RIGHT.rotated(Vector3.UP, u)
		var q := center + dir * (radius * 0.63)
		var height := strength * radius * (0.42 + 0.66 * _wobble(k + 48))
		var b := _axis(dir, radius * 0.39 * fade, height, radius * 0.32 * fade)
		b.y += dir * radius * 0.26
		color.a = strength
		_piece(&"plume", q, b, color)


func _spike(m: Dictionary) -> void:
	var p := SimPlane.to_3d(m.a)
	var t := _phase(m)
	var dir := _dir(m)
	var rise := 1.0 if _still else _ease((t + 0.14) * 3.1)
	var w := rise * 0.99
	if not _accent:
		var b := _axis(dir, w, rise * (1.14 + t * 0.69), w)
		_piece(&"spike", p, b, Color(Color.WHITE, 0.48 + 0.52 * t))
		return
	_light(p, dir, 1.28, 1.19, Color(SHADOW, rise), true)
	_light(p, dir, 1.49, 1.49, Color(ICE, rise * 0.39))
	if _still or _compact:
		return
	for k in 5:
		var age := fmod(t + float(k) * 0.2, 1.0)
		var fly := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * k + t * 4.7)
		var q := p + fly * (1.21 - age * 0.98) + Vector3.UP * (0.15 + 0.89 * age)
		_piece(&"spark", q, _axis(fly, 0.28, 0.082, 0.09), ICE)


func _crest(m: Dictionary) -> void:
	var p := _travel(m)
	var dir := _dir(m)
	var width := float(m.radius) * 2.0
	var age := float(m.span - m.left)
	if not _accent:
		var shape := _axis(dir, 1.06, 0.98 if _still else 1.0 + 0.082 * sin(age * 0.64), width)
		shape.y -= dir * 0.15
		_piece(&"crest", p, shape, Color(Color.WHITE, 0.9))
		return
	_light(p - dir * 0.21, dir, 0.91, width * 0.69, Color(SHADOW, 0.84), true)
	_light(p - dir * 0.34, dir, 1.14, width * 0.74, Color(ICE, 0.47))
	if _compact:
		return
	for k in 11:
		var u := 0.48 if _still else fmod(age * 0.094 + _wobble(k + 31), 1.0)
		var z := float(k - 5) * 0.092
		var side := dir.cross(Vector3.UP) * z
		var q := p + side * width * (1.0 + 0.62 * u) - dir * (2.31 * z * z + 1.44 * u)
		q.y = 0.95 - 2.71 * z * z + u * (1.19 + _wobble(k) * 0.41 - 2.08 * u)
		var b := _axis(dir - side + Vector3.UP * (u - 0.29), 0.76 * (1.0 - u), 0.119, 0.088)
		_piece(&"spark", q, b, ICE if k % 2 == 0 else LIGHT)


func _well(m: Dictionary) -> void:
	if _accent or m.n <= 0 or m.left <= 0:
		return
	var p := SimPlane.to_3d(m.a, 0.63)
	var age := float(m.span - m.left)
	var turn := 0.0 if _still else age * 0.098
	for k in int(m.n):
		var angle := turn + k * TAU / int(m.n)
		var dir := Vector3.RIGHT.rotated(Vector3.UP, angle)
		var travel := dir.cross(Vector3.UP)
		var q := p + dir * (0.32 + float(m.radius) * 0.53)
		q.y += sin(angle + k) * 0.24
		var b := _axis(dir, 0.19, 0.43, 0.22)
		b.y = travel * 0.36 + Vector3.UP * 0.09
		b.z = Vector3.DOWN * 0.22
		_piece(&"glass", q, b, Color(Color.WHITE, 0.93))


func _swallow(m: Dictionary) -> void:
	if _accent:
		return
	var p := _travel(m)
	var t := _phase(m)
	var dir := _dir(m)
	var size := (1.0 - t) * 0.51
	p.y = 0.48 + 0.35 * sin(t * PI)
	p += dir.cross(Vector3.UP) * (0.46 * sin(t * PI))
	var b := _axis(dir, size, size * 0.62, size * 0.84)
	_piece(&"glass", p, b, Color(Color.WHITE, 0.85))


func _shard(m: Dictionary) -> void:
	var p := _travel(m)
	var dir := _dir(m)
	var t := _phase(m)
	var returned: bool = m.n > 0
	var gain := minf(1.0, _ease((1.0 - t) * 4.0) + 0.16)
	var power := (0.86 if returned else 0.65) * gain
	p.y = 0.4 + (0.0 if _still else 0.36 * sin(t * PI))
	if not _accent:
		var b := _axis(dir, power * 0.48, power, power * 0.55)
		b.x = -Vector3.UP * power * 0.47
		b.y = dir * power - Vector3.UP * 0.14
		_piece(&"glass", p, b, Color(Color.WHITE, 1.0 if returned else 0.64))
	elif not _compact:
		var tint := Color("#EEBAFF") if returned else Color("#AA88FF")
		var q := p - dir * (0.33 + 0.18 * t)
		_piece(&"spark", q, _axis(dir, power, 0.083, 0.086), tint.srgb_to_linear())
		_light(p, dir, power, power * 0.64, Color(tint, 0.26 * gain))


## Sink overlapping ice and impact crowns into the open pit. The travelling fins
## stay on their actual paths up to contact, with their brightest accents gone.
func _calving(m: Dictionary) -> void:
	if _retired.has(m.target):
		return
	var rim := _host.budget.chasm(m.a)
	if rim > 0.0:
		if rim >= 0.99 and (_accent or m.kind != &"surge"):
			return
		var moving: bool = m.kind == &"surge" and not _accent
		_size *= 1.0 - (0.53 if moving else 1.0) * rim
		_gain *= 1.0 - (0.77 if moving else 1.0) * rim
	if m.kind == &"ice_break":
		_burst(m, ICE)
	else:
		_fin(m)
	_size = _host.budget.spell_scale
	_gain = _host.budget.spell_gain


func _fin(m: Dictionary) -> void:
	var surfing: bool = m.kind == &"surge"
	var age := float(m.span - m.left)
	var p := SimPlane.to_3d(m.a)
	var dir := _dir(m)
	var size := 1.0 if surfing else _ease(float(m.left) / 42.0) * _ease((age + 3.0) / 12.0)
	# Sink old planted ice into the paving. A travelling fin keeps its true position.
	if _focus > 0.0:
		if not surfing:
			size *= 1.0 - 0.59 * _focus
			p.y -= 0.063 * _focus
		if _accent:
			size *= 1.0 - _focus
		if size * _size < 0.015:
			return
	# Anchor each lean and silhouette to its planting site. Once lifted it banks with the wave.
	var seed_index := int(m.n) if surfing else roundi(p.x * 23.0 + p.z * 41.0)
	var variance := _wobble(seed_index)
	var tilt := variance * 0.68 - 0.34
	var shaft := dir.rotated(Vector3.UP, tilt)
	var side := dir.cross(Vector3.UP)
	var height := 1.04 if surfing else 0.53 + 0.34 * _wobble(seed_index + 16)
	if surfing and not _still:
		p.y += 0.16 + 0.15 * sin(float(m.n) + age * 0.17)
	if not _accent:
		var scale := (0.79 if surfing else 0.47 + variance * 0.18) * size
		var b := _axis(shaft, scale, height * size, scale * 0.83)
		b.y += (shaft * (0.33 if surfing else -0.52) + side * tilt) * size
		_piece(&"crystal", p, b, Color(Color.WHITE, 1.0 if surfing else 0.62))
		return
	_light(p, dir, 0.78, 0.59, Color(SHADOW, size), true)
	_light(p, dir, 0.97, 0.82, Color(ICE, size * (0.56 if surfing else 0.24)))
	if _low or (_compact and not surfing and _host.budget.threats >= 8):
		return
	for k in 3 if surfing else 2:
		var r := _wobble(seed_index + k + 5)
		var track := side * (0.23 + 0.11 * r) * (1 if k == 0 else -1)
		if k == 2:
			track = Vector3.ZERO
		var offset := track - dir * (0.28 + r * 0.28) if surfing else track - dir * 0.09
		var q := p + offset * (size * _size)
		q.y *= 0.57
		var h := (0.49 + 0.32 * r) if surfing else (0.16 + 0.21 * r)
		var b := _axis(dir, 0.31 * size, h * size, 0.23 * size)
		b.y += (track * 0.43 + dir * (0.14 if surfing else -0.23)) * size
		_piece(&"crystal", q, b, Color.WHITE)
	if surfing and not _still:
		for k in 5:
			var u := fmod(age * 0.12 + _wobble(seed_index + k * 23), 1.0)
			var q := p - dir * u * 1.28 + side * float(k - 2) * 0.21
			q.y += 0.28 + 1.15 * u * (1.0 - u)
			_piece(&"spark", q, _axis(dir, 0.55 * (1.0 - u), 0.09, 0.11), LIGHT)


func _seal(m: Dictionary) -> void:
	var moving: bool = m.kind == &"rune_gather"
	var age := float(m.span - m.left)
	var p := _travel(m) if moving else SimPlane.to_3d(m.a)
	var dir := _dir(m)
	var fade := _ease(float(m.left) / 23.0)
	var t := _phase(m)
	var pulse := 0.7 if _still else 0.56 + 0.28 * cos(age * 0.12)
	var scale := fade * _ease((age + 2.0) / 10.0)
	if moving:
		scale = 1.0 - t * 0.71
		p.y = 0.2 if _still else 0.11 + 0.75 * sin(t * PI)
		pulse = 1.0
	if not _accent:
		var b := _axis(dir, scale, 0.31 * scale, scale)
		_piece(&"seal", p, b, Color(Color.WHITE, pulse))
		return
	_light(p, dir, scale * 0.95, scale * 0.84, Color(SHADOW, scale), true)
	_light(p, dir, scale, scale, Color(FIRE, pulse * 0.41))
	if moving:
		_spray(p, t, 3, 0.46, FIRE)


func _inward(m: Dictionary) -> void:
	var p := _travel(m)
	var dir := _dir(m)
	var reach := minf(_ease((1.0 - _phase(m)) * 2.0) + 0.14, 1.0)
	if _accent:
		_spray(p, _phase(m), 4, reach, FIRE)
		return
	for k in 3:
		var side := dir.cross(Vector3.UP) * float(k - 1) * 0.31
		var b := _axis(dir, 0.41, (0.73 if k == 1 else 0.47) * reach, 0.33)
		b.y -= dir * 0.42
		_piece(&"plume", p + side, b, FIRE.srgb_to_linear())


func _mill(m: Dictionary) -> void:
	var age := float(m.span - m.left)
	var returning: bool = m.kind == &"mill_return"
	var lifting: bool = m.kind == &"mill_lift"
	var t := _phase(m)
	var p := _travel(m) if returning else SimPlane.to_3d(m.a)
	p.y = 0.63 + (0.25 * t if lifting else 0.0)
	var spin := 0.0 if _still else age * (-0.44 if returning else 0.24)
	var shaft := Vector3.RIGHT.rotated(Vector3.UP, spin)
	var scale := minf(1.0, _ease((age + 4.0) / 9.0) + 0.29)
	if returning or lifting:
		scale = 1.0 + (0.17 * sin(PI * t) if lifting else 0.0)
	else:
		scale *= _ease(float(m.left) / 14.0)
	var diameter := (0.51 + float(m.radius) * 1.75) * scale
	if not _accent:
		var b := _axis(shaft, diameter, 0.28 * scale, diameter)
		b = Basis(Vector3.RIGHT, 0.46) * b
		_piece(&"teeth", p, b, Color(ICE, 0.92 if returning else 0.64))
		var bevel := _axis(shaft, diameter * 0.56, 0.31 * scale, diameter * 0.56)
		_piece(&"crystal", p - Vector3.UP * (0.12 * _size), bevel, Color.WHITE)
		if int(m.n) > 1:
			var second := _axis(-shaft, diameter * 0.76, 0.18 * scale, diameter * 0.76)
			var crown := p + Vector3.UP * (0.14 * _size)
			_piece(&"teeth", crown, Basis(Vector3.RIGHT, -0.5) * second, ICE)
		return
	_light(p, shaft, diameter, diameter, Color(ICE, 0.28 * scale))
	if not _compact:
		for k in 3:
			var dir := shaft.rotated(Vector3.UP, TAU * float(k) / 3.0)
			var q := p + dir * diameter * 0.49
			q.y += sin(spin + k * 2.4) * 0.15
			_piece(&"spark", q, _axis(dir, 0.34 * scale, 0.12, 0.12), ICE)


func _feather(m: Dictionary) -> void:
	var armed: bool = m.kind == &"feather_call"
	var age := float(m.span - m.left)
	var n := int(m.hits[0])
	var angle := n * 2.4 + (0.0 if _still else age * 0.022)
	var dir := Vector3.RIGHT.rotated(Vector3.UP, angle)
	var gain := 1.0 if armed else _ease(float(m.left) / 23.0)
	var opening := 1.0 if armed else _ease((age + 3.0) / 9.0)
	var p := SimPlane.to_3d(m.a, 0.93 + 0.12 * (n % 2))
	p += dir * (0.26 + 0.23 * opening)
	var h := (0.94 + (0.23 if armed else 0.0)) * gain
	# Face the broad side of the quill toward the overhead camera on every orbit.
	var face := Vector3(1, 0, -1).normalized()
	var b := _axis(face, 1.08 * gain, h, 1.02 * gain)
	b.y += dir * 0.39 * gain
	if not _accent:
		_piece(&"feather", p, b, Color(Color.WHITE, 1.0 if armed else 0.68))
		return
	if _compact:
		return
	var flick := 0.5 if _still else 0.5 + 0.5 * sin(age * 0.19)
	var extent := 0.11 + 0.19 * flick
	_piece(&"spark", p + b.y, _axis(face, extent, 0.13, 0.11), LIGHT)
	if not _still and flick > 0.35:
		var root := p + b.y * 0.79
		var knee := root - face * (0.12 + 0.23 * flick) + dir * 0.19
		_stroke(root, knee, 0.052 * gain)
		_stroke(knee, p + b.y * 0.39, 0.038 * gain)


func _fork(m: Dictionary) -> void:
	var t := _phase(m)
	var p := SimPlane.to_3d(m.b, 0.39)
	var sky: bool = m.n == 0 or (m.a as Vector2).distance_squared_to(m.b) < 0.15
	var source := SimPlane.to_3d(m.a, 1.19)
	var shaft := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * int(m.n) + p.x)
	# Keep the bolt's bends visible in projection, including the first vertical strike.
	var sweep := Vector3(1, 0, -1).normalized()
	if shaft.dot(sweep) < 0:
		sweep = -sweep
	if sky:
		source = p + Vector3.UP * (2.4 if _still else 3.71) + sweep * 0.67
	var intensity := 1.0 - _ease(t)
	if _accent:
		_light(p, shaft, 1.37, 1.37, Color(ICE, 0.48 * intensity))
		_spray(p, t, 7, 0.84, LIGHT)
		if not _compact:
			for k in 4:
				var turn := shaft.rotated(Vector3.UP, k * 2.4)
				var q := p + turn * (0.24 + 0.42 * t)
				q.y = 0.11
				var b := _axis(
					Vector3.UP + turn, intensity * (0.49 + 0.68 * _wobble(k)), 0.21, 0.19
				)
				_piece(&"spark", q, b, ICE)
		return
	var sections := 5 if _compact else 9
	var prev := source
	for k in range(1, sections + 1):
		var u := float(k) / sections
		var point := source.lerp(p, u)
		var r := _wobble(k + int(m.n) + (0 if _still else int(t * 3.1)))
		var bend := sin(u * PI) * (r - 0.5)
		point += (sweep * (0.97 if sky else 0.54) + shaft * 0.33) * bend
		if not sky:
			point.y += 0.63 * sin(u * PI) + 0.34 * bend
		var thickness := (0.24 - 0.107 * u) * intensity + 0.017
		_stroke(prev, point, thickness)
		if not _compact and k % 3 == 2:
			var side := sweep * (1 if k % 2 == 0 else -1)
			var tip := point + side * (0.27 + r * 0.49) - Vector3.UP * (0.31 + 0.17 * r)
			var root := tip + shaft * 0.15 + side * 0.08
			_stroke(point, tip, thickness * 0.52)
			_stroke(tip, root, thickness * 0.37)
			_stroke(root, root + side * 0.23 + Vector3.DOWN * 0.39, thickness * 0.21)
		prev = point


func _offering(m: Dictionary) -> void:
	var t := _phase(m)
	var p := _travel(m)
	var dir := _dir(m)
	p.y = 0.79 + 0.32 * sin(t * PI)
	p += dir.cross(Vector3.UP) * (0.39 * sin(t * PI))
	var b := _axis(dir, 0.37, 0.28, 0.28)
	if not _accent:
		_piece(&"heart", p, b, Color.WHITE)
	else:
		_piece(&"spark", p - dir * 0.21, _axis(dir, 0.49, 0.094, 0.094), Color("#FFB75E"))


func _choir(m: Dictionary) -> void:
	var shot: bool = m.kind == &"ember_ball"
	var stage := int(m.n)
	var age := float(m.span - m.left) if shot else float(m.hits[0] + stage * int(m.hits[2]))
	var rise := 0.0 if shot else float(m.hits[0]) / maxi(1, int(m.hits[2]))
	var p := SimPlane.to_3d(m.a, 0.67)
	var radius := float(m.radius) + 0.056 * rise
	var turn := 0.0 if _still else age * (0.14 if shot else 0.077)
	var dir := Vector3.RIGHT.rotated(Vector3.UP, turn)
	var diameter := radius * 2.0
	if not _accent:
		var sphere := _axis(dir, diameter, diameter, diameter)
		var glow := minf(1.0, 0.49 + 0.11 * stage + rise * 0.14)
		_piece(&"heart", p, sphere, Color(Color.WHITE, glow))
		for k in stage:
			var toward := dir.rotated(Vector3.UP, TAU * float(k) / stage)
			var q := p + toward * (radius + 0.047)
			var shape := _axis(toward, 0.59 * radius, 1.18 * radius, 0.92 * radius)
			shape.y += toward * (0.12 + radius * 0.23)
			_piece(&"leaf", q, shape, Color(Color.WHITE, glow))
		return
	_light(p, dir, diameter * 1.05, diameter * 0.81, Color(SHADOW, 0.85), true)
	_light(p, dir, diameter * 1.46, diameter * 1.46, Color(FIRE, 0.53))
	if _compact:
		return
	if shot:
		_tongues(p, _dir(m), age, radius)
	for k in 5:
		var side := dir.rotated(Vector3.UP, TAU * k / 4.0)
		var u := 0.47 if _still else fmod(age * 0.059 + _wobble(k + 4), 1.0)
		var q := p + side * radius * (1.0 + 0.51 * u)
		if shot:
			q += _dir(m) * u * 0.93
		else:
			q.y += (u - 0.5) * 0.93
		var shape := _axis(side, 0.29 * (1.0 - u), 0.094, 0.09)
		_piece(&"spark", q, shape, Color("#FF9250"))


## Three tapered jets fold around the shell and narrow as the shot flies away.
func _tongues(p: Vector3, back: Vector3, age: float, radius: float) -> void:
	var side := back.cross(Vector3.UP)
	for k in 3:
		var turn := TAU * float(k) / 3.0
		if not _still:
			turn += age * 0.19
		var axis := side * cos(turn) + Vector3.UP * sin(turn)
		var pulse := 0.52 if _still else 0.5 + 0.5 * sin(age * 0.67 + 2.4 * k)
		var q := p + axis * radius * 0.52 + back * radius * 0.55
		var width := radius * (0.46 + 0.34 * pulse)
		var tail := back * radius * (1.55 + pulse) - axis * radius * 0.36
		var b := Basis(axis * width, tail, axis.cross(back) * width * 0.73)
		_piece(&"plume", q, b, Color("#FF924A").srgb_to_linear())


## A tilted, incandescent ring with an open centre. Its tail follows the actual swept tangent,
## including when the hero steers the orbit in the middle of a dash.
func _sunwheel(m: Dictionary) -> void:
	var p := SimPlane.to_3d(m.a, 0.63)
	var tail := _dir(m)
	var age := float(m.span - m.left)
	var spin := 0.0 if _still else age * 0.36
	var width := float(m.radius) * 2.13
	var rim := Vector3.RIGHT.rotated(Vector3.UP, spin)
	var power := 0.44 + 0.56 * _ease(float(m.left) / 5.0)
	var tone := Color("#FFB43A", power)
	if _accent:
		_light(p, tail, width, width, Color(FIRE, 0.53 * power))
		if not _compact:
			_tongues(p, tail, age, width * 0.44)
		return
	var tilt := Basis(tail, 0.36)
	_piece(&"teeth", p, tilt * _axis(rim, width, 0.22, width), tone)
	var center := _axis(rim, width * 0.56, 0.27, width * 0.56)
	_piece(&"heart", p + Vector3.UP * 0.07, tilt * center, Color(Color.WHITE, power))
	var flame := _axis(tail, width * 0.43, width * 1.24, width * 0.27)
	flame.x = Vector3.DOWN * width * 0.43
	flame.y = tail * width * 1.24 + Vector3.UP * 0.13
	_piece(&"plume", p, flame, FIRE.srgb_to_linear())


## Thorns uncoil outwards from the seed. Tips rise on alternate sides, then fold back
## into the stone. The contact glow stays under the strip between the clipped endpoints.
func _briar(m: Dictionary) -> void:
	var a := SimPlane.to_3d(m.a)
	var b := SimPlane.to_3d(m.b)
	var dir := _dir(m)
	var side := dir.cross(Vector3.UP)
	var bloom: bool = m.kind == &"briar_bloom"
	var span := a.distance_to(b)
	var count := clampi(ceili(span / (0.73 if _compact else 0.46)), 2, 14)
	var t := _phase(m)
	var rise := 0.77 if _still else sin(PI * (0.21 + 0.79 * t))
	var energy := rise if bloom else 0.21 + t * 0.22
	var green := Color("#9AFF59")
	if _accent:
		_light((a + b) * 0.5, dir, span, 0.85, Color(green, 0.42 * energy))
		if bloom and not _compact:
			for k in 3:
				_spray(a.lerp(b, (k + 0.5) / 3.0), t, 3, 0.74, green)
		return
	for k in count:
		var u := (float(k) + 0.5) / count
		var sway := side if k % 2 == 0 else -side
		var lift := energy * (0.94 + _wobble(k) * 0.57)
		var width := (0.37 + 0.26 * energy) * minf(1, span / count * 2.47)
		var shape := _axis(sway, width, lift, width)
		shape.y += dir * (u - 0.5) * 0.7 * energy
		_piece(&"thorn", a.lerp(b, u), shape, Color(Color.WHITE, energy))


## A low, revolving anvil cloud pulled apart by a forked sky strike. Its bright perimeter
## indicates which foes will be hit. Subsequent spins feed the core instead of stacking FX.
func _storm(m: Dictionary) -> void:
	var released: bool = m.kind == &"thunderbolt"
	var t := _phase(m)
	var p := SimPlane.to_3d(m.a)
	var radius := float(m.radius)
	var azimuth := 0.0 if _still else t * (2.1 if released else 5.1)
	var pulse := 1.0 - _ease(t) if released else minf(1.0, 0.39 + 0.1 * int(m.n) + t * 0.52)
	if released:
		_fork(m)
	if _accent:
		_light(p, Vector3.RIGHT, radius, radius, Color(ICE, 0.39 * pulse))
		return
	var count := 6 if _compact else 10
	for k in count:
		var rim := Vector3.RIGHT.rotated(Vector3.UP, azimuth + TAU * k / count)
		var tangent := rim.cross(Vector3.UP)
		var at := p + rim * radius * (0.82 if released else 0.94)
		at.y = 0.09 + 0.16 * _wobble(k)
		var length := radius * TAU / count
		var shape := _axis(tangent, length, 0.15 + pulse * 0.18, 0.23 + pulse * 0.31)
		shape.y -= rim * pulse * 0.31
		_piece(&"cloud", at, shape, Color(Color.WHITE, pulse))
		if k % 2 == 0:
			var q := p + rim * 0.54
			q.y = 1.52 + _wobble(k) * 0.42 + (0.54 * t if released else 0.0)
			var small := _axis(tangent, 1.02, pulse * 0.73, 0.92)
			_piece(&"cloud", q, small, Color(Color.WHITE, pulse))


func _glass_lance(m: Dictionary) -> void:
	var p := _travel(m)
	var dir := _dir(m)
	var tip: bool = m.kind == &"glass_lance"
	var width := float(m.radius) * (1.76 if tip else 1.24)
	var length := 1.68 if tip else 0.81
	p.y = 0.75 if tip or _still else 0.51 + sin(_phase(m) * PI) * 0.39
	var c := p - dir * (length * 0.33)
	if not _accent:
		_piece(&"icicle", c, _axis(dir, length, width, width), Color.WHITE)
		return
	_light(c, dir, length, width * 2.1, Color(ICE, 0.39))
	if _compact:
		return
	var turn := 0.0 if _still else _phase(m) * TAU
	for signum: float in [-1, 1]:
		var axis := dir.cross(Vector3.UP).rotated(dir, turn) * signum
		var q := c - dir * (0.26 * length) + axis * width * 0.66
		_piece(&"spark", q, _axis(dir + axis * 0.15, length * 0.74, 0.104, 0.12), ICE)
