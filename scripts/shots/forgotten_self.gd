extends "fold_review.gd"
## Private review on macOS and Windows. From the project root:
## godot --fixed-fps 60 -s scripts/shots/forgotten_self.gd -- void build/forgotten/review normal gun 2 3
## Options --play, --from-start, --es, --small, --movie. The profile and save are in memory.
## The shortcut supplies the route and loadout. Soul and visual slot use the real streams.

const Lab := preload("res://tests/support/forgotten_lab.gd")
const Driver := preload("res://tests/support/forgotten_driver.gd")
const PH := ForgottenState.Phase
var _args := OS.get_cmdline_user_args()
var _hero := &"gun"
var _seed_value := 2
var _destination := 3
var _source: FloorPlan
var _spawning: SpawnTable
var _record := false
var _index := 0
var _render_cost := PackedInt32Array()


func _initialize() -> void:
	if _args.has("--from-start"):
		_campaign.call_deferred()
		return
	if _args.has("--film"):
		GameSettings.ensure_buses()
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	super._initialize()


## Play from floor one with the same seed. No route changes, free cards or
## scripted combat. The character is unlocked only in this process.
func _campaign() -> void:
	if _args.size() < 6 or StringName(_args[3]) not in Lab.HEROES:
		quit(2)
		return
	var profile := ProfileStore.new("")
	ProfileStore.use_shared(profile)
	RunSaveStore.use_shared(RunSaveStore.new(""))
	var who := StringName(_args[3])
	if who == &"blade":
		SwordLock.grant(profile)
	elif who != &"gun":
		Main.CharacterFlow.Roster.grant(profile, who)
	Main.CharacterFlow.Roster.remember(profile, who)
	var prefs := profile.section("settings")
	prefs.language = "es" if _args.has("--es") else "en"
	prefs.effects_density = "low" if _args[2] == "low" else "high"
	prefs.reduced_motion = "on" if _args[2] == "calm" else "off"
	Main.fixed_seed = int(_args[4])
	root.size = Vector2i(1280, 720) if _args.has("--small") else Vector2i(1600, 900)
	_main = Main.new()
	root.add_child(_main)
	current_scene = _main
	_main.start_stage()
	var run := _main.run
	if (
		run == null
		or run.build_id != who
		or run.run_seed != Main.fixed_seed
		or run.floor_index != 1
	):
		push_error("Incorrect starting hero, seed or floor")
		quit(1)
		return
	print("CAMPAIGN ready ", run.build_id, " seed ", run.run_seed, " floor ", run.floor_index)


func _plan() -> FloorPlan:
	_hero = StringName(_args[3]) if _args.size() > 3 else &"gun"
	_seed_value = int(_args[4]) if _args.size() > 4 else 2
	_destination = int(_args[5]) if _args.size() > 5 else 3
	if _hero not in Lab.HEROES or _destination not in [2, 3, 4]:
		return null
	if _args.has("--es"):
		TranslationServer.set_locale("es")
	if _args.has("--small"):
		root.size = Vector2i(1280, 720)
	_source = Lab.plan(
		_seed_value, _destination, _hero, 1, {}, false, true, ViewPrefs.reduced_motion
	)
	if not _source.err.is_empty() or _source.world.forgotten == null:
		return null
	var w := _source.world
	_spawning = w.spawner
	Driver.equip(w, &"strong" if _args.has("--strong") else &"ordinary")
	if _hero == &"gun":
		for item in [&"gun_laser", &"gun_void"]:
			if _args.has("--" + String(item)):
				w.add_item(FusionRecipes.code(w, item))
		if _args.has("--split"):
			var split := FusionRecipes.code(w, &"split_shot")
			w.add_item(split)
			CardLevels.set_level(w, split, 2)
	print(
		"REVIEW ",
		_seed_value,
		" ",
		_hero,
		" f",
		_destination,
		" room ",
		w.forgotten.room,
		" ",
		_args,
		" ",
		RenderingServer.get_current_rendering_method()
	)
	return _source


func _input_tick(frame: InputFrame) -> void:
	_world.step(frame)
	_main.driver.ticked.emit()
	_main.driver.frame_ticked.emit()


func _sample(label: String) -> void:
	if _record:
		await _capture_frame()
	else:
		if not _args.has("--fast"):
			await RenderingServer.frame_post_draw
		if not label.is_empty():
			await _save(label, 2)


func _capture_frame() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := _out.path_join("frame-%06d.jpg" % _index)
	if img.save_jpg(path, 0.96) != OK:
		_failed = true
	_index += 1


