extends Node
## A disposable, in-memory Playground in the separate build. Enter only
## through the explicit launcher. No Main session, save or persistent setting.
const Rehearsal := preload("rehearsal.gd")
const SANS := preload("res://assets/fonts/AtkinsonHyperlegible-Regular.ttf")
const BOLD := preload("res://assets/fonts/AtkinsonHyperlegible-Bold.ttf")
const SERIF := preload("res://assets/fonts/cinzel/Cinzel-Variable.ttf")
const GOLD := Color("#ebc38a")
const IVORY := Color("#f4f0e9")
const COOL := Color("#a3b2cc")
const DARK := Color("#0c0f1a")
const COAT := [&"cream", &"fallen", &"divine"]
const NAMES := ["Keeper", "The Fallen’s Regalia", "Divine Hollow Crown"]
const RATES := [1.0, .5, .25]

var match_data: Rehearsal
var stage_view: WorldViewRoot
var mixer: AudioDirector
var interface := CanvasLayer.new()
var veil := CanvasLayer.new()
var shadow := ColorRect.new()
var header := Control.new()
var footer := Control.new()
var cover_title: Label
var sub: Label
var preparation := ColorRect.new()
var ready_part := ColorRect.new()
var steps: Label
var count: Label
var phase: Label
var controls: Label
var next: Button
var speed: Button
var sound: Button
var play: Button
var cue := ColorRect.new()
var fill := ColorRect.new()
var foe_pick: OptionButton
var act_pick: OptionButton
var stage_pick: OptionButton
var robe_pick: OptionButton
var list: Array
var building := true
var ended := false
var stopped := false
var rate := 0
var dash := false
var vent := false
var bank := .0
var zoom := 1.0
var orientation := 0
var ask_close := false
var _closing := false
var _ready_us := 0
var _prepared_models := false


func _ready() -> void:
	# All text in this preview-only director's panel uses the same language.
	# No game preference is read or written by this standalone scene.
	TranslationServer.set_locale("en")
	print("Studio review opening")
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	get_viewport().audio_listener_enable_3d = true
	get_viewport().msaa_3d = Viewport.MSAA_4X
	get_viewport().use_taa = true
	get_viewport().size_changed.connect(_resize)
	DisplayServer.window_set_title("Zero Depth   /   Studio review")
	_loading()
	_resize()
	await get_tree().process_frame
	await get_tree().process_frame
	match_data = Rehearsal.new()
	if OS.get_cmdline_user_args().has("--studio-heat"):
		match_data.choose(&"keeper")
	print("Studio catalogue ready")
	sub.text = "Loading voices and effects"
	await get_tree().process_frame
	list = match_data.moves.keys()
	mixer = AudioDirector.new()
	mixer.process_mode = Node.PROCESS_MODE_PAUSABLE
	mixer.captions_forced = 0
	add_child(mixer)
	mixer.finish_warm()
	print("Studio audio ready")
	sub.text = "Preparing the floor and models"
	await get_tree().process_frame
	if ask_close:
		_exit_player()
		return
	_build_ui()
	_resize()
	_refresh()
	_begin()


func _loading() -> void:
	veil.layer = 20
	add_child(veil)
	shadow.color = DARK
	veil.add_child(shadow)
	cover_title = _label(shadow, "Zero Depth", 0, 0, 1100, 57, GOLD, SERIF)
	cover_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub = _label(shadow, "Preparing the review room", 0, 0, 1100, 25, COOL)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preparation.color = Color("#353746")
	preparation.size = Vector2(510, 4)
	shadow.add_child(preparation)
	ready_part.color = GOLD
	preparation.add_child(ready_part)
	ready_part.size = Vector2(0, 4)
	steps = _label(shadow, "", 0, 0, 1100, 19, COOL)
	steps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preparation.hide()


