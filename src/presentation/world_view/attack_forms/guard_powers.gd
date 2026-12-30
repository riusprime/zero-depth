extends RefCounted
## Draw each sim-authored event in two passes. Keep a pressure front, a blade,
## or a shell under load, then spend the remaining allowance on moving details.
## All effects use the attack canvas's pools, threat fade and real camera cull.

const Shapes := preload("guard_shapes.gd")
const Sheet := preload("guard_sheet.gdshader")
const IDS := [&"pressure_valve", &"field_hospital", &"draw_cut"]
const LAYERS := {
	&"pressure_valve": [&"front", &"jet", &"mist", &"vent"],
	&"field_hospital": [&"canopy", &"splinter", &"guard"],
	&"draw_cut": [&"sabre", &"passage", &"edge"],
}
const EXTRAS := [&"glow", &"spark", &"chip"]
const ICE := Color("#91ECFF")
const FIRE := Color("#FFA34E")
const FOAM := Color("#A5DFFF")
const MINT := Color("#54F9CD")
const LILAC := Color("#A49AFF")
const CAP := 96

## Only the render clock advances between sim ticks. Never advance a block,
## change an aim or advance the sim-owned lifetime of these marks here.
var fraction := 0.0
var _host: AttackFormCanvas
var _glass: ShaderMaterial
var _pools := {}
var _ready := {}
var _still := false
var _compact := false
var _low := false
var _accent := false
var _clock := 0.0
var _left := 0
var _holes := 0


func prepare(host: AttackFormCanvas, reader: WorldReader) -> void:
	for id in reader.power_loadout():
		if not LAYERS.has(id) or _ready.has(id):
			continue
		_host = host
		if _ready.is_empty():
			for layer: StringName in EXTRAS:
				_pool(layer)
		for layer: StringName in LAYERS[id]:
			_pool(layer)
		_ready[id] = true
		_host = null


static func sheet_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Sheet
	material.set_shader_parameter("vapour", FxTextures.get_tex("fx_void_noise"))
	return material


func _pool(layer: StringName) -> AttackFormPool:
	if _pools.has(layer):
		return _pools[layer]
	var mat: Material
	if layer in Shapes.SHEETS:
		if _glass == null:
			_glass = sheet_material()
		mat = _glass
	elif layer == &"glow":
		mat = AttackFormMeshes.glow()
	else:
		mat = Shapes.matter()
	var mesh := Shapes.new().create(layer)
	var cap := CAP if layer in EXTRAS or layer in [&"splinter", &"jet", &"mist"] else 18
	var pool := AttackFormPool.new(StringName("Guard_" + String(layer)), mesh, mat, cap)
	_host.add_child(pool)
	_pools[layer] = pool
	return pool


func draw(host: AttackFormCanvas, marks: Array[Dictionary], allowance: int) -> void:
	_left = mini(allowance, host._mesh_left)
	if _left <= 0 or marks.is_empty():
		return
	_host = host
	_low = host.density == "low" or ViewPrefs.effects_density == "low"
	_still = ViewPrefs.reduced_motion
	_compact = _low or host.budget.threats >= 8 or marks.size() >= 12
	_clock = 0.0 if _still else (float(host._tick) + fraction) / 60.0
	_holes = 0
	for pass_index in 2:
		_accent = pass_index == 1
		for m in marks:
			if _left <= 0:
				break
			if not LAYERS.has(m.id) or (m.duration > 0 and m.age >= m.duration):
				continue
			var a: Vector2 = m.start
			var b: Vector2 = m.end
			if host._off_screen((a + b) * 0.5, maxf(1.0, m.radius) + a.distance_to(b) * 0.5):
				continue
			match m.id:
				&"pressure_valve":
					_pressure(m)
				&"field_hospital":
					_hospital(m, marks)
				&"draw_cut":
					_cut(m)
	if _glass != null:
		_glass.set_shader_parameter("broken", _holes)
		_glass.set_shader_parameter("drift", _clock)
	_host = null


func _put(layer: StringName, p: Vector3, basis: Basis, tint: Color) -> void:
	if _left <= 0 or tint.a < 0.012:
		return
	if _host._put_in(_pool(layer), Transform3D(basis, p), tint):
		_left -= 1


