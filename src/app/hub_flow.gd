class_name HubFlow
extends RefCounted
## How Main opens the hub, from Play, the end panel or the pause menu. A
## station's interact opens its panel (open_station; Back returns to the hub). It reads the profile, never the run's
## save. Kept apart from Main (its file stays under the length cap), like TrainingFlow.


## Tools and direct callers can still build the same jobs in one call.
static func open(main: Main) -> void:
	_leave(main)
	_plan(main, main._content()).run_all()
	main.loads.cover.unveil(Main.FADE_SECONDS)


## Play and return from a run. CoverLoads owns both the cover and its fade.
static func open_async(main: Main) -> void:
	_leave(main)
	var repo := await main._load_content()
	await main.loads.build_view(main.get_tree(), _plan(main, repo))


static func _leave(main: Main) -> void:
	main.saves.close()
	main.challenges.leave(main)
	main._end_stage()
	main._end_hub(true)
	main._set_menu(null)


## A first launch already has the full title cover up. Use it to draw the
## real hall once, then park the session until Play. No controls or rewards
## are wired here. A later launch can build it under the Play cover instead.
static func prepare(main: Main) -> void:
	var loads := main.loads
	loads.preparing_hall = true
	var repo := await main._load_content()
	var q := ViewBuildQueue.new()
	var hub := _build(main, repo, q, true)
	if DisplayServer.get_name() != "headless":
		const ROSTER := Main.CharacterFlow.Roster
		q.add(
			"title_portraits",
			hub.portal_actors.rehearse.bind(
				q, hub, ROSTER.portal_defs(repo), ROSTER.locks(main.profile), hub.look()
			)
		)
		q.add("title_ui", _warm_ui.bind(q, hub, loads.cover))
	q.add("park_hall", hub.park)
	await loads.build_view(main.get_tree(), q)
	loads.prepared_hall = hub
	loads.preparing_hall = false


## Draw a tiny sample of the two canvas materials under the opaque title.
## The actual cover remains hidden and still, with no pending fade.
static func _warm_ui(q: ViewBuildQueue, hub: HubSession, cover: LoadingCover) -> void:
	var sample := ColorRect.new()
	sample.size = Vector2(4, 4)
	sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sample.material = cover.fill.material
	var backdrop := MenuBackdrop.new()
	backdrop.own_scene = true
	backdrop.astral = true
	sample.add_child(backdrop)
	backdrop.hide()
	q.add_next_draw("title_cover", hub.add_child.bind(sample), true)
	q.add_next_draw("title_backdrop", backdrop.show, true)
	q.add_next("title_cleanup", sample.queue_free)
	# Wispwood and the other ungraded moods use a second glow/tonemap path.
	# Exercise it under the title, restoring the Hall's exact colour curve.
	var env := hub.view.stage.environment
	if env.adjustment_color_correction != null:
		var curve := env.adjustment_color_correction
		q.add_next_draw("title_glow", env.set.bind(&"adjustment_color_correction", null), true)
		q.add_next("title_grade", env.set.bind(&"adjustment_color_correction", curve))


static func _build(
	main: Main, repo: ContentRepository, q: ViewBuildQueue, prepare_only: bool
) -> HubSession:
	var hub := HubSession.new()
	hub.process_mode = Node.PROCESS_MODE_DISABLED
	main.add_child(hub)
	var stores := [main.codex, main.achievements, main.codex_catalog(repo)]
	hub.queue_setup(q, repo, main.profile, stores, main.ui, prepare_only)
	q.add_render("portal_actors", hub.portal_actors.prepare)
	for i in RobePreview.Heroes.LINEUP.size():
		q.add("portal_viewport", hub.portal_actors.stage.bind(i))
	return hub


static func _plan(main: Main, repo: ContentRepository) -> ViewBuildQueue:
	var q := ViewBuildQueue.new()
	var hub := main.loads.prepared_hall
	if (
		hub != null
		and hub.repo == repo
		and hub.profile == main.profile
		and hub.matches_visit(main.codex_catalog(repo))
	):
		main.loads.prepared_hall = null
		q.add("hub_resume", hub.resume_view)
		var stores := [main.codex, main.achievements, main.codex_catalog(repo)]
		hub.queue_controls(q, stores, Node.PROCESS_MODE_DISABLED)
	else:
		main.loads.drop_hall(main.get_tree())
		hub = _build(main, repo, q, false)
	q.add("hub_live", _activate.bind(main, hub))
	return q


## Publish the session only once its HUD, driver, world and all stations exist.
static func _activate(main: Main, hub: HubSession) -> void:
	main.hub = hub
	hub.station_used.connect(open_station.bind(main))
	hub.archive_changed.connect(MetaHooks.archive_reward.bind(main, hub.view.hero))
	# A complete archive can unlock an achievement on entry. Reuse this
	# visit's repository so the reward never starts a second content load.
	main._achievements_book(hub.repo)
	MetaHooks.archive_reward(main, hub.view.hero)
	hub.options_requested.connect(main.show_options.bind(hub.open_pause))
	hub.main_menu_requested.connect(main.show_main_menu)
	hub.cue_requested.connect(main.audio.play)  # The Runic Stone's hum
	hub.training_requested.connect(TrainingFlow.enter.bind(main))  # The south door
	hub.trials_requested.connect(_enter_trials.bind(main))
	main.audio.set_ambience(HubSession.BIOME)
	main.audio.music.menu()
	hub.present_returns(main.loads.cover)
	hub.process_mode = Node.PROCESS_MODE_INHERIT


static func _enter_trials(main: Main) -> void:
	if main.hub == null or main.loads.busy():
		return
	main.hub.set_held(true)
	main.loads.behind(main.get_tree(), main.ui, _open_trials.bind(main), Main.FADE_SECONDS)


static func _open_trials(main: Main) -> void:
	var repo := main.hub.repo
	main._end_hub()
	main._set_menu(null)
	main._end_stage()
	var session := preload("the_trials/trial_session.gd").new()
	session.embedded = true
	main.trials = session
	main.add_child(session)
	session.leave_requested.connect(main._show_hub)
	await session.start(repo, main.profile, main.audio, main.loads)


## A station was used: the Portal Machine's build pick, or the Rune Archive's Codex (on its collectibles).
static func open_station(_id: StringName, panel: StringName, main: Main) -> void:
	match panel:
		&"portal":
			main.show_build_picker()
		&"achievements":
			main.challenges.open(main)
		&"codex":
			main.show_codex(CodexView.page_of(panel))
