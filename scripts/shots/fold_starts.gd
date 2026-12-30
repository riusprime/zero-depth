extends "fold_sweep.gd"
## With the same seed and camera for each first-floor engraving, toggle
## only its native cut mask. Use "void" instead for ordinary floor rooms.
## -- starfall D:/frames red_canyon,night_rocks,ruins,wispwood,belfry,hanging_market,frozen_shore
## -- void D:/frames


func _plan() -> FloorPlan:
	if _study == "void":
		return super._plan()
	var def: RunDefinition = _repo.get_def(&"run", RunSaver.RUN_ID)
	var run := RunState.start(42, ContentCompiler.compile_run(def), &"gun")
	run.biome_order[0] = def.biomes.find(StringName(_study))
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.stage_seed = run.run_seed
	plan.repo = _repo
	plan.build()
	return plan


func _locals() -> void:
	_step(_world.boss_flow.arrive_left + 4)
	_focus(_world.player_pos())
	if _study == "void":
		await _rooms()
		return
	var floor_mat := _main.view.stage.floor_material
	var controls := _main.view.get_node_or_null("GroundControls") as GroundControls
	if not controls or not controls.visible or not floor_mat.get_shader_parameter(&"carved"):
		push_error("Missing controls at " + _study)
		_failed = true
		return
	print("FOLD_CUT ", _study, " ", _main.view.rig.view_size, " ", _world.player_pos())
	await _save("keys", 16)
	floor_mat.set_shader_parameter(&"carved", false)
	await _save("plain", 5)
	floor_mat.set_shader_parameter(&"carved", true)


func _rooms() -> void:
	var f := _world.floor_layout
	var samples := 0
	await _save("landing", 20)
	var stage := _main.view.stage
	var mats := stage.kit.fold_materials
	if (
		mats.size() != 2
		or not (mats[0] in stage.edge.fold._materials and mats[1] in stage.edge.fold._materials)
	):
		push_error("Cover materials out of sync with Void backdrop")
		_failed = true
	for i in f.room_count():
		if i in [f.start_room, f.boss_room, f.overrun_room, f.shop_room, f.purple_room]:
			continue
		if i in _reader.hidden_rooms() or i in f.arena_rooms or i in f.lockdown_rooms:
			continue
		if (
			f.spawn_points[i].is_empty()
			or (f.room_purpose.size() > i and not f.room_purpose[i].is_empty())
		):
			continue
		var point := f.rooms[i].get_center()
		var best := INF
		for at in f.spawn_points[i]:
			var score := at.distance_squared_to(f.rooms[i].get_center())
			if score < best and _open(at, 0.6):
				point = at
				best = score
		if not _open(point, 0.5):
			continue
		_put(point)
		_step(2)
		_focus(point)
		print("FOLD_ORDINARY ", i, " ", f.room_layout[i], " ", f.rooms[i], " ", point)
		await _save("ordinary-%02d" % i, 16)
		samples += 1
		if samples >= 8:
			break
	if samples < 3:
		push_error("Too few ordinary rooms")
		_failed = true
		return
	await _at_the_rim()


func _at_the_rim() -> void:
	var hero := _world.player_pos()
	var behind := Vector2(-1, 1).normalized()
	var along := Vector2(1, 1).normalized()
	var id := -1
	for d: float in [3.4, 2.85, 2.15]:
		for side: float in [0.0, -0.5, 0.5, -1.0, 1.0]:
			var at := hero + d * behind + side * along
			if _open(at, 0.66):
				id = _world.add_enemy(ActorStore.Kind.VOID_KNIGHT, at)
				break
		if id != -1:
			break
	if id == -1:
		push_error("No Knight approach to rim")
		_failed = true
		return
	var idx := _world.actors.index_of(id)
	_main.ui.show()
	var peak := false
	var incoming := false
	var landed := false
	for k in 162:
		_step(1)
		_focus(_world.player_pos())
		if _reader.actor_state(idx) == WorldReader.STATE_WINDUP:
			var cue := _reader.telegraph_cue(idx)
			var progress := int(cue.get("progress", 0))
			if not peak and progress >= 640:
				peak = true
				print("FOLD_RIM_CAST ", _reader.actor_pos(idx), " ", cue)
				await _save("rim-cast", 24)
				await _gpu("rim-cast")
				var veil := _main.view.stage.edge.get_node("Upwellings") as MultiMeshInstance3D
				veil.hide()
				await _save("rim-control", 5)
				await _gpu("rim-control")
				veil.show()
				ViewPrefs.reduced_motion = true
				ViewPrefs.effects_density = "low"
				await _save("rim-calm", 19)
				await _gpu("rim-calm")
				ViewPrefs.reduced_motion = false
				ViewPrefs.effects_density = "high"
			elif peak and not incoming and progress > 930:
				incoming = true
				await _save("rim-impact", 8)
		elif incoming and _reader.actor_state(idx) == WorldReader.STATE_ACTIVE:
			landed = true
			await _save("rim-contact", 8)
			_step(5)
			await _save("rim-stones", 6)
			break
		if k % 5 == 0:
			await RenderingServer.frame_post_draw
	if not landed:
		push_error("Missed rim contact")
		_failed = true