static func _axis(theta: float, length: float, height: float, width: float, roll := 0.0) -> Basis:
	var b := Basis(Vector3.UP, theta) * Basis(Vector3.RIGHT, roll)
	return Basis(b.x * length, b.y * height, b.z * width)


func _u(m: Dictionary) -> float:
	return clampf((float(m.age) + fraction) / maxf(1.0, m.duration), 0.0, 1.0)


func _spill(
	p: Vector3, angle: float, size_x: float, size_z: float, ink: Color, strength: float
) -> void:
	p.y = 0.058
	_put(&"glow", p, _axis(angle, size_x, 1, size_z), Color(ink, strength))


func _pressure(m: Dictionary) -> void:
	var yaw := SimPlane.yaw_of(m.angle)
	var origin := SimPlane.to_3d(m.start, 0.06)
	var facing := Basis(Vector3.UP, yaw)
	if m.phase == &"ready":
		# The narrow perfect-vent window. Two hot ceramic vents frame the
		# current aim at hip height, leaving the feet and the visor clear.
		var heat := 0.72 + 0.28 * cos(_clock * 8.5)
		for sign_i: float in [-1, 1]:
			var valve := facing.x * 0.37 + facing.z * (0.46 * sign_i)
			var pos := origin + valve + Vector3.UP * 0.36
			var dir := yaw + sign_i * 0.38
			if not _accent:
				_put(
					&"vent",
					pos,
					_axis(dir, 0.39, 0.24, 0.24, -sign_i * 0.46),
					Color(Color.WHITE, heat)
				)
			elif not _compact:
				_spill(pos, dir, 0.48, 0.32, FIRE, 0.36 * heat)
				_put(&"jet", pos, _axis(dir, 0.39, 0.19, 0.27), Color(FOAM, heat * 0.51))
		return
	if m.phase != &"steam":
		return
	var u := _u(m)
	var spread := 1.0 if _still else 1.0 - pow(1.0 - clampf(u / 0.62, 0, 1), 3.2)
	var reach := float(m.radius) * (0.35 + spread * 0.65)
	var alpha := 1.0 - smoothstep(0.31, 1.0, u)
	var rise := 0.53 if _still else sin(u * PI)
	if not _accent:
		var tall := minf(3.54, reach) * (0.44 + 0.42 * rise)
		_put(&"front", origin, _axis(yaw, reach, tall, reach), Color(Color.WHITE, alpha * 0.98))
		return
	var count := 3 if _compact else (5 if _still else 7)
	var fog := 0.41 if _compact else 0.55
	for j in count:
		var ratio := float(j) / (count - 1) * 2.0 - 1.0
		var dir := yaw + ratio * Shapes.SECTOR * 0.83 + 0.083 * cos(float(j) * 2.46 + rise)
		var flow := Basis(Vector3.UP, dir)
		var pulse := 0.5 + 0.5 * cos(j * 3.57 + 1.33)
		var offset := 0.18 + (0.19 if _still else u * 0.41) + pulse * 0.14
		var air := (reach - offset) * (0.67 + pulse * 0.31)
		var from := origin + flow.x * offset + Vector3.UP * 0.17
		var height := 0.37 + (0.41 + 0.36 * pulse) * rise
		var size := 1.23 + 0.57 * pulse
		_put(&"jet", from, _axis(dir, air, height, size), Color(Color.WHITE, alpha * fog))
		if _compact:
			continue
		var vortex := 1.37 * pulse + (-0.67 if _still else (u - 0.58) * 1.7)
		var eddy := yaw + ratio * Shapes.SECTOR * 0.81 - 0.10 * cos(j + vortex)
		var radius := reach * (0.76 + pulse * 0.13)
		var ring := Basis(Vector3.UP, eddy)
		var pocket := origin + ring.x * radius
		pocket.y += 0.08 + 0.15 * sin(vortex)
		var envelope := minf(1.0, reach * 0.32) * (0.52 + 0.73 * rise)
		var body := _axis(eddy, 0.66, 0.52 + 0.23 * pulse, 1.17, 0.23 * sin(j * 3.08))
		_put(&"mist", pocket, body.scaled(Vector3.ONE * envelope), Color(Color.WHITE, 0.77 * alpha))
		_spill(origin + flow.x * (0.41 * reach), dir, reach * 0.49, 0.65, FIRE, 0.23 * alpha)
		if _still:
			continue
		for b in 2:
			var arc := minf(1.0, u * (1.3 + pulse * 0.56) + b * 0.11)
			var d := dir + 0.074 * (1.0 - b * 2.0)
			var point := origin + Basis(Vector3.UP, d).x * (0.36 + arc * (reach - 0.51))
			point.y += 0.14 + 4.0 * arc * (1.0 - arc) * (0.27 + 0.44 * pulse)
			var r := 0.071 * sin(PI * arc)
			if r > 0.006:
				_put(&"spark", point, _axis(d, r * 3.96, r, r), Color(FOAM if b else FIRE, alpha))
				if b == 0:
					_spill(point, d, r * 6.7, r * 3.85, FIRE, alpha * 0.43)


