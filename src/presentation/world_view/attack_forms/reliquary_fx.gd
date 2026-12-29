extends RefCounted
## Powered weapons are articulated VAT figures. The smaller pieces share
## pooled 3D surfaces. Anchors and contact times always come from simulation.

const Figures := preload("power_figures.gd")
const KINDS := Figures.Kind
const Meshes := preload("reliquary_meshes.gd")
const BEETLE := &"spell_rune_beetle"
const HAND := &"spell_second_hand"
const BARREL := &"crossfire"
const FLEET := &"treasure_fleet"
const CHARM := &"bad_luck_charm"
const SHARED := [&"glow", &"shade", &"spark", &"scale"]
const LAYERS := {
	BEETLE: [],
	HAND: [&"time_dial", &"time_arrow", &"time_spur"],
	BARREL: [&"ignition", &"brass_slug"],
	FLEET: [&"ignition", &"smoke", &"ember_crown"],
	CHARM: [&"cinder_claw"],
}
const JADE := Color("#63E49F")
const SKY := Color("#6AD9FF")
const PURPLE := Color("#B283FF")
const CINDER := Color("#FF3951")
const GOLD := Color("#FFC050")
const FIRE := Color("#FF791D")
const WHITE := Color("#FFEFBA")
const UMBRA := Color("#140D23")
const COLD := Color("#9BA0CB")
const SHELL := {
	"fire": Color("#FF5111"),
	"frost": Color("#28D7FF"),
	"lightning": Color("#BC63FF"),
	"venom": Color("#A7FE24"),
	"bleed": Color("#FF1047")
}
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const O := Vector3.ZERO
const DIAGONAL := Vector3(0.707107, 0.0, -0.707107)
const REAR := Vector3(-0.707107, 0.0, -0.707107)

var fraction := 0.0
var player := Vector3.ZERO
var models := Figures.new()
var _pools := {}
var _known := {}
var _host: AttackFormCanvas
var _left := 0
var _quiet := false
var _sparse := false
var _marks: Array[Dictionary] = []
var _shoot := {}
var _dice := {}
var _salvo := {}
var _had_models := false


func _pool(layer: StringName) -> AttackFormPool:
	if _pools.has(layer):
		return _pools[layer]
	var shape: Mesh
	var material: Material
	if layer in [&"glow", &"shade"]:
		shape = Meshes.feather()
		material = Meshes.shadow() if layer == &"shade" else AttackFormMeshes.glow()
	else:
		shape = Meshes.new().shape(layer)
		material = Meshes.material_for(layer)
	var count := 208 if layer in [&"scale", &"spark"] else 76
	var batch := AttackFormPool.new(StringName("Power_" + String(layer)), shape, material, count)
	_host.add_child(batch)
	_pools[layer] = batch
	return batch


func _prepare(id: StringName) -> void:
	if _known.has(id) or not LAYERS.has(id):
		return
	if _known.is_empty():
		for layer: StringName in SHARED:
			_pool(layer)
	for layer: StringName in LAYERS[id]:
		_pool(layer)
	models.prepare(_host, id)
	_known[id] = true


func prepare(host: AttackFormCanvas, reader: WorldReader) -> void:
	_host = host
	for id: StringName in reader.power_loadout():
		_prepare(id)
	_host = null


func hide_models() -> void:
	if _had_models:
		models.hide_all()
	_had_models = false


