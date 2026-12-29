extends "fold_review.gd"


## Capture a real secret door from the hero's perspective, through the
## campaign floor and input frame. Use -- starfall OUTPUT [low|calm].
func _plan() -> FloorPlan:
	var def: RunDefinition = _repo.get_def(&"run", RunSaver.RUN_ID)
	for seed_value in range(40, 100):
		var run := RunState.start(seed_value, ContentCompiler.compile_run(def), &"gun")
		run.biome_order[0] = def.biomes.find(&"ruins" if _study == "void" else StringName(_study))
		var plan := FloorPlan.next_floor(run, def.biomes, {}, ViewPrefs.reduced_motion)
		plan.repo = _repo
		plan.build()
		if plan.world.breakables != null and plan.world.breakables.has_crack():
			print("DOOR seed ", seed_value, " in ", plan.biome.id)
			return plan
	return null


func _region() -> void:
	_step(_world.boss_flow.arrive_left + 2)
	# Let the floor title finish before the close-up.
	_step(145)
	var pivot := _reader.crack_door_center()
	var aim := _reader.crack_door_angle()
	var inward := Kin.dir(aim)
	var face := pivot - inward * _reader.crack_door_depth() * 0.5
	var slab := _main.view.breakables
	var id := "stone"
	_put(face - inward * 4.35)
	_step(1)
	_focus(pivot - inward * 1.65, 16.8)
	await _save(id + "-far", 12)
	_put(face - inward * 1.24)
	_step(2)
	_focus(pivot, 8.6)
	_main.ui.show()
	await _save(id + "-near", 32)
	if not _reader.crack_in_reach():
		push_error("Aimed at the fault, with no correct prompt")
		_failed = true
	var film := preload("review_sequence.gd").new()
	film.begin(_out, "fracture")
	var width := 16.8 if film.recording else 8.6
	if film.recording:
		_focus(pivot, width)
		for n in 45:
			await RenderingServer.frame_post_draw
			film.write(root)
	else:
		_main.ui.hide()
	slab.set_process(false)
	var f := InputFrame.make(Vector2i.ZERO, aim, 300, InputFrame.DASH, InputFrame.DASH)
	for tick in 87 if film.recording else 46:
		_world.step(f)
		f = InputFrame.make(Vector2i.ZERO, aim, 300, 0, 0)
		_main.driver.ticked.emit()
		_main.driver.frame_ticked.emit()
		slab._process(1.0 / 60)
		_focus(pivot, width)
		await RenderingServer.frame_post_draw
		film.write(root)
		if tick in [3, 8, 16, 25, 43]:
			print("DOOR ", tick, " broken ", _reader.crack_broken(), " time ", slab.fall)
			await _save(id + "-%02d" % tick, 0)
	film.finish()
	if not _reader.crack_broken() or not slab.revealed:
		push_error("The wall blocked an inward dash")
		_failed = true
