extends RefCounted
## Physical accents for four powers. The combat reader owns the anchors, path, ages and
## clipping. Every visible event receives its shape before any secondary pieces or sparks.

const Hood := preload("../heroes/hood_clearance.gd")
const Meshes := preload("impact_meshes.gd")
const CAP := 192
const LINK_LIMIT := 7
const LINK_CLUSTER := 0.78
const CHIME := &"bellringer"
const NEEDLES := &"wall_of_needles"
const SENTENCE := &"passing_sentence"
const FAULT := &"spell_fault_line"
const SHARED := [&"glow", &"shade", &"chip", &"spark"]
const LAYERS := {
	&"flywheel": [&"chime"],
	&"blood_mirror": [&"tooth"],
	&"last_light": [&"quarrel"],
	CHIME: [&"chime"],
	NEEDLES: [&"quarrel", &"wake"],
	SENTENCE: [&"stamp", &"bond"],
	FAULT: [&"cleft", &"tooth", &"rupture", &"vein"],
}
const AMBER := Color("#FFB649")
const MINT := Color("#47E5FF")
const JADE := Color("#ABFBFF")
const HEAT := Color("#FF6727")
const RED := Color("#F85454")
const SHADE := Color("#161426", 0.94)
const SOOT := Color("#705C64")
const PALE := Color("#FFF2BC")

## The shared canvas sends only the visual remainder of this tick.
var fraction := 0.0
var labels: Hood
var links_combined := 0
var links_thinned := 0
var _pools := {}
var _warm := {}
var _host: AttackFormCanvas
var _visible: Array[Dictionary] = []
var _eruptions: Array[Dictionary] = []
var _peaks := PackedVector3Array()
var _recipients := PackedVector2Array()
var _left := 0
var _compact := false
var _quiet := false


## A normal build pays nothing for these effects. Acquire the actual meshes when the
## corresponding passive or neutral spell enters the loadout, before the first hit.
func prepare(host: AttackFormCanvas, reader: WorldReader) -> void:
	for id in reader.power_loadout():
		if LAYERS.has(id):
			_prime(host, id)


func _prime(host: AttackFormCanvas, id: StringName) -> void:
	if _warm.has(id):
		return
	if _warm.is_empty():
		for layer: StringName in SHARED:
			_open(host, layer)
	for layer: StringName in LAYERS[id]:
		_open(host, layer)
	_warm[id] = true


func _open(host: AttackFormCanvas, layer: StringName) -> void:
	if _pools.has(layer):
		return
	var light := layer == &"glow" or layer == &"shade"
	var mesh: Mesh = Meshes.feather() if light else Meshes.new().shape(layer)
	var mat: Material = Meshes.pressure() if layer == &"chime" else Meshes.matter()
	if light:
		mat = Meshes.shadow() if layer == &"shade" else AttackFormMeshes.glow()
	var pool := AttackFormPool.new(StringName("Impact_" + String(layer)), mesh, mat, CAP)
	_pools[layer] = pool
	host.add_child(pool)