func draw(host: AttackFormCanvas, marks: Array[Dictionary], allowance: int) -> void:
	_host = host
	_quiet = ViewPrefs.reduced_motion
	_left = allowance
	models.begin()
	_had_models = true
	_marks.clear()
	_shoot.clear()
	_dice.clear()
	_salvo = {}
	for m in marks:
		if not LAYERS.has(m.id) or m.age < 0 or (m.duration > 0 and m.age >= m.duration):
			continue
		var extent := maxf(1.7, float(m.radius) + 0.65)
		var center: Vector2 = m.pos
		if m.phase in [&"rocket", &"die", &"shot"]:
			center = (m.start as Vector2).lerp(m.end, 0.5)
			extent += (m.start as Vector2).distance_to(m.end) * 0.5
		if host._off_screen(center, extent):
			continue
		_prepare(m.id)
		_marks.append(m)
		if m.phase == &"shot":
			_shoot[m.index] = m.age
		elif m.id == FLEET:
			var launched: bool = m.phase == &"rocket"
			if (
				_salvo.is_empty()
				or (launched and _salvo.phase != &"rocket")
				or (m.phase == _salvo.phase and m.age < _salvo.age)
			):
				_salvo = m
		elif m.id == CHARM and m.phase == &"strike":
			_dice[m.index] = m
	_sparse = _marks.size() >= 12 or host.density == "low" or host.budget.threats >= 8
	if not _salvo.is_empty():
		_chest(_salvo)
	for m in _marks:
		match m.id:
			BEETLE:
				if m.phase == &"ram":
					_beetle(m)
				else:
					_ram(m)
			HAND:
				_hand(m)
			BARREL:
				if m.phase == &"barrel":
					_barrel(m)
				else:
					_shot(m)
			FLEET:
				if m.phase == &"rocket":
					_rocket(m)
				else:
					_impact(m)
			CHARM:
				if m.phase == &"die" or _dice.get(m.index, {}).get("uid", -1) == m.uid:
					_die(m)
				if m.phase == &"strike":
					_talon(m)
	models.end()
	# Reserving debris for the end keeps the last trigger visible in a crowd.
	if not _quiet and _left > 0:
		for m in _marks:
			if _left <= 0:
				break
			if m.phase in [&"impact", &"strike", &"shot"]:
				_fragments(m)
	_marks.clear()
	_host = null


func _piece(layer: StringName, p: Vector3, basis: Basis, tint: Color) -> void:
	if _left <= 0:
		return
	if _host._put_in(_pools[layer], Transform3D(basis, p), tint):
		_left -= 1


func _pool_of_light(p: Vector3, r: float, hue: Color, strength: float, width := 1.0) -> void:
	if strength < 0.01 or r <= 0.01 or _left <= 0:
		return
	p.y = 0.046
	var shade := hue == UMBRA
	var color := Color(hue, strength * (0.50 if _quiet and not shade else 1.0))
	_piece(&"shade" if shade else &"glow", p, Basis.from_scale(Vector3(r, 1, r * width)), color)


static func _lengthwise(n: Vector3, size: float, height: float, width: float) -> Basis:
	var x := X if n.length_squared() < 0.00001 else n.normalized()
	var z := x.cross(Z if absf(x.y) > 0.96 else Y).normalized()
	return Basis(x * size, z.cross(x) * height, z * width)


static func _size(x: float, y: float, z: float) -> Basis:
	return Basis.from_scale(Vector3(x, y, z))


static func _at(v: Vector2, height := 0.0) -> Vector3:
	return SimPlane.to_3d(v, height)


static func _noise(index: int) -> float:
	return 0.5 + 0.5 * sin(index * 28.517 + 1.819)


func _age(m: Dictionary) -> float:
	return float(m.age) + fraction


func _time(m: Dictionary) -> float:
	return clampf(_age(m) / maxf(float(m.duration), 1.0), 0.0, 1.0)


static func _element(m: Dictionary, second := false) -> Color:
	var colors: PackedStringArray = m.elements
	if colors.is_empty():
		return GOLD
	var k := 1 if second and colors.size() > 1 else 0
	return SHELL.get(colors[k], GOLD)


func _beetle(m: Dictionary) -> void:
	var age := _age(m)
	var p := _at(m.pos)
	var aim := Basis(Y, SimPlane.yaw_of(int(m.angle)))
	var t := minf(1.0, age / 4.0)
	var spin := age * float(m.get("speed", 0.2)) / (TAU * 0.239)
	var roll := fposmod(spin * (0.16 if _quiet else 1.0), 1.0)
	var flare := 0.26 + 0.58 * (1.0 - t) + 0.12 * cos(roll * TAU)
	var d := Vector4(roll, 0.92 * t, 0.18 if _quiet else flare, fposmod(age / 9.0, 1.0))
	var first := _element(m)
	var second := _element(m, true)
	models.inlays(first, second)
	var scale := (0.96 + 0.04 * t) * (1.08 if _sparse else 1.16)
	p.y = 0.252 * scale
	models.put(KINDS.BEETLE, Transform3D(aim.scaled(Vector3.ONE * scale), p), d, 2.45)
	_pool_of_light(p, 0.51, UMBRA, 0.92)
	_pool_of_light(p, 0.76, first, 0.50)
	if _quiet:
		return
	# Split furrows follow the current ram segment. They fade at its origin.
	var distance := minf(float(m.speed) * age, p.distance_to(_at(m.start, p.y)))
	for j in 2 if _sparse else 5:
		var u := fposmod(age / 9.0 + j * 0.236, 1.0)
		var back := 0.21 + 0.91 * u
		if back > distance:
			continue
		var side := 1.0 if j % 2 == 0 else -1.0
		var q := p - aim.x * back + aim.z * (0.13 + 0.18 * u) * side
		q.y = 0.025 + 0.22 * sin(PI * u)
		var s := 1.0 - u
		var xf := aim * Basis(Z, u * 4.0) * _size(0.215 * s, 0.135 * s, 0.09 * s)
		_piece(&"scale", q, xf, Color(first if side > 0.0 else second, s))


