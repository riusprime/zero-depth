extends GutTest
## The Options screen stages its changes: nothing reaches the profile or the engine until Apply, Apply sends them
## together through GameSettings.apply_many, and leaving with some waiting asks to keep or discard them.

var _profile: ProfileStore
var _menu: OptionsMenu


func before_each() -> void:
	_profile = ProfileStore.new("")
	_menu = OptionsMenu.new(_profile)
	add_child_autofree(_menu)


func after_each() -> void:
	GameSettings.apply_one(ProfileStore.new(""), "glow")
	GameSettings.apply_one(ProfileStore.new(""), "language")
	GameSettings.apply_one(ProfileStore.new(""), "audio/master")


func _cycler(key: String) -> OptionCycler:
	return _menu.find_child(key, true, false) as OptionCycler


func test_a_change_waits_for_apply() -> void:
	_cycler("glow").step(1)
	assert_eq(
		GameSettings.get_value(_profile, "glow"), "on", "the profile still holds the old value"
	)
	assert_true(GraphicsSettings.glow, "and the engine side is untouched")
	assert_eq(_menu.staged, {"glow": "off"})
	assert_true(_menu.has_staged())


func test_changing_back_to_the_stored_value_is_no_change() -> void:
	_cycler("glow").step(1)
	_cycler("glow").step(1)
	assert_false(_menu.has_staged(), "off then on again leaves nothing waiting")


func test_apply_applies_every_staged_change_together_and_saves() -> void:
	var seen: Array = []
	_menu.setting_changed.connect(func(k: String) -> void: seen.append(k))
	_cycler("glow").step(1)
	_cycler("language").step(1)
	(_menu.find_child("audio_master", true, false) as Range).value = 40
	assert_eq(_menu.staged.size(), 3)
	_menu.apply()
	assert_eq(GameSettings.get_value(_profile, "glow"), "off")
	assert_false(GraphicsSettings.glow)
	assert_eq(GameSettings.get_value(_profile, "language"), "es")
	assert_eq(TranslationServer.get_locale(), "es")
	assert_eq(int(GameSettings.get_value(_profile, "audio/master")), 40)
	assert_false(_menu.has_staged(), "nothing waits after Apply")
	seen.sort()
	assert_eq(seen, ["audio/master", "glow", "language"], "one notice per applied setting")


func test_apply_with_nothing_staged_does_nothing() -> void:
	var seen: Array = []
	_menu.setting_changed.connect(func(k: String) -> void: seen.append(k))
	_menu.apply()
	assert_eq(seen, [])


func test_apply_many_applies_the_display_group_once_in_order() -> void:
	var p := ProfileStore.new("")
	p.section("settings")["window_mode"] = "fullscreen"
	p.section("settings")["render_scale"] = "50"
	p.section("settings")["upscaler"] = "fsr1"
	GameSettings.apply_many(p, ["upscaler", "window_mode", "render_scale"])
	var root := get_tree().root
	assert_almost_eq(root.scaling_3d_scale, 0.5, 0.001)
	assert_eq(root.scaling_3d_mode, Viewport.SCALING_3D_MODE_FSR)
	GameSettings.apply_many(ProfileStore.new(""), ["window_mode", "render_scale", "upscaler"])
	assert_almost_eq(root.scaling_3d_scale, 1.0, 0.001)
	assert_eq(root.scaling_3d_mode, Viewport.SCALING_3D_MODE_BILINEAR)


func test_back_with_changes_waiting_asks_first() -> void:
	var left := [0]
	_menu.back_pressed.connect(func() -> void: left[0] += 1)
	_menu._on_back()
	assert_eq(left[0], 1, "nothing waiting: Back leaves")
	_cycler("glow").step(1)
	_menu._on_back()
	assert_eq(left[0], 1, "with a change waiting it asks and does not leave")
	assert_not_null(_menu.find_child("ConfirmLeave", true, false))


func test_keep_applies_and_leaves() -> void:
	var left := [0]
	_menu.back_pressed.connect(func() -> void: left[0] += 1)
	_cycler("glow").step(1)
	_menu._on_back()
	(_menu.find_child("Keep", true, false) as Button).pressed.emit()
	assert_eq(GameSettings.get_value(_profile, "glow"), "off")
	assert_eq(left[0], 1)


func test_discard_leaves_the_settings_as_they_were() -> void:
	var left := [0]
	_menu.back_pressed.connect(func() -> void: left[0] += 1)
	_cycler("glow").step(1)
	_menu._on_back()
	(_menu.find_child("Discard", true, false) as Button).pressed.emit()
	assert_eq(GameSettings.get_value(_profile, "glow"), "on")
	assert_true(GraphicsSettings.glow)
	assert_eq(left[0], 1)
	assert_false(_menu.has_staged())


func test_stay_closes_the_question_and_keeps_the_changes_waiting() -> void:
	var left := [0]
	_menu.back_pressed.connect(func() -> void: left[0] += 1)
	_cycler("glow").step(1)
	_menu._on_back()
	(_menu.find_child("Stay", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(left[0], 0)
	assert_true(_menu.has_staged())
	assert_null(_menu.find_child("ConfirmLeave", true, false))


func test_the_new_strings_exist_in_both_languages() -> void:
	for key in [
		"UI_APPLY",
		"UI_OPTIONS_UNAPPLIED",
		"UI_OPTIONS_KEEP",
		"UI_OPTIONS_DISCARD",
		"UI_OPTIONS_STAY"
	]:
		TranslationServer.set_locale("en")
		var en := TranslationServer.translate(key)
		TranslationServer.set_locale("es")
		var es := TranslationServer.translate(key)
		assert_ne(en, key, key + " has English")
		assert_ne(es, key, key + " has Spanish")
		assert_ne(en, es, key + " differs by language")
	TranslationServer.set_locale("en")