func _hospital(m: Dictionary, marks: Array[Dictionary]) -> void:
	var origin := SimPlane.to_3d(m.start, 0.05)
	if m.phase == &"shelter":
		var r := float(m.radius)
		var charged := int(m.value) > 0
		if not _accent:
			# A gap belongs to this specific orb. Picking it up clears the
			# canopy even if fragments from its last deflection are still live.
			for other in marks:
				if other.id != m.id or other.phase != &"block" or other.start != m.start:
					continue
				var yaw := -SimPlane.yaw_of(other.angle)
				var tile := posmod(roundi(yaw * Shapes.TILES / TAU), Shapes.TILES)
				_holes |= 1 << tile
			var tint := Color.WHITE if charged else Color("#88A5BE", 0.21)
			var h := 0.64 if charged else 0.18
			_put(&"canopy", origin, _axis(0, r, h, r), tint)
			return
		if not charged:
			return
		var count := mini(int(m.value), 6)
		for i in count:
			var a := PI * 0.75 + (float(i) - (count - 1.0) * 0.5) * 0.25
			var at := origin + Basis(Vector3.UP, a).x * (r - 0.10)
			at.y += 0.13 + 0.019 * cos(i + _clock * 3.1)
			_put(&"guard", at, _axis(a, 0.44, 0.33, 0.44), Color(Color.WHITE, 0.72))
		if not _compact:
			_spill(origin, 0.0, r * 0.68, r * 0.68, MINT, 0.18)
		return
	if m.phase != &"block":
		return
	var u := _u(m)
	var angle := SimPlane.yaw_of(m.angle)
	var contact := SimPlane.to_3d(m.end, 0.44)
	var face := Basis(Vector3.UP, angle)
	var fade := 1.0 - smoothstep(0.27, 1.0, u)
	var split := 0.31 if _still else 1.0 - (1.0 - u) * (1.0 - u)
	if not _accent:
		var size := 1.0 - u * 0.85
		var shield := _axis(angle, 0.46 * size, 1.01 * size, 0.83 * size)
		_put(&"splinter", contact, shield, Color(Color.WHITE, fade))
		return
	var count := 3 if _compact else 7
	for k in count:
		var t := TAU * float(k) / count
		var lateral := face.z * cos(t) + Vector3.UP * sin(t) * 0.72
		var p := contact + lateral * (0.065 + 0.49 * split) + face.x * (0.33 * split)
		p.y += 0.25 * sin(split * PI)
		var size := (0.20 + 0.14 * cos(k * 1.83)) * (1.0 - split * 0.67)
		var shard := _axis(angle + t, size, size * 1.59, size, t + split * 3.4)
		_put(&"splinter", p, shard, Color(Color.WHITE, fade))
	if not _compact:
		_spill(contact, angle, 0.55, 0.86, MINT, 0.8 * fade)
		if not _still:
			var echo := contact.lerp(origin, split) + Vector3.UP * 0.25
			_put(&"spark", echo, _axis(angle, 0.39, 0.065, 0.065), Color(ICE, fade))


## Face one broad bevel toward the camera. The hilt must be just as
## visible approaching a target from the side as it is from below.
func _riposte(direction: Vector3, phase: float) -> Basis:
	var back := Vector3.ONE.normalized()
	if _host.is_inside_tree():
		var camera := _host.get_viewport().get_camera_3d()
		if camera != null:
			back = camera.global_basis.z.normalized()
	var aim := -direction - Vector3.UP * 0.61
	var x := aim.slide(back)
	if x.length_squared() < 0.025:
		x = Vector3.DOWN.slide(back)
	if x.length_squared() < 0.025:
		x = Vector3.RIGHT.slide(back)
	x = x.normalized()
	var z := x.cross(back).normalized()
	var y := z.cross(x).normalized()
	return Basis(x * 0.64, y * 0.31, z * 0.61).rotated(x, 0.09 + 0.18 * phase)