func draw(host: AttackFormCanvas, marks: Array[Dictionary], allowance: int) -> void:
	links_combined = 0
	links_thinned = 0
	if marks.is_empty() or allowance <= 0:
		return
	_host = host
	_left = mini(allowance, host.mesh_cap())
	_quiet = ViewPrefs.reduced_motion
	var crowded := host.budget.threats >= 8 or marks.size() > 10
	for m in marks:
		if not LAYERS.has(m.id) or m.age < 0 or (m.duration > 0 and m.age >= m.duration):
			continue
		var reach := maxf(2.0, float(m.radius) + 1.0)
		var center: Vector2 = m.pos
		if m.phase in [&"fissure", &"recall", &"share"]:
			center = (m.start as Vector2).lerp(m.end, 0.5)
			reach += (m.start as Vector2).distance_to(m.end) * 0.5
		if host._off_screen(center, reach):
			continue
		if crowded and m.id == SENTENCE and m.phase == &"share" and not _admit_link(m.end):
			continue
		# A resumed visual may outlive its slot for a few ticks.
		_prime(host, m.id)
		_visible.append(m)
		if m.id == FAULT and m.phase == &"eruption":
			_eruptions.append(m)
	_compact = (
		host.density == "low"
		or ViewPrefs.effects_density == "low"
		or host.budget.threats >= 8
		or _visible.size() > 10
		or _visible.size() * 9 > _left
		or links_combined + links_thinned > 0
	)
	for pass_index in 2 if _quiet or _compact else 3:
		for m in _visible:
			if _left <= 0:
				break
			var sample := float(m.age) + fraction
			var t := minf(1.0, sample / maxi(1, int(m.duration)))
			match m.id:
				&"flywheel", &"blood_mirror", &"last_light":
					_prize(m, t, pass_index)
				CHIME:
					_bell(m, t, pass_index)
				NEEDLES:
					if m.phase == &"embedded":
						_embedded(m, sample, pass_index)
					else:
						_recall(m, t, pass_index)
				SENTENCE:
					if m.phase == &"seal":
						_seal(m, t, pass_index)
					else:
						_chain(m, t, pass_index)
				FAULT:
					if m.phase == &"fissure":
						_tear(m, sample, pass_index)
					else:
						_heave(m, t, pass_index)
	_visible.clear()
	_eruptions.clear()
	_peaks.clear()
	_recipients.clear()
	_host = null


## The same target can receive many transfers from overlapping Twin
## paths. Keep one travelling link per nearby recipient in a crowd.
## Every target seal and every simulation hit remains independent.
func _admit_link(at: Vector2) -> bool:
	for recipient in _recipients:
		if recipient.distance_squared_to(at) <= LINK_CLUSTER * LINK_CLUSTER:
			links_combined += 1
			return false
	if _recipients.size() >= LINK_LIMIT:
		links_thinned += 1
		return false
	_recipients.append(at)
	return true


func _put(layer: StringName, p: Vector3, basis: Basis, tint: Color) -> void:
	if _left > 0 and _host._put_in(_pools[layer], Transform3D(basis, p), tint):
		_left -= 1


## Local X is tangent to the shot. Use a second pole to preserve the facet normals on
## short and vertical throws. A zero-length segment still gets its impact silhouette.
static func _axis(direction: Vector3, x: float, y: float, z: float, roll := 0.0) -> Basis:
	var d := direction.normalized() if direction.length_squared() > 0.00001 else Vector3.RIGHT
	var top := Vector3.UP if absf(d.y) < 0.995 else Vector3.BACK
	var side := d.cross(top).normalized().rotated(d, roll)
	return Basis(d * x, side.cross(d) * y, side * z)


func _floor(p: Vector3, f: Vector3, x: float, z: float, c: Color, shadow := false) -> void:
	p.y = 0.042 if shadow else 0.048
	f.y = 0.0
	_put(&"shade" if shadow else &"glow", p, _axis(f, x, 1.0, z), c)


static func _spread(seed: int) -> float:
	return 0.5 + 0.5 * sin(seed * 27.176 + 2.946)


