extends Node3D
## Key the animation to the device's simulation state, including mid-windup resumes.
const Forge := preload("res://src/presentation/world_view/device_forge.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BRONZE := Color("#b17a3e")
const GOLD := Color("#efb658")
const WOOD := Color("#734739")
const BARK := Color("#493421")
const IRON := Color("#433e45")
const SAP := Color("#a5f585")
const TEAL := Color("#249994")
const ROOTS := &"DEVICE_ROOTS"
const BELL := &"DEVICE_BELL"

var _reader: WorldReader
var _items: Array[Dictionary] = []
var _last := -1


func setup(reader: WorldReader) -> void:
	name = "RoomDevices"
	_reader = reader
	for k in reader.room_device_count():
		var d := reader.room_device(k)
		var base := Node3D.new()
		base.name = "%s_%d" % [d.style, k]
		add_child(base)
		d.origin = reader.interactable_pos(d.slot)
		base.position = SimPlane.to_3d(d.origin)
		var direction := SimPlane.to_3d(d.goal - d.origin)
		base.rotation.y = atan2(-direction.z, direction.x)
		d.length = direction.length()
		var frame := Forge.new()
		var moving := Forge.new()
		var ready := Forge.new()
		match d.style:
			ROOTS:
				_stump(frame, moving, ready)
				d.fx = _ring(base, SAP)
				d.fx.position.x = d.length
				d.fx.scale = Vector3.ONE * 3.0
				d.vines = Node3D.new()
				add_child(d.vines)
			BELL:
				_bell(frame, moving, ready)
				d.fx = _ring(base, GOLD)
			_:
				_cart(frame, moving, ready)
				d.fx = _lane(base, d.length)
		frame.put(base, "Frame")
		d.moving = moving.put(base, "Mechanism")
		d.ready = ready.put(base, "Pull")
		_items.append(d)
	_process(0.0)


func _process(_dt: float) -> void:
	if _reader == null or _last == _reader.tick():
		return
	_last = _reader.tick()
	var player := _reader.player_pos()
	for k in _items.size():
		var d := _items[k]
		var state := _reader.interactable_state(d.slot)
		var age := maxi(0, state - 2)
		var near := player.distance_squared_to(d.origin) < 6.25
		d.ready.visible = state == 0
		match d.style:
			ROOTS:
				d.moving.visible = state == 0 or (state > 0 and age < d.root_delay)
				var fold := 0.0
				if state > 0 and not ViewPrefs.reduced_motion:
					fold = clampf(float(age) / d.root_delay, 0.0, 1.0)
				d.moving.scale = Vector3.ONE * (1.0 - 0.8 * fold)
				d.moving.position.y = 0.48 * fold
				d.fx.visible = (state == 0 and near) or (state > 0 and age < d.root_delay)
				var pinned: bool = state > 0 and age >= d.root_delay
				if pinned and not d.has("grown"):
					d.grown = true
					_grow(d.vines, _reader.room_device(k).pins)
				d.vines.visible = pinned
				if pinned and not ViewPrefs.reduced_motion:
					d.vines.scale.y = clampf((age - d.root_delay + 1) * 0.16, 0.15, 1.0)
			BELL:
				d.fx.visible = state > 0 and age >= d.bell_delay
				if d.fx.visible:
					d.fx.scale = Vector3.ONE * (age - d.bell_delay + 1) * d.wave_speed
				if state > 0 and not ViewPrefs.reduced_motion:
					d.moving.rotation.z = sin(age * 0.26) * 0.48
				else:
					d.moving.rotation.z = 0.0
				# Swing around the bail below the crossbar.
				d.moving.position = Y * 1.33 - d.moving.basis.y * 1.33
			_:
				d.fx.visible = state == 0 and near
				d.moving.visible = state >= 0
				var x := minf(d.length, (age + 1) * d.drum_speed) if state > 0 else 0.0
				d.moving.position = Vector3(x, 0.78 - minf(x * 0.23, 0.23), 0)
				if not ViewPrefs.reduced_motion:
					d.moving.rotation.z = -x / 0.55


static func _ring(base: Node3D, color: Color) -> MeshInstance3D:
	var circle := TorusMesh.new()
	circle.inner_radius = 0.983
	circle.outer_radius = 1.0
	circle.rings = 56
	circle.ring_segments = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	var mi := MeshInstance3D.new()
	mi.mesh = circle
	mi.material_override = mat
	mi.position.y = 0.09
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(mi)
	return mi


static func _lane(base: Node3D, span: float) -> MeshInstance3D:
	var f := Forge.new()
	for i in int(span - 0.35):
		for s in [-1, 1]:
			f.pole(Vector3(i + 0.8, 0.065, s * 0.26), Vector3(i + 1.05, 0.065, 0), 0.027, GOLD)
	return f.put(base, "RollingLane")


static func _stump(frame: Forge, moving: Forge, ready: Forge) -> void:
	frame.lathe(Vector3.ZERO, [[0, 0.44], [0.25, 0.3], [0.55, 0.22], [0.67, 0.38]], BARK, Y, 9)
	frame.disc(Y * 0.66, 0.33, 0.07, BRONZE)
	for i in 7:
		var arm := X.rotated(Y, i * TAU / 7.0)
		frame.pole(arm * 0.15 + Y * 0.39, arm * 0.63 + Y * 0.04, 0.14, WOOD, 0.034)
		var axis := (arm * 0.72 + Y).normalized()
		frame.oval(arm * 0.33 + Y * 0.69, 0.49, 0.086, Color("#6d9037"), axis)
		ready.oval(arm * 0.17 + Y * 0.89, 0.47, 0.09, GOLD, axis, 0.32)
	moving.oval(Y * 1.05, 0.84, 0.21, SAP, Y, 1.6)


static func _grow(parent: Node3D, pins: PackedVector2Array) -> void:
	if pins.is_empty():
		return
	var f := Forge.new()
	for i in 5:
		var a := i * TAU / 5
		var b := X.rotated(Y, a) * 0.5
		var c := X.rotated(Y, a + 0.63) * 0.31 + Y * 0.26
		var e := X.rotated(Y, a + 1.4) * 0.22 + Y * 0.57
		f.pole(b, c, 0.072, Color("#89ac4b"), 0.052)
		f.pole(c, e, 0.059, Color("#89ac4b"), 0.018)
		f.oval(c + Y * 0.08, 0.22, 0.06, SAP, (b + Y).normalized(), 0.45)
	var mesh := f.finish()
	for pin in pins:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = SimPlane.to_3d(pin)
		parent.add_child(mi)


static func _bell(f: Forge, moving: Forge, ready: Forge) -> void:
	for s in [-1, 1]:
		var p := Z * 0.54 * float(s)
		f.block(p + Y * 0.11, Vector3(0.68, 0.22, 0.31), IRON)
		f.block(p + Y * 0.87, Vector3(0.2, 1.54, 0.2), WOOD)
		for height in [0.26, 1.44]:
			f.disc(p + Y * float(height), 0.16, 0.12, BRONZE, Y, 0.51)
	f.block(Y * 1.49, Vector3(0.26, 0.17, 1.52), BARK)
	f.disc(Y * 1.39, 0.13, 0.17, GOLD, Y, 0.4)
	moving.lathe(
		Vector3.ZERO,
		[[0.59, 0.44], [0.67, 0.45], [0.8, 0.33], [1.16, 0.25], [1.28, 0.18], [1.33, 0.084]],
		BRONZE,
		Y,
		18,
		0.42
	)
	for pair in [[0.655, 0.462], [0.82, 0.352], [1.17, 0.267]]:
		moving.disc(Y * pair[0], pair[1], 0.04, GOLD, Y, 0.47)
	moving.oval(Y * 0.52, 0.29, 0.097, IRON)
	ready.pole(Y * 0.49, Y * 0.19 - X * 0.36, 0.03, GOLD)
	ready.oval(Y * 0.205 - X * 0.37, 0.29, 0.092, GOLD, Y, 1.2)


static func _cart(f: Forge, moving: Forge, ready: Forge) -> void:
	f.block(Y * 0.19, Vector3(1.0, 0.18, 1.07), WOOD)
	for s in [-1, 1]:
		var p := Z * float(s)
		f.disc(Y * 0.24 + p * 0.52, 0.23, 0.09, IRON, Z)
		f.disc(Y * 0.24 + p * 0.58, 0.13, 0.05, BRONZE, Z)
		f.pole(-X * 0.28 + Y * 0.24 + p * 0.45, -X * 0.55 + Y * 1.03 + p * 0.45, 0.066, WOOD)
		moving.disc(p * 0.39, 0.516, 0.083, BRONZE, Z, 0.33)
		moving.disc(p * 0.47, 0.33, 0.035, TEAL, Z)
		moving.disc(p * 0.49, 0.17, 0.046, GOLD, Z)
	moving.lathe(Vector3.ZERO, [[-0.46, 0.45], [0, 0.55], [0.46, 0.45]], WOOD, Z, 16)
	moving.disc(Vector3.ZERO, 0.556, 0.2, TEAL, Z)
	ready.pole(Vector3(-0.55, 1.03, -0.6), Vector3(-0.55, 1.03, 0.6), 0.057, GOLD)
	ready.oval(Vector3(-0.56, 1.03, 0), 0.66, 0.12, GOLD, Z, 0.96)
	for s: float in [-1, 1]:
		ready.disc(Vector3(-0.56, 1.03, 0.108 * s), 0.112, 0.066, TEAL, Z)
