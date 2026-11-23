extends SceneTree
## The stat-card shots: the HUD's bottom-right row and the pause menu's stat-cards panel after a few stat cards.
## Needs a renderer (run off screen):
##   godot --path . --position -10000,-10000 --resolution 1600x900 -s scripts/shots/stat_cards.gd
## SHOT HELPER (labelled): the cards are added to the sim directly (earning them is the pick's subject).
## Writes hud.png and pause.png to build/shots/v0125_stats/.

const OUT := "res://build/shots/v0125_stats/"

var _main: Main
var _frame := 0
var _at := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Main.fixed_seed = Main.STAGE_SEED
	Main.quick_start = true  # the run starts from the build screen, as the e2e tests do
	ProfileStore.use_shared(ProfileStore.new(""))
	SwordLock.grant(ProfileStore.shared())
	RunSaveStore.use_shared(RunSaveStore.new(""))
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame in [20, 60]:
		_key(KEY_ENTER, true)
	if _frame in [21, 61]:
		_key(KEY_ENTER, false)
	if _main.driver != null and _at == 0 and not _main.driver.reader.arriving():
		var w := _main.driver.world
		for s: int in [
			Stats.Stat.DAMAGE, Stats.Stat.DAMAGE, Stats.Stat.DAMAGE, Stats.Stat.CRIT_CHANCE
		]:
			Stats.add_card(w, s, 0)
		for s: int in [Stats.Stat.ATTACK_SPEED, Stats.Stat.MAX_HP, Stats.Stat.MOVE]:
			Stats.add_card(w, s, 1)
		_at = _frame
	if _at > 0 and _frame == _at + 40:
		_grab("hud")
		_key(KEY_ESCAPE, true)
	if _at > 0 and _frame == _at + 41:
		_key(KEY_ESCAPE, false)
	if _at > 0 and _frame == _at + 90:
		_grab("pause")
		quit(0)
	if _frame > 8000:
		quit(1)
	return false


func _grab(shot: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(OUT + shot + ".png")
	print("stat_cards: ", OUT + shot + ".png")


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
