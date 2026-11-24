extends SceneTree
## The Wardrobe's character-select stage, two shots: an owned colour robe (Night) previewed before it is equipped
## (robe.png), and The Fallen's Regalia not owned yet, a black silhouette named "???" (epic_locked.png).
## Needs a renderer (run off screen):
##   godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/wardrobe_preview.gd
## SHOT HELPERS (labelled): Night is unlocked in the profile before the boot (buying it is the Progression Station's
## subject), and the Wardrobe is opened by its HubSession call (walking there is the e2e's subject).
## Writes to build/shots/v0125_wardrobe_preview/.

const OUT := "res://build/shots/v0125_wardrobe_preview/"

var _main: Main
var _frame := 0
var _open := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Main.fixed_seed = Main.STAGE_SEED
	Main.quick_start = false  # Play goes to the hub
	var profile := ProfileStore.new("")
	Wardrobe.unlock_robe(profile, &"night")
	ProfileStore.use_shared(profile)
	RunSaveStore.use_shared(RunSaveStore.new(""))
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 30:
		_tap(KEY_ENTER)
	if _open == 0 and _main.hub != null and _frame > 90:
		_main.hub.open_wardrobe()
		_open = _frame
	if _open > 0:
		var t := _frame - _open
		if t in [20, 30]:
			_tap(KEY_RIGHT)  # Ash, then Night
		if t == 110:
			_grab("robe")
		if t in [120, 130, 140, 150]:
			_tap(KEY_RIGHT)  # Canyon, Frost, Moss, The Fallen's Regalia
		if t == 230:
			_grab("epic_locked")
			quit(0)
	if _frame > 4000:
		print("wardrobe_preview: the hub never opened")
		quit(1)
	return false


func _grab(shot: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(OUT + shot + ".png")
	print("wardrobe_preview: ", ProjectSettings.globalize_path(OUT + shot + ".png"))


func _tap(code: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
