extends Node
## Isolated, unsaved room for comparing two characters on the same seed.
## Run this scene directly (F6). No menu, unlock or campaign build is replaced.

const Loadouts := preload("model_loadouts.gd")
const Bench := preload("bench.gd")
const Parts := preload("workshop.gd")
const Trial := preload("world.gd")
const Roster := preload("roster.gd")
const Fixtures := preload("machines.gd")
const Overlay := preload("overlay.gd")
const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")

var sim: Trial
var driver: SimDriver
var view: WorldViewRoot
var fixtures: Fixtures
var ui := Overlay.new()
var bench := Bench.new()
var spirit_row: Array[int] = []
var forms := [0, 0]
var workshop_row: Array[int] = []
var best := {}
var featured := "--combo-playtest" in OS.get_cmdline_user_args()
var _slot := 0
var _models := "--model-trial" in OS.get_cmdline_user_args()
var _paused_before := false
var _edited := false
var _show_bench := true
var _repo: ContentRepository
var _sound := AudioDirector.new()
var _pad := false
var _loading := false
var _queue: ViewBuildQueue
var _play_after := false


func _ready() -> void:
	if not NativeCheck.passes(self):
		return
	if _models:
		_slot = Loadouts.start(OS.get_cmdline_user_args())
	elif featured:
		forms = [Trial.Hunt.Form.MOONWHEEL, Parts.Form.SAW]
		spirit_row = [Trial.Hunt.Rune.BROOD, Trial.Hunt.Rune.SCENT, Trial.Hunt.Rune.THREAD]
		workshop_row = [Parts.Part.JUNCTION, Parts.Part.SPLITTER, Parts.Part.DYNAMO]
	InputDefaults.apply()
	get_window().title = "Zero Depth   /   Attack Form Trials"
	var profile := ProfileStore.shared()
	ViewPrefs.apply_settings(profile)
	_sound.setup(profile)
	add_child(_sound)
	_repo = ContentRepository.load_all()
	add_child(ui)
	add_child(bench)
	bench.applied.connect(_apply_parts)
	bench.drafted.connect(_pick)
	bench.dismissed.connect(_dismiss)
	bench.room_requested.connect(_start_draft)
	bench.change_kit.connect(_change_kit)
	var kit := _select_model(_slot) if _models else Trial.Kit.CRESCENT
	_load_room(kit, false, _models)


func _select_model(index: int) -> int:
	_slot = posmod(index, Loadouts.SETS.size())
	var choice: Array = Loadouts.SETS[_slot]
	var kit: int = choice[1]
	forms[kit] = choice[2]
	var row := spirit_row if kit == Trial.Kit.CRESCENT else workshop_row
	row.assign(choice[3])
	ui.model_label = "%d/%d   %s" % [_slot + 1, Loadouts.SETS.size(), choice[0]]
	return kit


func _clear() -> void:
	if driver != null:
		_sound.detach()
		driver.free()
		view.free()


func _load_room(kit: int, boss: bool, play: bool, draft := false) -> void:
	_loading = true
	_play_after = play
	ui.loading(kit)
	_clear()
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"ruins")
	sim = PlaygroundScenario.build(_repo, &"gun", biome, Vector2i(2, 2), false, Trial)
	sim.prepare(kit, boss, draft)
	_edited = false
	if kit == Trial.Kit.WORKSHOP:
		sim.machine.configure([] if draft else workshop_row, forms[kit])
		if featured and not draft and not boss and forms[kit] == Parts.Form.SAW:
			# Keep the cell clear of the two prebuilt rails.
			sim.machine.cells[0] = sim.centre + Vector2(-3, 2.1)
			var door := WorkshopDevice.new(sim.centre + Vector2(-0.1, 0))
			door.end = sim.centre + Vector2(5.5, 0)
			var cross := WorkshopDevice.new(sim.centre + Vector2(1.45, -3.1))
			cross.end = sim.centre + Vector2(1.45, 3.1)
			sim.machine.devices.append(door)
			sim.machine.devices.append(cross)
	elif kit == Trial.Kit.CRESCENT:
		sim.hunt.configure(forms[kit], [] if draft else spirit_row, sim.player_pos())
	driver = SimDriver.new()
	driver.setup(sim)
	ui.reader = driver.reader
	driver.paused = true
	add_child(driver)
	view = WorldViewRoot.new()
	view.stage.prop_style = biome.id
	view.stage.look = biome.look
	view.stage.mood = biome.mood
	if biome.look != null:
		view.actors.enemy_tint = biome.look.enemy_tint
	view.actors.hero_rig = Heroes.Summoner if kit == 0 else Heroes.Engineer
	add_child(view)
	var bounds := driver.reader.floor_bounds()
	var half := maxf(bounds.position.length(), bounds.end.length())
	_queue = ViewBuildQueue.new()
	view.queue_setup(_queue, driver.reader, biome.palette, half + 4.0)


func _finish_room() -> void:
	var controls := PlayerInput.new(view.rig, driver.reader)
	Roster.bind_controls(controls, sim)
	view.add_child(controls)
	driver.input_source = controls.sample
	fixtures = Fixtures.new()
	fixtures.audio = _sound
	view.add_child(fixtures)
	var root := view.actors.actor_node(driver.reader.actor_id(0))
	fixtures.build(sim, root.get_meta(&"avatar"))
	_sound.attach(driver.reader, &"ruins")
	driver.ticked.connect(view.note_tick)
	driver.ticked.connect(_sound.sync.bind(driver.reader))
	driver.ticked.connect(_results)
	driver.frame_ticked.connect(view.sync)
	driver.frame_ticked.connect(fixtures.sync)
	_loading = false
	_pause(not _play_after)
	if _models:
		print("Model trial ready ", sim.mode, " / ", forms[sim.mode])
		return
	if sim.choosing_part or _show_bench:
		_open_bench()
	if _show_bench:
		print("Attack form trial ready")
	_show_bench = false


