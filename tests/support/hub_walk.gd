class_name HubWalk
extends RefCounted
## v0.9.0 HB (owner Q27): drives the hub the way a player does (E2e: Input.parse_input_event only; reads are fine):
## Play from the main menu, the left stick to a station (the hub's plan: the screen's up is its north), E to use it.

var e: E2e


func _init(p_e: E2e) -> void:
	e = p_e


## Enter on the main menu's Play (focused at boot without a save): the hub. True when it runs.
func enter() -> bool:
	await e.tap(KEY_ENTER)
	await e.frames(2)
	return e.main.hub != null


## v0.9.0 HB (owner 2026-10-23, "To the hub (Recommended)"): in a run, Esc, then the pause menu's last row (Resume ->
## Build -> Restart run -> Options -> Codex -> To the Rune Ring) with the keys: the run saved, the hub. True when the
## hub runs.
func from_run() -> bool:
	await e.tap(KEY_ESCAPE)
	for k in 5:
		await e.tap(KEY_DOWN)
	await e.tap(KEY_ENTER)
	await e.frames(2)
	return e.main.hub != null and e.main.driver == null


## v0.9.0 HB: the hub's pause (Resume -> Options -> Main menu) to the main menu. True when it shows.
func to_main_menu() -> bool:
	# A find earned during the run can make the ring own the next input.
	# Finish its real reveal before asking the Hall to open Pause.
	if e.main.hub != null and e.main.hub.reveal != null:
		await e.tap(KEY_E)
		if e.main.hub.reveal != null:
			return false
	await e.tap(KEY_ESCAPE)
	await e.frames(1)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_ENTER)
	await e.frames(2)
	return e.main.get_node_or_null("UI/MainMenu") != null and e.main.hub == null


## Walks the hero until it stands at station `id` (HubSession.at; the machine is &"portal"), at most `limit` frames,
## the stick let go after. Steers round the machine's dais. True when it stands there.
func walk_to(id: StringName, limit: int = 900) -> bool:
	var hub := e.main.hub
	if hub == null:
		return false
	var goal := Vector2.ZERO
	if id != HubLayout.MACHINE:
		goal = hub.layout.station(id).at
	var ok := false
	var keys := _key_only_moves()
	for k in limit:
		if e.main.hub == null:
			break
		if hub.at == id:
			ok = true
			break
		var p := HubLayout.to_plan(hub.driver.reader.player_pos())
		var to := goal - p
		# Round the machine: while the straight line passes near its base, aim at a point beside it (the way between
		# here and the goal, pushed out to 4.8 m from the centre).
		if id != HubLayout.MACHINE and _gap_to_centre(p, goal) < 3.9:
			var side := p + goal
			if side.length() < 0.5:
				side = Vector2(-p.y, p.x)
			to = side.normalized() * 4.8 - p
		var d := to.normalized()
		e.joy_axis(JOY_AXIS_LEFT_X, d.x)
		e.joy_axis(JOY_AXIS_LEFT_Y, -d.y)
		_keys(keys, d)
		await e.frames(1)
	e.joy_axis(JOY_AXIS_LEFT_X, 0.0)
	e.joy_axis(JOY_AXIS_LEFT_Y, 0.0)
	_keys(keys, Vector2.ZERO)
	await e.frames(2)
	return ok


## The move actions the stick doesn't drive (a profile remapped them to keys only): action -> its key.
static func _key_only_moves() -> Dictionary:
	var out := {}
	for action: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		var key := KEY_NONE
		var axis := false
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadMotion:
				axis = true
			elif ev is InputEventKey and key == KEY_NONE:
				key = (ev as InputEventKey).physical_keycode
		if not axis and key != KEY_NONE:
			out[action] = key
	return out


## Holds those keys toward plan direction `d` (ZERO lets go).
func _keys(keys: Dictionary, d: Vector2) -> void:
	var want := {
		&"move_up": d.y > 0.3,
		&"move_down": d.y < -0.3,
		&"move_right": d.x > 0.3,
		&"move_left": d.x < -0.3
	}
	for action: StringName in keys:
		e.key(keys[action], want[action])


## v0.9.0 HB2: after the weapon pick, waits (reading only) while the hero walks up into the portal, until the run's
## load has begun behind the cover (or no hub runs), `limit` frames at most. True when the walk happened and ended.
func through_portal(limit: int = 600) -> bool:
	var hub := e.main.hub
	if hub == null or not hub.walking:
		return false
	for k in limit:
		if e.main.hub == null or e.main.loads.busy():
			return true
		await e.test.get_tree().physics_frame  # raw frames: E2e.frames would wait the walk out
	return false


## Play, then the Portal Machine: its build screen opens (what Play alone did before the hub). True when it did.
func to_build_screen() -> bool:
	await enter()
	await use(HubLayout.MACHINE)
	return e.main.get_node_or_null("UI/BuildPicker") != null


## v0.9.0 CL: walks the hero (the stick) through plan points `points` in turn, each until within `within` m, at most
## `limit` frames each, the stick let go after. True when it reached the last.
func walk_through(points: Array[Vector2], within: float = 0.8, limit: int = 900) -> bool:
	var hub := e.main.hub
	if hub == null:
		return false
	var ok := true
	for goal in points:
		var there := false
		for k in limit:
			var p := HubLayout.to_plan(hub.driver.reader.player_pos())
			if p.distance_to(goal) <= within:
				there = true
				break
			var d := (goal - p).normalized()
			e.joy_axis(JOY_AXIS_LEFT_X, d.x)
			e.joy_axis(JOY_AXIS_LEFT_Y, -d.y)
			await e.frames(1)
		ok = ok and there
	e.joy_axis(JOY_AXIS_LEFT_X, 0.0)
	e.joy_axis(JOY_AXIS_LEFT_Y, 0.0)
	await e.frames(2)
	return ok


## Walks to station `id` and presses interact (E): its panel opens over the hub. True when the hero got there.
func use(id: StringName) -> bool:
	var there := await walk_to(id)
	e.test.assert_true(there, "the hero walked to the %s" % id)
	await e.tap(KEY_E)
	await e.frames(2)
	return there


## How near the segment from `a` to `b` (plan m) passes to the plaza's centre.
static func _gap_to_centre(a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf(-a.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (a + ab * t).length()
