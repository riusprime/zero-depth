extends GutTest
## v0.8.0 N12 (owner O70: "the loading screens still freeze the game … never stop moving or freezing";
## docs/roadmap/v0.8.0/evidence/LOADS_NO_FREEZE.md): the view's build queue. Its jobs run in order, a job's added
## follow-ups right after it, a worker job off the main thread while the frames go on, and a budget spreads them over
## frames. A floor's view built in slices (step, a few ms a frame, as a load does it) is the view built in one call
## (setup): the same nodes, in the same places, and the sim untouched.

var _log: Array[String] = []
## Engine-made names ("@MeshInstance3D@123") count up across the whole run: compared without their numbers.
var _auto := RegEx.create_from_string("@\\d+")


func _note(s: String) -> void:
	_log.append(s)


func test_jobs_run_in_order_with_follow_ups_right_after_their_job() -> void:
	_log.clear()
	var q := ViewBuildQueue.new()
	q.add("a", _note.bind("a"))
	q.add(
		"b",
		func() -> void:
			_note("b")
			q.add_next("b1", _note.bind("b1"))
			q.add_next("b2", _note.bind("b2"))
	)
	q.add("c", _note.bind("c"))
	q.run_all()
	assert_eq(_log, ["a", "b", "b1", "b2", "c"] as Array[String])
	assert_true(q.done())
	assert_true(q.ms.has("b1"), "each job timed")


func test_review_slices_use_the_owner_and_keep_inserted_jobs_in_order() -> void:
	_log.clear()
	var q := ViewBuildQueue.new()
	q.add_worker(
		"first",
		func() -> void:
			assert_eq(OS.get_thread_caller_id(), OS.get_main_thread_id())
			_note("first")
			q.add_next_draw("draw", _note.bind("draw"))
	)
	q.add("last", _note.bind("last"))
	assert_false(q.run_owner_slice(0.0))
	assert_eq(_log, ["first"] as Array[String])
	assert_false(q.run_owner_slice(1000.0))
	assert_eq(_log, ["first", "draw"] as Array[String])
	assert_true(q.run_owner_slice(1.0))
	assert_eq(_log, ["first", "draw", "last"] as Array[String])
	assert_eq(q.size(), 3)
	assert_true(q.done())
	assert_true(q._jobs.is_empty())


func test_camera_draw_finishes_the_frame_before_next_attachment() -> void:
	_log.clear()
	var q := ViewBuildQueue.new()
	q.add(
		"view",
		func() -> void:
			q.add_next_draw("camera", _note.bind("camera"))
			q.add_next("ground", _note.bind("ground"))
	)
	q.add("hud", _note.bind("hud"))
	assert_false(q.step(1000.0))
	assert_eq(_log, ["camera"] as Array[String])
	assert_true(q.step(1000.0))
	assert_eq(_log, ["camera", "ground", "hud"] as Array[String])
	assert_eq(q.steps, 2)


func test_slow_initial_render_defers_the_next_title_material() -> void:
	_log.clear()
	var q := ViewBuildQueue.new()
	q.add_next_draw("cover", _note.bind("cover"), true)
	q.add_next_draw("backdrop", _note.bind("backdrop"), true)
	assert_false(q.step(100.0))
	assert_eq(_log, ["cover"] as Array[String])
	q._last_step_us = Time.get_ticks_usec() - 150000
	assert_false(q.step(100.0))
	assert_eq(_log, ["cover"] as Array[String])
	q._last_step_us = Time.get_ticks_usec()
	assert_true(q.step(100.0))
	assert_eq(_log, ["cover", "backdrop"] as Array[String])


