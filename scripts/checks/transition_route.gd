extends Node
## Time actual rendered frames from the title through Play, the portal and
## each requested floor. Use a disposable user directory for the cache.
## -- --seed=12151695 [--floors=3] [--trace=D:/.../report.json]
## Drives gameplay through the UI and real boss portals. The standard test
## uses an in-memory profile. --character-playtest uses the launcher's profile
## in the test directory. Neither path should point to the player's APPDATA.
var main: Main
var label := ""
var last := 0
var rows: Array = []
var trace := ""
var report := {}
var count := 3
var hero := &"gun"
var last_spin := -1.0
var previous := ""
var draw_start := 0
var draw_end := 0
var breakdown := false
var captures := ""
var close_at := ""
var close_sent := false
var record_boost := false
var pipeline_counts := PackedInt32Array([0, 0, 0, 0, 0])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("ROUTE release=", OS.has_feature("release"))
	ProfileStore.use_shared(ProfileStore.new(""))
	RunSaveStore.use_shared(RunSaveStore.new(""))
	# The normal timing route has a blank in-memory profile, skipping first-run graphics.
	record_boost = (
		OS.get_environment("ZERO_DEPTH_RECORD_SHADERS") == "1"
		and OS.get_cmdline_user_args().has("--boost-graphics")
	)
	if record_boost:
		GameSettings._first_look(ProfileStore.shared(), true)
	ViewBuildQueue.probe = true
	CoverLoads.probe = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			captures = arg.trim_prefix("--screenshots=")
		if arg.begins_with("--close-at="):
			close_at = arg.trim_prefix("--close-at=")
		if arg.begins_with("--cap="):
			var limit := arg.trim_prefix("--cap=")
			if limit in ["30", "60", "120", "144"]:
				GameSettings.set_value(ProfileStore.shared(), "frame_cap", limit)
		if arg.begins_with("--floors="):
			count = clampi(int(arg.trim_prefix("--floors=")), 0, 6)
		if arg.begins_with("--hero="):
			hero = StringName(arg.trim_prefix("--hero="))
		if arg.begins_with("--trace="):
			trace = arg.trim_prefix("--trace=")
	if hero == &"blade":
		SwordLock.grant(ProfileStore.shared())
	elif hero != &"gun":
		if not Main.CharacterFlow.Roster.enabled(hero):
			push_error("Unknown benchmark character")
			get_tree().quit(2)
			return
		Main.CharacterFlow.Roster.grant(ProfileStore.shared(), hero)
	breakdown = "--breakdown" in OS.get_cmdline_user_args()
	if breakdown:
		RenderingServer.frame_pre_draw.connect(func() -> void: draw_start = Time.get_ticks_usec())
		RenderingServer.frame_post_draw.connect(func() -> void: draw_end = Time.get_ticks_usec())
	_start.call_deferred()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if not label.is_empty():
		var took := (now - last) * .001
		var frame := Engine.get_process_frames()
		var info := ""
		if frame - ViewBuildQueue.probe_frame <= 1:
			info = ",".join(ViewBuildQueue.probe_jobs)
		if frame - CoverLoads.probe_free_frame <= 1:
			info += " free:%.2f" % CoverLoads.probe_free_ms
		var cover := 0
		var frozen := false
		if close_at == "boot" and main == null and get_tree().current_scene is Main:
			main = get_tree().current_scene
		if main != null:
			var c := main.loads.cover
			cover = c.phase
			if (
				not close_sent
				and close_at == label
				and (main.loads.busy() or main.loads.get("preparing_hall") == true)
				and "wait:" in info
			):
				close_sent = true
				print("CLOSE REQUEST ", label, " ", info)
				var close_time := Time.get_ticks_msec()
				main.tree_exiting.connect(
					func() -> void: print("CLOSED IN ", Time.get_ticks_msec() - close_time, " ms")
				)
				main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
			frozen = c.shut() and last_spin >= 0.0 and last_spin == c._spin
			last_spin = c._spin if c.shut() else -1.0
		rows.append(
			[
				took,
				info,
				cover,
				frozen,
				previous,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
			]
		)
		if breakdown:
			_measure_draw(took, info)
		previous = info
	last = now


func _measure_draw(took: float, info: String) -> void:
	if "wait:hub_surfaces" in info and (previous != info or rows.size() % 144 == 0):
		print("HALL WORKERS effects waiting=", PackFx._queued.size())
	var counts := PackedInt32Array()
	var diff := PackedInt32Array()
	for k in [
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
	]:
		counts.append(RenderingServer.get_rendering_info(k))
		diff.append(counts[-1] - pipeline_counts[diff.size()])
	pipeline_counts = counts
	if took > 30.0:
		print(
			(
				"DRAW %s@%d %.1f pre=%.1f draw=%.1f pipes=%s %s"
				% [
					label,
					rows.size() - 1,
					took,
					maxi(0, draw_start - last) * .001,
					(draw_end - draw_start) * .001,
					diff,
					info.right(48)
				]
			)
		)


func _begin(name: String) -> void:
	label = name
	rows = []
	last = Time.get_ticks_usec()
	last_spin = -1.0
	previous = ""
	print("BEGIN ", label)


