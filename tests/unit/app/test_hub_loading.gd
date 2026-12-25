extends GutTest
## Exercise the same worker, ordered station builds and delayed input as Play,
## forcing a frame break even between the fastest two jobs.


func test_resume_does_not_spend_game_ticks_on_first_draws() -> void:
	var loads := CoverLoads.new()
	var driver := SimDriver.new()
	var world := World.new(790, PlayerTable.starting_values())
	world.tick = 100
	driver.setup(world)
	add_child_autofree(loads.cover)
	add_child_autofree(driver)
	loads.cover.cover_now()
	assert_true(driver.is_physics_processing())
	var start := Engine.get_process_frames()
	await loads.finish_view(get_tree(), driver, 0.45, 0.55)
	assert_gte(Engine.get_process_frames() - start, ShaderWarmup.FRAMES)
	assert_eq(world.tick, 100)
	assert_true(driver.is_physics_processing())
	assert_true(loads.phases.has("first_draws"))
	assert_true(loads.cover.showing())
	assert_false(loads.cover.is_covered())
	driver.set_physics_process(false)
	await loads.finish_view(get_tree(), driver, 0.45, 0.55)
	assert_false(driver.is_physics_processing())


func test_hall_builds_under_cover_without_advancing_or_accepting_input() -> void:
	var repo := SharedContent.repo()
	var ui := CanvasLayer.new()
	var session := HubSession.new()
	add_child_autofree(session)
	add_child_autofree(ui)
	var profile := ProfileStore.new("")
	var catalog := CodexCatalog.build(repo)
	var stores := [CodexStore.new(profile), AchievementStore.new(profile), catalog]
	var q := ViewBuildQueue.new()
	session.queue_setup(q, repo, profile, stores, ui)
	assert_null(session.driver)
	assert_false(session.can_process())
	var partial := false
	var advanced := false
	var before := Engine.get_process_frames()
	while not q.step(0.0):
		if session.driver != null:
			partial = true
			advanced = advanced or session.driver.can_process() or session.driver.reader.tick() != 0
		await get_tree().process_frame
	assert_gt(Engine.get_process_frames(), before)
	assert_true(partial)
	assert_false(advanced)
	assert_true(session.can_process())
	assert_true(session.player_input.can_process())
	assert_true(session.driver.input_source.is_valid())
	assert_eq(session.driver.reader.tick(), 0)
	assert_eq(session.driver.reader.player_pos(), session.layout.spawn())
	assert_false(session.view.gate_open())
	assert_eq(session.view.runes.size(), session.hub.rune_count)
	assert_eq(session.view.stations.size(), session.hub.stations.size() + 1)
	assert_not_null(session.view.plan.get_node_or_null("Masonry"))
	assert_not_null(session.view.plan.get_node_or_null("FootShadows"))
	assert_eq(session.hud.get_parent(), ui)
	for label in ["hub_resources", "hub_ground", "hub_hero", "hub_portal", "hub_input"]:
		assert_has(q.ms, label)
	for station in session.hub.stations:
		assert_has(session.view.stations, station.id)
		assert_has(q.ms, "hub_" + String(station.id))


func test_title_hall_is_inert_and_play_reuses_the_rendered_world() -> void:
	var play := E2e.new(self)
	play.real_start = true
	var main := await play.boot()
	var data := main.profile.data.duplicate(true)
	await HubFlow.prepare(main)
	var parked := main.loads.prepared_hall
	await play.frames(4)
	assert_false(main.loads.preparing_hall)
	assert_null(main.hub)
	assert_false(parked.can_process())
	assert_false(parked.driver.can_process())
	assert_eq(parked.driver.reader.tick(), 0)
	assert_null(parked.player_input)
	assert_null(parked.hud)
	assert_false(parked.view.is_visible_in_tree())
	if parked.view.stage.vignette != null:
		assert_false(parked.view.stage.vignette.is_visible_in_tree())
	assert_false(parked.view.rig.camera.is_current())
	assert_eq(main.profile.data, data, "warming the hall must not grant rewards")
	main._show_hub()
	await main.loads.finished
	assert_same(main.hub, parked)
	assert_null(main.loads.prepared_hall)
	assert_has(main.loads.phases, "view:hub_resume")
	assert_false(main.loads.phases.has("view:hub_resources"))
	assert_true(main.hub.can_process())
	assert_true(main.hub.player_input.can_process())
	assert_true(main.hub.hud.is_visible_in_tree())
	assert_true(main.hub.view.is_visible_in_tree())
	if main.hub.view.stage.vignette != null:
		assert_true(main.hub.view.stage.vignette.is_visible_in_tree())
	assert_true(main.hub.view.rig.camera.is_current())
	await play.frames(2)
	assert_gt(main.hub.driver.reader.tick(), 0)


