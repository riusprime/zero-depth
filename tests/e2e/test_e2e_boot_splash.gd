extends GutTest
## The game's first scene (project.godot run/main_scene) is the title splash: the menu logo on the loading cover's
## ink, the same picture as the engine's boot splash (no Godot logo), while main.tscn loads on a loader thread so
## the window keeps drawing. Then Main goes in under it and the title holds, its thin bar filling (no text), until every
## warm-up job is done; then it lifts, and the menu answers input.

## Wall clock for main.tscn's load and for the title's own model job (headless, a busy machine).
const LOAD_MS := 180000


## A warm-up job the test finishes by hand (BootSplash.WARM_GROUP).
class FakeJob:
	extends Node
	var progress := 0.0

	func boot_warm_progress() -> float:
		return progress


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


func test_the_title_holds_until_the_warm_up_is_done_then_the_menu_answers() -> void:
	Main.fixed_seed = Main.STAGE_SEED
	Main.quick_start = true
	E2e.center_sticks()
	ProfileStore.use_shared(ProfileStore.new(""))
	RunSaveStore.use_shared(RunSaveStore.new(""))
	var job := FakeJob.new()
	job.add_to_group(BootSplash.WARM_GROUP)
	add_child_autofree(job)
	var first := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var splash := first.instantiate() as BootSplash
	assert_not_null(splash, "the first scene is the splash")
	var host := Node.new()
	add_child_autofree(host)
	host.add_child(splash)
	assert_true(splash.is_inside_tree(), "the splash draws while main.tscn loads")
	var from := Time.get_ticks_msec()
	while splash.main == null and Time.get_ticks_msec() - from < LOAD_MS:
		await get_tree().process_frame
	var main := splash.main as Main
	assert_not_null(main, "Main is in")
	if main == null:
		return
	assert_eq(main.get_parent(), host, "under the splash's parent")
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
	job.progress = 1.0
	from = Time.get_ticks_msec()
	while is_instance_valid(splash) and Time.get_ticks_msec() - from < LOAD_MS:
		await get_tree().process_frame
	assert_false(is_instance_valid(splash), "every job done, the title lifts and goes")
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"Play")
	await _press(KEY_DOWN)
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"Options", "the menu answers input")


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