func test_a_worker_job_runs_off_the_main_thread_and_the_next_job_waits_for_it() -> void:
	_log.clear()
	var main_id := OS.get_thread_caller_id()
	var seen := {"id": main_id}
	var q := ViewBuildQueue.new()
	q.add("a", _note.bind("a"))
	q.add_worker(
		"w",
		func() -> void:
			seen["id"] = OS.get_thread_caller_id()
			OS.delay_msec(30)
	)
	q.add("c", _note.bind("c"))
	var frames := 0
	while not q.step(4.0):
		frames += 1
		await get_tree().process_frame
		assert_lt(frames, 100000, "the queue finishes")
		if frames >= 100000:
			return
	assert_ne(seen["id"], main_id, "the worker job ran on another thread")
	assert_eq(_log, ["a", "c"] as Array[String])
	assert_gt(frames, 0, "and the frames went on while it ran")


func test_parallel_floor_dress_finishes_before_attach_without_blocking_frames() -> void:
	var gate := Semaphore.new()
	var result := {}
	var bake := func() -> void:
		# Bound the wait so a blocking regression fails instead of hanging the suite.
		var deadline := Time.get_ticks_msec() + 3000
		while not gate.try_wait():
			if Time.get_ticks_msec() >= deadline:
				result.timeout = true
				return
			OS.delay_msec(1)
		result.walls = 23
	var task := ViewBuildQueue.AssetJob.new()
	task.start(bake, "dress")
	assert_false(task.occupies_pool(), "a long wall bake never takes a graphics worker")
	var q := ViewBuildQueue.new()
	var attached := []
	q.add_started_worker("floor_dress", task)
	q.add("attach", func() -> void: attached.append(result.get("walls", 0)))
	for frame in 3:
		assert_false(q.step(4.0), "the cover keeps drawing on frame %d" % frame)
		assert_true(attached.is_empty(), "never consume a partial plan")
		await get_tree().process_frame
	gate.post()
	var deadline := Time.get_ticks_msec() + 5000
	while not q.step(4.0) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	assert_false(result.has("timeout"))
	assert_true(q.done())
	assert_false(q._task.active(), "the queue collected the task")
	assert_true(q.ms.has("floor_dress"))
	assert_true(q.step(4.0))
	assert_eq(attached, [23], "attach exactly once with the completed walls")


func test_parallel_floor_dress_already_ready_and_synchronous_build() -> void:
	for synchronous: bool in [false, true]:
		var result := {}
		var task := ViewBuildQueue.AssetJob.new()
		task.start(func() -> void: result.walls = 23, "dress")
		var q := ViewBuildQueue.new()
		var attached := []
		q.add_started_worker("floor_dress", task)
		q.add("attach", func() -> void: attached.append(result.get("walls", 0)))
		if synchronous:
			q.run_all()
		else:
			while task.pending():
				await get_tree().process_frame
			assert_true(q.step(1000.0), "no extra frame for a completed plan")
		assert_true(q.done())
		assert_false(q._task.active())
		assert_eq(attached, [23])


func test_an_isolated_room_job_uses_a_private_thread_and_keeps_upload_order() -> void:
	var q := ViewBuildQueue.new()
	var result := []
	var owner := OS.get_main_thread_id()
	q.add_next_isolated("shards_place", func() -> void: result.append(OS.get_thread_caller_id()))
	q.add("shards", func() -> void: result.append(OS.get_thread_caller_id()))
	assert_false(q.step(4.0))
	assert_true(q._task.active())
	assert_false(q._task.occupies_pool())
	while not q.step(4.0):
		await get_tree().process_frame
	assert_false(q._task.active())
	assert_eq(result.size(), 2)
	assert_ne(result[0], owner)
	assert_eq(result[1], owner)


func test_file_batches_leave_workers_available_for_graphics_and_reuse_the_handle() -> void:
	var handle := ViewBuildQueue.AssetJob.new()
	var main_id := OS.get_main_thread_id()
	for read: bool in [true, false, true]:
		var gate := Semaphore.new()
		var result := {}
		var work := func() -> void:
			gate.wait()
			result.id = OS.get_thread_caller_id()
			if read:
				result.scene = ResourceLoader.load("res://src/app/boot.tscn")
		handle.start(work, "test_background_job", read)
		var held := handle.pending()
		var pooled := handle.occupies_pool()
		gate.post()
		while handle.pending():
			await get_tree().process_frame
		handle.finish()
		assert_true(held, "the owner polls while the job is held")
		assert_eq(pooled, not read, "file batches leave shader workers available")
		assert_ne(result.id, main_id)
		if read:
			assert_true(result.scene is PackedScene)
		assert_false(handle.active(), "no task survives the handoff")


