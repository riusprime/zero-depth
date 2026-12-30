extends GutTest
## Archive finds are saved at pickup. The hall only owns acknowledgement and presentation.

const Ledger := preload("res://src/application/hall_runes.gd")

var _repo := SharedContent.repo()
var _defs: Array[CollectibleDefinition] = CollectibleBook.defs(_repo)
var _motion := false


class CountingProfile:
	extends ProfileStore
	var writes := 0
	var ok := true

	func save_file() -> bool:
		writes += 1
		return ok


func before_all() -> void:
	InputDefaults.apply()


func before_each() -> void:
	_motion = ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false


func after_each() -> void:
	ViewPrefs.reduced_motion = _motion


func _find(profile: ProfileStore, number: int, from_run := true) -> void:
	var id := _defs[number].id
	assert_true(CollectibleBook.record(profile, id, 177))
	assert_true(Ledger.record(profile, _defs, id, from_run))


func _pending(profile: ProfileStore) -> Array[Dictionary]:
	return Ledger.pending(profile, _defs, _defs.size())


func _session(profile: ProfileStore, cover: LoadingCover = null) -> HubSession:
	var session := HubSession.new()
	var ui := CanvasLayer.new()
	add_child_autofree(session)
	add_child_autofree(ui)
	var stores := [
		CodexStore.new(profile), AchievementStore.new(profile), CodexCatalog.build(_repo)
	]
	if cover == null:
		session.setup(_repo, profile, stores, ui)
		return session
	var q := ViewBuildQueue.new()
	session.queue_setup(q, _repo, profile, stores, ui, true)
	q.run_all()
	session.park()
	assert_null(session.reveal, "a title preload never acknowledges a return")
	assert_null(session.hud)
	assert_false(session.can_process())
	session.resume_view()
	var controls := ViewBuildQueue.new()
	session.queue_controls(controls, stores, Node.PROCESS_MODE_INHERIT)
	controls.run_all()
	session.present_returns(cover)
	return session


func test_run_find_before_a_view_still_banks_once_and_cannot_reappear() -> void:
	var p := CountingProfile.new("unused")
	var main: Main = autofree(Main.new())
	main.profile = p
	main.tuning = DevTuning.new()
	main.achievements = AchievementStore.new(p)
	main.codex = CodexStore.new(p)
	main.codex_catalog(_repo)
	main.driver = autofree(SimDriver.new())
	main.run = SaveLab.run_state(7, 3, &"blade", Routes.Route.DEEP, _repo)
	main.run.fragment_table = MetaProgress.compile_table(_repo)
	var w := SaveLab.build_floor(main.run, &"", _repo)
	main.driver.setup(w)
	assert_null(main.view)
	var eye := w.collect.ids.find("violet_eye")
	assert_gte(eye, 0)
	if eye < 0:
		return
	w.boss_flow.arrive_left = 0
	Collectibles.advance(w)
	assert_gte(w.collect.shown_tick[eye], 0)
	w.actors.set_pos(0, w.collect.pos[eye])
	Collectibles.advance(w)
	assert_gte(w.collect.taken_tick[eye], 0)
	var before := main.run.fragments_done
	MetaHooks.bank_finds(main)
	MetaHooks.bank_finds(main)
	assert_true(CollectibleBook.found(p, &"violet_eye"))
	assert_eq(main.run.collected_run.count(&"violet_eye"), 1)
	assert_eq(main.run.collected.count(&"violet_eye"), 1)
	assert_eq(main.run.fragments_done, before + main.run.fragment_table.collectible)
	assert_eq(main.achievements.stat(&"archive:secrets"), 1)
	assert_eq(main.toast.current_id(), &"violet_eye")
	assert_eq(_pending(p).size(), 1)
	assert_eq(p.writes, 1)
	var next := SaveLab.build_floor(main.run, &"", _repo)
	assert_true(next.collect == null or not next.collect.ids.has("violet_eye"))


