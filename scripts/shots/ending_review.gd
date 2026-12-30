extends "fold_review.gd"


## -- starfall OUTPUT [return|calm|narrow|skip|low] on the actual last floor.
## The selected study is a layout, the argument determines profile evidence.
func _plan() -> FloorPlan:
	var def: RunDefinition = _repo.get_def(&"run", RunSaver.RUN_ID)
	var run := RunState.start(69, ContentCompiler.compile_run(def), &"gun")
	run.floor_index = def.floors
	run.routes.resize(def.floors)
	if _variant != "":
		_main.profile.section("unlocks")[LoopAccess.KEY] = true
	if _variant == "narrow":
		root.size = Vector2i(1280, 960)
	if _study == "void":
		run.routes[def.floors - 1] = Routes.Route.DEEP
	else:
		run.biome_order[def.floors - 1] = def.biomes.find(StringName(_study))
	var plan := FloorPlan.next_floor(run, def.biomes, {}, ViewPrefs.reduced_motion)
	plan.repo = _repo
	plan.build()
	return plan


func _region() -> void:
	var flow := _world.boss_flow
	var f := _world.floor_layout
	_step(flow.arrive_left + 2)
	_put(f.boss_door_inside(2.4))
	_step(4)
	_put(f.portal_pos + f.portal_facing() * 5.2)
	_step(2)
	_focus(_reader.player_pos())
	_main.ui.show()
	_main.hints.hide()
	for i in 152:
		await process_frame
	await _save("before")
	var film := preload("review_sequence.gd").new()
	film.begin(_out, "loop" if _reader.has_loop_device() else "first")
	if film.recording:
		for n in 25:
			await RenderingServer.frame_post_draw
			film.write(root)
	var bi := _world.actors.index_of(_world.boss_id)
	if bi < 0:
		push_error("Missing floor boss")
		_failed = true
		return
	_world.actors.invuln[bi] = 0
	var at := _world.actors.pos(bi)
	Damage.hit(_world, bi, 999999, 0, 0, 1, 0, at, at)
	var repeat := _reader.has_loop_device()
	print("END_REVIEW repeat ", repeat, " portal ", f.portal_pos, " device ", f.loop_pos)
	var seen := -1
	for tick in 360:
		var frame := InputFrame.new()
		if _variant == "skip" and flow.reveal_tick == 119:
			frame.pressed = InputFrame.INTERACT
		_world.step(frame)
		_main.driver.ticked.emit()
		_main.driver.frame_ticked.emit()
		await RenderingServer.frame_post_draw
		film.write(root)
		var t := flow.reveal_tick
		if t < 0 and flow.portal_active():
			break
		if t in [10, 59, 88, 98, 109, 124, 150, 208, 222, 230, 246, 275, 300] and seen != t:
			seen = t
			await _save("show-%03d" % t, 0)
	if film.recording:
		for n in 30:
			_step(1)
			await RenderingServer.frame_post_draw
			film.write(root)
	film.finish()
	await _save("after", 12)
	if not _main.view.ascension.visible or _main.view.rig.reveal_zoom != 1.0:
		_failed = true
	if repeat and not _main.view.loop_device.visible:
		_failed = true
