extends GutTest
## v0.10.0 VX-W: the pack's warm-up once a session under the title (PackFxSessionWarm): paced batches of ids, in an
## off-screen viewport, from scenes the loader threads read; a floor load then only warms what is left.


func before_each() -> void:
	PackFx._warmed.clear()


func after_each() -> void:
	PackFx._warmed.clear()


func test_it_is_not_wanted_without_a_renderer() -> void:
	assert_eq(PackFxSessionWarm.wanted(), DisplayServer.get_name() != "headless")


func test_only_a_later_launch_excludes_file_readers_from_the_graphics_check() -> void:
	var queued := PackFx._queued
	var mode := PackFx._background_reads
	PackFx._queued = {"busy": true}
	PackFx._background_reads = false
	assert_eq(PackFx.background_workers(), 0)
	PackFx._background_reads = true
	assert_eq(PackFx.background_workers(), PackFx.IN_FLIGHT)
	PackFx._queued.clear()
	assert_eq(PackFx.background_workers(), 0)
	PackFx._queued = queued
	PackFx._background_reads = mode


func test_exit_collects_only_the_reads_already_started() -> void:
	var scenes := PackFx._scenes
	var requested := PackFx._requested
	var queued := PackFx._queued
	var mode := PackFx._background_reads
	PackFx._scenes = {}
	PackFx._requested = {}
	PackFx._queued = {}
	PackFx.request_scenes(true)
	PackFx.pump_requests()
	# The dummy renderer reads synchronously. A real viewport leaves the same
	# first batch in flight until the shutdown path gathers those requests.
	var started := PackFx._scenes.keys() + PackFx._requested.keys()
	var waiting := PackFx._queued.keys()
	PackFx.finish_reads()
	PackFx.finish_reads()
	assert_eq(started.size(), PackFx.IN_FLIGHT)
	assert_gt(waiting.size(), 0)
	assert_false(PackFx.requests_queued())
	assert_false(PackFx._background_reads)
	assert_eq(PackFx._scenes.size(), started.size())
	for path in started:
		assert_not_null(PackFx._scenes.get(path))
	for path in waiting:
		assert_false(PackFx._scenes.has(path))
	PackFx._scenes = scenes
	PackFx._requested = requested
	PackFx._queued = queued
	PackFx._background_reads = mode


func test_removing_the_warmup_collects_pending_reads_without_a_close_event() -> void:
	var scenes := PackFx._scenes
	var requested := PackFx._requested
	var queued := PackFx._queued
	var mode := PackFx._background_reads
	PackFx._scenes = {}
	PackFx._requested = {}
	PackFx._queued = {}
	var warm := PackFxSessionWarm.new(false)
	add_child(warm)
	PackFx.pump_requests()
	var started := PackFx._scenes.keys() + PackFx._requested.keys()
	assert_false(PackFx._queued.is_empty())
	warm.free()
	assert_false(PackFx.requests_queued())
	assert_false(PackFx._background_reads)
	assert_eq(PackFx._scenes.size(), started.size())
	for path in started:
		assert_not_null(PackFx._scenes.get(path))
	PackFx._scenes = scenes
	PackFx._requested = requested
	PackFx._queued = queued
	PackFx._background_reads = mode


func test_detached_first_instance_joins_the_normal_pool_and_unused_ones_are_released() -> void:
	var fx := PackFx.new()
	add_child(fx)
	var used := PackFx.scene_path_of(&"explosion_fire_a")
	var spare := PackFx.scene_path_of(&"fumes_cloud")
	PackPrefill._instantiate(used, PackFx.scene_at(used), fx._first_instances)
	assert_eq(fx._first_instances.size(), 1)
	assert_false(fx._first_instances.has(spare))
	PackPrefill._instantiate(spare, PackFx.scene_at(spare), fx._first_instances)
	assert_eq(fx._first_instances.size(), 2)
	var first: Node3D = fx._first_instances[used]
	var leftover: Node3D = fx._first_instances[spare]
	assert_false(first.is_inside_tree())
	var made := fx.prefill(&"explosion_fire_a", 2)
	assert_same(first, made.front())
	assert_ne(first, made.back())
	assert_false(fx._first_instances.has(used))
	assert_eq(fx._first_instances.size(), 1)
	assert_eq(fx.idle_outside(), 2)
	var effect := fx.spawn(&"explosion_fire_a", Vector3.ZERO)
	assert_true(effect.is_inside_tree())
	assert_true(effect.visible)
	fx.free()
	assert_false(is_instance_valid(effect))
	assert_false(is_instance_valid(first))
	assert_false(is_instance_valid(leftover))


func test_title_timeout_leaves_undrawn_ids_for_the_floor() -> void:
	var w := PackFxSessionWarm.new()
	add_child_autofree(w)
	var ids := w.fx.pending_warm_ids()
	assert_false(ids.is_empty())
	assert_true(w.boot_warm_finish())
	assert_true(w.done())
	await wait_process_frames(PackFxSessionWarm.STEP_FRAMES + 2)
	assert_eq(w._viewport.render_target_update_mode, SubViewport.UPDATE_DISABLED)
	assert_eq(w.fx.pending_warm_ids(), ids)


func test_it_warms_the_table_one_id_at_a_time() -> void:
	var w := PackFxSessionWarm.new()
	add_child_autofree(w)
	var all := w.fx.warm_ids().size()
	assert_gte(all, 4)
	assert_false(PackFx.is_warmed(w.fx.warm_ids()[0]))
	var n := 0
	for k in 600:  # the scenes load on a thread first; a busy machine takes longer
		await wait_process_frames(1)
		n = 0
		for id in w.fx.warm_ids():
			n += 1 if PackFx.is_warmed(id) else 0
		if n > 0:
			break
	assert_gt(n, 0, "some ids are warmed")
	assert_lt(n, all, "paced in batches, not all at once")
	assert_false(w.done())