func test_graphics_probe_returns_to_cover_and_collects_finished_tasks() -> void:
	var pace := ViewBuildQueue.PipelinePace.new()
	assert_false(pace.ready(), "first poll only queues work")
	var renderer := 0 if RenderingServer.is_on_render_thread() else 1
	var available := ViewBuildQueue.PipelinePace.slots() - renderer
	assert_eq(pace._width, maxi(1, available))
	var deadline := Time.get_ticks_msec() + 12000
	var done := false
	var draws := 0
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		draws += 1
		if pace.ready():
			done = true
			break
	assert_true(done)
	assert_gt(draws, 0)
	assert_eq(pace._group, -1, "the worker group was collected")
	assert_eq(pace._running, 0)
	var aborted := ViewBuildQueue.PipelinePace.new()
	assert_false(aborted.ready(1))
	assert_eq(aborted._width, maxi(1, available - 1))
	aborted.finish()
	aborted.finish()
	assert_eq(aborted._group, -1, "an early exit joins the outstanding group once")


func test_synchronous_setup_does_not_wait_for_render_frames() -> void:
	var q := ViewBuildQueue.new()
	q.add("setup", q.add_next_graphics.bind("hidden"))
	q.run_all()
	assert_true(q.done())
	assert_false(q.ms.has("hidden"))


func test_a_budget_spreads_the_jobs_over_frames() -> void:
	var q := ViewBuildQueue.new()
	for k in 6:
		q.add("slow", Callable(OS, "delay_msec").bind(5))
	var steps := 0
	while not q.step(4.0):
		steps += 1
	assert_eq(steps, 5, "one 5 ms job a frame against a 4 ms budget: six frames")
	assert_gte(q.longest_ms, 5.0)


## Paced jobs (an effect's first draw, whose cost is the next frame's): a batch of them a quick frame, the batch
## doubling up to PACED_MAX; none after a slow frame, the batch halving; in order with the rest. In one call, all.
func test_paced_jobs_wait_for_quick_frames_a_few_at_a_time() -> void:
	_log.clear()
	var q := _paced_queue()
	assert_false(q.step(100.0))
	assert_eq(_log, ["a", "add", "p1"] as Array[String], "the first frame: one")
	q._last_step_us = Time.get_ticks_usec() - int(ViewBuildQueue.PACED_SLOW_MS * 4000.0)
	assert_false(q.step(100.0))
	assert_eq(_log.size(), 3, "after a slow frame none starts")
	assert_false(q.step(100.0))
	assert_eq(_log.back(), "p2", "a quick one: the halved batch, one")
	assert_false(q.step(100.0))
	assert_eq(_log.slice(4), ["p3", "p4"] as Array[String], "then PACED_MAX")
	assert_true(q.step(100.0))
	assert_eq(_log.slice(6), ["p5", "z"] as Array[String], "the jobs after them follow in order")
	var paced := _log.duplicate()
	_log.clear()
	_paced_queue().run_all()
	assert_eq(_log, paced, "the same jobs in the same order in one call")


func _paced_queue() -> ViewBuildQueue:
	var q := ViewBuildQueue.new()
	q.add("a", _note.bind("a"))
	q.add(
		"add",
		func() -> void:
			_note("add")
			for k in 5:
				q.add_next_paced("p%d" % (k + 1), _note.bind("p%d" % (k + 1)))
	)
	q.add("z", _note.bind("z"))
	return q


func _paths(n: Node, base: Node, out: PackedStringArray) -> void:
	for c in n.get_children():
		var line := "%s %s" % [_auto.sub(str(base.get_path_to(c)), "@", true), c.get_class()]
		# v0.8.0 GX: the atmosphere's fog layer and dust follow whichever camera is current when they turn on, not the
		# floor, so only their place in the tree is compared.
		if (
			c is Node3D
			and not (c.get_parent() is StageAtmosphere and c.name in [&"FogLayer", &"Dust"])
		):
			line += " %s" % str((c as Node3D).transform)
		out.append(line)
		_paths(c, base, out)


