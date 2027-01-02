class_name SummonedBlade
extends Node3D
## The Duelist summons the same faceted sword seen in the portal.
## KitView supplies the swing pivot and HeroArms reads the two-handed grip.
## Scaling the whole mesh from the pommel keeps the tip on the simulated
## reach during a thrust, finisher spin or Lunge Cleave. The holder is
## prepared during warmup and reused on every swing.
##
## A flash forms at the hilt. Motes disperse after recovery. Both follow
## the moving player, with only the newest flash riding the hilt. Reduced
## motion and the held-sword option leave out these bursts. In held mode
## HeroArms carries another instance of this same mesh between attacks.

## What shows: nothing, the combo swing (on KitView's pivot) or the Lunge Cleave.
enum { NONE, SWING, CLEAVE }

const Sword := preload("heroes/rune_blade.gd")
const RUNE := Sword.CYAN
const FLASH_SCALE := 0.25
const MOTES_SCALE := 0.3
## The flash and the motes play this many times faster than their scenes: quick, readability first.
const FLASH_SPEED := 1.6
const MOTES_SPEED := 4.0
const FLASH_ID := &"bl_form"
const MOTES_ID := &"bl_motes"
## Where along the blade (0 the pommel, 1 the tip) the motes break from.
const MOTES_AT := 0.6
## The shortest the blade draws (m): a thrust's deepest pull-back never folds it into the body.
const MIN_SPAN_M := 0.4

## Flashes and mote bursts played, and swings and cleaves the blade was shown for (tests).
var flashes := 0
var motes := 0
var forms := 0
var _kit: KitView
var _holder := Node3D.new()
var _length := 0.0
var _span := 0.0
## The length it draws at on a plain swing (the pommel at the body, the tip on the reach): the size it is carried at.
var _rest_span := 0.0
var _has_model := false
var _mode := NONE
var _last_t := 0
var _last_step := -1
var _last_cleave := -1
## The hero's centre at blade height as of the last sync.
var _centre := Vector3.ZERO
## The pommel's distance from the centre as of the last sync (KitView's hidden root).
var _root := 0.0
## The flashes and motes still playing: [node, offset from the hero's centre, on the hilt].
var _riders: Array = []


func _init(p_kit: KitView = null) -> void:
	name = "SummonedBlade"
	_kit = p_kit
	_holder.name = "Blade"
	_holder.visible = false
	_holder.set_meta(ShaderWarmup.WARM_META, true)
	add_child(_holder)
	_build()


func _build() -> void:
	_length = build_model(_holder)
	_span = _length
	_rest_span = _length
	_has_model = _length > 0.0


static func build_model(holder: Node3D) -> float:
	return Sword.install(holder)


## A mirror duelist uses the same model and two-hand rig with its own pose.
func pose_reflection(at: Vector3, yaw_radians: float, reach: float) -> void:
	if _has_model:
		_holder.visible = true
		_place(at, yaw_radians, reach, 0.18)


func has_model() -> bool:
	return _has_model


func sync(reader: WorldReader) -> void:
	if not _has_model:
		return
	_centre = SimPlane.to_3d(reader.player_pos(), KitView.BLADE_HEIGHT)
	_sync_blade(reader)
	_follow()


func _sync_blade(reader: WorldReader) -> void:
	var was := _mode
	var t := reader.swing_tick()
	var dead := reader.player_dead()
	var root := reader.player_radius() * KitView.ROOT_FRACTION
	_root = root
	if _kit != null:
		_rest_span = maxf(
			KitView.blade_span(reader.swing_shape(), _kit.length_scale).y - root, MIN_SPAN_M
		)
	if t > 0 and not dead and _kit != null and _kit.blade_visible():
		var fresh := was != SWING or t < _last_t or reader.combo_step() != _last_step
		_last_t = t
		_last_step = reader.combo_step()
		_mode = SWING
		# The tip as KitView draws it, measured from the hero's centre (a thrust pulls the pivot back).
		_place(_centre, _kit.blade_yaw(), _kit.blade_tip_m() - _kit.blade_offset(), root)
		if fresh:
			_form()
		return
	_last_t = 0
	var cleave := _cleave_pose(reader) if not dead else []
	if not cleave.is_empty():
		var fresh := was != CLEAVE or int(cleave[3]) != _last_cleave
		_last_cleave = int(cleave[3])
		_mode = CLEAVE
		_place(cleave[0], cleave[1], cleave[2], root)
		if fresh:
			_form()
		return
	if was != NONE:
		_break()
	_mode = NONE


## The cleave's blade: [centre (3D), yaw, tip radius m, the use's start tick], or [] when no cleave is out. It is out
## from the lunge's first tick until the sweep has faded (SkillVisuals.cleave_progress's hold and fade).
func _cleave_pose(reader: WorldReader) -> Array:
	var s := reader.skill_state()
	if s.is_empty() or int(s["kind"]) != WorldReader.SKILL_LUNGE_CLEAVE:
		return []
	var running := int(s["running"])
	var hit := int(s["hit_tick"])
	var since := reader.tick() - hit if hit >= 0 and running == 0 else -1
	if (
		running <= 0
		and (since < 0 or since >= SkillVisuals.CLEAVE_HOLD_TICKS + SkillVisuals.CLEAVE_FADE_TICKS)
	):
		return []
	var p := SkillVisuals.cleave_progress(running, int(s["move_ticks"]), since).x
	var half := TAU * float(s["half_arc"]) / 4096.0
	var yaw := SimPlane.yaw_of(int(s["angle"])) - half + 2.0 * half * p
	var centre: Vector2 = reader.player_pos() if running > 0 else s["hit_pos"]
	var tip := reader.player_radius() + float(s["reach_m"])
	return [SimPlane.to_3d(centre, KitView.BLADE_HEIGHT), yaw, tip, int(s["tick"])]