func _resize() -> void:
	var size := get_viewport().get_visible_rect().size
	shadow.size = size
	cover_title.position = Vector2((size.x - 1100.0) * .5, size.y * .5 - 85)
	sub.position = Vector2(cover_title.position.x, size.y * .5 + 14)
	preparation.position = Vector2((size.x - preparation.size.x) * .5, size.y * .5 + 96)
	steps.position = Vector2(cover_title.position.x, size.y * .5 + 118)
	header.position = Vector2((size.x - 1720.0) * .5, 26.0)
	footer.position = Vector2((size.x - 1372.0) * .5, size.y - 131.0)


func _build_ui() -> void:
	interface.layer = 18
	add_child(interface)
	interface.add_child(header)
	interface.add_child(footer)
	header.size = Vector2(1720, 112)
	footer.size = Vector2(1372, 106)
	_panel(header, header.size)
	_panel(footer, Vector2(1372, 70))
	_label(header, "Zero Depth", 26, 15, 222, 31, GOLD, SERIF)
	_label(header, "STUDIO   /   REVIEW ROOM", 28, 61, 230, 15, COOL, BOLD)
	for x in [254, 682, 1096, 1364]:
		_line(header, x, 21, 1, 71, Color("#434659"))
	foe_pick = _picker("Subject", 276, 386)
	act_pick = _picker("Action", 702, 374)
	stage_pick = _picker("Paving and light", 1116, 230)
	robe_pick = _picker("Keeper robe", 1386, 312)
	for id: StringName in list:
		foe_pick.add_item(match_data.names[id])
	for id: StringName in match_data.stages:
		stage_pick.add_item(String(id).capitalize())
	for title: String in NAMES:
		robe_pick.add_item(title)
	foe_pick.item_selected.connect(_foe)
	act_pick.item_selected.connect(_move)
	stage_pick.item_selected.connect(_stage)
	robe_pick.item_selected.connect(_coat)
	play = _button(footer, "Pause", 14, 11, 114, _pause)
	_button(footer, "Replay", 138, 11, 112, _restart)
	speed = _button(footer, "1×", 260, 11, 90, _rate)
	sound = _button(footer, "Sound on", 360, 11, 136, _sound)
	phase = _label(footer, "Ready", 522, 5, 280, 21, IVORY, BOLD)
	count = _label(footer, "", 854, 6, 196, 19, COOL)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_line(footer, 522, 47, 526, 5, Color("#434758"))
	fill.color = GOLD
	fill.position = Vector2(522, 47)
	footer.add_child(fill)
	cue.color = Color("#ffffea")
	footer.add_child(cue)
	next = _button(footer, "Next attack", 1074, 11, 167, _next, true)
	_button(footer, "Exit", 1251, 11, 105, _close)
	controls = _label(footer, "", 0, 76, 1372, 19, IVORY, BOLD)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_constant_override("outline_size", 6)
	controls.add_theme_color_override("font_outline_color", Color(DARK, .66))


func _panel(parent: Control, size: Vector2) -> void:
	var p := Panel.new()
	parent.add_child(p)
	p.size = size
	var bg := _box(Color(DARK, .93), Color("#49404a"))
	bg.shadow_color = Color(.01, .0, .02, .28)
	bg.shadow_size = 12
	p.add_theme_stylebox_override("panel", bg)


func _line(p: Control, x: int, y: int, width: int, h: int, c: Color) -> void:
	var line := ColorRect.new()
	line.color = c
	line.position = Vector2(x, y)
	line.size = Vector2(width, h)
	p.add_child(line)


func _label(
	p: Node, s: String, x: int, y: int, width: int, fs: int, color: Color, font: Font = SANS
) -> Label:
	var l := Label.new()
	l.text = s
	l.position = Vector2(x, y)
	l.size = Vector2(width, fs * 1.52)
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l