func _view(biome: BiomeDefinition) -> WorldViewRoot:
	var v := WorldViewRoot.new()
	v.stage.mood = biome.mood
	v.stage.prop_style = biome.id
	v.stage.look = biome.look
	v.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(v)
	return v


func _assert_dressing(stage: StageView, requested: bool) -> void:
	assert_eq(stage._placements.is_empty(), not requested, "placements are opt-in per stage")
	assert_null(stage._dress_plan)
	assert_true(stage._shard_input.is_empty())
	assert_true(stage._shard_placed.is_empty())
	assert_true(stage._shard_surfaces.is_empty())
	assert_gt(stage.shards.clusters.size(), 0)
	assert_gt(stage.shards.room_meshes.size(), 0)
	assert_eq(stage.shards.room_meshes.keys(), stage.shards._by_room.keys())


func test_a_view_built_in_slices_is_the_view_built_in_one_call() -> void:
	var warm := PackFx.warm_mode  # (VX-W: the session warms an id once; both builds must warm the same ids)
	PackFx.warm_mode = &"load"
	var repo := ContentRepository.load_all()
	# The Market also places crystals, after its district has queued the stalls.
	var cases := [[&"ruins", 7, 1], [&"night_rocks", 11, 2], [&"hanging_market", 7, 1]]
	for c: Array in cases:
		var biome: BiomeDefinition = repo.get_def(&"biomes", c[0])
		var w := SaveLab.floor_world(c[1], c[2])
		var reader := WorldReader.new(w)
		var before := reader.state_hash()
		var one := _view(biome)
		var request_one := biome.id == &"ruins"
		if request_one:
			one.stage.retain_placements = true
		one.setup(reader, biome.palette, 60.0)
		var sliced := _view(biome)
		if not request_one:
			sliced.stage.retain_placements = true
		var q := ViewBuildQueue.new()
		sliced.queue_setup(q, reader, biome.palette, 60.0)
		var frames := 0
		while not q.step(4.0):
			frames += 1
			await get_tree().process_frame
		assert_gt(frames, 3, "%s: the build took several frames" % c[0])
		_assert_dressing(one.stage, request_one)
		_assert_dressing(sliced.stage, not request_one)
		var direct := one.stage.shards
		var staged := sliced.stage.shards
		assert_eq(
			staged.clusters.size(), direct.clusters.size(), "%s: same crystal clusters" % c[0]
		)
		assert_eq(staged.room_meshes.keys(), direct.room_meshes.keys())
		assert_eq(staged.room_fragments.keys(), direct.room_fragments.keys())
		for room: int in direct.room_meshes:
			var source: Mesh = direct.room_meshes[room].mesh
			var copy: Mesh = staged.room_meshes[room].mesh
			assert_eq(copy.surface_get_arrays(0), source.surface_get_arrays(0))
		var a := PackedStringArray()
		var b := PackedStringArray()
		_paths(one, one, a)
		_paths(sliced, sliced, b)
		assert_gt(a.size(), 100, "%s: a dressed floor" % c[0])
		assert_eq(b.size(), a.size(), "%s: the same number of nodes" % c[0])
		assert_eq(b, a, "%s: the same nodes, names and places" % c[0])
		assert_eq(reader.state_hash(), before, "%s: the sim untouched" % c[0])
		one.queue_free()
		sliced.queue_free()
	PackFx.warm_mode = warm


