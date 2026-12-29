class_name IsoRig
extends Node3D
## Fixed orthographic iso camera (PRESENTATION_CONTRACTS §1): yaw +45°, a pitch picked at the v0.0.1 gate,
## following a target with a dead zone. It moves in _process, so physics interpolation is off for it.

const YAW_DEG := 45.0
## The hit-stop's tiny camera kick: an offset (screen metres: h, v) along the swing, easing
## back over KICK_SECONDS. Off with shake off or reduced motion, like the shake.
const KICK_SECONDS := 0.09
## the vibration's offset at level 1 (screen metres) and how fast a thud fades (level per second). Three fast
## incommensurate sines per axis (Hz): a buzz with no direction that averages to nothing, unlike shake()'s sweep.
const VIBRATE_M := 0.06
const VIBRATE_DECAY := 2.2
const VIBRATE_HZ_H := [23.0, 31.7, 47.3]
const VIBRATE_HZ_V := [19.3, 37.1, 53.9]

@export var pitch_deg := 35.26
## Vertical extent of the view in metres (ortho size).
@export var view_size := 17.0
@export var dead_zone_m := 1.5
@export var smoothing := 8.0

var camera: Camera3D
var target := Vector3.ZERO
## Screen shake (PRESENTATION §1, §6): off means none at all.
var shake_enabled := true
## The arrival's flourish (PortalTransitView sets it each tick): a roll of the view about its
## axis (radians) and a zoom (1 = none, above 1 closer). None with shake off or reduced motion, like the shake.
var flourish_roll := 0.0
var flourish_zoom := 1.0
var reveal_zoom := 1.0
var _shake := 0.0
var _shake_seed := 0
## The kick (see KICK_SECONDS).
var _kick := Vector2.ZERO
var _kick_t := 0.0
## The vibration's level (0..1) and its clock (seconds).
var _vibrate := 0.0
var _vibrate_t := 0.0
var _pitch: Node3D
var _court_goal := 0.0
var _court_extra := 0.0


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rotation_degrees = Vector3(0, YAW_DEG, 0)
	_pitch = Node3D.new()
	add_child(_pitch)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = view_size
	camera.near = RenderSwitches.camera_near()  # 0.1, or 30 m with the cheaper sun (v0.10.5 PB, switch 8)
	# The directional shadow of an orthographic camera covers near..far, so a long far plane spreads the shadow
	# map thin and the edges stair-step. At the default size and pitch the ground is 48-72 m away.
	camera.far = 100.0
	camera.position = Vector3(0, 0, 60)
	_pitch.add_child(camera)
	set_pitch(pitch_deg)


func set_pitch(deg: float) -> void:
	pitch_deg = deg
	_pitch.rotation_degrees = Vector3(-deg, 0, 0)


func snap_to(p: Vector3) -> void:
	target = p
	position = p


## Frame both the hero and the singularity. Project to the axes of this
## orthographic rig so the boss name, action prompt and corner controls leave
## walking space around both ends of a shot. The input ray still uses the
## live camera. No extra pan during a tell, hit, rupture or victory.
func follow(player: Vector2, heart: Dictionary) -> void:
	target = SimPlane.to_3d(player)
	_court_goal = 0.0
	if heart.is_empty() or not heart.active or heart.room < 0 or heart.arena_radius < 17.0:
		return
	var delta: Vector2 = player - heart.center
	var weight := 1.0
	if heart.state == &"approach":
		weight -= smoothstep(18.5, 28.5, delta.length())
	if weight <= 0.0:
		return
	var screen := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	var aspect := maxf(0.75, screen.x / maxf(1.0, screen.y))
	var up := -toward_camera_on_plane()
	var right := Vector2(up.y, -up.x)
	var tilt := maxf(0.1, sin(deg_to_rad(pitch_deg)))
	var x := delta.dot(right)
	var y := delta.dot(up) * tilt
	# Include the body, angled disk and the head of the taller heroes. Pull
	# back farther only at the rim or if the viewport is unusually narrow.
	var high := maxf(6.6, y + 2.0)
	var low := minf(-1.35, y - 0.9)
	var east := maxf(5.35, x + 1.45)
	var west := minf(-5.35, x - 1.45)
	# While the cores are gold, let the player choose among all four. Keep
	# the same bounds as they break to avoid a sudden shift on dash contact.
	if heart.state == &"consume":
		for at: Vector2 in heart.anchors:
			var d: Vector2 = at - heart.center
			var u := d.dot(right)
			var v := d.dot(up) * tilt
			high = maxf(high, v + 2.85)
			low = minf(low, v - 0.9)
			east = maxf(east, u + 1.6)
			west = minf(west, u - 1.6)
	var span := maxf(20.8, maxf((high - low) / 0.67, (east - west) / (0.737 * aspect)))
	span = maxf(span, view_size)
	var across := span * aspect
	var cx := clampf(0.53 * x, east - across * 0.325, west + across * 0.418)
	var cy := clampf(2.4 + y * 0.46, high - span * 0.305, low + span * 0.389)
	var focus: Vector2 = heart.center + right * cx + up * (cy / tilt)
	target = target.lerp(SimPlane.to_3d(focus), weight)
	_court_goal = (span - view_size) * weight