func _box(color: Color, stroke: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.border_color = stroke
	b.set_border_width_all(1)
	b.set_corner_radius_all(8)
	b.content_margin_left = 12
	b.content_margin_right = 12
	return b


func _style(b: Button, primary := false) -> void:
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override(
		"normal", _box(GOLD if primary else Color("#232739"), GOLD if primary else Color("#3d4259"))
	)
	b.add_theme_stylebox_override(
		"hover", _box(Color("#ffe0b0") if primary else Color("#363b50"), GOLD)
	)
	b.add_theme_stylebox_override(
		"pressed", _box(Color("#dfa665") if primary else Color("#414458"), GOLD)
	)
	b.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, GOLD))
	for state: String in [
		"font_color", "font_pressed_color", "font_hover_color", "font_focus_color"
	]:
		b.add_theme_color_override(state, DARK if primary else IVORY)


func _button(
	p: Control, s: String, x: int, y: int, width: int, fn: Callable, primary := false
) -> Button:
	var b := Button.new()
	b.text = s
	b.position = Vector2(x, y)
	b.size = Vector2(width, 48)
	_style(b, primary)
	b.pressed.connect(fn)
	p.add_child(b)
	return b


func _picker(s: String, x: int, width: int) -> OptionButton:
	_label(header, s.to_upper(), x + 3, 11, width, 16, COOL, BOLD)
	var p := OptionButton.new()
	p.fit_to_longest_item = false
	p.clip_text = true
	p.position = Vector2(x, 41)
	p.size = Vector2(width, 52)
	_style(p)
	p.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.add_child(p)
	var pop := p.get_popup()
	pop.add_theme_font_override("font", SANS)
	pop.add_theme_font_size_override("font_size", 21)
	pop.add_theme_constant_override("v_separation", 12)
	pop.add_theme_stylebox_override("panel", _box(DARK, Color("#534b53")))
	pop.add_theme_stylebox_override("hover", _box(Color("#393649"), GOLD))
	pop.max_size = Vector2i(0, 630)
	return p


func _refresh() -> void:
	foe_pick.select(list.find(match_data.foe))
	stage_pick.select(match_data.stages.find(match_data.stage))
	robe_pick.select(COAT.find(match_data.hero))
	act_pick.clear()
	var actions: Array = match_data.moves[match_data.foe]
	for id: StringName in actions:
		act_pick.add_item(String(id).capitalize())
	act_pick.select(actions.find(match_data.move))
	next.text = "Next enemy" if match_data.foe == &"enemies" else "Next attack"
	controls.text = (
		"WASD   Move    Shift   Dash    Q E   Orbit    Wheel   Zoom    "
		+ "Space   Pause    R   Replay    [   ]   Attack    V   Vent test    H   Hide"
	)
	if match_data.foe == &"keeper":
		next.text = "Next test"
		var guide := "Automatic vent at 96"
		match match_data.move:
			&"vent_and_breaker":
				guide = "Automatic vent at 82"
			&"overheat_and_stall":
				guide = "Wait for the stall or vent early"
			&"time_your_vent":
				guide = "Press before heat reaches 100"
		controls.text = (
			"F   Vent from 40     ·     "
			+ guide
			+ "       WASD   Move      Q E   Orbit      Space   Pause      R   Replay      H   Hide"
		)


func _foe(n: int) -> void:
	if building:
		return
	match_data.choose(list[n])
	_refresh()
	_begin()


func _move(n: int) -> void:
	if building:
		return
	var actions: Array = match_data.moves[match_data.foe]
	match_data.move = actions[n]
	_refresh()
	_begin()


func _next(direction := 1) -> void:
	if building:
		return
	var actions: Array = match_data.moves[match_data.foe]
	var k := act_pick.selected + direction
	if k >= 0 and k < actions.size():
		_move(k)
		return
	match_data.choose(list[posmod(foe_pick.selected + direction, list.size())])
	if direction < 0:
		match_data.move = match_data.moves[match_data.foe].back()
	_refresh()
	_begin()


func _stage(n: int) -> void:
	if not building:
		match_data.stage = match_data.stages[n]
		_begin()


func _coat(n: int) -> void:
	if not building:
		match_data.hero = COAT[n]
		_begin()