## The blade along `yaw` from `centre`: its pommel `root_m` out, its tip `tip_m` out, the model scaled uniformly
## to span the two.
func _place(centre: Vector3, yaw: float, tip_m: float, root_m: float) -> void:
	_span = maxf(tip_m - root_m, MIN_SPAN_M)
	var out := Vector3(cos(yaw), 0, -sin(yaw))
	_holder.position = centre + out * (tip_m - _span)
	_holder.rotation = Vector3(0, yaw, 0)
	_holder.scale = Vector3.ONE * (_span / _length)


## KitView's spin: while it shows, the holder leaves the engine's interpolation and is posed every frame with
## the pivot (pose_spin), so it turns on the circle rather than along the chords between two tick poses.
func set_spin(on: bool) -> void:
	_holder.physics_interpolation_mode = (
		Node.PHYSICS_INTERPOLATION_MODE_OFF if on else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	)
	if not on:
		_holder.reset_physics_interpolation()


## The spin's pose this frame: the blade on KitView's pivot as just posed, from the hero's centre `centre`.
func pose_spin(centre: Vector3) -> void:
	if _mode != SWING or not _has_model or _kit == null:
		return
	_place(centre, _kit.blade_yaw(), _kit.blade_tip_m(), _root)


## A new swing or cleave: the blade shows at once where the arc starts, in a flash of runes at its hilt.
func _form() -> void:
	forms += 1
	_holder.visible = true
	_holder.reset_physics_interpolation()
	for r: Array in _riders:  # the hilt is the new flash's; an older one stays by the hero
		r[2] = false
	if not _quiet() and _spawn(FLASH_ID, hilt_point(), FLASH_SCALE, FLASH_SPEED, true):
		flashes += 1


## The move is over: the blade breaks into motes and is gone.
func _break() -> void:
	for r: Array in _riders:
		r[2] = false
	if (
		not _quiet()
		and _spawn(
			MOTES_ID, _holder.position + _axis() * (_span * MOTES_AT), MOTES_SCALE, MOTES_SPEED
		)
	):
		motes += 1
	_holder.visible = false


func _spawn(id: StringName, at: Vector3, scale: float, speed: float, on_hilt := false) -> bool:
	var pack := _pack()
	if pack == null or not pack.has_id(id):
		return false
	var node := pack.spawn(id, at, scale, BladePack.colors_of(RUNE), -1.0, speed)
	if node == null:
		return false
	node.reset_physics_interpolation()
	for k in range(_riders.size() - 1, -1, -1):  # past its cap the pack hands back a live one: one rider each
		if _riders[k][0] == node:
			_riders.remove_at(k)
	_riders.append([node, at - _centre, on_hilt])
	return true


## Every flash and mote burst still playing moves with the hero (the newest flash on the hilt while the blade is
## out); the ones the pack has taken back are dropped.
func _follow() -> void:
	if _riders.is_empty():
		return
	var pack := _pack()
	for k in range(_riders.size() - 1, -1, -1):
		var r: Array = _riders[k]
		var node: Node3D = r[0] if is_instance_valid(r[0]) else null
		if pack == null or node == null or not pack.is_live(node):
			_riders.remove_at(k)
			continue
		if r[2] and _holder.visible:
			r[1] = hilt_point() - _centre
		node.global_position = _centre + r[1]


## No flash and no motes: reduced motion, or the sword is held between swings (it never forms or breaks).
func _quiet() -> bool:
	return ViewPrefs.reduced_motion or ViewPrefs.blade_held


func _pack() -> PackFx:
	return BladePack.pack_of(self) if is_inside_tree() else null


func _axis() -> Vector3:
	var yaw := _holder.rotation.y
	return Vector3(cos(yaw), 0, -sin(yaw))


# --- Reads (tests, the swing spark) ----------------------------------------------------------------------------
func blade_visible() -> bool:
	return _holder.visible


## The blade's yaw (radians, SimPlane.yaw_of convention) as of the last sync.
func yaw() -> float:
	return _holder.rotation.y


## The hilt (the pommel end) and the tip as of the last sync (world space).
func hilt_point() -> Vector3:
	return _holder.position


func tip_point() -> Vector3:
	return _holder.position + _axis() * _span


## The blade as drawn this frame (world space, between two ticks: the pommel at the origin, +X to the tip, scaled),
## the same as of the last sync, and the scale it is carried at between swings. The hero's hands read these.
func drawn_transform() -> Transform3D:
	return _holder.get_global_transform_interpolated() if is_inside_tree() else _holder.transform


func tick_transform() -> Transform3D:
	return _holder.global_transform if is_inside_tree() else _holder.transform


func carry_scale() -> float:
	return _rest_span / _length if _length > 0.0 else 1.0


## The model's own length (m), and the length it draws at now (its uniform scale times that).
func length_m() -> float:
	return _length


func span_m() -> float:
	return _span


## The flashes and motes moving with the hero now (tests).
func riders() -> int:
	return _riders.size()


## Where rider `k` stands now (world space; tests).
func rider_point(k: int) -> Vector3:
	return (_riders[k][0] as Node3D).global_position


## The nodes the blade is drawn with (tests: one pooled holder, never more).
func node_count() -> int:
	return _holder.get_child_count()
