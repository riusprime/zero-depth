extends MultiMeshInstance3D
## A single stone mesh is shared by the Warden's seven interlocking plates and
## their landing pieces. The sockets use the same torso and upper arm drives as
## the VAT rig. The scene and native rows both pass their live drives here.
const Cut := preload("biome_foes/carving.gd")
const SOCKETS := [
	Vector3(-0.25, 1.108, -0.035),
	Vector3(-0.265, 1.071, 0.188),
	Vector3(-0.12, 1.125, -0.216),
	Vector3(-0.086, 0.173, 0.024),
	Vector3(0.085, 0.151, 0.038),
	Vector3(-0.075, 0.176, -0.027),
	Vector3(0.107, 0.156, -0.023)
]
const SIZES := [
	Vector3(0.44, 0.42, 0.39),
	Vector3(0.38, 0.29, 0.30),
	Vector3(0.315, 0.31, 0.346),
	Vector3(0.356, 0.337, 0.31),
	Vector3(0.24, 0.25, 0.29),
	Vector3(0.392, 0.34, 0.35),
	Vector3(0.246, 0.262, 0.24)
]
const TWIST := [0.18, -0.75, 1.98, 1.03, -0.2, 0.58, -1.12]
const COUNT := 7
const FALL_TICKS := 24.0
const UP := Color("#899AB0")
const ROCK := Color("#5D7289")
const SHADE := Color("#364657")
const COPPER := Color("#C97943")
const RING := [1.0, 0.88, 1.03, 0.85, 0.92, 0.96, 0.89]
static var _stone: ArrayMesh
var _actor: WardenAvatar
var _drives := PackedFloat32Array()
var _bind: Array[Transform3D] = []
var _at: Array[Transform3D] = []
var _from: Array[Transform3D] = []
var _to: Array[Transform3D] = []


func _init() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = stone()
	mm.instance_count = COUNT
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_at.resize(COUNT)
	set_process(false)


## An uneven cut, graphite underside, struck blue faces and a bronze seam.
static func stone() -> ArrayMesh:
	if _stone != null:
		return _stone
	var cut := Cut.new()
	var lower := PackedVector3Array()
	var belly := PackedVector3Array()
	var rim := PackedVector3Array()
	var top := PackedVector3Array()
	for i in RING.size():
		var a := TAU * float(i) / RING.size()
		var side := Vector3(cos(a), 0.0, sin(a)) * float(RING[i])
		var chip := Vector3.UP * sin(a * 2.0) * 0.057
		lower.append(side * 0.31 - Vector3.UP * 0.47)
		belly.append(side * 0.53 - Vector3.UP * 0.095 + chip)
		rim.append(side * 0.514 - Vector3.UP * 0.043 + chip)
		top.append(side * 0.36 + Vector3(-0.06, 0.398 + side.z * 0.1, 0.02))
	for i in RING.size():
		var j := (i + 1) % RING.size()
		var face := ROCK.lerp(UP, 0.1 + (i % 3) * 0.18)
		var edge := COPPER if i in [0, 1, 4, 5] else SHADE
		cut.tri(lower[j], lower[i], Vector3.DOWN * 0.48, Vector3.ZERO, SHADE)
		cut.tri(lower[i], belly[i], belly[j], Vector3.ZERO, SHADE)
		cut.tri(lower[i], belly[j], lower[j], Vector3.ZERO, ROCK.darkened(0.24))
		cut.tri(belly[i], rim[i], rim[j], Vector3.ZERO, edge)
		cut.tri(belly[i], rim[j], belly[j], Vector3.ZERO, edge.darkened(0.14))
		cut.tri(rim[i], top[i], top[j], Vector3.ZERO, face)
		cut.tri(rim[i], top[j], rim[j], Vector3.ZERO, face.darkened(0.12))
		cut.tri(top[i], top[j], Vector3(-0.12, 0.51, 0.10), Vector3.ZERO, UP.lerp(face, 0.45))
	_stone = cut.mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	_stone.surface_set_material(0, mat)
	return _stone