func test_an_archive_change_at_the_title_rebuilds_the_hall_before_play() -> void:
	var play := E2e.new(self)
	play.real_start = true
	var main := await play.boot()
	await HubFlow.prepare(main)
	var parked := main.loads.prepared_hall
	var catalog := main.codex_catalog(parked.repo)
	for i in 12:
		main.profile.section("collectibles")[catalog.collectibles[i].id] = true
	assert_false(parked.matches_visit(catalog))
	main._show_hub()
	await main.loads.finished
	assert_null(main.loads.prepared_hall)
	assert_false(is_instance_valid(parked))
	assert_has(main.loads.phases, "view:hub_resources")
	assert_true(main.hub.view.gate_open())
	assert_true(main.hub.view.rune_lit(11))
	await play.frames(2)


func test_skip_the_hall_releases_the_parked_view_and_its_portraits() -> void:
	var play := E2e.new(self)
	play.real_start = true
	var main := await play.boot()
	await HubFlow.prepare(main)
	var parked := main.loads.prepared_hall
	var view := parked.view
	var portrait: Node = parked.portal_actors.portraits[0]
	main._end_hub()
	await play.frames(2)
	assert_null(main.hub)
	assert_null(main.loads.prepared_hall)
	assert_false(is_instance_valid(parked))
	assert_false(is_instance_valid(view))
	assert_false(is_instance_valid(portrait))


func test_budget_respects_a_low_cap_and_preserves_a_high_one() -> void:
	var old := Engine.max_fps
	for cap in [0, 144, 60, 30]:
		Engine.max_fps = cap
		assert_eq(CoverLoads.frame_budget(6.0), 12.0 if cap == 30 else 6.0)
		assert_eq(CoverLoads.frame_budget(2.5), 5.0 if cap == 30 else 2.5)
	Engine.max_fps = old


func test_covered_load_reuses_definitions_only_until_content_is_edited() -> void:
	var loads := CoverLoads.new()
	autofree(loads.cover)
	await loads.on_worker(get_tree(), loads.prefetch_content, "title_content")
	var initial := await loads.read_content(get_tree())
	assert_false(loads.phases.has("content"), "no second content read at Play")
	var fresh := await loads.read_content(get_tree())
	assert_same(initial, fresh)
	assert_true(fresh.current())
	var dev_before := ContentRepository._dev_edited
	ContentRepository.recheck()
	ContentRepository._dev_edited = dev_before
	assert_false(initial.current())
	var updated := await loads.read_content(get_tree())
	assert_not_same(initial, updated)
	assert_true(updated.current())
	assert_eq(initial.manifest_hash(), updated.manifest_hash())


func test_close_before_play_begins_leaves_the_cover_responsive_and_never_opens_a_hall() -> void:
	var loads := CoverLoads.new()
	var ui := CanvasLayer.new()
	add_child_autofree(ui)
	ui.add_child(loads.cover)
	var calls := []
	var job := func() -> void: calls.append("started")
	loads.behind(get_tree(), ui, job, 0.1, true)
	assert_true(loads.waiting)
	assert_true(loads.cover.shut())
	await loads.stop(get_tree())
	assert_false(loads.busy())
	loads.behind(get_tree(), ui, job, 0.1, true)
	assert_false(loads.busy())
	assert_eq(calls.size(), 0, "shutdown cancels pending and subsequent loads")


