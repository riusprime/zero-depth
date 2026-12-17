extends SceneTree
## The Laser's cooldown cue mid-fill: a Gun run with the Laser, one lance fired, then the HUD's attack square once
## half its 3 s has run (cooldown.png). Needs a renderer (run off screen):
##   godot --path . --position -10000,-10000 --resolution 1600x900 -s scripts/shots/laser_cooldown.gd
## SHOT HELPER (labelled): the Laser card is added to the sim directly (earning it is the altar's subject).
## Writes cooldown.png to build/shots/v0125_laser_cooldown/.

const OUT := "res://build/shots/v0125_laser_cooldown/"

var _main: Main
var _frame := 0
var _at := 0
var _shot := -1


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Main.fixed_seed = Main.STAGE_SEED
	Main.quick_start = true  # the run starts from the build screen, as the e2e tests do
	ProfileStore.use_shared(ProfileStore.new(""))
	RunSaveStore.use_shared(RunSaveStore.new(""))
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 20:
		_key(KEY_ENTER, true)
	if _frame == 21:
		_key(KEY_ENTER, false)
	if _frame == 40:
		_key(KEY_RIGHT, true)  # the Gun
	if _frame == 41:
		_key(KEY_RIGHT, false)
	if _frame == 60:
		_key(KEY_ENTER, true)
	if _frame == 61:
		_key(KEY_ENTER, false)
	if _main.driver != null and _at == 0 and _frame > 70 and not _main.driver.reader.arriving():
		var w := _main.driver.world
		w.add_item(AttackScenario.item_index(w.item_tables, &"gun_laser"))
		_at = _frame
	if _at > 0 and _frame == _at + 60:
		_shot = _main.driver.world.mx.lz_shot_tick
		_right(true)
	if _at > 0 and _frame == _at + 64:
		_right(false)
	var cd: Array = _main.driver.reader.laser_cooldown() if _at > 0 else []
	if _at > 0 and _frame > _at + 64 and not cd.is_empty() and cd[0] > 0 and cd[0] <= cd[1] / 2:
		var lz := _main.driver.reader.laser_cooldown()
		print(
			"laser_cooldown: ",
			lz,
			" shot tick before ",
			_shot,
			" now ",
			_main.driver.world.mx.lz_shot_tick
		)
		_grab("cooldown")
		quit(0)
	if _frame > 8000:
		quit(1)
	return false


func _grab(shot: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(OUT + shot + ".png")
	print("laser_cooldown: ", OUT + shot + ".png")


func _right(pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = pressed
	ev.position = Vector2(1100, 300)
	ev.global_position = ev.position
	Input.parse_input_event(ev)


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