## A gravity arc for separated sparks and heavier pieces of displaced rock. Motion and
## rotation depend only on the active effect's age. Never use a simulation random stream.
func _debris(p: Vector3, t: float, n: int, r: float, c: Color, seed: int, rock := false) -> void:
	if _quiet or t >= 1.0:
		return
	for k in n:
		if _left <= 0:
			return
		var v := _spread(k + 17 * seed)
		var q := clampf((t - 0.12 * v) / 0.88, 0.0, 1.0)
		if q <= 0.0 or q >= 1.0:
			continue
		var d := Vector3.RIGHT.rotated(Vector3.UP, k * 2.39 + 0.43 * seed)
		var arc := 4 * q * (1.0 - q)
		var at := p + d * r * (0.18 + (0.51 + 0.47 * v) * q)
		at.y = maxf(0.07, p.y * (1.0 - q)) + (0.26 + 0.96 * v) * arc
		var chip := rock and k % 3 != 1
		var scale := (0.085 + 0.15 * v) * sqrt(arc)
		var h := scale * (0.9 if chip else 0.29)
		var aim := d + Vector3.UP * ((2.0 - 4.0 * q) if not chip else sin(k + q * 8.0))
		var b := _axis(aim, scale * (1.3 if chip else 1.85), h, h, k + q * 6.0)
		_put(&"chip" if chip else &"spark", at, b, SOOT if chip else Color(c, 1.0 - 0.56 * q))


## Reuse the faceted impact pools. Each prize has a distinct silhouette at
## reduced density, before allocating the secondary orbit and debris pass.
func _prize(m: Dictionary, t: float, pass_index: int) -> void:
	var wheel: bool = m.id == &"flywheel"
	var mirror: bool = m.id == &"blood_mirror"
	var at := SimPlane.to_3d(m.pos, 0.1)
	var color := MINT if wheel else (Color("#FF3969") if mirror else PALE)
	var phase := 0.0 if _quiet else t * (4.6 if wheel else 0.42)
	var reach := float(m.radius) * (1.0 - pow(1.0 - t, 3.0) * 0.82)
	var fade := 1.0 - smoothstep(0.52, 1.0, t)
	if not wheel and not mirror:
		at = SimPlane.to_3d(m.start, 0.56).lerp(at, smoothstep(0.1, 0.7, t))
		at.y += sin(PI * t) * 0.62 if not _quiet else 0.15
	if pass_index == 0:
		if wheel:
			_put(&"chime", at, _axis(Vector3.RIGHT, reach, 0.25, reach), Color(MINT, 0.68 * fade))
		var count := (6 if _compact else 10) if mirror or wheel else 4
		for i in count:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / count + phase)
			var tip := at + d * reach * (0.84 if wheel or mirror else 0.37)
			if wheel:
				_put(
					&"chip",
					tip,
					_axis(d.cross(Vector3.UP), 0.69, 0.18, 0.33, 0.52),
					Color(AMBER if i % 2 else MINT, fade)
				)
			elif mirror:
				var high := 0.22 + 1.3 * sin(PI * t) * (0.6 + 0.4 * _spread(i))
				_put(
					&"tooth",
					tip,
					_axis(d, 0.34, high, 0.28, 0.12),
					Color(color if i % 2 else PALE, fade)
				)
			else:
				_put(&"quarrel", tip, _axis(d + Vector3.UP, 0.56, 0.16, 0.19), Color(color, fade))
	elif pass_index == 1:
		_floor(at, Vector3.RIGHT, reach * 1.32, reach * 1.32, Color(color, 0.46 * fade))
	else:
		_debris(at, t, 13, reach, color, int(m.uid))


## A flared bronze pressure crest, like a struck bell mouth. The trailing lip follows
## the initial rise. Stacked echoes use the simulation's ten-tick spacing and same origin.
func _bell(m: Dictionary, t: float, pass_index: int) -> void:
	var p := SimPlane.to_3d(m.pos, 0.045)
	var strength := 1.0 - smoothstep(0.44, 1.0, t)
	var reach := float(m.radius) * (1.0 - 0.80 * pow(1.0 - t, 3.0))
	var h := maxf(0.035, strength * (0.40 if _quiet else 0.32 + 0.36 * sin(t * PI)))
	var yaw := float(m.index) * 0.117 + (0.0 if _quiet else t * 0.23)
	var d := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	var power := 0.42 if _quiet else 0.92
	if pass_index == 0:
		_put(&"chime", p, _axis(d, reach, h, reach), Color(Color.WHITE, power * strength))
	elif pass_index == 1:
		_floor(p, d, reach * 1.36, reach * 1.36, Color(AMBER, 0.40 * strength))
		if _compact:
			return
		var inner := reach * (0.53 + 0.25 * t)
		var rim := _axis(d.rotated(Vector3.UP, PI / 12.0), inner, h * 0.46, inner)
		_put(&"chime", p, rim, Color("#FFCD99", power * 0.43 * strength))
		if t < 0.6:
			_floor(p, d, 0.91, 0.91, Color(PALE, 0.69 * (1.0 - t / 0.6)))
	else:
		for i in 8:
			var side := d.rotated(Vector3.UP, TAU * float(i) / 8.0)
			var tangent := side.cross(Vector3.UP)
			var point := p + side * reach * 0.89
			_floor(point, tangent, 1.42, 0.74, Color(AMBER, 0.52 * strength))
		_debris(p, t, 14, float(m.radius) * 1.24, PALE, int(m.uid))


