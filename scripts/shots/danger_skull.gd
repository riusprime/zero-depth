extends SceneTree
## The danger bar with its skull: calm at tier 5, and a tier rise mid-pulse (the red outline running out), side by side
## and magnified 4x, on the HUD's dark ground. A tool, not a test. Needs a renderer (off screen):
##   godot --path . --position -10000,-10000 -s scripts/shots/danger_skull.gd
## Writes build/shots/v0125_hud/danger_skull.png.

const ZOOM := 4
const SETTLE := 6

var _calm := DangerMeter.new()
var _rising := DangerMeter.new()
var _frames := 0


func _initialize() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#10131f")
	bg.size = Vector2(400, 60)
	root.add_child(bg)
	_calm.position = Vector2(10, 20)
	_rising.position = Vector2(260, 20)
	bg.add_child(_calm)
	bg.add_child(_rising)
	_calm.set_danger(5, 0.4)
	_rising.set_danger(4, 0.9)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_rising.set_danger(5, 0.0)  # the rise
	if _frames == SETTLE:
		_rising._rise = 0.45  # mid-pulse, held for the picture
		_rising._pulse = 0.5
		_rising.queue_redraw()
	if _frames == SETTLE + 3:
		var img := root.get_texture().get_image().get_region(Rect2i(0, 0, 400, 60))
		img.resize(400 * ZOOM, 60 * ZOOM, Image.INTERPOLATE_NEAREST)
		var dir := ProjectSettings.globalize_path("res://build/shots/v0125_hud/")
		DirAccess.make_dir_recursive_absolute(dir)
		print("saved ", img.save_png(dir + "danger_skull.png"), " ", dir)
		quit()
	return false