func test_legacy_and_in_hall_discoveries_do_not_pause_or_replay() -> void:
	var p := CountingProfile.new("unused")
	assert_true(CollectibleBook.record(p, _defs[10].id, 8))
	assert_true(_pending(p).is_empty())
	assert_false(p.data.has(Ledger.SECTION))
	_find(p, 3, false)
	var session := _session(p)
	assert_null(session.reveal)
	assert_false(session.driver.paused)
	assert_true(session.view.rune_lit(0))
	assert_true(session.view.rune_lit(1))
	assert_false(session.view.rune_lit(2))
	assert_eq(p.writes, 0)
	_find(p, 1)
	assert_eq(_pending(p)[0].slot, 2)
	assert_eq(_pending(p)[0].id, _defs[1].id)


func test_duplicates_unknowns_and_a_later_batch_cannot_light_other_sockets() -> void:
	var p := CountingProfile.new("unused")
	_find(p, 5)
	_find(p, 3)
	assert_false(CollectibleBook.record(p, _defs[5].id, 200))
	assert_false(Ledger.record(p, _defs, _defs[5].id, true))
	assert_false(Ledger.record(p, _defs, &"unavailable", true))
	var ledger := p.section(Ledger.SECTION)
	ledger.pending.append_array([String(_defs[3].id), "unknown", 17, null, String(_defs[9].id)])
	var batch := _pending(p)
	assert_eq(batch.size(), 2)
	assert_eq(batch[0].id, _defs[5].id)
	assert_eq(batch[1].id, _defs[3].id)
	assert_eq(batch[1].name_key, _defs[3].name_key)
	assert_eq(batch[1].color, _defs[3].color)
	assert_eq(Ledger.pending(p, _defs, 1).size(), 1)
	_find(p, 4)
	assert_true(Ledger.acknowledge(p, batch))
	assert_eq(_pending(p).size(), 1)
	assert_eq(_pending(p)[0].id, _defs[4].id)
	assert_false(Ledger.acknowledge(p, batch))
	assert_eq(p.writes, 1)
	ledger.pending = "broken"
	assert_true(_pending(p).is_empty())


func test_interruption_and_reload_keep_real_ids_and_order_until_accepted() -> void:
	var path := "user://test_hall_return_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var p := ProfileStore.new(path)
	for i: int in [8, 2, 4]:
		_find(p, i)
	assert_true(p.save_file())
	var session := _session(p)
	for frame in 5:
		session._process(0.1)
	assert_eq(session.reveal.revealed, 1)
	session.queue_free()
	await get_tree().process_frame
	var reloaded := ProfileStore.open(path)
	var batch := _pending(reloaded)
	assert_eq(batch.size(), 3)
	assert_eq(batch[0].id, _defs[8].id)
	assert_eq(batch[1].id, _defs[2].id)
	assert_eq(batch[2].id, _defs[4].id)
	assert_true(Ledger.acknowledge(reloaded, batch))
	var saved := ProfileStore.open(path)
	assert_true(_pending(saved).is_empty())
	assert_eq(CollectibleBook.count(saved), 3)
	assert_eq(int(saved.section(CollectibleBook.SECTION)[String(_defs[8].id)]), 177)
	assert_eq(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)), OK)


func test_skip_under_a_single_key_lights_everything_once_and_restores_input() -> void:
	var p := CountingProfile.new("unused")
	for i: int in [0, 7, 4, 9]:
		_find(p, i)
	var progress := p.section("progress").duplicate(true)
	var session := _session(p)
	var start := session.reveal._position
	var target := session.reveal._target
	var pitch := session.reveal._pitch
	var size := session.reveal._size
	assert_true(session.driver.paused)
	assert_ne(session.view.rig.position, start)
	assert_false(session.view.rune_lit(0))
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	session._unhandled_input(event)
	assert_null(session.reveal)
	assert_false(session.driver.paused)
	assert_null(session.overlay)
	assert_eq(session.view.rig.position, start)
	assert_eq(session.view.rig.target, target)
	assert_eq(session.view.rig.pitch_deg, pitch)
	assert_almost_eq(session.view.rig.camera.size, size, 0.0001)
	for i in session.view.runes.size():
		assert_eq(session.view.rune_lit(i), i < 4)
	assert_true(session.hud.prompt_text().is_empty())
	assert_true(_pending(p).is_empty())
	assert_eq(p.section("progress"), progress)
	session.finish_reveal()
	session.present_returns()
	assert_null(session.reveal)
	assert_eq(p.writes, 1)