func _passage(
	start: Vector3, at: Vector3, aim: Basis, angle: float, travel: float, life: float
) -> void:
	var length := (at - start).length()
	if length < 0.05:
		return
	var dir := (at - start).normalized()
	var thick := 0.24 + 0.75 * life
	if not _accent:
		_put(&"passage", start, _axis(angle, length, 0.76, thick, 0.22), Color(ICE, life))
		return
	if _compact:
		return
	_spill(start.lerp(at, 0.5), angle, length * 0.67, 0.49, LILAC, 0.43 * life)
	for k in 4:
		var s := -1.0 if k % 2 == 0 else 1.0
		var origin := start + aim.z * (0.15 + 0.065 * k) * s
		origin += dir * (0.26 * length * travel) + Vector3.UP * (0.075 * k - 0.12)
		var splinter := _axis(angle, length * 0.71, 0.13, 0.15, 0.48 * s)
		_put(&"passage", origin, splinter, Color(LILAC if k % 2 else ICE, 0.61 * life))


func _cut(m: Dictionary) -> void:
	var at := SimPlane.to_3d(m.end, 0.54)
	var start := SimPlane.to_3d(m.start, 0.46)
	var angle := SimPlane.yaw_of(m.angle)
	var aim := Basis(Vector3.UP, angle)
	var u := _u(m)
	if m.phase == &"ready":
		var left := 1.0 - smoothstep(0.81, 1.0, u)
		var pulse := 0.77 + 0.23 * cos(_clock * 9.0)
		var stage := 0.0 if _still else u
		var target := at + aim.x * (float(m.radius) + 0.22)
		target.y += 0.32 + float(m.radius) * 0.53 - 0.08 * stage
		if not _accent:
			var sword := _riposte(aim.x, stage)
			_put(
				&"sabre",
				target,
				sword.scaled(Vector3.ONE * maxf(0.08, left)),
				Color(Color.WHITE, pulse)
			)
		elif not _compact:
			var direction := _riposte(aim.x, stage)
			var glimmer := target + direction.x * (0.34 + stage * 0.48) + direction.y * 0.21
			var flash := 0.063 * pulse
			_put(&"spark", glimmer, _axis(angle, 0.29, flash, flash), Color(ICE, left))
		return
	var life := 1.0 - smoothstep(0.25, 1.0, u)
	var travel := 0.5 if _still else 1.0 - (1.0 - u) * (1.0 - u)
	var lean := -1.0 if int(m.index) % 2 == 0 else 1.0
	if m.phase == &"dash":
		_passage(start, at, aim, angle, travel, life)
	elif m.phase == &"slash":
		var radius := float(m.radius)
		var tilt := (0.43 - 0.18 * travel) * lean
		var spin := angle + (travel - 0.43) * 1.36 * lean
		var size := radius * (0.72 + 0.28 * travel)
		var point := at + aim.x * (0.29 * travel - 0.12)
		if not _accent:
			_put(&"edge", point, _axis(spin, size, 0.87, size, tilt), Color(Color.WHITE, life))
			return
		if _compact:
			return
		var after := _axis(spin - 0.24 * lean, size * 0.90, 0.72, size, tilt + 0.055)
		_put(&"edge", point - aim.x * 0.17, after, Color(LILAC, 0.34 * life))
		_spill(point, spin, 0.58, radius, LILAC, 0.46 * life)
		if _still:
			return
		for k in 7:
			var dir := spin + k * 2.399
			var axis := Basis(Vector3.UP, dir)
			var p := at + axis.x * (0.12 + travel * (0.41 + 0.25 * cos(k)))
			p.y += 0.28 * sin(PI * travel) + 0.15 * sin(float(k))
			var amount := (0.034 + 0.026 * (1.0 + cos(k * 1.23))) * life
			var shard := _axis(dir, amount * 3.8, amount, amount)
			_put(&"spark" if k % 2 else &"chip", p, shard, Color(ICE if k % 2 else LILAC, life))