func _ram(m: Dictionary) -> void:
	var t := _time(m)
	var p := _at(m.start, 0.25)
	var dir := _at(m.end) - _at(m.start)
	var forward := _lengthwise(dir, 1, 1, 1)
	var edge := 1.0 - t * t
	_pool_of_light(p, 0.9 + 0.36 * t, _element(m), 0.97 * edge)
	for side: int in [-1, 1]:
		var color := _element(m, side > 0)
		for j in 1 if _sparse else 3:
			var swing := forward * Basis(Y, side * (0.57 + 0.58 * j))
			var pos := p + swing.x * (0.17 + t * 0.43)
			pos.y = 0.069 + 0.19 * edge + 0.16 * sin(PI * t)
			var b := swing * Basis(Z, 0.82 - 1.3 * t) * _size(0.32 * edge, 0.4 * edge, 0.16 * edge)
			_piece(&"scale", pos, b, Color(color, edge))


func _hand(m: Dictionary) -> void:
	var age := _age(m)
	var hit: bool = m.phase == &"strike"
	var wait := maxf(0.0, float(m.get("until_strike", 999)) - fraction)
	var p := _at(m.end, 0.045)
	var max_r := float(m.radius)
	var u := _time(m) if hit else 0.0
	var warning := 1.0 if hit else 1.0 - smoothstep(0.0, 13.0, wait)
	var energy := (1.0 - u * u) if hit else 0.4 + warning * 0.48
	var extent := max_r * (0.32 + 0.38 * warning + 0.28 * sin(PI * u))
	var weight := clampf(log(1.0 + float(m.value)) / 9.0, 0.18, 1.0)
	var amp := 0.55 if _sparse else 1.0
	var tick := minf(1.0, age / 4.0)
	extent *= (1.0 - 0.61 * smoothstep(0.54, 1, u)) if hit else 0.6 + 0.4 * tick
	var spin := -minf(4.0, wait / 22.0) if not hit else 2.67 * u
	if _quiet:
		spin = 0.0
	var base := Basis(Y, int(m.index) * 0.48)
	var dial := base * _size(extent, 0.074 + 0.09 * warning, extent)
	_piece(&"time_dial", p, dial, Color(Color.WHITE, 0.12 + energy * amp * 0.61))
	if not _sparse or warning > 0.23:
		var hand := Basis(Y, -spin) * _size(extent, extent * 0.34, extent)
		_piece(&"time_arrow", p + Y * 0.096, hand, Color(Color.WHITE, energy * 0.69))
	_pool_of_light(p, extent * 1.48, PURPLE, (0.37 + 0.44 * weight) * energy)
	if not hit and wait > 12.0:
		return
	# Wrist and fingers open during anticipation. Contact is at simulation
	# age zero, when damage is awarded. Recoil keeps the hand above the floor.
	var fall := clampf(1.0 - wait / 12.0, 0.0, 1.0)
	var rebound := 1.0 - pow(1.0 - u, 2.7)
	var size := amp * (0.82 + 0.23 * weight)
	var bend := 1.0 - fall
	var height := 1.77 * (1.0 - fall * fall) + 0.45 * rebound
	var curl := 0.41 * (1.0 - fall) + 0.49 * rebound
	if _quiet:
		height *= 0.28
		bend *= 0.17
		curl *= 0.24
	size *= (0.24 + 0.76 * smoothstep(0.0, 0.29, fall)) * (1.0 - smoothstep(0.16, 0.83, u))
	if size > 0.04:
		var tilt := 0.06 - 0.62 * bend - 0.13 * rebound
		var drives := Vector4(
			curl, 0.26 + 0.63 * fall, fposmod(0.61 * fall - u, 1.0), maxf(0.0, tilt)
		)
		var heading := Basis(Y, -0.3 + 0.27 * sin(int(m.index) * 12.63)) * Basis(Z, minf(0.0, tilt))
		var wrist := p + Y * (0.214 * size + height) - heading.x * 0.11
		models.put(
			KINDS.HAND,
			Transform3D(heading.scaled(Vector3.ONE * size), wrist),
			drives,
			0.97 + 0.83 * (1.0 - u)
		)
	if hit:
		var r := max_r * (0.56 + 0.44 * (1.0 - pow(1.0 - u, 4)))
		var high := (0.23 + weight * 0.58) * energy * amp
		_piece(&"time_spur", p, base * _size(r, high, r), Color(Color.WHITE, energy * 0.63))
		_pool_of_light(p, 1.48 * max_r, SKY, amp * (1.0 - u) * 0.54)


