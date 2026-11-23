extends SceneTree
## Shots of the corner minimap in the real HUD: a calm frame and one in a fight (the map faded), plus a sheet of the
## door runes glyphs. A tool, not a test. Needs a renderer (off screen):
##   godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/map_shots.gd
## Writes build/shots/v0125_map/{minimap_calm,minimap_fight,door_runes}.png.

const OUT := "res://build/shots/v0125_map/"
const LAND_MAX := 1200
## Rooms within this distance of the hero (m) are posed as found, so the map shows a lived-in floor with stubs left.
const KNOWN_M := 75.0
const CALM_AT := 360
const FIGHT_ENEMIES := 6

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
		main.driver.world.actors.invuln[0] = 1 << 24  # shot setup: the hero can't be hurt
		main.toast.visible = false
		main.hints.visible = false
		(main.get_node("UI/Hud") as Hud).lockdown_hud.modulate.a = 0.0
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
				push_error("map_shots: no landing")
				quit(1)
		2:
			if _frames == CALM_AT:
				_shot("minimap_calm")
			elif _frames == CALM_AT + 1:
				_start_fight()
				_next()
		3:
			if _frames == 45:
				_shot("minimap_fight")
				_runes_sheet()
				quit(0)
	return false


func _next() -> void:
	_step += 1
	_frames = 0


## The hero in the room with the most rooms round it, the rooms within KNOWN_M posed as found.
func _pose() -> void:
	var mm := (main.get_node("UI/Hud") as Hud).minimap
	var r := main.driver.reader
	mm.state.update(r)
	var at := _busiest_room(r)
	main.driver.world.actors.set_pos(0, at)
	for i in r.floor_room_count():
		if r.floor_room(i).get_center().distance_to(at) < KNOWN_M and not mm.state.hidden.has(i):
			mm.state.discovered[i] = 1
	mm.state.revision += 1


func _busiest_room(r: WorldReader) -> Vector2:
	var best := r.player_pos()
	var most := -1
	for i in r.floor_room_count():
		if (
			i in [r.floor_start_room(), r.shop_room(), r.floor_portal_room()]
			or r.floor_room(i).size.x > 40.0
		):
			continue
		var c := r.floor_room(i).get_center()
		var n := 0
		for j in r.floor_room_count():
			if r.floor_room(j).get_center().distance_to(c) < 45.0:
				n += 1
		if n > most:
			most = n
			best = c
	return best


func _start_fight() -> void:
	var w := main.driver.world
	var at := w.player_pos()
	var kinds: Array[int] = []
	for kind in 64:
		if w.enemy_table(kind) != null and w.enemy_table(kind).elite == null and kinds.size() < 2:
			kinds.append(kind)
	for k in FIGHT_ENEMIES:
		var a := TAU * k / float(FIGHT_ENEMIES)
		w.add_enemy(kinds[k % kinds.size()], at + Vector2(cos(a), sin(a)) * 3.0)


func _shot(shot_name: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT + shot_name + ".png")
	img.save_png(path)
	print("map_shots: shot ", path)


## The door runes' glyphs, tinted as the floor shows them.
func _runes_sheet() -> void:
	var cell := 256
	var kinds := DoorRuneViews.Kind.values()
	var sheet := Image.create(cell * kinds.size(), cell, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.13))
	for i in kinds.size():
		var k: int = kinds[i]
		var g := DoorRuneViews.glyph(k).get_image()
		g.resize(cell, cell, Image.INTERPOLATE_BILINEAR)
		var c: Color = DoorRuneViews.COLORS[k]
		for y in cell:
			for x in cell:
				var a := g.get_pixel(x, y).a
				sheet.set_pixel(i * cell + x, y, Color(0.1, 0.1, 0.13).lerp(c, a))
	var path := ProjectSettings.globalize_path(OUT + "door_runes.png")
	sheet.save_png(path)
	print("map_shots: shot ", path)