## A Continue already in battle must start framed. The normal entry eases
## toward the same view as the hero moves from the bridge to the circle.
func settle_follow() -> void:
	_court_extra = _court_goal
	snap_to(target)
	camera.size = (view_size + _court_extra) / (flourish_zoom * reveal_zoom)


func _process(delta: float) -> void:
	var offset := target - position
	offset.y = 0.0
	var dist := offset.length()
	var zone := minf(dead_zone_m, 0.28) if _court_goal > 0 else dead_zone_m
	if dist > zone:
		var want := position + offset * ((dist - zone) / dist)
		position = position.lerp(want, clampf(delta * smoothing, 0.0, 1.0))
	if _court_extra != _court_goal:
		var speed := 8.0 if _court_goal > _court_extra else 4.0
		_court_extra = lerpf(_court_extra, _court_goal, 1.0 - exp(-speed * delta))
		if absf(_court_goal - _court_extra) < 0.002:
			_court_extra = _court_goal
	camera.size = (view_size + _court_extra) / (flourish_zoom * reveal_zoom)
	camera.rotation.z = flourish_roll
	_shake = maxf(0.0, _shake - delta * 2.5)
	_shake_seed += 1
	_vibrate = maxf(0.0, _vibrate - delta * VIBRATE_DECAY)
	_vibrate_t += delta
	var off := kick_offset() + vibration_offset()
	_kick_t = maxf(0.0, _kick_t - delta)
	if _shake > 0.0:
		var a := float(_shake_seed) * 2.399
		camera.h_offset = cos(a) * _shake * 0.35 + off.x
		camera.v_offset = sin(a * 1.7) * _shake * 0.35 + off.y
	else:
		camera.h_offset = off.x
		camera.v_offset = off.y


## A tiny kick of the view along `dir` (a direction in 3D, flat), `metres` at its start. Does nothing when
## shake is off or reduced motion is on. A kick replaces the last one (never stacked).
func kick(dir: Vector3, metres: float) -> void:
	if not shake_enabled or ViewPrefs.reduced_motion:
		return
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() < 1e-6:
		return
	d = d.normalized()
	var yaw := deg_to_rad(YAW_DEG)
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var back := Vector3(sin(yaw), 0.0, cos(yaw))  # toward the camera on the ground
	_kick = Vector2(d.dot(right), -d.dot(back) * sin(deg_to_rad(pitch_deg))) * metres
	_kick_t = KICK_SECONDS


## The kick's offset now (screen metres), easing out to zero.
func kick_offset() -> Vector2:
	if _kick_t <= 0.0:
		return Vector2.ZERO
	var u := _kick_t / KICK_SECONDS
	return _kick * u * u


## Adds shake (0..1). Does nothing when shake is off or reduced motion is on (ViewPrefs, v0.3.0 O).
func shake(amount: float) -> void:
	if shake_enabled and not ViewPrefs.reduced_motion:
		_shake = minf(1.0, _shake + amount)


## The arrival's roll (radians) and zoom (1 = none); back to none with shake off or reduced motion.
func set_flourish(roll: float, zoom: float) -> void:
	if not shake_enabled or ViewPrefs.reduced_motion:
		roll = 0.0
		zoom = 1.0
	flourish_roll = roll
	flourish_zoom = maxf(0.25, zoom)


func shake_level() -> float:
	return _shake


## Holds the vibration at `level` (0..1) at least: a build-up (the arrival's charge, the Ascension portal's
## pull). It fades by itself once nothing holds it. Off with shake off or reduced motion, like the shake.
func vibrate_to(level: float) -> void:
	if shake_enabled and not ViewPrefs.reduced_motion:
		_vibrate = maxf(_vibrate, clampf(level, 0.0, 1.0))


## A burst of vibration (a heavy landing: the hero's pop, the boss door's slab) that eases out.
func thud(amount: float) -> void:
	if shake_enabled and not ViewPrefs.reduced_motion:
		_vibrate = minf(1.0, _vibrate + amount)


func vibration_level() -> float:
	return _vibrate


## The vibration's offset now (screen metres: h, v), at most VIBRATE_M × the level on each axis.
func vibration_offset() -> Vector2:
	if _vibrate <= 0.0:
		return Vector2.ZERO
	return Vector2(_buzz(VIBRATE_HZ_H), _buzz(VIBRATE_HZ_V)) * VIBRATE_M * _vibrate


## A sum of fast sines weighted 0.5 / 0.3 / 0.2 (so within -1..1), at the rig's clock.
func _buzz(hz: Array) -> float:
	var t := _vibrate_t * TAU
	return 0.5 * sin(t * hz[0]) + 0.3 * sin(t * hz[1] + 1.3) + 0.2 * sin(t * hz[2] + 2.1)


## Horizontal direction on the sim plane from a point toward the camera.
## The yaw is fixed, so this is exact and needs no scene tree.
func toward_camera_on_plane() -> Vector2:
	var yaw := deg_to_rad(YAW_DEG)
	return SimPlane.to_sim(Vector3(sin(yaw), 0, cos(yaw))).normalized()
