extends SceneTree
## Shots of the threat line (two curses held, no window) and the big map (Select held, no window) in the real HUD.
## A tool, not a test. Needs a renderer (off screen):
##   godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/threat_map_shots.gd
## Writes build/shots/v0125_threat_map/{threat_line,big_map}.png.

const OUT := "res://build/shots/v0125_threat_map/"
const LAND_MAX := 1200
const KNOWN_M := 75.0

var main: Main
var _step := 0
var _frames := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var profile := ProfileStore.new("")
	profile.section("settings")["language"] = "en"
	SwordLock.grant(profile)
	profile.section("loadout")["build"] = "gun"
	ProfileStore.use_shared(profile)
	main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	_frames += 1
	if main.driver != null:
		main.driver.world.actors.invuln[0] = 1 << 24
		main.toast.visible = false
		main.hints.visible = false
	match _step:
		0:
			if _frames == 3:
				main.start_stage()
				_next()
		1:
			if main.driver != null and not main.driver.reader.arriving() and _frames > 30:
				_pose()
				_next()
			elif _frames > LAND_MAX:
				push_error("threat_map_shots: no landing")
				quit(1)
		2:
			if _frames == 200:
				_shot("threat_line")
				Input.action_press(&"map")
				_next()
		3:
			if _frames == 40:
				_shot("big_map")
				Input.action_release(&"map")
				quit(0)
	return false


func _next() -> void:
	_step += 1
	_frames = 0


func _pose() -> void:
	var w := main.driver.world
	for c in w.ev.curses.size():
		if w.ev.curses[c].id in [&"rooted", &"brittle"]:
			Curses.add(w, c)
	var mm := (main.get_node("UI/Hud") as Hud).minimap
	var r := main.driver.reader
	mm.state.update(r)
	var at := r.player_pos()
	for i in r.floor_room_count():
		if r.floor_room(i).get_center().distance_to(at) < KNOWN_M and not mm.state.hidden.has(i):
			mm.state.discovered[i] = 1
	mm.state.revision += 1


func _shot(shot_name: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT + shot_name + ".png")
	img.save_png(path)
	print("threat_map_shots: shot ", path)