func attach(actor: WardenAvatar) -> void:
	_actor = actor
	_drives.resize(WardenAvatar.LEG0)
	for i in COUNT:
		var rot := Basis(Vector3.UP, TWIST[i]) * Basis(Vector3.BACK, -0.19 + i * 0.046)
		_bind.append(Transform3D(rot.scaled_local(SIZES[i]), SOCKETS[i] * actor._scale))
	process_priority = 1
	set_process(true)
	_process(0.0)


func _ready() -> void:
	if _actor == null:
		set_process(false)


func _process(_delta: float) -> void:
	if visible and is_instance_valid(_actor):
		_pose(_actor.transform, _actor._vd, _actor._lift)


## Never pull the avatar's full native row back into the script object.
func batch_pose(avatars: BatchAvatars, slot: int) -> void:
	if not visible:
		return
	if not avatars.on:
		_process(0.0)
		return
	for j in WardenAvatar.LEG0:
		_drives[j] = avatars.row_value(slot, BatchWarden.W_VD + j)
	_pose(avatars.avatar_xf(slot), _drives, avatars.row_value(slot, BatchWarden.W_LIFT))


func _pose(lean: Transform3D, d: PackedFloat32Array, lift: float) -> void:
	var body := lean * _actor._body_xf(d, lift)
	for i in 3:
		_place(i, body * _bind[i])
	for k in 2:
		var arm := WardenAvatar.ARM0 + 4 * k
		var turn := Basis(Vector3.UP, d[arm]) * Basis(Vector3.RIGHT, d[arm + 1])
		turn *= Basis(Vector3.BACK, d[arm + 2])
		var pivot := _actor._pivot("arm_r_u" if k == 0 else "arm_l_u")
		var shoulder := body * Transform3D(turn, pivot)
		for j in 2:
			var i := 3 + k * 2 + j
			_place(i, shoulder * _bind[i])


func _place(i: int, xf: Transform3D) -> void:
	_at[i] = xf
	multimesh.set_instance_transform(i, xf)


## Report the last displayed position, including the native holder's lean and
## the interpolated facing. A release must survive removal of the owner.
func sockets() -> Array[Transform3D]:
	var frames: Array[Transform3D] = []
	var origin := global_transform if is_inside_tree() else transform
	for xf in _at:
		frames.append(origin * xf)
	return frames


## The actual patch centre and radius come from the sim. The armour fragments
## spread inside it, still visible after the fall and until the patch expires.
func scatter(at: Vector3, radius: float, sd: int, source: Array[Transform3D]) -> void:
	for i in COUNT:
		var a := TAU * (float(i) / COUNT + VfxCore.h(sd, 17) + 0.035 * VfxCore.h(sd, i))
		var dist := radius * (0.48 + 0.33 * VfxCore.h(sd, i + 21))
		var target := Vector3(cos(a) * dist, SIZES[i].y * 0.34, sin(a) * dist)
		var rot := Basis(Vector3.UP, a + TWIST[i]) * Basis(Vector3.BACK, 0.41 * sin(a * 2.0))
		_to.append(Transform3D(rot.scaled_local(SIZES[i]), target))
		if source.size() == COUNT:
			var start := source[i]
			start.origin -= at
			_from.append(start)
		_place(i, _to[i])


func falling(age: float) -> void:
	if _from.is_empty():
		return
	for i in COUNT:
		var t := clampf((age - 1.0) / (FALL_TICKS - 2.0 * (i % 3)), 0.0, 1.0)
		if ViewPrefs.reduced_motion:
			t = 1.0
		var frame := _from[i].interpolate_with(_to[i], t)
		frame.origin.y += t * (1.0 - t) * (1.7 + 0.36 * (i % 3))
		_place(i, frame)
	if age >= FALL_TICKS + 1.0 or ViewPrefs.reduced_motion:
		_from.clear()
