extends GutTest
## The game's first scene (project.godot run/main_scene) is the title splash: the menu logo on the loading cover's
## ink, the same picture as the engine's boot splash (no Godot logo), while main.tscn loads on a loader thread so
## the window keeps drawing. Then Main goes in under it. A first launch (no marker of this build) holds the title, its
## thin bar filling (no text), until every warm-up job is done, then writes the marker; a later launch (the marker
## there) lifts as soon as the menu is ready, the jobs going on behind it. Either way the menu answers once it lifts.
## The effect warm-up draws its effects behind a first launch's title; a later launch's only reads their scenes
## behind the menu, and the first floor's load draws them under its cover before the cover lifts.

## Wall clock for main.tscn's load and for the title's own model job (headless, a busy machine).
const LOAD_MS := 180000
## The tests' own marker (the game's stays as the test machine's launches left it).
const MARKER := "user://test_boot_warm_marker.cfg"

var _marker_was := ""


## A warm-up job the test finishes by hand (BootSplash.WARM_GROUP).
class FakeJob:
	extends Node
	var progress := 0.0
	var can_reveal := true

	func boot_warm_finish() -> bool:
		return can_reveal

	func boot_warm_progress() -> float:
		return progress


func before_each() -> void:
	_marker_was = BootSplash.marker_path
	BootSplash.marker_path = MARKER
	DirAccess.remove_absolute(MARKER)
	PackFxSessionWarm.headless_too = true  # Main starts the effect warm-up as the game does
	PackFx._warmed.clear()


func after_each() -> void:
	BootSplash.marker_path = _marker_was
	DirAccess.remove_absolute(MARKER)
	PackFxSessionWarm.headless_too = false


func test_a_close_between_material_requests_releases_the_detached_menu() -> void:
	var splash := BootSplash.new()
	var menu := Main.new()
	menu.audio.prepare_streams()
	var bank := menu.audio._bank
	var loose: Array[WeakRef] = []
	for n: Node in [
		menu.ui,
		menu.fps_counter,
		menu.toast,
		menu.hints,
		menu.loads.cover,
		menu.audio,
		menu.audio._caption_layer,
		menu.audio._caption_label
	]:
		loose.append(weakref(n))
	splash._reading_scene = false
	splash._pending.append(menu)
	var calls := []
	splash._material_jobs.append(func() -> void: calls.append(1))
	splash._material_jobs.append(func() -> void: calls.append(2))
	splash._poll_load()
	assert_eq(calls, [1], "the second request waits for the next draw")
	assert_true(is_instance_valid(menu))
	splash._exit_tree()
	assert_false(is_instance_valid(menu))
	for ref in loose:
		assert_null(ref.get_ref(), "a detached node was left behind")
	assert_true(bank.all_loaded(), "every pending stream was collected")
	assert_true(splash._material_jobs.is_empty())
	assert_true(splash._pending.is_empty())
	assert_eq(calls, [1], "an interrupted preparation stays private")
	splash.free()


func test_the_settings_show_the_title_not_the_godot_logo() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://src/app/boot.tscn")
	var image: String = ProjectSettings.get_setting("application/boot_splash/image")
	assert_eq(
		image, "res://assets/ui/menu/boot_splash.png", "the title, not the engine's default logo"
	)
	assert_true(ResourceLoader.exists(image))
	assert_true(ProjectSettings.get_setting("application/boot_splash/show_image"))
	var bg: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	assert_true(bg.is_equal_approx(BootSplash.INK), "the loading cover's ink behind it")


func test_a_marker_of_another_build_is_a_cold_start() -> void:
	assert_false(BootSplash.is_warm_start(), "no marker: cold")
	var cfg := ConfigFile.new()
	cfg.set_value("boot", "build", BootSplash.build_id() + "|an older export")
	cfg.save(MARKER)
	assert_false(BootSplash.is_warm_start(), "an update or another export counts as cold")
	BootSplash.write_marker()
	assert_true(BootSplash.is_warm_start(), "this build's marker: warm")
	assert_string_contains(
		BootSplash.build_id(), str(ProjectSettings.get_setting("application/config/version"))
	)