## v0.8.0 LD (owner O70): a load makes the view's parts a few a frame (WorldViewRoot.prebuild) before the view; the
## view takes every one of them, and built from them it is the view made in one call.
func test_a_view_made_from_parts_made_ahead_is_the_same_view() -> void:
	var repo := ContentRepository.load_all()
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"ruins")
	var w := SaveLab.floor_world(7, 1)
	var reader := WorldReader.new(w)
	var one := _view(biome)
	one.setup(reader, biome.palette, 60.0)
	var slices := 1
	while not WorldViewRoot.prebuild(2.0):
		slices += 1
	assert_gt(slices, 1, "the parts are made over several slices")
	assert_eq(WorldViewRoot._made.size(), WorldViewRoot.parts.size(), "every part made ahead")
	var ahead := _view(biome)
	assert_eq(WorldViewRoot._made.size(), 0, "the view took every part made ahead")
	ahead.setup(reader, biome.palette, 60.0)
	var a := PackedStringArray()
	var b := PackedStringArray()
	_paths(one, one, a)
	_paths(ahead, ahead, b)
	assert_gt(a.size(), 100, "a dressed floor")
	assert_eq(b, a, "the same nodes, names and places")
	WorldViewRoot.drop_prebuilt()
	one.queue_free()
	ahead.queue_free()


func test_loading_budget_ignores_intentional_caps_and_recovers_gradually() -> void:
	var pace := ViewBuildQueue.BuildBudget.new()
	for cap in [16667, 33333]:
		for i in 12:
			pace.adjust(cap + i, 6000, cap, 1000)
			assert_false(pace.defer_render)
	assert_eq(pace.cpu_us, 6000)
	assert_eq(pace.render_us, pace.cpu_us)
	assert_eq(pace.pressure_frames, 0)
	pace.adjust(20000, 6000, 16667, 0)
	assert_lt(pace.cpu_us, 6000)
	var reduced := pace.cpu_us
	pace.adjust(15000, 6000, 16667, 0)
	assert_eq(pace.cpu_us, reduced)
	pace.adjust(15000, 6000, 16667, 0)
	assert_gt(pace.cpu_us, reduced)


func test_loading_budget_gives_backlogged_draws_room_and_avoids_starvation() -> void:
	var pace := ViewBuildQueue.BuildBudget.new()
	for k in 6:
		pace.adjust(12000, 6000, 0, 50000)
		assert_eq(pace.defer_render, k % 3 < 2)
		assert_lte(pace.render_us, pace.cpu_us)
		assert_gte(pace.cpu_us, 2000)
	pace.adjust(26000, 6000, 0, 0)
	assert_true(pace.defer_render)
	pace.adjust(8000, 6000, 0, 0)
	assert_false(pace.defer_render)
	pace.adjust(36000, 6000, 0, 0)
	assert_eq(pace.pressure_frames, 7)
	assert_eq(pace.peak_lag_us, 50000)
	assert_lte(pace.render_us, 2500)


func test_loading_budget_spends_spare_time_only_after_repeated_good_frames() -> void:
	var pace := ViewBuildQueue.BuildBudget.new()
	assert_eq(pace.cpu_us, 5000)
	assert_eq(pace.render_us, 2500)
	for i in 8:
		pace.adjust(8000, 6000, 0, 400)
		assert_eq(pace.render_us, mini(2500 + 1000 * ((i + 1) >> 1), 6000))
	pace.adjust(9000, 6000, 0, 29500)
	assert_true(pace.defer_render)
	assert_lte(pace.render_us, 2500)
	pace.adjust(8000, 6000, 0, 2000)
	assert_false(pace.defer_render)
	assert_lte(pace.render_us, 2500)


func test_adaptive_queue_keeps_order_when_expensive_submissions_are_delayed() -> void:
	_log.clear()
	var q := ViewBuildQueue.new()
	q._budget = ViewBuildQueue.BuildBudget.new()
	q.add_next_surface("upload", _note.bind("x"))
	q.add_next("plain", _note.bind("y"))
	# Every turn appears very late. A bounded delay still makes progress.
	for i in 6:
		q._last_step_us = Time.get_ticks_usec() - 80000
		if q.step(6.0):
			break
	assert_true(q.done())
	assert_eq(_log, ["x", "y"] as Array[String])
	assert_gte(q.delays().pressure_frames, 3)