func _region() -> void:
	_record = _args.has("--movie")
	_world.actors.invuln[0] = 0
	_world.spawner = _spawning
	_step(_world.boss_flow.arrive_left + 2)
	# Skip the arrival card and the unrelated new-profile onboarding prompts.
	_main._hud._process(3.0)
	_main.hints.set_covered(true)
	_main.ui.show()
	_main.fps_counter.hide()
	var z := _world.forgotten
	var door: Dictionary = _reader.forgotten().doors[0]
	var axis: Vector2 = door["in"]
	var from: Vector2 = door.pos - axis * (door.depth * 0.5 + 1.35)
	_put(from)
	_input_tick(InputFrame.make(Vector2i.ZERO, Kin.angle_of(axis), 600, 0, 0))
	_main.view.rig.settle_follow()
	for i in 12:
		await process_frame
	if _args.has("--play"):
		for child in _main.get_children():
			if child is GameCursor:
				child.set_process(true)
		_main.hints.set_covered(false)
		_main.hints.show()
		_main.toast.show()
		_main.driver.set_physics_process(true)
		_main.driver.set_process(true)
		print("PLAY ready at the graveyard door. Entry direction in world space ", axis)
		await tree_exiting_review()
		return
	if _args.has("--film"):
		print("FILM opening ", Engine.get_frames_drawn())
		for j in 55:
			await RenderingServer.frame_post_draw
	await _sample("threshold")
	for i in 100:
		if z.phase != PH.WAIT:
			break
		_input_tick(InputFrame.make(Vector2i(axis * 127), Kin.angle_of(axis), 500, 0, 0))
		await _sample("")
	if z.phase != PH.INTRO:
		push_error("The walk did not enter the chamber")
		_failed = true
		return
	for age in ForgottenState.INTRO_TICKS:
		var frame := InputFrame.make(
			Vector2i.ZERO, Kin.angle_of(z.spawn - _world.player_pos()), 450, 0, 0
		)
		_input_tick(frame)
		await _sample({26: "seal", 89: "threads", 114: "assembly", 144: "reflection"}.get(age, ""))
	var fight := 0
	var drawn := false
	var max_shots := 0
	while z.phase == PH.DUEL and not _world.player_dead() and fight < 5400:
		var start := Time.get_ticks_usec()
		_input_tick(Driver.frame(_world, fight))
		var label := ""
		if z.cycle == 0 and z.age == 32 and not drawn and z.move != ForgottenState.Move.REST:
			drawn = true
			label = "signature"
		if fight == 180:
			label = "duel"
		max_shots = maxi(max_shots, _world.projectiles.owner.count(z.actor_id))
		if _args.has("--timing"):
			await RenderingServer.frame_post_draw
			_render_cost.append(Time.get_ticks_usec() - start)
		else:
			await _sample(label)
		fight += 1
	print(
		"RESULT ",
		z.phase,
		" pending ",
		z.pending,
		" slot ",
		z.winner,
		" ticks ",
		fight,
		" damage taken ",
		_world.damage_taken,
		" enemy shots ",
		max_shots
	)
	if not _render_cost.is_empty():
		_render_cost.sort()
		print(
			"RENDER frames=",
			fight,
			" us median=",
			_render_cost[fight / 2],
			" p95=",
			_render_cost[fight * 95 / 100]
		)
	if z.phase != PH.REVEAL:
		push_error("The input driver failed to defeat the double")
		_failed = true
		return
	for age in ForgottenState.REVEAL_TICKS + 125:
		_input_tick(InputFrame.new())
		await _sample(
			(
				{
					16: "fall",
					85: "rising",
					109: "chosen",
					132: "arc",
					183: "bound",
					251: "following"
				}
				. get(age, "")
			)
		)
	if _world.soul == null or z.phase != PH.CLEAR or _main.view.forgotten.follower.visible == false:
		push_error("The bound light did not appear")
		_failed = true
	print("FILM binding ", Engine.get_frames_drawn())
	await _extras()


func _extras() -> void:
	if not _args.has("--extras"):
		return
	for k in 70:
		_input_tick(InputFrame.new())
		await RenderingServer.frame_post_draw
	_main.open_pause()
	_main._open_pause_build()
	var page := _main._pause_build
	if _world.soul.id == BoundSoul.DEVOURER and _args.has("--split"):
		await _tap(KEY_2)
	await _save("build", 8)
	if _world.soul.id == BoundSoul.DEVOURER:
		if page.soul.action.disabled:
			push_error("Devour declined: " + page.soul._why.text)
			_failed = true
			return
		var credit: int = page.soul._quote.credit
		var wallet := _world.shards
		await _tap(KEY_D)
		await _save("confirm", 6)
		if not page.soul.cancel.has_focus():
			push_error("Cancel must have focus")
			_failed = true
			return
		await _tap(KEY_RIGHT)
		await _tap(KEY_ENTER)
		_input_tick(_main.driver.latch.close_frame(Vector2.ZERO, Vector2.RIGHT, 3.0))
		for k in 10:
			_input_tick(InputFrame.new())
			await RenderingServer.frame_post_draw
		if _world.shards != wallet + credit:
			push_error("Incorrect payment after confirmation")
			_failed = true
		await _save("devour")
		for k in 24:
			_input_tick(InputFrame.new())
			await RenderingServer.frame_post_draw
		await _save("credit")
		return
	_main.close_pause()
	_main.hints.set_covered(true)
	if _world.soul.id == BoundSoul.CARTOGRAPHER:
		Input.action_press(Minimap.ACTION)
		await _save("map", 9)
		Input.action_release(Minimap.ACTION)
	if _world.soul.id == BoundSoul.FALLEN:
		# A controlled lethal strike for the shell. Damage and grace are real.
		Lab.lethal(_world, 0, 999)
		for k in 20:
			_input_tick(InputFrame.new())
			await RenderingServer.frame_post_draw
		await _save("sacrifice")
		if not _world.soul.spent:
			push_error("Fallen was not spent")
			_failed = true


func _tap(key: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await process_frame


func tree_exiting_review() -> void:
	while is_instance_valid(_main) and (_main.driver != null or _main.loads.busy()):
		await process_frame
