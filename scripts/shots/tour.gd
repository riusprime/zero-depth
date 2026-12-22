extends SceneTree
## Screenshot tour of the real game (PRESENTATION_CONTRACTS §10): boots main.tscn and drives it with input
## events, saving PNGs to build/shots/<version>/<lang>/. Needs a renderer (not --headless):
##   xvfb-run -a godot --path . --audio-driver Dummy --resolution 1600x900 -s scripts/shots/tour.gd -- lang=es

var _main: Main
var _frame := 0
var _wait_ms := 0
var _wait_frames := 0
var _capture_size := Vector2i.ZERO
var _lang := "en"
var _dir := ""
var _script: Array = []


func _initialize() -> void:
	_lang = ScriptArgs.parse().get("lang", _lang)
	_dir = "res://build/shots/%s/%s/" % [GameVersion.label(), _lang]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var profile := ProfileStore.new("")
	profile.section("settings")["language"] = _lang
	SwordLock.grant(profile)
	ProfileStore.use_shared(profile)
	RunSaveStore.use_shared(RunSaveStore.new(""))
	Main.fixed_seed = Main.STAGE_SEED
	Main.quick_start = true  # Play opens the build picker directly.
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	# [frame, action]: menu -> credits -> back -> play -> move -> pause -> options.
	_script = [
		[10, _shot.bind("01_main_menu")],
		[12, _key.bind(KEY_DOWN, true)],
		[13, _key.bind(KEY_DOWN, false)],
		[14, _key.bind(KEY_DOWN, true)],
		[15, _key.bind(KEY_DOWN, false)],
		[16, _key.bind(KEY_ENTER, true)],
		[17, _key.bind(KEY_ENTER, false)],
		[24, _shot.bind("02_credits")],
		[26, _key.bind(KEY_ESCAPE, true)],
		[27, _key.bind(KEY_ESCAPE, false)],
		[32, _key.bind(KEY_ENTER, true)],
		[33, _key.bind(KEY_ENTER, false)],
		[39, _settle_picker],
		[44, _shot.bind("03a_build_picker")],
		[45, _key.bind(KEY_ENTER, true)],
		[46, _key.bind(KEY_ENTER, false)],
		[56, _shot.bind("03_stage")],
		[53, _key.bind(KEY_D, true)],
		[93, _key.bind(KEY_D, false)],
		[94, _key.bind(KEY_W, true)],
		[124, _key.bind(KEY_W, false)],
		[132, _shot.bind("04_stage_moved")],
		[133, _shot_when_telegraph.bind("04b_fight")],
		[334, _key.bind(KEY_ESCAPE, true)],
		[335, _key.bind(KEY_ESCAPE, false)],
		[342, _shot.bind("05_pause")],
		[344, _key.bind(KEY_DOWN, true)],
		[345, _key.bind(KEY_DOWN, false)],
		[346, _key.bind(KEY_DOWN, true)],  # v0.6.5 WN2: past Build
		[347, _key.bind(KEY_DOWN, false)],
		[348, _key.bind(KEY_DOWN, true)],  # Past Restart
		[349, _key.bind(KEY_DOWN, false)],
		[356, _key.bind(KEY_ENTER, true)],
		[357, _key.bind(KEY_ENTER, false)],
		[364, _shot.bind("06_options")],
		[366, _close],
	]


func _process(_delta: float) -> bool:
	# Wait for staged loading and the arrival animation before driving the hero.
	if _frame == 50:
		if _wait_frames == 0:
			_wait_ms = Time.get_ticks_msec()
			_capture_size = root.size
			# The software Vulkan runner can spend seconds drawing a full-size
			# loading cover. These frames are never photographed.
			if _main.loads.busy():
				root.size = Vector2i(320, 180)
		_wait_frames += 1
		var elapsed := Time.get_ticks_msec() - _wait_ms
		if _wait_frames % 120 == 0:
			print(
				"tour load ", _wait_frames, " frames, ", elapsed, " ms, busy ", _main.loads.busy()
			)
		if elapsed > 900000:
			push_error("tour: timed out after %d frames loading the first floor" % _wait_frames)
			quit(1)
			return false
		if _main.loads.busy():
			return false
		if root.size != _capture_size:
			root.size = _capture_size
			return false
		if _main.loads.cover.showing() or (_main.driver != null and _main.driver.reader.arriving()):
			return false
		if _main.driver == null:
			push_error("tour: Play did not start a run")
			quit(1)
			return false
		print("tour ready in ", _wait_frames, " frames, ", elapsed, " ms")
	_frame += 1
	for step: Array in _script.duplicate():
		if step[0] == _frame:
			(step[1] as Callable).call()
	return false


func _settle_picker() -> void:
	var picker := _main.get_node_or_null("UI/BuildPicker") as BuildPicker
	if picker == null:
		push_error("tour: Play did not reach the roster")
		quit(1)
		return
	picker.settle()


func _close() -> void:
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


## Waits (up to frame 320) until an enemy telegraph is on screen, then takes the shot.
func _shot_when_telegraph(name: String) -> void:
	if _main.view != null and _main.view.telegraphs.count() > 0:
		_shot(name)
	elif _frame < 320:
		_script.append([_frame + 1, _shot_when_telegraph.bind(name)])


func _shot(name: String) -> void:
	var path := _dir + name + ".png"
	var image := root.get_texture().get_image()
	if _capture_size != Vector2i.ZERO and image.get_size() != _capture_size:
		push_error("tour: capture size changed at " + name)
		quit(1)
		return
	if image.save_png(path) != OK:
		push_error("tour: could not write " + path)
		quit(1)
		return
	print("tour: ", path)