## A later launch: the scenes are read behind the menu and no id is drawn (the first floor's cover draws them).
func test_reading_only_draws_nothing() -> void:
	var w := PackFxSessionWarm.new(false)
	add_child_autofree(w)
	assert_null(w._viewport, "no viewport")
	assert_null(w.fx)
	assert_true(w.done(), "no id to draw")
	for k in 6000:  # a busy machine reads slowly
		if not PackFx.requests_queued():
			break
		await wait_process_frames(1)
	assert_false(PackFx.requests_queued(), "all files have been collected")
	assert_true(PackFx._requested.is_empty(), "no requests held until the first floor")
	for path in PackFx.shared_def().scenes:
		assert_not_null(PackFx._scenes.get(path), "ready for reuse on the floor")
	assert_eq(w.boot_warm_progress(), 1.0)
	for id in PackFx.shared_def().ids:
		assert_false(PackFx.is_warmed(id), "%s not drawn" % id)
	await wait_process_frames(PackFxSessionWarm.STEP_FRAMES + 2)
	assert_false(w.is_processing(), "then it stops")


## v0.10.5 (DRAW_CALLS.md): once every id is warmed the viewport stops rendering its empty world.
func test_the_viewport_stops_once_everything_is_warmed() -> void:
	var w := PackFxSessionWarm.new()
	add_child_autofree(w)
	assert_eq(w._viewport.render_target_update_mode, SubViewport.UPDATE_ALWAYS)
	w._todo.clear()
	await wait_process_frames(PackFxSessionWarm.STEP_FRAMES + 2)
	assert_true(w.done())
	assert_eq(w._viewport.render_target_update_mode, SubViewport.UPDATE_DISABLED)
	assert_eq(
		w.is_processing(), PackFx.requests_queued(), "it goes on only to read the queued scenes"
	)


func test_a_scene_kept_for_the_session_is_the_same_resource() -> void:
	PackFx.request_scenes()
	var fx := PackFx.new()
	add_child_autofree(fx)
	var id := fx.warm_ids()[0]
	for i in 600:
		if PackFx.scenes_ready(id):
			break
		PackFx.pump_requests()
		await wait_process_frames(1)
	assert_true(PackFx.scenes_ready(id))
	assert_not_null(fx.spawn(id, Vector3.ZERO))
	var def := PackFx.shared_def()
	var path: String = def.scenes[def.row(id)]
	assert_same(PackFx._scene(path), PackFx._scene(path), "read once")


## The title splash's pacing: after a slow frame (the last batch still compiling) nothing new starts and the batch
## halves; after a quick one a batch starts and the next doubles.
func test_a_slow_frame_holds_the_next_batch() -> void:
	var w := PackFxSessionWarm.new()
	add_child_autofree(w)
	w.set_process(false)
	w._batch = PackFxSessionWarm.BATCH_MAX
	var left := w._todo.size()
	w._last_us = Time.get_ticks_usec() - int(PackFxSessionWarm.SLOW_MS * 4000.0)
	w._process(0.0)
	assert_eq(w._held, 1, "a slow frame holds")
	assert_eq(w._batch, PackFxSessionWarm.BATCH_MAX / 2, "and halves the batch")
	assert_eq(w._todo.size(), left, "nothing new started")
	w._last_us = Time.get_ticks_usec()
	w._process(0.0)
	assert_eq(w._held, 0)
	assert_eq(w._batch, PackFxSessionWarm.BATCH_MAX, "a quick frame doubles it")


func test_hidden_preparation_counts_as_warm_only_after_the_real_draw() -> void:
	var w := PackFxSessionWarm.new()
	add_child_autofree(w)
	w.set_process(false)
	var id := w.fx.warm_ids()[0]
	for k in 1000:
		if PackFx.scenes_ready(id):
			break
		PackFx.pump_requests()
		await wait_process_frames(1)
	assert_true(PackFx.scenes_ready(id))
	w.fx.hide()
	w.fx.warm(id, false)
	assert_false(PackFx.is_warmed(id))
	assert_has(w.fx.pending_warm_ids(), id)
	await wait_process_frames(PackFx.WARM_FRAMES + 1)
	w.fx.show()
	w.fx.warm(id)
	assert_true(PackFx.is_warmed(id))
	assert_does_not_have(w.fx.pending_warm_ids(), id)


func test_a_30_fps_cap_does_not_hold_every_title_batch() -> void:
	var previous := Engine.max_fps
	Engine.max_fps = 30
	var w := PackFxSessionWarm.new()
	add_child_autofree(w)
	w.set_process(false)
	w._last_us = Time.get_ticks_usec() - 33333
	w._process(0.0)
	Engine.max_fps = previous
	assert_eq(w._held, 0)
	assert_eq(w._batch, 2)


## BootSplash reads boot_warm_progress(): under 1 while ids or scene reads are left, 1 when nothing is.
func test_its_progress_for_the_title() -> void:
	var w := PackFxSessionWarm.new()
	add_child_autofree(w)
	w.set_process(false)
	assert_true(w.is_in_group(PackFxSessionWarm.BOOT_GROUP), "the title waits for it")
	assert_lt(w.boot_warm_progress(), 1.0)
	var half: Array[StringName] = w._todo.slice(0, w._todo.size() / 2)
	w._todo = half
	assert_lt(w.boot_warm_progress(), 1.0)
	w._todo.clear()
	PackFx._queued.clear()
	assert_eq(w.boot_warm_progress(), 1.0)