func _finish() -> void:
	var tt := 0.0
	var slow := 0
	var frozen := 0
	var over := 0
	var values: Array[float] = []
	for row: Array in rows:
		tt += row[0]
		values.append(row[0])
		over += int(row[0] > 33.333)
		slow += int(row[0] > 50.0)
		frozen += int(row[3])
	values.sort()
	var n := values.size()
	print(
		(
			"RESULT %s frames=%d total_ms=%d med=%.2f p95=%.2f p99=%.2f max=%.2f >33=%d >50=%d still=%d"
			% [
				label,
				n,
				tt,
				values[n / 2],
				values[floori(n * .95)],
				values[floori(n * .99)],
				values[-1],
				over,
				slow,
				frozen
			]
		)
	)
	var phases := main.loads.phases.duplicate() if main != null else {}
	report[label] = {"frames": rows, "phases": phases}
	var ranked := rows.duplicate()
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in mini(9, n):
		if ranked[i][0] > 18:
			print(
				(
					"  %.2fms phase=%d %s prev=%s"
					% [ranked[i][0], ranked[i][2], ranked[i][1], ranked[i][4]]
				)
			)
	if not trace.is_empty():
		var f := FileAccess.open(trace, FileAccess.WRITE)
		f.store_string(JSON.stringify(report))
		f.close()
	label = ""


func _frames(n: int) -> void:
	for j in n:
		await get_tree().process_frame


## Optional visual checks deliberately run outside the timed interval.
func _capture(area: String) -> void:
	if captures.is_empty():
		return
	await RenderingServer.frame_post_draw
	var filename := captures.path_join(area + ".png")
	var err := get_tree().root.get_texture().get_image().save_png(filename)
	if err != OK:
		push_error("%s: %s" % [filename, error_string(err)])


func _start() -> void:
	print(
		"DEVICE ",
		RenderingServer.get_video_adapter_name(),
		" ",
		RenderingServer.get_current_rendering_method()
	)
	_begin("boot")
	while get_tree().current_scene == null:
		await get_tree().process_frame
	var boot := get_tree().current_scene
	if not boot is BootSplash:
		push_error("Expected the real boot scene")
		get_tree().quit(4)
		return
	while is_instance_valid(boot) and boot.is_processing_input():
		await get_tree().process_frame
	main = get_tree().current_scene as Main
	_finish()
	print("SIZE ", get_tree().root.size, " seed=", main._stage_seed)
	if record_boost:
		print("BOOST TAA ", get_tree().root.use_taa)
	await _frames(3)
	_begin("hall")
	(main._menu as MainMenu).play_pressed.emit()
	while main.loads.busy() or main.loads.cover.showing() or main.hub == null:
		await get_tree().process_frame
	await _frames(36)
	_finish()
	await _capture("hall")
	if count > 0:
		_begin("roster")
		main.show_build_picker()
		await _frames(30)
		_finish()
		if not captures.is_empty() or "--reopen" in OS.get_cmdline_user_args():
			await _frames(100)
			await _capture("roster")
		if "--reopen" in OS.get_cmdline_user_args():
			(main._menu as BuildPicker).back_pressed.emit()
			await _frames(12)
			_begin("reopen")
			main.show_build_picker()
			await _frames(30)
			_finish()
		_begin("first")
		(main._menu as BuildPicker).picked.emit(hero)
		await _ready_floor(1)
		for index in range(2, count + 1):
			await _gate(index)
	if close_sent:
		# The close handler must drive shutdown after its worker handoff. The
		# benchmark itself must never free Main while the boot worker runs.
		await get_tree().create_timer(45.0).timeout
		push_error("Close did not reach shutdown")
		get_tree().quit(3)
		return
	while not ViewWarmup.common_done():
		await get_tree().process_frame
	await _frames(8)
	main.queue_free()
	await _frames(4)
	WorldViewRoot.drop_prebuilt()
	BossPieceModels.clear_cache()
	await _frames(3)
	if record_boost:
		# Let the recording viewport release temporal history and finish any
		# pending Vulkan work after removing the last world.
		get_tree().root.use_taa = false
		await _frames(24)
		RenderingServer.force_sync()
	print("TRACE DONE")
	get_tree().quit()


func _ready_floor(index: int) -> void:
	while (
		main.view == null
		or main.run.floor_index != mini(5, index)
		or main.run.final_fight != (index == 6)
		or main.loads.busy()
		or main.loads.cover.showing()
	):
		await get_tree().process_frame
	await _frames(40)
	_finish()
	print("FLOOR ", index, " ", main.view.stage.prop_style)
	if not captures.is_empty():
		while main.driver.reader.arriving():
			await get_tree().process_frame
		await _frames(12)
		await _capture("floor%d" % index)


func _put(p: Vector2) -> void:
	var world := main.driver.world
	world.actors.set_pos(0, p)
	world.vel = Vector2.ZERO
	main.view.rig.snap_to(SimPlane.to_3d(p))


func _gate(index: int) -> void:
	while main.driver.reader.arriving():
		await get_tree().process_frame
	var w := main.driver.world
	w.actors.invuln[0] = 1 << 24
	var floor := w.floor_layout
	_put(floor.boss_door_inside(2.5))
	await _frames(64)
	var i := w.actors.index_of(w.boss_id)
	if i >= 0:
		w.actors.invuln[i] = 0
		Damage.hit(w, i, 999999, 0, 0, w.take_root(), 0, w.actors.pos(i), w.actors.pos(i))
	await _frames(70)
	# Crossing the portal while it forms would leave the player underneath
	# it. Wait outside the mouth until the final camera returns control.
	if w.boss_flow.ascension:
		while w.boss_flow.opened_tick < 0 or w.boss_flow.reveal_tick >= 0:
			await get_tree().process_frame
	_begin("gate_%d" % index)
	_put(floor.portal_pos + Kin.dir(floor.portal_angle) * (FloorLayout.GATE_HALF_DEPTH + 0.6))
	await _ready_floor(index)