func _barrel(m: Dictionary) -> void:
	var age := _age(m)
	var recoil := 0.0
	if _shoot.has(m.index):
		recoil = 1.0 - smoothstep(1.0, 8.0, float(_shoot[m.index]) + fraction)
	var t := minf(age, float(m.duration) - age)
	var extent := 0.5 + 0.5 * smoothstep(0.0, 5.0, t)
	if _sparse:
		extent *= 0.84
	var heading := Basis(Y, SimPlane.yaw_of(int(m.angle)))
	var muzzle := _at(m.end, 0.78 + (int(m.index) / 2) * 0.081)
	var bob := 0.0 if _quiet else sin(age * 0.19 + int(m.index) * 0.91) * 0.023
	var d := Vector4(recoil * (0.39 if _quiet else 1.0), 0.2 + 0.8 * recoil, 1.0 - recoil, 0.0)
	models.put(
		KINDS.GUN,
		Transform3D(heading.scaled(Vector3.ONE * extent), muzzle + Y * bob),
		d,
		0.4 + 1.1 * recoil
	)
	_pool_of_light(muzzle, 0.44, UMBRA, 0.73)


func _shot(m: Dictionary) -> void:
	var t := _time(m)
	var fade := 1.0 - t
	var muzzle := _at(m.start, 0.78 + (int(m.index) / 2) * 0.081)
	var end := _at(m.end, 0.50)
	var delta := end - muzzle
	var dir := delta.normalized()
	var size := (0.58 if _sparse else 1.0) * (0.67 if _quiet else 1.0)
	var spark := maxf(0.02, 1.0 - t * 1.8) * size
	if spark > 0.05:
		var plume := _lengthwise(
			dir, minf(0.44, delta.length()) * spark, 0.12 * spark, 0.12 * spark
		)
		_piece(&"ignition", muzzle, plume, Color(Color.WHITE, fade))
		_pool_of_light(muzzle, 0.84, FIRE, 0.81 * spark)
	# Compressed slug and two separated bits of hot brass, never an opaque
	# strip extending from player to victim. The target sparks at once.
	var travel := 1.0 - pow(1.0 - t, 3.0)
	for j in 1 if _sparse or _quiet else 3:
		var u := travel - (0.032 + 0.09 * t) * j
		if u < 0.0:
			continue
		var w := size * (1.0 - j * 0.29) * (1.0 - t * t)
		var pos := muzzle + delta * u
		var shape := _lengthwise(dir, minf(0.63, delta.length()) * w, w * 0.17, w * 0.17)
		_piece(&"brass_slug", pos, shape, Color(WHITE if j == 0 else FIRE, fade))
	_pool_of_light(end, 0.66, GOLD, 0.74 * fade)


static func _tubes(from: Vector3, to: Vector3, index: int) -> Vector3:
	var d := to - from
	d.y = 0.0
	var f := d.normalized() if d.length_squared() > 0.002 else X
	return from + Y * 1.16 + REAR * 0.39 + f.cross(Y) * float(index % 3 - 1) * 0.166