func _look() -> Dictionary:
	return Wardrobe.look(match_data.repo, match_data.repo.get_def(&"robe", match_data.hero), &"")


func _restart() -> void:
	if not building:
		_begin()


func _begin() -> void:
	building = true
	_ready_us = Time.get_ticks_usec()
	stopped = false
	ended = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	play.text = "Pause"
	phase.text = "Ready"
	count.text = ""
	cue.hide()
	fill.hide()
	cover_title.text = String(match_data.names[match_data.foe])
	sub.text = (
		String(match_data.move).capitalize() + "     /     " + String(match_data.stage).capitalize()
	)
	steps.text = "Preparing models"
	ready_part.size.x = 0.0
	preparation.show()
	veil.show()
	if stage_view:
		mixer.detach()
		stage_view.queue_free()
		stage_view = null
	await get_tree().process_frame
	await get_tree().process_frame
	if ask_close:
		_exit_player()
		return
	match_data.build()
	print("Studio loading ", match_data.foe, " / ", match_data.move)
	var d := match_data.biome
	var r := match_data.reader
	stage_view = WorldViewRoot.new()
	stage_view.process_mode = Node.PROCESS_MODE_PAUSABLE
	# The Playground normally prepares every boss in the game. Here each
	# new view only needs the selected match and its possible twin.
	var a := match_data.w.actors
	var i := a.index_of(match_data.subject)
	stage_view.encounter_bosses = PackedInt32Array([a.kinds[i]])
	if match_data.foe == &"twin_wardens":
		stage_view.encounter_bosses = PackedInt32Array(
			[ActorStore.Kind.TWIN_WARDEN, ActorStore.Kind.TWIN_WARDEN_VIOLET]
		)
	stage_view.stage.prop_style = d.id
	stage_view.stage.mood = d.mood
	stage_view.stage.look = d.look
	if d.look:
		stage_view.actors.enemy_tint = d.look.enemy_tint
	stage_view.actors.hero_look = _look()
	add_child(stage_view)
	# The review room owns the view, even as the covered floor is built.
	# Give the window a chance to draw between setup jobs. The milestones
	# here come from completed jobs, since a job may add more work.
	var jobs := ViewBuildQueue.new()
	if not _prepared_models:
		await _prepare_models()
		if ask_close:
			_exit_player()
			return
	stage_view.queue_setup(jobs, r, ArtLayers.palette_for(d.id, d.palette), 32.0)
	var peak := 0
	var costliest := ""
	while true:
		var since := Time.get_ticks_usec()
		var done := jobs.run_owner_slice(9.0)
		var took := Time.get_ticks_usec() - since
		if took > peak:
			peak = took
			costliest = steps.text
		if done:
			_progress("Setting the camera", 1.0)
			break
		if jobs.ms.has("pack_fx_warmup"):
			_progress("Preparing attack effects", .91)
		elif jobs.ms.has("first_sync"):
			_progress("Preparing materials", .80)
		elif jobs.ms.has("devices"):
			_progress("Building the floor", .61)
		elif jobs.ms.has("views"):
			_progress("Preparing the cast", .46)
		elif jobs.ms.has("models"):
			_progress("Placing the lights", .34)
		if ask_close:
			steps.text = "Closing the room"
		await get_tree().process_frame
	print(
		"Studio view ready, longest slice ",
		peak / 1000,
		" ms in ",
		costliest,
		", model preparation ",
		int(jobs.ms.get("models", 0.0)),
		" ms"
	)
	if ask_close:
		_exit_player()
		return
	stage_view.actors.cull = null
	stage_view.rig.snap_to(SimPlane.to_3d((match_data.source + match_data.target) * .5, .75))
	stage_view.rig.camera.current = true
	stage_view.rig.set_process(false)
	_orbit(0)
	_adjust_zoom(1.0)
	mixer.attach(r, d.id)
	# Prime the camera and new materials on the covered viewport.
	for n in 3:
		await get_tree().process_frame
	if ask_close:
		_exit_player()
		return
	bank = 0.0
	dash = false
	vent = false
	Engine.time_scale = RATES[rate]
	building = false
	veil.hide()
	_show_time()
	print(
		"Studio match ",
		match_data.foe,
		" ",
		match_data.move,
		" ",
		match_data.hero,
		" in ",
		match_data.stage,
		" ready in ",
		(Time.get_ticks_usec() - _ready_us) / 1000,
		" ms"
	)