## The wall supplies the real impact point and outward normal. Offset the backs of a
## repeated volley vertically and fan the shafts slightly without moving the collision.
static func _height(index: int) -> float:
	return 0.49 + 0.153 * float(index % 4)


func _embedded(m: Dictionary, age: float, pass_index: int) -> void:
	var index := int(m.index)
	var tip := SimPlane.to_3d(m.start, _height(index))
	var n := SimPlane.to_3d((m.pos as Vector2) - (m.start as Vector2)).normalized()
	if n.is_zero_approx():
		n = Vector3.RIGHT
	var wobble := 0.0
	if not _quiet and age < 9.0:
		wobble = sin(age * 1.8) * (9.0 - age) * 0.016
	var f := n.rotated(Vector3.UP, (float(index % 4) - 1.5) * 0.14)
	var tail := (f + Vector3.UP * (0.12 + wobble)).normalized()
	var p := tip + tail * 0.68
	var power := 0.82 if _quiet else 0.76 + 0.19 * cos(age * 0.12 + index)
	if pass_index == 0:
		_put(&"quarrel", p, _axis(-tail, 1.46, 0.31, 0.43), Color(Color.WHITE, power))
	elif pass_index == 1:
		_floor(tip + n * 0.23, n, 0.94, 0.71, Color(MINT, power * 0.50))
		if not _compact:
			_floor(p, n, 1.02, 0.32, SHADE, true)
			_put(&"spark", p + tail * 0.46, _axis(tail, 0.38, 0.13, 0.14), Color(MINT, power))
	elif age < 12.0:
		_debris(tip + n * 0.14, age / 12.0, 5, 0.64, JADE, int(m.uid), true)


func _recall(m: Dictionary, t: float, pass_index: int) -> void:
	var a := SimPlane.to_3d(m.start, _height(int(m.index)))
	var b := SimPlane.to_3d(m.end, 0.63)
	var length := a.distance_to(b)
	var d := (b - a).normalized()
	var front := minf(1.0, t + 1.0 / maxi(1, int(m.duration))) * length
	var span := minf(1.58, maxf(0.065, front))
	var p := a + d * (front - span * 0.5)
	var roll := 0.0 if _quiet else 5.2 * t
	if pass_index == 0:
		_put(&"quarrel", p, _axis(d, span, 0.32, 0.43, roll), Color(Color.WHITE, 0.94))
	elif pass_index == 1:
		var trail := minf(2.55, front - span * 0.75)
		if trail > 0.14:
			var wake := a + d * (front - span * 0.75 - trail * 0.5)
			_put(&"wake", wake, _axis(d, trail, 0.20, 0.21, roll), Color(Color.WHITE, 0.74))
		if not _compact:
			_floor(p, d, 1.17, 0.67, Color(MINT, 0.46))
	else:
		_debris(a, t, 7, 0.76, JADE, int(m.uid), true)
		if t > 0.6:
			_debris(b, (t - 0.6) / 0.42, 4, 0.43, JADE, int(m.uid))