func _results() -> void:
	if sim.choosing_part:
		_open_bench()
		return
	if sim.complete and not _edited:
		var key := sim.record_key(sim.mode)
		best[key] = mini(sim.tick, best.get(key, sim.tick))
	if sim.complete or sim.player_dead():
		_pause(true)


func _open_bench() -> void:
	if sim.complete or sim.player_dead():
		return
	if sim.gauntlet and not sim.choosing_part:
		return
	_paused_before = driver.paused
	_pause(true)
	var spirit := sim.mode == Trial.Kit.CRESCENT
	var row := sim.hunt.parts if spirit else sim.machine.upgrades.parts
	bench.open(row, sim.offer(), sim.solo, sim.tick > 0, spirit, forms[sim.mode])


func _change_kit() -> void:
	_show_bench = true
	_switch(1 - sim.mode, sim.solo, false)


func _apply_parts(row: Array, kind: int) -> void:
	if sim.gauntlet or not Parts.valid(row) or kind < 0 or kind > 5:
		return
	var spirit := sim.mode == Trial.Kit.CRESCENT
	if spirit and row.any(func(id): return id >= Trial.Hunt.NAMES.size()):
		return
	var current := spirit_row if spirit else workshop_row
	if current != row or forms[sim.mode] != kind:
		_edited = _edited or sim.tick > 0
		forms[sim.mode] = kind
		current.assign(row)
		if spirit:
			sim.hunt.configure(kind, row, sim.player_pos())
		else:
			sim.machine.configure(row, kind)
		fixtures.sync()
	bench.hide()
	_pause(false)


func _pick(id: int) -> void:
	if sim.pick_part(id):
		bench.hide()
		_pause(false)


func _dismiss() -> void:
	bench.hide()
	if sim.gauntlet:
		_show_bench = true
		_switch(sim.mode, false, false)
	else:
		_pause(_paused_before)


func _start_draft() -> void:
	forms[sim.mode] = bench.form
	_switch(sim.mode, false, false, true)


func _pause(on: bool) -> void:
	driver.paused = on
	driver.latch.drop_presses()
	view.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	ui.sync(sim, on, best, _pad)


func _process(_delta: float) -> void:
	if _queue != null:
		if _queue.step(8.0):
			_queue = null
			_finish_room()
		return
	if driver != null and not _loading:
		ui.sync(sim, driver.paused, best, _pad)


func _switch(kit: int, boss: bool, start: bool, draft := false) -> void:
	_loading = true
	driver.paused = true
	bench.hide()
	_load_room.call_deferred(kit, boss, start, draft)


func _input(event: InputEvent) -> void:
	if _loading or driver == null:
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_pad = false
	if not event.is_pressed() or event.is_echo():
		return
	var key := -1
	if event is InputEventKey:
		key = event.keycode
	elif event is InputEventJoypadButton:
		var bindings := {
			JOY_BUTTON_Y: KEY_R,
			JOY_BUTTON_BACK: KEY_B,
			JOY_BUTTON_A: KEY_ENTER,
			JOY_BUTTON_START: KEY_ESCAPE,
			JOY_BUTTON_LEFT_SHOULDER: KEY_TAB,
			JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT,
			JOY_BUTTON_DPAD_LEFT: KEY_LEFT
		}
		key = bindings.get(event.button_index, -1)
	if _models:
		if key in [KEY_LEFT, KEY_RIGHT, KEY_TAB] or (key >= KEY_0 and key <= KEY_9):
			var index := _slot + (-1 if key == KEY_LEFT else 1)
			if key >= KEY_0 and key <= KEY_9:
				index = 9 if key == KEY_0 else key - KEY_1
			_switch(_select_model(index), sim.solo, true)
			return
		if key == KEY_B:
			_switch(sim.mode, not sim.solo, true)
			return
	if bench.visible:
		if key == KEY_B:
			_show_bench = true
			_switch(sim.mode, not sim.solo, false)
		elif key == KEY_SPACE or (bench.picking and key in [KEY_ENTER, KEY_KP_ENTER]):
			return  # Let the focused card accept the key.
		elif key != -1 and (event is InputEventKey or key in [KEY_ESCAPE, KEY_TAB]):
			if (
				event is InputEventJoypadButton
				or key not in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
			):
				get_viewport().set_input_as_handled()
				bench.shortcut(key)
		return
	match key:
		KEY_TAB:
			_open_bench()
		KEY_1, KEY_2:
			_show_bench = true
			_switch(key - KEY_1, sim.solo, false)
		KEY_LEFT, KEY_RIGHT:
			_switch(1 - sim.mode, sim.solo, false)
		KEY_B:
			_switch(sim.mode, not sim.solo, false)
		KEY_R:
			_switch(sim.mode, sim.solo, true, sim.gauntlet)
		KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE:
			if sim.complete or sim.player_dead():
				_switch(sim.mode, sim.solo, true, sim.gauntlet)
			else:
				_pause(not driver.paused)


func _exit_tree() -> void:
	WorldViewRoot.drop_prebuilt()
	BossPieceModels.clear_cache()