## The campaign reads these in the background under the title. Here there
## is no title, so fill the same caches in small batches on their owner.
## ViewWarmup still performs its complete pass, including the biome textures.
func _prepare_models() -> void:
	var total := EnemyModels.SPECS.size() + KitModels.SPECS.size()
	var count := 0
	var since := Time.get_ticks_usec()
	var peak := 0
	for cast in [true, false]:
		var list_of_models: Dictionary = EnemyModels.SPECS if cast else KitModels.SPECS
		for id: StringName in list_of_models:
			if cast:
				EnemyModels.get_model(id)
			else:
				var piece := KitModels.get_piece(id)
				if not piece.is_empty() and KitModels.SPECS[id]["role"] == &"decor":
					KitModels.decor_mesh(piece["mesh"])
			count += 1
			var took := Time.get_ticks_usec() - since
			if took >= 9000:
				peak = maxi(peak, took)
				_progress("Preparing models    ·    %d / %d" % [count, total], .28 * count / total)
				await get_tree().process_frame
				if ask_close:
					return
				since = Time.get_ticks_usec()
	_progress("Preparing textures", .30)
	print("Studio prepared ", count, " models, longest batch ", peak / 1000, " ms")
	_prepared_models = true
	await get_tree().process_frame


func _progress(label: String, fraction: float) -> void:
	steps.text = label
	ready_part.size.x = preparation.size.x * fraction


func _orbit(turns: int) -> void:
	orientation = posmod(orientation + turns, 8)
	stage_view.rig.rotation.y = PI * .25 * (1 + orientation)


func _adjust_zoom(factor: float) -> void:
	zoom = clampf(zoom * factor, .48, 1.6)
	var span := match_data.view_size * zoom
	stage_view.rig.view_size = span
	stage_view.rig.camera.size = span


func _rate() -> void:
	if not building:
		rate = (rate + 1) % RATES.size()
		speed.text = ["1×", "½×", "¼×"][rate]
		Engine.time_scale = RATES[rate]


func _sound() -> void:
	var mute := not AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, mute)
	sound.text = "Muted" if mute else "Sound on"


func _pause() -> void:
	if building:
		return
	if ended:
		_restart()
		return
	stopped = not stopped
	get_tree().paused = stopped
	play.text = "Play" if stopped else "Pause"


func _show_time() -> void:
	var t := match_data._k
	var total := match_data.end
	var mark := match_data.strike
	fill.size = Vector2(526.0 * minf(1.0, float(t) / total), 5)
	fill.show()
	if mark >= 0:
		cue.show()
		cue.position = Vector2(521 + 526.0 * float(mark) / total, 42)
		cue.size = Vector2(3, 15)
	count.text = "%.2f s    /    %.2f s" % [t / 60.0, total / 60.0]
	if match_data.foe == &"keeper" and not ended:
		var state := match_data.reader.heat_state()
		var heat := float(state.heat)
		var label := "Warming"
		var accent := GOLD
		if state.stall > 0:
			label = "Stalled"
			accent = Color("#ff8765")
		elif state.overheat_tick >= 0:
			label = "Recovered"
			accent = Color("#7bdfed")
		elif state.vent_tick >= 0:
			label = "Perfect vent" if state.vent_heat >= state.perfect_from else "Vented"
			accent = Color("#7bdfed")
		elif heat >= state.perfect_from:
			label = "Near stall"
			accent = Color("#ff8765")
		elif heat >= state.overclock:
			label = "Overclock"
			accent = Color("#ffb56e")
		elif heat >= state.hot:
			label = "Hot"
		phase.text = "Heat %d    ·    %s" % [int(heat), label]
		_phase_color(accent, accent)
		return
	_phase_color(GOLD, IVORY)
	if ended:
		phase.text = "End of take"
	elif mark >= 0:
		phase.text = "Release    ·    %.2f s" % (mark / 60.0)
	elif match_data.charge >= 0:
		phase.text = "Windup"
	elif match_data.foe == &"enemies":
		phase.text = "Free movement"
	else:
		phase.text = "Approach"


