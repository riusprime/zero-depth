extends SceneTree
## Run with a GPU and --disable-vsync --audio-driver Dummy. Pass optional
## biome names after -- to filter. Runs the campaign camera, simulation and
## effects, with the HUD hidden. No profile writes. Each row is a mean, median
## and 95th percentile over 240 frames after 90 frames of warmup.
## The synthetic stress wave adds 48 enemies to the live guardian encounter
## then positions the player and camera back at the large hall.
const IDS := [&"wispwood", &"belfry", &"hanging_market"]

var session: Main


func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	ProfileStore.use_shared(ProfileStore.new(""))
	RunSaveStore.use_shared(RunSaveStore.new(""))
	TranslationServer.set_locale("en")
	root.size = Vector2i(1920, 1080)

	session = Main.new()
	root.add_child(session)
	session._set_menu(null)
	session.toast.hold = func() -> bool: return true
	for child in session.get_children():
		if child is GameCursor:
			child.set_process(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	print(
		"SYSTEM ",
		RenderingServer.get_video_adapter_name(),
		" engine ",
		Engine.get_version_info()["string"],
		" res ",
		root.size,
		" effects ",
		ViewPrefs.effects_density,
		" shadows ",
		ViewPrefs.enemy_shadows,
		" VAT ",
		ViewPrefs.enemy_vat
	)
	var repo := ContentRepository.load_all()

	for id in IDS:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0 and not String(id) in args:
			continue
		var seed_value: int = [519, 537, 525][IDS.find(id)]
		var t0 := Time.get_ticks_usec()
		var plan := FloorPlan.new_run(Main.RUN_ID, seed_value, &"gun", false)
		plan.repo = repo
		plan.build()
		print("PLAN ", id, " ", (Time.get_ticks_usec() - t0) / 1000.0)
		session._adopt_run(plan)
		var nodes := session._floor_nodes(plan)
		print("NODES ", id, " ", (Time.get_ticks_usec() - t0) / 1000.0)
		(nodes.queue as ViewBuildQueue).run_all()
		session._floor_live(nodes)
		print("BUILD ", id, " ", (Time.get_ticks_usec() - t0) / 1000.0)
		print("RUN ", id, " ", seed_value)
		await measure(String(id))
		session._end_stage()
		await process_frame
	for file: String in AstralCardArt._asked.keys():
		AstralCardArt.icon(StringName(file.get_file().trim_prefix("icon_").get_basename()))
	session.queue_free()
	await process_frame
	WorldViewRoot.drop_prebuilt()
	BossPieceModels.clear_cache()
	await process_frame
	await process_frame
	quit()


func measure(id: String) -> void:
	var driver := session.driver
	driver.set_physics_process(false)
	driver.set_process(false)
	session.ui.hide()
	session.hints.hide()
	var w := driver.world
	var r := driver.reader
	var rig := session.view.rig
	while r.arriving():
		w.step(InputFrame.new())
		driver.ticked.emit()
	driver.frame_ticked.emit()
	var f := w.floor_layout
	var target: Vector2 = [
		Vector2(11.579, 8.864), Vector2(13.07789, -8.811), Vector2(33.585, 16.194)
	][IDS.find(StringName(id))]
	var room := f.rooms[f.landmark_room]
	var vp := root.get_viewport_rid()
	var centers := [
		target + Vector2(3.2, -4.8),
		f.rooms[f.boss_room].get_center() + Vector2(4, -2),
		room.get_center()
	]
	for k in centers.size():
		var p: Vector2 = centers[k]
		w.actors.set_pos(0, p)
		if k == 2:
			var ids := (
				[
					[
						WorldReader.KIND_ROOTBINDER,
						WorldReader.KIND_THORNBACK,
						WorldReader.KIND_BRIAR_CHARGER
					],
					[
						WorldReader.KIND_BELL_KEEPER,
						WorldReader.KIND_CHAIN_WRAITH,
						WorldReader.KIND_ECHO_WARDEN
					],
					[
						WorldReader.KIND_CARPET_RIDER,
						WorldReader.KIND_GLASSBLOWER,
						WorldReader.KIND_SLING_NEEDLE
					]
				][IDS.find(StringName(id))]
				as Array
			)
			for a in 48:
				var offset := Vector2.from_angle(a * TAU / 24.0) * (5.0 + floori(a / 24.0) * 2.5)
				w.add_enemy(ids[a % 3], p + offset)
		var frames := {
			"ms": [], "sim": [], "gpu": [], "cpu": [], "draws": [], "primitives": [], "actors": []
		}
		var last := Time.get_ticks_usec()
		for j in 330:
			var start := Time.get_ticks_usec()
			w.actors.invuln[0] = 90
			var motion := Vector2i(roundi(1000 * cos(j * 0.058)), roundi(1000 * sin(j * 0.058)))
			w.step(InputFrame.make(motion, (j * 17) % 4096, 950, 0, 0))
			var elapsed := Time.get_ticks_usec() - start
			driver.ticked.emit()
			driver.frame_ticked.emit()
			rig.snap_to(SimPlane.to_3d(w.player_pos(), 0.55))
			await process_frame
			var now := Time.get_ticks_usec()
			if j >= 90:
				frames.ms.append((now - last) / 1000.0)
				frames.sim.append(elapsed / 1000.0)
				frames.draws.append(
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				)
				frames.primitives.append(
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
				)
				frames.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
				frames.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				frames.actors.append(r.actor_count() - 1)
			last = now
		var results := {}
		for key in frames:
			var values: Array = frames[key]
			values.sort()
			results[key] = [
				snappedf(float(values.reduce(func(a, b): return a + b)) / values.size(), 0.001),
				snappedf(values[values.size() / 2], 0.001),
				snappedf(values[floori(values.size() * 0.95)], 0.001)
			]
		print("BENCH ", id, " ", ["landmark", "boss", "stress"][k], " ", JSON.stringify(results))