## The sentence appears as matching wax seals, tilted toward the game camera. No permanent
## tether obscures targets. A later direct hit throws a knot of gold links between the seals.
func _seal(m: Dictionary, t: float, pass_index: int) -> void:
	var r := clampf(float(m.radius), 0.19, 1.15)
	var p := _seal_at(m.pos, r)
	var turn := 0.0 if _quiet else sin(0.084 * (float(m.age) + fraction) + 0.17 * int(m.index))
	p.y += 0.048 * turn
	var fade := 1.0 - smoothstep(0.83, 1.0, t)
	var strike := 0.0 if _quiet else 1.0 - smoothstep(0.0, 0.15, t)
	var size := (0.50 + r * 0.20 + 0.15 * strike) * (0.39 + 0.61 * fade)
	if pass_index == 0 and labels != null and labels.strength > 0.0:
		p += labels.shift(p, Vector2.ONE * (size * .55))
	if pass_index == 0:
		var up := Vector3(0.62, 0.76, 0.62).normalized()
		var right := Vector3(1, 0, -1).normalized().rotated(up, 0.15 * turn)
		var orientation := Basis(right * size, up * size, right.cross(up) * size)
		_put(&"stamp", p, orientation, Color(Color.WHITE, 0.52 * fade + strike * 0.42))
	elif pass_index == 1:
		_floor(p, Vector3.RIGHT, 0.77, 0.77, Color(RED, 0.35 * fade + 0.13 * strike))
	elif t < 0.12:
		_debris(p, t / 0.12, 4, size * 0.8, AMBER, int(m.uid))


## Leave the actor's centred HP stripe and floating counters unobstructed. In an
## isometric 45° camera this offset is lateral and a little in front of the shoulder.
static func _seal_at(at: Vector2, radius: float) -> Vector3:
	var d := 0.49 + 0.20 * radius
	return SimPlane.to_3d(at, 1.02 + 1.19 * radius) + Vector3(d + 0.10, 0, -d + 0.10)


func _chain(m: Dictionary, t: float, pass_index: int) -> void:
	var a := _seal_at(m.start, 0.36)
	var b := _seal_at(m.end, 0.36)
	var travel := b - a
	var span := minf(1.13, 0.40 + 0.24 * travel.length())
	var arc := 0.0 if _quiet else clampf(0.13 * travel.length(), 0.24, 0.91)
	var swing := Vector3(0.53, 0.78, -0.53) * arc
	var head := minf(1.0, t + 0.06)
	var p := a.lerp(b, head) + swing * 4.0 * head * (1.0 - head)
	var f := travel + swing * 4.0 * (1.0 - 2.0 * head)
	var spin := 0.0 if _quiet else 3.9 * t + int(m.index)
	if pass_index == 0:
		var size := 0.70 if _compact else 1.0
		var link := _axis(f, span * size, 0.87 * size, 0.87 * size, spin)
		_put(&"bond", p, link, Color(Color.WHITE, 0.65 if _compact else 0.97))
	elif pass_index == 1:
		if _compact:
			return
		_floor(p, f, 1.4, 0.82, Color(AMBER, 0.35))
		var lag := minf(0.33, span * 0.81 / maxf(0.05, travel.length()))
		if head >= lag:
			var q := head - lag
			var prev := a.lerp(b, q) + swing * 4.0 * q * (1.0 - q)
			var tangent := travel + swing * 4.0 * (1.0 - 2.0 * q)
			_put(
				&"bond",
				prev,
				_axis(tangent, span * 0.75, 0.63, 0.63, spin - 0.48),
				Color("#FFB397", 0.55)
			)
	else:
		var side := Vector3.RIGHT if f.is_zero_approx() else f.normalized().cross(Vector3.UP)
		for j in 4:
			var offset := side * (0.18 + j * 0.023) * (1 if j % 2 == 0 else -1)
			var q := maxf(0.0, head - j * 0.047)
			var pos := a.lerp(b, q) + swing * 4.0 * q * (1.0 - q) + offset
			var tint := AMBER if j % 2 == 0 else RED
			_put(&"spark", pos, _axis(f, 0.31, 0.083, 0.10, j + spin), Color(tint, 0.89))
		if t > 0.5:
			_debris(b, (t - 0.5) * 2.0, 4, 0.74, AMBER, int(m.uid))