func test_portraits_follow_unlocks_across_reopening_and_release_with_the_session() -> void:
	var profile := ProfileStore.new("")
	var builds := Main.CharacterFlow.Roster.portal_defs(SharedContent.repo())
	var actors := BuildPicker.PortalActors.new()
	actors.prepare()
	for i in 4:
		actors.stage(i)
	var locks := Main.CharacterFlow.Roster.locks(profile)
	var first := BuildPicker.new(builds, &"gun", locks, {}, actors)
	add_child(first)
	var keeper = first.cards[1].get("figure")
	var summoner = first.cards[2].get("figure")
	assert_true(summoner.silhouette)
	actors.store(first)
	first.free()
	assert_eq(actors.portraits.size(), 4)
	var again := BuildPicker.new(builds, &"gun", {}, {}, actors)
	add_child(again)
	assert_same(again.cards[1].get("figure"), keeper)
	assert_same(again.cards[2].get("figure"), summoner)
	assert_false(summoner.silhouette)
	assert_eq(summoner._stars.size(), 35)
	actors.store(again)
	again.free()
	actors = null
	assert_false(is_instance_valid(keeper))
	assert_false(is_instance_valid(summoner))


func test_title_previews_detach_and_stay_alive_until_the_floor_has_rendered() -> void:
	var profile := ProfileStore.new("")
	const ROSTER := Main.CharacterFlow.Roster
	var hub := HubSession.new()
	hub.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(hub)
	hub.portal_actors.prepare()
	for i in 4:
		hub.portal_actors.stage(i)
	var q := ViewBuildQueue.new()
	var defs := ROSTER.portal_defs(SharedContent.repo())
	var locks := ROSTER.locks(profile)
	q.add("title_portraits", hub.portal_actors.rehearse.bind(q, hub, defs, locks, {}))
	while not q.step(0.0):
		await get_tree().process_frame
	var keeper: Node = hub.portal_actors.portraits[1]
	var summoner: Node = hub.portal_actors.portraits[2]
	assert_false(keeper.is_inside_tree())
	assert_false(summoner.is_inside_tree())
	assert_false(keeper.get("silhouette"))
	assert_true(summoner.get("silhouette"))
	var picker := BuildPicker.new(defs, &"gun", locks, {}, hub.portal_actors)
	add_child(picker)
	assert_same(picker.cards[1].get("figure"), keeper)
	hub.portal_actors.store(picker)
	picker.free()
	var loads := CoverLoads.new()
	autofree(loads.cover)
	var replace := func() -> void:
		loads.retire(get_tree(), hub)
		var stage := ViewBuildQueue.new()
		stage.add("first_draw", func() -> void: assert_true(is_instance_valid(keeper)))
		await loads.build_view(get_tree(), stage)
		assert_false(is_instance_valid(keeper))
	await loads._run(replace)
	assert_false(is_instance_valid(hub))
	assert_false(is_instance_valid(summoner))


func test_direct_setup_still_returns_a_complete_hall_with_current_profile() -> void:
	var repo := SharedContent.repo()
	var ui := CanvasLayer.new()
	var session := HubSession.new()
	add_child_autofree(session)
	add_child_autofree(ui)
	var profile := ProfileStore.new("")
	var catalog := CodexCatalog.build(repo)
	var stores := [CodexStore.new(profile), AchievementStore.new(profile), catalog]
	for i in 12:
		profile.section("collectibles")[catalog.collectibles[i].id] = true
	session.setup(repo, profile, stores, ui)
	assert_true(session.view.gate_open())
	assert_true(session.view.rune_lit(11))
	assert_false(session.view.rune_lit(12))
	assert_true(session.driver.can_process())
	assert_true(session.view.stations.has(HubLayout.MACHINE))
	assert_true(session.hud.is_inside_tree())