func test_prepared_hall_waits_until_uncovered_and_old_runes_stay_dim() -> void:
	var p := CountingProfile.new("unused")
	_find(p, 9, false)
	_find(p, 1)
	var cover := LoadingCover.new()
	add_child_autofree(cover)
	cover.cover_now()
	var session := _session(p, cover)
	var notes: Array[StringName] = []
	session.cue_requested.connect(
		func(id: StringName, _pos: Variant, _pitch: float) -> void: notes.append(id)
	)
	for i in 12:
		session._process(0.1)
	assert_true(notes.is_empty())
	assert_eq(session.reveal.elapsed, 0.0)
	assert_eq(session.driver.reader.tick(), 0)
	assert_true(session.view.rune_lit(0))
	assert_false(session.view.rune_lit(1))
	assert_eq(p.writes, 0)
	cover.unveil(0.08)
	for i in 15:
		cover._process(0.1)
	session.set_held(true)
	session._process(0.1)
	assert_eq(session.reveal.elapsed, 0.0)
	session.set_held(false)
	for i in 5:
		session._process(0.1)
	assert_eq(notes.size(), 1)
	assert_eq(notes[0], &"shard_collect")
	assert_eq(session.hud.station_name(), tr(_defs[1].name_key))
	assert_true(session.view.rune_lit(1))
	var old: OmniLight3D = session.view.rune_glows[0].light
	var current: OmniLight3D = session.view.rune_glows[1].light
	assert_lt(old.light_energy, current.light_energy * 0.25)
	assert_gt(session.reveal._sparks.multimesh.visible_instance_count, 0)
	for i in 15:
		session._process(0.1)
	assert_null(session.reveal)
	assert_eq(current.light_energy, old.light_energy)
	assert_false(session.driver.paused)
	assert_eq(p.writes, 1)


func test_full_ring_lights_in_order_with_a_short_distinct_note_per_id() -> void:
	var p := CountingProfile.new("unused")
	for i in _defs.size():
		_find(p, _defs.size() - i - 1)
	var session := _session(p)
	# A full archive may separately unlock and persist a line on the Runic Stone at setup.
	var setup_writes := p.writes
	var order := []
	session.reveal.struck.connect(
		func(id: StringName, slot: int, pitch: float) -> void: order.append([id, slot, pitch])
	)
	for frame in 48:
		session._process(0.1)
		if session.reveal != null:
			assert_lte(session.reveal._sparks.multimesh.visible_instance_count, 96)
	assert_null(session.reveal)
	assert_eq(order.size(), _defs.size())
	for i in order.size():
		assert_eq(order[i][0], _defs[_defs.size() - i - 1].id)
		assert_eq(order[i][1], i)
		assert_true(session.view.rune_lit(i))
		if i > 0:
			assert_ne(order[i][2], order[i - 1][2])
	assert_false(session.driver.paused)
	assert_eq(p.writes, setup_writes + 1)


func test_reduced_motion_and_failed_acknowledgement_allow_another_visit() -> void:
	ViewPrefs.reduced_motion = true
	var p := CountingProfile.new("unused")
	p.ok = false
	_find(p, 6)
	var session := _session(p)
	var start := session.view.rig.position
	assert_null(session.reveal._sparks)
	for i in 8:
		session._process(0.1)
	assert_eq(session.view.rig.position, start)
	for i in 7:
		session._process(0.1)
	assert_null(session.reveal)
	assert_false(session.driver.paused)
	assert_eq(_pending(p).size(), 1)
	assert_eq(p.writes, 1)
	p.ok = true
	session.present_returns()
	assert_not_null(session.reveal)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	session._unhandled_input(click)
	assert_true(_pending(p).is_empty())
	assert_eq(p.writes, 2)