func _chest(m: Dictionary) -> void:
	var firing: bool = m.phase == &"rocket"
	var age := _age(m)
	var intro := 1.0 if not firing or m.index > 2 else smoothstep(0, 5, age + 4 * int(m.index))
	var finish := 0.0 if firing else smoothstep(0.0, 15.0, age)
	var fired := 0.0 if not firing else 1.0 - smoothstep(0, 4, age)
	var size := (0.85 if _sparse else 0.99) * (0.4 + 0.6 * intro) * (1.0 - finish)
	if size < 0.07:
		return
	var launch := _at(m.end) - player
	var dir := launch.normalized() if launch.length_squared() > 0.002 else X
	var heading := _lengthwise(dir, size, size, size)
	var p := _tubes(player, _at(m.end), 1) - Y * 0.16
	var d := Vector4(intro * (1.0 - finish), intro * (1.0 - finish), intro, fired)
	models.put(KINDS.CHEST, Transform3D(heading, p), d, 0.43 + 0.91 * fired)
	_pool_of_light(p, 0.65, GOLD, fired * 0.48)


func _flight(a: Vector3, b: Vector3, height: float, swing: Vector3, u: float) -> Vector3:
	return a.lerp(b, u) + (Y * height + swing) * (4.0 * u * (1.0 - u))


func _rocket(m: Dictionary) -> void:
	var i := int(m.index)
	var a := _tubes(_at(m.start), _at(m.end), i)
	var b := _at(m.end, 0.16)
	var t := _time(m)
	var u := t * t * (2.0 - t)
	var size := 0.74 if _sparse else 1.0
	var arc := 0.42 if _quiet else 1.11 + 0.33 * _noise(45 * i)
	var swing := _lengthwise(b - a, 1, 1, 1).z * (i % 3 - 1) * (0.11 if _quiet else 0.35)
	var p := _flight(a, b, arc, swing, u)
	var velocity := b - a + (Y * arc + swing) * (4.0 - 8.0 * u)
	var heading := _lengthwise(velocity, size, size, size)
	var drive := Vector4(0.0 if _quiet else u, smoothstep(0, 0.31, t), t, 0)
	models.put(KINDS.BOLT, Transform3D(heading, p), drive, 1.8)
	var jet := _lengthwise(-velocity, size * 0.39, size * 0.081, size * 0.081)
	_piece(&"ignition", p - heading.x * 0.22, jet, Color(Color.WHITE, 0.75))
	_pool_of_light(p, 0.77, GOLD, size * 0.32)
	if _quiet:
		return
	var steps := 3 if _sparse else 7
	for j in steps:
		var h := (j + 1.0) / steps
		var trail := u - (0.046 + h * 0.39)
		if trail < 0:
			break
		var q := _flight(a, b, arc, swing, trail)
		var seed_value := i * 31 + j
		var r := size * (0.13 + _noise(seed_value) * 0.18) * (1.0 - 0.73 * h)
		q.y += 0.083 * sin(1.4 * seed_value)
		var tint := FIRE.lerp(COLD, smoothstep(0.1, 0.74, h))
		_piece(&"smoke", q, _lengthwise(velocity, r * 1.7, r, r), Color(tint, 0.66 - h * 0.59))


func _impact(m: Dictionary) -> void:
	var p := _at(m.end, 0.044)
	var t := _time(m)
	var r := float(m.radius) * (0.25 + 0.75 * (1.0 - pow(1.0 - t, 3.2)))
	var h := (1.0 - t * t) * (0.66 if _sparse or _quiet else 1.06)
	var yaw := Basis(Y, int(m.index) * 1.21)
	var fade := 1.0 - smoothstep(0.27, 1.0, t)
	# Repeated impacts separate in time. Keep the opaque part low even when
	# three rockets land on the same small enemy.
	if h > 0.033:
		_piece(&"ember_crown", p, yaw * _size(r, h, r), Color(Color.WHITE, 1.0 - t))
	_pool_of_light(p, r * 1.52, FIRE, 0.65 * fade)
	if _sparse or _quiet:
		return
	for i in 4:
		var dir := (yaw * Basis(Y, i * TAU / 4.0)).x
		var point := p + dir * (0.19 + r * 0.55)
		point.y += 0.57 * sin(PI * (0.12 + 0.88 * t))
		var scale := (0.14 + 0.27 * _noise(22 + i)) * fade
		if scale < 0.01:
			continue
		var shape := Basis(Z, -0.65 + t * 1.5) * _size(scale, scale * 1.29, scale)
		_piece(&"smoke", point, shape, Color(GOLD.lerp(COLD, t), fade * 0.48))