func test_the_title_holds_until_the_warm_up_is_done_then_the_menu_answers() -> void:
	var job := _job()
	var leaver := _job()  # done, then freed before the title lifts: a job may leave on its own
	leaver.progress = 1.0
	var splash := await _boot()
	assert_not_null(splash, "the first scene is the splash")
	if splash == null or splash.main == null:
		return
	assert_false(splash.warm_start, "no marker: a first launch")
	var main := splash.main as Main
	var host := main.get_parent()
	assert_eq(
		host.get_child(host.get_child_count() - 1),
		splash,
		"the title is last: it hears input first"
	)
	assert_eq(splash.layer, BootSplash.LAYER, "drawn over everything")
	assert_eq(_texts(splash), 0, "no text on the title")
	assert_eq(
		PackFxSessionWarm.BOOT_GROUP, BootSplash.WARM_GROUP, "the effect warm-up is one of its jobs"
	)
	var menu: MainMenu = main.get_node("UI/MainMenu")
	assert_not_null(menu, "the menu is built under the title")
	var fx_warm := main.get_node_or_null("PackFxSessionWarm") as PackFxSessionWarm
	assert_not_null(fx_warm, "the effect warm-up runs under the title")
	if fx_warm != null:
		assert_true(fx_warm.draws, "a first launch draws the effects under the title")
		fx_warm.free()  # (its own pacing is the unit test's; a job that is gone counts as done)
	await _frames(30)
	var a := splash.bar_fill()
	assert_true(is_instance_valid(splash), "a job not done holds the title")
	job.progress = 0.5
	await _frames(60)
	assert_true(is_instance_valid(splash), "half done still holds it")
	assert_gt(splash.bar_fill(), a, "the bar fills as the work goes")
	assert_lt(splash.bar_fill(), 1.0)
	await _press(KEY_DOWN)
	assert_eq(
		main.get_viewport().gui_get_focus_owner().name, &"Play", "the menu waits under the title"
	)
	leaver.free()  # the splash has seen it: the lift must step over a job that is gone
	job.progress = 1.0
	var from := Time.get_ticks_msec()
	while is_instance_valid(splash) and Time.get_ticks_msec() - from < LOAD_MS:
		await get_tree().process_frame
	assert_false(is_instance_valid(splash), "every job done, the title lifts and goes")
	assert_true(
		BootSplash.is_warm_start(), "a complete warm-up wrote the marker: the next launch is warm"
	)
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"Play")
	await _press(KEY_DOWN)
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"Options", "the menu answers input")


func test_timeout_polls_for_a_safe_handoff_without_marking_the_build_warm() -> void:
	var job := _job()
	job.can_reveal = false
	var splash := await _boot()
	splash._warm_from_ms = Time.get_ticks_msec() - BootSplash.HOLD_MAX_MS
	await _frames(3)
	assert_false(splash.lifted(), "a staged scene may still be visible below the title")
	job.can_reveal = true
	await _frames(3)
	assert_true(splash.lifted())
	assert_false(BootSplash.is_warm_start())
	await _frames(30)
	assert_false(is_instance_valid(splash))


