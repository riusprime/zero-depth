class_name PlayerInput
extends Node
## Samples the player's devices once per tick for SimDriver (ARCHITECTURE §7):
## - move: the move actions as a screen vector (y up);
## - aim: with a gamepad, the right stick (screen-relative), and where the hero faces (the last move direction)
##   until the stick has aimed since the pad took over; otherwise, the mouse ray on the
##   ground plane.
## The device tracker switches between them on the last device used.
## The aim it hands on is bent by the aim assist (AimAssist) on the devices in ASSISTED, before the latch quantizes
## it, so the recorded frame holds the aim the shot takes; its own raw aim is never bent, so the pull never builds up.

enum Device { MOUSE_KEYBOARD, GAMEPAD }

const STICK_AIM_MIN := 0.3
const STICK_AIM_DIST_M := 4.0
## After the input map's dead zone. A light tilt can issue a nearby order.
const ORDER_MIN := 0.14
const ORDER_DROP := 0.10
const ORDER_STEADY_DOT := 0.9994  # About two degrees.
## The devices whose aim the assist bends.
const ASSISTED: Array[Device] = [Device.MOUSE_KEYBOARD, Device.GAMEPAD]

var device := Device.MOUSE_KEYBOARD
## null: no assist (the hub).
var assist: AimAssist
## Raised banners use the same moving joints as the shape on screen.
var actors: ActorViews
## Set only for a Summoner. Read each tick because a form card changes reach.
var order_reach: Callable
var _rig: IsoRig
var _reader: WorldReader
var _mouse := Vector2.ZERO
var _last_aim := Vector2.RIGHT
var _last_dist := 4.0
## The right stick has aimed since the pad took over; until then a pad aim follows the move direction.
var _stick_aimed := false
var _order_tilt := 0.0


func _init(rig: IsoRig, reader: WorldReader, p_assist: AimAssist = null) -> void:
	_rig = rig
	_reader = reader
	assist = p_assist


## The aim the devices gave last, before any assist (sim plane; its length is the aim distance).
func raw_aim() -> Vector2:
	return _last_aim


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		device = Device.MOUSE_KEYBOARD
		_mouse = event.position
	elif event is InputEventKey:
		device = Device.MOUSE_KEYBOARD
	elif (
		event is InputEventJoypadButton
		or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.3)
	):
		if device != Device.GAMEPAD:
			_stick_aimed = false
			_order_tilt = 0.0
		device = Device.GAMEPAD


## Keep the last marked point when the stick springs back through intermediate
## values. A deliberate shorter hold settles on the next sample. Turning across
## the pack is immediate, and tiny changes in the grip cannot swap two targets.
func _sample_order(stick: Vector2) -> void:
	var previous := _order_tilt
	_order_tilt = minf(stick.length(), 1.0)
	if _order_tilt < ORDER_MIN:
		return
	var direction := InputLatch.screen_to_sim(stick).normalized()
	var alignment := direction.dot(_last_aim.normalized())
	if _stick_aimed and previous - _order_tilt > ORDER_DROP and alignment > 0.92:
		return
	var fraction := smoothstep(ORDER_MIN, 1.0, _order_tilt)
	var distance := lerpf(0.65, float(order_reach.call()), fraction)
	if _stick_aimed and alignment >= ORDER_STEADY_DOT and absf(_last_dist - distance) < 0.14:
		return
	_last_aim = direction * distance
	_last_dist = distance
	_stick_aimed = true


func _sample_pad(move: Vector2, stick: Vector2) -> void:
	if order_reach.is_valid():
		_sample_order(stick)
	elif stick.length() >= STICK_AIM_MIN:
		_last_aim = InputLatch.screen_to_sim(stick)
		_last_dist = STICK_AIM_DIST_M * minf(stick.length(), 1.0)
		_stick_aimed = true
	if not _stick_aimed and move.length() > 0.01:
		# Until the first stick aim the shot goes where the hero walks.
		_last_aim = InputLatch.screen_to_sim(move).normalized()
		_last_dist = STICK_AIM_DIST_M


## [move_screen: Vector2, aim_world: Vector2, aim_dist_m: float], the shape SimDriver.input_source expects.
func sample() -> Array:
	var move := Input.get_vector(&"move_left", &"move_right", &"move_down", &"move_up")
	if device == Device.GAMEPAD:
		var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_down", &"aim_up")
		_sample_pad(move, stick)
	else:
		var hit: Variant = mouse_world(_mouse)
		if hit != null:
			var d: Vector2 = hit - _reader.player_pos()
			if d.length() > 0.01:
				_last_aim = d
				_last_dist = d.length()
	var aim := _last_aim
	if assist != null and device in ASSISTED:
		var flag := _flag_direction()
		aim = flag * aim.length() if flag != Vector2.ZERO else assist.assisted(aim, _reader)
	return [move, aim, _last_dist]


## A pointer on the raised cloth is on the standard, even when its ground
## projection would be metres behind the pole. Only redirect this direct
## mouse hit. Raw aim, ordered positions and ground distances are unchanged.
func _flag_direction() -> Vector2:
	if device != Device.MOUSE_KEYBOARD or order_reach.is_valid():
		return Vector2.ZERO
	if actors == null or not _reader.any_kind(WorldReader.KIND_STANDARD_BEARER):
		return Vector2.ZERO
	var reach := assist.active_range()
	if reach <= 0:
		return Vector2.ZERO
	var cam := _rig.camera
	var eye := cam.project_ray_origin(_mouse)
	var ray := cam.project_ray_normal(_mouse)
	var nearest := INF
	var target := Vector2.ZERO
	for i in _reader.elite_indices():
		if (
			_reader.actor_kind(i) != WorldReader.KIND_STANDARD_BEARER
			or not AimAssist.is_target(_reader, i)
		):
			continue
		var delta := _reader.actor_pos(i) - _reader.player_pos()
		if delta.length_squared() > reach * reach:
			continue
		if _reader.elite_special(i) <= 0.0:
			continue
		var bearer := EliteAvatar.active(actors, _reader.actor_id(i))
		if bearer == null or bearer.posing == null or not bearer.is_visible_in_tree():
			continue
		var depth := bearer.posing.flag_distance(bearer.body.global_transform, eye, ray)
		if depth < nearest:
			nearest = depth
			target = delta.normalized()
	return target


## Where a screen position's camera ray meets the plane at core height (sim coordinates), or null.
func mouse_world(screen_pos: Vector2) -> Variant:
	var cam := _rig.camera
	var origin := cam.project_ray_origin(screen_pos)
	var normal := cam.project_ray_normal(screen_pos)
	var hit: Variant = Plane(Vector3.UP, SimPlane.CORE_HEIGHT).intersects_ray(origin, normal)
	return SimPlane.to_sim(hit) if hit != null else null
