extends "res://scripts/checks/transition_frames.gd"
## Write one fresh archive. Metal can crash serializing a previously loaded
## archive after new descriptors have been added to it.


class BiomeRoute:
	extends "res://scripts/checks/transition_route.gd"
	const Shaders := preload("res://scripts/shots/long_run_shaders.gd")
	var recording_more := false

	func _ready_floor(index: int) -> void:
		await super._ready_floor(index)
		if recording_more or index != count:
			return
		recording_more = true
		await _record_hero(&"summoner", 19, 6)
		await _record_hero(&"engineer", 20261006, 5)
		await _record_hero(&"blade", 525, 1)
		if await _record_void():
			print("BIOMES DONE")
		else:
			push_error("Missing Forgotten Self materials in the Metal recording")

	# The ordinary gates never visit a Void floor. Reuse the Windows
	# recorder's exact poses so that both backends see the same materials.
	func _record_void() -> bool:
		var repo := main._content()
		var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
		var run := RunState.start(15, ContentCompiler.compile_run(def), &"gun")
		run.floor_index = 2
		run.routes = PackedInt32Array([0, Routes.Route.DEEP])
		run.purple_floors.append(1)
		var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
		plan.repo = repo
		plan.build()
		if not plan.err.is_empty() or plan.world.forgotten == null:
			return false
		main._end_stage()
		main._adopt_run(plan)
		main._open_floor_now(plan)
		main.driver.set_physics_process(false)
		main.driver.set_process(false)
		plan.world.spawner = null
		Shaders.step_review(main, plan.world.boss_flow.arrive_left + 1)
		var drawn := await Shaders.record_forgotten(main, _pose)
		# This final stop uses the synchronous floor builder. Collect the last
		# room and binding writes before the parent frees Main and quits.
		await main.loads.stop(get_tree())
		main.saves.close()
		main.audio.finish_warm()
		main._end_stage()
		await _frames(1)
		AstralCardArt.finish_icons()
		PackFx.finish_reads()
		return drawn

	func _pose(sample: String) -> void:
		await _frames(4)
		print("METAL ", sample)

	func _record_hero(id: StringName, seed_value: int, floors: int) -> void:
		if id == &"blade":
			SwordLock.grant(main.profile)
		else:
			Main.CharacterFlow.Roster.grant(main.profile, id)
		Main.CharacterFlow.Roster.remember(main.profile, id)
		main._seeds = RunSeeds.new(seed_value)
		_begin("restart_" + String(id))
		main.restart()
		await _ready_floor(1)
		for index in range(2, floors + 1):
			await _gate(index)


func _start() -> void:
	if (
		not OS.has_feature("macos")
		or (
			OS.get_environment("ZD_METAL_RECORD").is_empty()
			and OS.get_environment("ZD_METAL_CAPTURE") != "1"
		)
	):
		quit(2)
		return
	root.add_child(BiomeRoute.new())
	var boot := (load("res://src/app/boot.tscn") as PackedScene).instantiate()
	root.add_child(boot)
	current_scene = boot