func _phase_color(bar: Color, ink: Color) -> void:
	if fill.color != bar:
		fill.color = bar
	if phase.get_theme_color("font_color") != ink:
		phase.add_theme_color_override("font_color", ink)


func _physics_process(dt: float) -> void:
	if building or ended or stopped or ask_close:
		return
	bank += dt
	var ticked := false
	while bank >= 1.0 / 60.0 - .000001:
		bank -= 1.0 / 60.0
		var axis := Vector2(
			(
				float(Input.is_physical_key_pressed(KEY_D))
				- float(Input.is_physical_key_pressed(KEY_A))
			),
			(
				float(Input.is_physical_key_pressed(KEY_W))
				- float(Input.is_physical_key_pressed(KEY_S))
			)
		)
		match_data.advance(axis.rotated(stage_view.rig.rotation.y), dash, vent)
		dash = false
		vent = false
		mixer.sync(match_data.reader)
		stage_view.note_tick()
		ticked = true
		if match_data._k >= match_data.end:
			ended = true
			break
	if ticked:
		stage_view.sync()
		var focus := (match_data.source + match_data.target) * .5
		var delta := match_data.w.player_pos() - match_data.target
		stage_view.rig.snap_to(SimPlane.to_3d(focus + delta * .67, .75))
		_show_time()
	if ended:
		play.text = "Again"
		get_tree().paused = true


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		_close()
		return
	if building:
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_zoom(.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_zoom(1.0 / .9)
		return
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_SPACE:
			_pause()
		KEY_R:
			_restart()
		KEY_Q:
			_orbit(-1)
		KEY_E:
			_orbit(1)
		KEY_H:
			interface.visible = not interface.visible
		KEY_M:
			_sound()
		KEY_SHIFT:
			dash = not stopped and not ended
		KEY_V:
			_foe(list.find(&"keeper"))
		KEY_F:
			vent = match_data.foe == &"keeper" and not stopped and not ended
		KEY_BRACKETLEFT:
			_next(-1)
		KEY_BRACKETRIGHT:
			_next()
		KEY_1:
			_coat(0)
		KEY_2:
			_coat(1)
		KEY_3:
			_coat(2)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_adjust_zoom(1.1)
		KEY_EQUAL, KEY_KP_ADD:
			_adjust_zoom(.90)
		KEY_0:
			_orbit(-orientation)
			_adjust_zoom(1.0 / zoom)
		KEY_T:
			_rate()
		_:
			return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close()


func _close() -> void:
	ask_close = true
	if not building:
		_exit_player()


func _exit_player() -> void:
	if _closing:
		return
	_closing = true
	building = true
	set_process_input(false)
	get_tree().paused = false
	Engine.time_scale = 1.0
	if is_instance_valid(mixer):
		mixer.detach()
		mixer.finish_warm()
		mixer.queue_free()
		mixer = null
	if is_instance_valid(stage_view):
		stage_view.queue_free()
		stage_view = null
	# Flush the held view, detached pools and their render work while
	# the tree can still release queued nodes.
	await get_tree().process_frame
	await get_tree().process_frame
	match_data = null
	get_tree().quit()


func _exit_tree() -> void:
	# A standalone room owns the session in the same way as the trials.
	PackFx.finish_reads()
	WorldViewRoot.drop_prebuilt()
	BossPieceModels.clear_cache()
