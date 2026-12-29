extends "fold_review.gd"
## Hidden Vulkan QA. One real floor at a time, keeping GPU and pose caches
## alive between visits. Args: first biome, output directory, remaining ids
## separated by commas. Report 45 warmed-frame GPU samples for each room.
const EARLY := [31, 57, 78, 99]


func _region() -> void:
	if _variant == "dodge":
		await _dodge()
		return
	await _locals()
	for id in _variant.split(",", false):
		_main._end_floor()
		for k in 6:
			await process_frame
		_study = id
		var plan := _plan()
		_main._adopt_run(plan)
		_main._open_floor_now(plan)
		_main.driver.set_physics_process(false)
		_main.driver.set_process(false)
		_main.hints.hide()
		_main.ui.hide()
		_main.toast.hide()
		_world = _main.driver.world
		_reader = _main.driver.reader
		_world.actors.invuln[0] = 10000000
		_world.spawner = null
		await _locals()


func _open(p: Vector2, radius: float) -> bool:
	if not EnemyAi.clear_of_walls(_world, p, radius):
		return false
	var solids := _world.solids
	for i in solids.size():
		var ext := solids.half[i]
		if p.distance_to(solids.center[i]) < radius + maxf(ext.x, ext.y):
			return false
	return true


func _room_center() -> Vector2:
	var f := _world.floor_layout
	for size: float in [4.1, 3.4, 2.95]:
		for i in f.room_count():
			if i in [f.start_room, f.boss_room, f.shop_room, f.overrun_room]:
				continue
			if i in f.arena_rooms or i in f.lockdown_rooms or i in _reader.hidden_rooms():
				continue
			if f.spawn_points[i].is_empty():
				continue
			var c := f.rooms[i].get_center()
			for k in 21:
				var at := c + Vector2.from_angle(k * 2.39996) * sqrt(float(k)) * 1.4
				if f.room_of(at) == i and _open(at, size):
					return at
	return f.rooms[f.start_room].get_center()


func _locals() -> void:
	_step(_world.boss_flow.arrive_left + 2)
	var room := _room_center()
	var north := Vector2(-1, 1).normalized()
	var side := Vector2(1, 1).normalized()
	var hero := room - north * 1.65
	_put(hero)
	_step(2)
	var gameplay := _main.view.rig.view_size
	_focus(hero, gameplay)
	await _save("entry", 18)
	var kinds := _world.roster_kinds.duplicate()
	if kinds.size() != 3:
		push_error("%s unexpected roster %s" % [_study, kinds])
		_failed = true
		return
	var common := ActorStore.Kind.ARC_CASTER
	if _study != "void":
		kinds.append(common)
	for k in kinds.size():
		var pos := room + north * 1.65 + side * (k - (kinds.size() - 1) * 0.5) * 2.02
		if not _open(pos, 0.68):
			pos -= north * 0.93
		_world.add_enemy(kinds[k], pos)
	for tick in 119:
		_step(1)
		if tick in EARLY:
			_focus(room + north * 0.17, 7.5)
			await _save("native-%03d" % tick, 6)
			if tick == 31:
				_log_actors(tick)
			if tick == 78:
				_focus(hero, gameplay)
				await _save("nearby", 6)
				await _gpu("pack")
				if _study == "belfry":
					for cycle in 2:
						await _gpu("pack_repeat")
		elif tick % 4 == 0:
			await RenderingServer.frame_post_draw
	_main.ui.show()
	_focus(hero, gameplay)
	await _save("hud", 6)
	_main.ui.hide()
	if _study == "void":
		var f := _world.floor_layout
		var edge := f.rooms[f.start_room].position
		for k in f.room_count():
			var p := f.rooms[k].position
			if k != f.boss_room and k not in _reader.hidden_rooms() and p.x + p.y < edge.x + edge.y:
				edge = p
		_put(edge + Vector2(3.0, 2.9))
		_step(2)
		_focus(edge)
		await _save("cliff", 15)
		await _gpu("cliff")
		var fold := _main.view.stage.edge.fold
		fold.visible = false
		await _gpu("no_dust_or_well")
		fold.visible = true
		ViewPrefs.effects_density = "low"
		await _save("low", 18)
		await _gpu("low")
		for high: bool in [true, false, false, true]:
			ViewPrefs.effects_density = "high" if high else "low"
			for k in 6:
				await RenderingServer.frame_post_draw
			await _gpu("repeat_" + ViewPrefs.effects_density)
		ViewPrefs.effects_density = "low"
		ViewPrefs.reduced_motion = true
		await _save("calm", 15)
		ViewPrefs.effects_density = "high"
		ViewPrefs.reduced_motion = false


## Check the live leap with the hero sidestepping out of its path. This makes
## the ankle, body and mask silhouettes visible at contact and at recovery.
func _dodge() -> void:
	_step(_world.boss_flow.arrive_left + 2)
	var room := _room_center()
	var across := Vector2(1, 1).normalized()
	var back := Vector2(-1, 1).normalized()
	_put(room + across * 1.94 - back * 0.69)
	_step(2)
	var id := _world.add_enemy(ActorStore.Kind.VOID_STALKER, room - across * 1.94 + back * 0.69)
	var move := 0
	var frame := -1
	var land := -1
	for tick in 141:
		var i := _world.actors.index_of(id)
		var stage := _reader.actor_state(i)
		if stage == EnemyAi.State.WINDUP and frame == -1:
			frame = tick
			move = 25
		elif stage == EnemyAi.State.ACTIVE and land == -1:
			land = tick
		var delta := Vector2i(-90, 90) if move > 0 else Vector2i.ZERO
		move -= 1
		_world.step(InputFrame.make(delta, 0, 1000, 0, 0))
		_main.driver.ticked.emit()
		_main.driver.frame_ticked.emit()
		_focus(room + back * 0.52, 5.7)
		var strike := frame >= 0 and tick - frame in [2, 20, 27, 31, 33, 35, 38, 40, 42, 43]
		var landed := land >= 0 and tick - land in [0, 5, 14, 29]
		if strike or landed:
			var cue := _reader.telegraph_cue(i)
			print(
				"POUNCE ",
				tick,
				" status ",
				_reader.actor_state(i),
				" progress ",
				cue.get("progress")
			)
			await _save("pounce-%03d" % tick, 4)
		else:
			await RenderingServer.frame_post_draw
	if land == -1:
		push_error("The stalker did not complete its leap")
		_failed = true


func _gpu(layer: String) -> void:
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var samples := PackedFloat32Array()
	for frame in 57:
		await RenderingServer.frame_post_draw
		if frame >= 12:
			samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	samples.sort()
	print(
		"REGIONAL_GPU ",
		_study,
		" ",
		layer,
		" median ms ",
		samples[22],
		" p90 ",
		samples[40],
		" draws ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" triangles ",
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	)
	RenderingServer.viewport_set_measure_render_time(viewport, false)