func test_a_later_launch_lifts_early_and_the_warm_up_goes_on_behind_the_menu() -> void:
	BootSplash.write_marker()
	var job := _job()
	var splash := await _boot()
	assert_not_null(splash, "the first scene is the splash")
	if splash == null or splash.main == null:
		return
	assert_true(splash.warm_start, "this build's marker: a later launch")
	var main := splash.main as Main
	var fx_warm := main.get_node_or_null("PackFxSessionWarm") as PackFxSessionWarm
	assert_not_null(fx_warm, "the effect warm-up runs behind the menu")
	if fx_warm != null:
		assert_false(fx_warm.draws, "a later launch only reads the effect scenes")
		assert_null(fx_warm._viewport, "no viewport to draw them in")
	var from := Time.get_ticks_msec()
	while not splash.lifted() and Time.get_ticks_msec() - from < LOAD_MS:
		await get_tree().process_frame
	assert_true(splash.lifted(), "the title lifts with a job not done")
	assert_eq(job.progress, 0.0)
	await _frames(30)  # the fade
	assert_eq(splash.phase, BootSplash.Phase.TAIL, "gone from the screen, waiting for its jobs")
	assert_false(splash.get_node("Frame").visible)
	await _press(KEY_DOWN)
	assert_eq(
		main.get_viewport().gui_get_focus_owner().name,
		&"Options",
		"the menu answers while the warm-up goes on"
	)
	await _press(KEY_UP)
	assert_eq(_warmed(), 0, "no effect drawn behind the menu")
	# A run started while the model job still reads: its load waits behind the cover for it, then the floor goes live.
	# (Headless, the real job is over in a moment; a slow stand-in takes its place.)
	ViewWarmup.finish_common()
	var release := Semaphore.new()
	ViewWarmup._common_task.start(_hold_models.bind(release), "test_models")
	await _press(KEY_ENTER)  # Play: the build screen
	await _press(KEY_ENTER)  # the Blade (raw frames: E2e.frames would wait the load out)
	# Pass the normal cover delay while the worker is still held, even on a busy runner.
	await _frames(CoverLoads.COVER_FRAMES + 1)
	var held := not ViewWarmup.common_done()
	release.post()
	ViewWarmup.finish_common()
	assert_true(held, "the model job stayed pending until released")
	assert_true(main.loads.waiting, "the load waited for the model job")
	assert_null(main.driver, "no floor is built while the model job reads")
	assert_true(main.loads.cover.shut(), "behind the cover")
	var all := PackFx.shared_def().ids.size()
	var under_cover := 0
	var max_frame := 0
	var frames := 0
	while main.loads.busy() and frames < 60000:
		var before := _warmed()
		await get_tree().process_frame
		frames += 1
		var now := _warmed()
		if now > before:
			assert_true(main.loads.cover.shut(), "an effect is drawn only under the cover")
			under_cover += now - before
			max_frame = maxi(max_frame, now - before)
	assert_false(main.loads.busy(), "the load ended")
	assert_eq(under_cover, all, "every effect drawn under the first floor's cover")
	assert_lte(max_frame, ViewBuildQueue.PACED_MAX, "a couple a frame at most")
	assert_eq(_warmed(), all, "all drawn before the cover lifts")
	assert_not_null(main.driver, "then the run started")
	await _frames(60)
	assert_false(main.loads.cover.showing(), "the cover lifted")
	assert_true(is_instance_valid(splash), "a job not done keeps the hidden title waiting")
	job.progress = 1.0
	await _frames(3)
	assert_false(is_instance_valid(splash), "every job done, it goes")


## The pack's ids drawn once this session (PackFx.warm).
func _warmed() -> int:
	var n := 0
	for id: StringName in PackFx.shared_def().ids:
		n += 1 if PackFx.is_warmed(id) else 0
	return n


## A timeout lets teardown join the worker even if the test aborts before releasing it.
static func _hold_models(release: Semaphore) -> void:
	var deadline := Time.get_ticks_msec() + LOAD_MS
	while not release.try_wait() and Time.get_ticks_msec() < deadline:
		OS.delay_msec(1)


## A warm-up job held at 0 until the test moves it.
func _job() -> FakeJob:
	var job := FakeJob.new()
	job.add_to_group(BootSplash.WARM_GROUP)
	add_child_autofree(job)
	return job


## The project's first scene in the tree, waited until Main is in under it.
func _boot() -> BootSplash:
	Main.fixed_seed = Main.STAGE_SEED
	Main.quick_start = true
	E2e.center_sticks()
	ProfileStore.use_shared(ProfileStore.new(""))
	SwordLock.grant(ProfileStore.shared())
	RunSaveStore.use_shared(RunSaveStore.new(""))
	var first := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var splash := first.instantiate() as BootSplash
	if splash == null:
		return null
	var host := Node.new()
	add_child_autofree(host)
	host.add_child(splash)
	assert_true(splash.is_inside_tree(), "the splash draws while main.tscn loads")
	var from := Time.get_ticks_msec()
	while splash.main == null and Time.get_ticks_msec() - from < LOAD_MS:
		await get_tree().process_frame
	assert_not_null(splash.main, "Main is in")
	if splash.main != null:
		assert_eq(splash.main.get_parent(), host, "under the splash's parent")
	return splash


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press(key: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.keycode = key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame
	await get_tree().process_frame


## Labels, rich labels and buttons under `n` (the title shows none).
func _texts(n: Node) -> int:
	var k := 1 if n is Label or n is RichTextLabel or n is Button else 0
	for c in n.get_children():
		k += _texts(c)
	return k