## Each sim row is one straight, wall-clipped leg. A split basalt wedge pushes the front
## up and leaves fragments of the floor behind. No straight path bridges an unseen corner.
func _tear(m: Dictionary, age: float, pass_index: int) -> void:
	var a := SimPlane.to_3d(m.start, 0.039)
	var b := SimPlane.to_3d(m.end, 0.039)
	var dist := maxf(0.001, a.distance_to(b))
	var d := (b - a).normalized()
	if d.is_zero_approx():
		d = Vector3.RIGHT
	var f := d.cross(Vector3.UP)
	var front := minf(dist, dist * (age + 1.0) / maxi(1, int(m.duration)))
	var end := a + d * front
	var roll := 0.0 if _quiet else sin(age * 0.84 + int(m.index)) * 0.11
	if pass_index == 0:
		var span := minf(0.82, maxf(0.09, front))
		var p := end - d * span * 0.5
		_put(&"cleft", p, _axis(d, span, 0.64, 0.88, roll), Color(Color.WHITE, 0.91))
	elif pass_index == 1:
		_floor(end, d, 1.37, 1.04, Color(HEAT, 0.67))
		var gap := 0.94 if _compact else 0.64
		var last := floori(front / gap)
		var trail := 2 if _compact else 6
		for i in range(last - 1, maxi(-1, last - trail - 1), -1):
			var behind := front - gap * (i + 0.5)
			var fade := 1.0 - smoothstep(gap * 0.5, (trail + 0.62) * gap, behind)
			var v := _spread(i + int(m.index) * 5)
			var p := a + d * gap * (i + 0.5) + f * (v - 0.50) * 0.18
			var h := 0.12 + fade * (0.32 + v * 0.24)
			var basis := _axis(d, gap * 1.04, h, 0.44 + fade * 0.46)
			_put(&"cleft", p, basis, Color(Color.WHITE, 0.78 * fade))
		for s: float in [-1, 1]:
			var p := end + f * (0.28 * s) - d * minf(front, 0.27)
			var h := 0.42 if _quiet else 0.61 + 0.18 * cos(0.6 * age + 1.63 * s)
			_put(&"tooth", p, _axis(f * s, 0.38, h, 0.46), Color(Color.WHITE, 0.91))
	else:
		var tick := floori(age)
		for j in 2:
			var t := fmod(age + j * 4.0, 8.0) / 8.0
			var center := end - d * minf(front, t * 1.63)
			_debris(center, t, 4, 0.86, HEAT, (tick + j * 4) / 8 + int(m.uid), true)