func _die(m: Dictionary) -> void:
	var i := int(m.index)
	var result: bool = m.phase == &"strike"
	var age := _age(m)
	var u := 1.0 if result else smoothstep(0.0, 0.78, _time(m))
	var a := _at(m.start, 0.77)
	# Land to one side of the elite so the face and the elite remain visible.
	var side := -1.0 if i % 2 == 0 else 1.0
	var b := _at(m.end, 0.76) + (DIAGONAL * side) * (1.39 + 0.12 * (i % 3)) - REAR * 0.24
	var p := _flight(a, b, 0.39 if _quiet else 1.44, REAR * 0.12, u)
	var settle := maxf(0.0, age - float(m.duration) * 0.78) if not result else 8.0
	var scale := (0.91 if _sparse else 1.3) * (1.0 - smoothstep(4.0, 10.0, age) if result else 1.0)
	if scale < 0.06:
		return
	if not _quiet and settle < 5.0:
		p.y += 0.13 * sin(PI * settle / 5.0)
	var spin := 1.0 - u
	var aim := Basis(Y, PI * 0.25) * Basis(X, 0.52) * Figures.Die.face_up(m.value)
	var drive := Vector4(
		fposmod(spin * 2.0, 1.0), spin, 1.0 - 0.68 * spin, fposmod(0.22 + spin, 1.0)
	)
	if _quiet:
		drive = Vector4(0, 0, 0.92, 0.22)
	models.put(
		KINDS.DIE, Transform3D(aim.scaled(Vector3.ONE * scale), p), drive, 1.23 - 0.64 * spin
	)
	_pool_of_light(p, scale * 0.63, UMBRA, 0.88)
	_pool_of_light(p, scale, CINDER, 0.73 * u)


func _talon(m: Dictionary) -> void:
	var p := _at(m.end, 0.043)
	var t := _time(m)
	var fade := 1.0 - smoothstep(0.18, 1.0, t)
	var size := (0.62 if _sparse else 1.0) * (0.78 if _quiet else 1.0)
	var base := Basis(Y, float(m.uid) * 2.39)
	var reach := size * (1.22 - t * 0.83)
	for i in 1 if _sparse else 2:
		var basis := base * Basis(Y, i * PI)
		var origin := p - basis.x * reach + Y * 0.24 * sin(PI * t)
		var height := (0.2 + 0.71 * fade) * size
		var strike := basis * _size(size * 0.94, height, size * 0.61 * fade)
		_piece(&"cinder_claw", origin, strike, Color(Color.WHITE, fade))
	_pool_of_light(p, 1.26 * size, CINDER, 0.79 * fade)


func _fragments(m: Dictionary) -> void:
	var t := _time(m)
	var at := _at(m.end, 0.14 if m.phase != &"shot" else 0.47)
	var radius := maxf(0.46, float(m.radius))
	if m.id == BEETLE:
		at = _at(m.start, 0.17)
	var spark := GOLD
	var metal := COLD
	match m.id:
		BEETLE:
			spark = _element(m)
			metal = JADE.darkened(0.21)
		HAND:
			spark = SKY
			metal = PURPLE
		CHARM:
			spark = CINDER
			metal = UMBRA.lightened(0.23)
		FLEET:
			spark = FIRE
			metal = Color("#A56954")
	var n := 5 if m.id in [CHARM, BARREL] else 11
	if _sparse:
		n = 2
	for i in n:
		var seed_value := int(m.uid) * 17 + i * 41
		var life := t * (1.0 + 0.37 * _noise(seed_value))
		if life >= 1.0:
			continue
		var theta := TAU * (float(i) / n + 0.16 * _noise(seed_value + 1))
		var dir := X.rotated(Y, theta)
		var h := (0.23 + 0.59 * _noise(seed_value + 3)) * (0.62 if _sparse else 1.0)
		var reach := radius * (0.31 + _noise(seed_value + 2))
		var p := at + dir * (0.12 + life * reach)
		p.y = lerpf(at.y, 0.043, life) + 4.0 * life * (1.0 - life) * h
		var size := (1.0 - life) * (0.08 + _noise(seed_value + 4) * 0.093)
		if i % 3 == 2:
			var b := Basis(Y, theta) * Basis(Z, 4.0 * life) * _size(size * 1.7, size, size)
			_piece(&"scale", p, b, Color(metal, size))
		else:
			var along := dir * reach + Y * 4.0 * (1.0 - 2.0 * life) * h
			var b := _lengthwise(along, size * 1.8, size * 0.34, size * 0.34)
			_piece(&"spark", p, b, Color(spark, 1.0 - life))
