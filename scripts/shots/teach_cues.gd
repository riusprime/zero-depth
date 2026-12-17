extends SceneTree
## The wordless vent and dash cues in the real game's frame (a tool, not a test): the heat is posed to Hot (the ring at
## the vent radius and the glint on its way to the Vent plate), then a dash is posed with a hit let through (the ghost
## trail and the ripple). Needs a renderer (off screen):
##   godot --path . --position -10000,-10000 -s scripts/shots/teach_cues.gd
## Writes vent_cue.png and dash_cue.png to build/shots/v0125_teach/.

const LAND_MAX := 1200
## Seconds into the cue at which the vent shot is taken (the glint mid-trip, a pulse near its peak).
const VENT_AT_S := 0.5

var main: Main
var _out := "res://build/shots/v0125_teach/"
var _step := 0
var _frames := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	var profile := ProfileStore.new("")
	profile.section("settings")["language"] = "en"
	ProfileStore.use_shared(profile)
	main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


func _set_heat(h: int) -> void:
	var w := main.driver.world
	if w.heat == null:
		var repo := ContentRepository.load_all()
		Heat.enable(w, ContentCompiler.compile_heat(repo.get_def(&"heat", &"overclock")))
	w.heat.milli = h * HeatTable.MILLI
	w.heat.idle = 0
	Heat.advance(w)


func _process(_delta: float) -> bool:
	_frames += 1
	var w: World = main.driver.world if main.driver != null else null
	match _step:
		0:
			if _frames == 3:
				main.start_stage()
				_step = 1
				_frames = 0
		1:
			if w != null and _frames > 10 and not main.driver.reader.arriving():
				w.actors.invuln[0] = 1 << 24
				_set_heat(10)
				if _frames > 80:
					_step = 2
					_frames = 0
		2:
			w.actors.invuln[0] = 1 << 24
			if _frames == 1:
				w.actors.set_pos(0, w.actors.pos(0) + Vector2(7, 0))  # off the arrival dais
				_set_heat(58)
			elif _frames == 2:
				_set_heat(58)
			elif _frames > 1:
				_set_heat(58)
			if main.teach._vent_t >= VENT_AT_S:
				_shot("vent_cue")
				print("vent cue live: ", main.teach.vent_cue_live())
				_set_heat(0)
				_step = 3
				_frames = 0
		3:
			w.actors.invuln[0] = 1 << 24
			if _frames == 20:
				w.dash_ticks_left = 12
			if _frames > 20 and _frames <= 26:
				w.actors.set_pos(0, w.actors.pos(0) + Vector2(0.45, 0))
				if _frames == 23:
					var e := w.emit_event(
						SimEvent.Kind.HIT, 99, 99, w.actors.ids[0], w.player_pos()
					)
					e.amount = 5
			if _frames == 27:
				w.dash_ticks_left = 0
			if _frames == 29:
				_shot("dash_cue")
				print("ghosts: ", main.teach.world_fx.ghost_count())
				quit(0)
	if _frames > 4000:
		push_error("teach_cues: stuck at step %d" % _step)
		quit(1)
	return false


func _shot(shot_name: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_out + shot_name + ".png")
	print("teach_cues: ", _out + shot_name + ".png")