## Erupt from the inner strata and push the teeth away from the centre. The observer
## can still see each struck body through the open crown and the gaps between peaks.
func _heave(m: Dictionary, t: float, pass_index: int) -> void:
	var p := SimPlane.to_3d(m.pos, 0.041)
	var r := float(m.radius)
	var seed := int(m.uid) * 13 + int(m.index) * 7
	var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * _spread(seed))
	var fade := 1.0 - smoothstep(0.36, 1.0, t)
	var force := maxf(0.035, fade * (0.36 + 0.64 * smoothstep(0.0, 0.22, t)))
	if pass_index == 0:
		var size := r * (0.25 + 0.55 * sqrt(force)) * (0.88 + 0.24 * _spread(seed + 47))
		var core := _axis(d, size, 0.19 * force, size * 0.73)
		_put(&"rupture", p, core, Color(Color.WHITE, force))
	elif pass_index == 1:
		var n := 4 if _compact else 6
		_floor(p, d, 1.17 * r, 1.13 * r, Color(HEAT, 0.86 * fade))
		for k in n:
			var v := _spread(k + seed)
			var angle := TAU * float(k) / n + 0.73 * (_spread(k * 19 + seed + 3) - 0.5)
			var f := d.rotated(Vector3.UP, angle)
			var delay := 0.09 * v if not _quiet else 0.0
			var q := clampf((t - delay) / (1.0 - delay), 0.0, 1.0)
			var lift := (
				smoothstep(0.0, 0.16 + 0.19 * v, q) * (1.0 - smoothstep(0.37 + v * 0.14, 1.0, q))
			)
			var edge := p + f * r * (0.64 + 0.24 * _spread(seed + k * 23 + 6))
			if not _exposed(edge, m):
				continue
			var front := smoothstep(-0.02, 0.82, (f.x + f.z) * 0.7071)
			var h := (
				0.055 + lift * (0.39 + 0.83 * v) * (0.66 if _quiet else 1.0) * (1.0 - 0.67 * front)
			)
			var point := edge if _quiet else edge - f * (1.0 - smoothstep(0.0, 0.45, t)) * 0.11
			var w := r * (0.085 + 0.15 * fade) * (0.83 + 0.38 * v)
			_put(&"tooth", point, _axis(f, w, h, w * 0.79), Color(Color.WHITE, 0.34 + 0.54 * lift))
			if not _compact:
				_floor(point, f, 0.69, 0.49, SHADE, true)
				_branch(p, point, f, r, seed + k, force, lift)
	else:
		var count := 7 if _eruptions.size() > 1 else 12
		_debris(p, t, count, r * 0.97, HEAT, int(m.uid), true)


## Split away from the core on one side, then follow a dogleg to the heaving edge.
## Some branches splinter a second time. No two spokes share a uniform reach or azimuth.
func _branch(
	center: Vector3, end: Vector3, f: Vector3, radius: float, key: int, force: float, lift: float
) -> void:
	var v := _spread(key * 29)
	var side := f.cross(Vector3.UP) * (1.0 if key % 2 == 0 else -1.0)
	var offset := side * (0.04 + 0.25 * v)
	var start := center + (f * (0.08 + 0.21 * v) + offset) * radius
	var delta := end - start
	var point := start.lerp(end, 0.5)
	var scale := _axis(delta, delta.length(), 0.13 * force, radius * (0.29 + v * 0.19))
	_put(&"vein", point, scale, Color(Color.WHITE, force))
	_floor(point, delta, 0.99, 0.74, Color(HEAT, 0.77 * lift))
	if v > 0.49:
		var elbow := start.lerp(end, 0.56)
		var fork := (f * (0.30 - 0.29 * v) - side * 0.32) * radius
		var sprout := _axis(fork, fork.length(), 0.13 * force, radius * 0.27)
		_put(&"vein", elbow + fork * 0.5, sprout, Color("#FFB683", force * 0.78))
		var b := _axis(fork, 0.44, 0.32 * force, 0.36, key)
		_put(&"chip", elbow + fork + Vector3.UP * 0.033, b, Color("#87504B"))


## Nearby branches share their exposed rim. Do not put an opaque peak inside another
## simultaneous impact or on top of a neighbouring peak. Every core still lights.
func _exposed(point: Vector3, m: Dictionary) -> bool:
	for other in _eruptions:
		if m.uid == other.uid:
			continue
		if (m.pos as Vector2).distance_squared_to(other.pos) < 0.125:
			if m.uid < other.uid:
				continue
			return false
		var distance := point.distance_squared_to(SimPlane.to_3d(other.pos))
		if distance < 0.82 * float(other.radius) * float(other.radius):
			return false
	for prev in _peaks:
		if point.distance_squared_to(prev) < 0.64:
			return false
	_peaks.append(point)
	return true
