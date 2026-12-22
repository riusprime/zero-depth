extends GutTest
## Bindings, menu hints, floor markings, the Vent exchange and accessibility options.

var _locale := ""


func before_all() -> void:
	_locale = TranslationServer.get_locale()
	InputDefaults.apply()


func after_all() -> void:
	TranslationServer.set_locale(_locale)
	InputDefaults.apply()


func _reader() -> WorldReader:
	return WorldReader.new(WandLab.world(&"blade"))


func test_every_hint_has_its_line_in_both_languages_and_fits() -> void:
	var h := OnboardingHints.new()
	add_child_autofree(h)
	h.setup(HintStore.new(ProfileStore.new("")))
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		for id in HintStore.IDS:
			var key := "HINT_" + String(id).to_upper()
			assert_ne(tr(key), key, "%s: %s has a line" % [lang, key])
			for dev in [InputRebind.KBM, InputRebind.PAD]:
				h.device = dev
				var t := h.hint_text(id)
				assert_false(t.contains("%"), "%s %s: every key filled (%s)" % [lang, id, t])
				var font := h.line.get_theme_font("font")
				var size := h.line.get_theme_font_size("font_size")
				var width := OnboardingHints.W
				var lines := ceili(
					TextFit.text_height(font, t, width, size) / font.get_height(size) - 0.01
				)
				var most := 2
				assert_lte(lines, most, "%s %s (%s): %d lines" % [lang, id, dev, lines])
	TranslationServer.set_locale("en")


func test_over_a_centre_panel_the_slab_sits_low() -> void:
	var h := OnboardingHints.new()
	add_child_autofree(h)
	h.setup(HintStore.new(ProfileStore.new("")))
	h.begin_floor(2, _reader())
	await wait_physics_frames(2)
	h._place()
	assert_eq(h.offset_top, OnboardingHints.TOP, "top centre in play")
	h._panel_open = true
	h._place()
	var bottom := h.get_viewport_rect().size.y - OnboardingHints.LOW_BOTTOM
	assert_true(h.is_low())
	assert_almost_eq(h.offset_top + h.size.y, bottom, 0.5, "low over a panel: clear of its title")


func test_the_keys_named_are_the_live_bindings_of_the_last_device() -> void:
	var h := OnboardingHints.new()
	add_child_autofree(h)
	h.setup(HintStore.new(ProfileStore.new("")))
	TranslationServer.set_locale("en")
	h.begin_floor(1, _reader())
	var marks := GroundControls.new(_reader(), h)
	add_child_autofree(marks)
	assert_eq(marks.keys[-2], "Space")
	var p := ProfileStore.new("")
	InputRebind.rebind(p, &"dash", [&"key", KEY_J])
	InputRebind.rebind(p, &"vent", [&"key", KEY_G])
	h.refresh_bindings()
	assert_eq(marks.keys[-2], "J")
	assert_eq(h.hint_text(&"dash"), tr("VENT_DASH_READY") % "[J]")
	assert_eq(h.hint_text(&"vent"), tr("VENT_LESSON") % "[G]")
	h.device = InputRebind.PAD
	h.refresh_bindings()
	assert_eq(marks.keys[0], tr("HINT_PAD_LEFT_STICK"))
	assert_eq(marks.keys[-2], AbilitySquares.glyph_text(&"dash", true))
	assert_eq(marks.keys[-1], AbilitySquares.glyph_text(&"primary", true))
	InputDefaults.apply()


func test_a_vent_waits_under_pause_without_marking_the_lesson_complete() -> void:
	var store := HintStore.new(ProfileStore.new(""))
	var h := OnboardingHints.new()
	add_child_autofree(h)
	h.setup(store)
	h.begin_floor(1, _reader())
	assert_eq(h.current_id(), &"", "no text over the ground markings")
	h.prompt_vent(true)
	h._process(20)
	assert_eq(h.current_id(), &"vent")
	h.set_covered(true)
	assert_false(h.visible)
	h.set_covered(false)
	assert_true(h.visible)
	assert_false(store.seen(VentLesson.ID))
	h.end_floor()
	assert_false(h.visible, "no floor, no hint")
	assert_eq(h.current_id(), &"")


func test_the_codex_hint_waits_for_the_second_floor() -> void:
	var store := HintStore.new(ProfileStore.new(""))
	for id in [&"move", &"attack", &"dash"]:
		store.mark(id)
	var h := OnboardingHints.new()
	add_child_autofree(h)
	h.setup(store)
	h.begin_floor(1, _reader())
	assert_eq(h.current_id(), &"", "floor 1: the first-run steps were seen; no Codex yet")
	h.end_floor()
	h.begin_floor(2, _reader())
	assert_eq(h.current_id(), &"codex", "the second floor: the Codex")
	h.set_covered(true)
	assert_eq(h.current_id(), &"", "opening the pause menu (where the Codex is) closes it")


func test_options_carry_interface_size_show_hints_and_reset_hints() -> void:
	var p := ProfileStore.new("")
	var o := OptionsMenu.new(p)
	add_child_autofree(o)
	var acc := o.sections[&"accessibility"] as Control
	for n in ["ui_scale", "hints", "ResetHints"]:
		assert_not_null(acc.find_child(n, true, false), "%s in Accessibility" % n)
	HintStore.new(p).mark(&"move")
	(acc.find_child("ResetHints", true, false) as Button).pressed.emit()
	assert_true(HintStore.new(p).due(&"move"), "Reset hints")


func test_the_interface_size_scales_the_window_content() -> void:
	var p := ProfileStore.new("")
	var root := get_tree().root
	var before := root.content_scale_factor
	assert_eq(GameSettings.get_value(p, "ui_scale"), "100", "100 % by default")
	GameSettings.set_value(p, "ui_scale", "110")
	assert_almost_eq(root.content_scale_factor, 1.1, 0.001)
	GameSettings.set_value(p, "ui_scale", "90")
	assert_almost_eq(root.content_scale_factor, 0.9, 0.001)
	GameSettings.set_value(p, "ui_scale", "100")
	assert_almost_eq(root.content_scale_factor, 1.0, 0.001)
	root.content_scale_factor = before
