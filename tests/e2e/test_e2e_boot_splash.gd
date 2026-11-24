extends GutTest
## The game's first scene (project.godot run/main_scene) is the title splash: the menu logo on the loading cover's
## ink, the same picture as the engine's boot splash (no Godot logo), while main.tscn loads on a loader thread so
## the window keeps drawing. Then Main takes its place, its menu answers input, and the splash is gone.

const LOAD_FRAMES := 3000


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


func test_the_splash_hands_over_to_the_menu() -> void:
	Main.fixed_seed = Main.STAGE_SEED
	Main.quick_start = true
	E2e.center_sticks()
	ProfileStore.use_shared(ProfileStore.new(""))
	RunSaveStore.use_shared(RunSaveStore.new(""))
	var first := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var splash := first.instantiate() as BootSplash
	assert_not_null(splash, "the first scene is the splash")
	var host := Node.new()
	add_child_autofree(host)
	host.add_child(splash)
	assert_true(splash.is_inside_tree(), "the splash draws while main.tscn loads")
	var main: Main = null
	for n in LOAD_FRAMES:
		await get_tree().process_frame
		for c in host.get_children():
			if c is Main:
				main = c
		if main != null:
			break
	assert_not_null(main, "Main took the splash's place, under the same parent")
	if main == null:
		return
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(splash), "the splash is gone")
	var menu: MainMenu = main.get_node("UI/MainMenu")
	assert_not_null(menu, "the menu shows")
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"Play")
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_DOWN
		ev.keycode = KEY_DOWN
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"Options", "the menu answers input")
