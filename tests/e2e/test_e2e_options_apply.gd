extends GutTest
## Options stage their changes and apply them together on Apply, in the real game (main.tscn, input events only):
## every option changed, applied, kept after reopening; the same options flipped in quick bursts; and leaving with
## changes waiting asks to keep or discard them.

var _e: E2e
var _main: Main


func after_each() -> void:
	InputDefaults.apply()
	ViewPrefs.reduced_motion = false
	ThemePalette.mode = &"off"
	TranslationServer.set_locale("en")
	var blank := ProfileStore.new("")
	GameSettings.apply_all(blank)
	for k in ["resolution", "upscaler", "shadows", "ambient_occlusion", "glow", "anti_aliasing"]:
		GameSettings.apply_one(blank, k)


func _focused() -> Control:
	return _main.get_viewport().gui_get_focus_owner()


func _key_to(key: Key, target: StringName, limit: int = 20) -> bool:
	for k in limit:
		if _focused() != null and _focused().name == target:
			return true
		await _e.tap(key)
	return _focused() != null and _focused().name == target


func _open_options() -> OptionsMenu:
	await _e.frames(4)
	assert_true(await _key_to(KEY_DOWN, &"Options"), "down to Options")
	await _e.tap(KEY_ENTER)
	await _e.frames(2)
	return _main.get_node_or_null("UI/OptionsMenu") as OptionsMenu


## The controls a section holds that stage a setting, in focus order: cyclers and sliders, by their setting key.
func _rows(options: OptionsMenu, id: StringName) -> Array:
	var out: Array = []
	for c in (options.sections[id] as Node).find_children("*", "Control", true, false):
		if c is OptionCycler or c is StepSlider:
			out.append(c)
	return out


func _key_of(c: Control) -> String:
	return String(c.name).replace("audio_", "audio/")


## Walks into section `id` from its category and steps every row once with Right.
func _step_section(options: OptionsMenu, id: StringName) -> void:
	var tab := options.tabs[id] as Button
	assert_true(await _key_to(KEY_DOWN, tab.name), "down to " + String(tab.name))
	await _e.tap(KEY_RIGHT)
	for c in _rows(options, id):
		assert_true(await _key_to(KEY_DOWN, c.name), "down to " + String(c.name))
		await _e.tap(KEY_RIGHT)
	await _e.tap(KEY_ESCAPE)  # back to the category


func test_every_option_changes_applies_together_and_is_kept() -> void:
	_e = E2e.new(self)
	_main = await _e.boot()
	var options := await _open_options()
	assert_not_null(options, "Options opens from the main menu")
	var before := {}
	var rows: Array = []
	for id in OptionsMenu.SECTIONS:
		for c in _rows(options, id):
			before[_key_of(c)] = GameSettings.get_value(_main.profile, _key_of(c))
			rows.append(c)
	assert_gt(rows.size(), 20, "every option row was found")
	for id in OptionsMenu.SECTIONS:
		if not _rows(options, id).is_empty():
			await _step_section(options, id)
	assert_eq(options.staged.size(), rows.size(), "every row staged a change")
	for key: String in before:
		assert_eq(GameSettings.get_value(_main.profile, key), before[key], key + " waits for Apply")
	assert_eq(TranslationServer.get_locale(), "en", "the language waits too")
	await OptionsApply.press(_e, options)
	assert_false(options.has_staged(), "nothing waits after Apply")
	var after := {}
	for c in rows:
		var key := _key_of(c)
		after[key] = GameSettings.get_value(_main.profile, key)
		if c is OptionCycler:
			assert_eq(after[key], (c as OptionCycler).value(), key + " holds what the row shows")
		assert_ne(after[key], before[key], key + " changed on Apply")
	assert_eq(TranslationServer.get_locale(), "es", "the language applied")
	# Out (no question: nothing waits) and in again: the rows show what was kept.
	await _e.tap(KEY_ESCAPE)
	await _e.frames(2)
	assert_null(_main.get_node_or_null("UI/ConfirmLeave"))
	assert_not_null(_main.get_node_or_null("UI/MainMenu"), "Back returns to the main menu")
	var again := await _open_options()
	assert_not_null(again)
	for c in _rows(again, &"audio") + _rows(again, &"display") + _rows(again, &"graphics"):
		var key := _key_of(c)
		if c is OptionCycler:
			assert_eq((c as OptionCycler).value(), after[key], key + " kept")
		else:
			assert_eq(int((c as Range).value), int(after[key]), key + " kept")
	assert_eq(get_errors().size(), 0, "no engine or script error")


## The same options flipped quickly: a frame between every step, Apply pressed every few steps.
func test_options_flipped_quickly_never_error() -> void:
	_e = E2e.new(self)
	_main = await _e.boot()
	var options := await _open_options()
	for id: StringName in [&"display", &"graphics"]:
		var tab := options.tabs[id] as Button
		assert_true(await _key_to(KEY_DOWN, tab.name))
		await _e.tap(KEY_RIGHT)
		var rows := _rows(options, id)
		for c in rows:
			assert_true(await _key_to(KEY_DOWN, c.name), "down to " + String(c.name))
			for n in 12:
				_e.key(KEY_RIGHT, true)
				await _e.frames(1)
				_e.key(KEY_RIGHT, false)
				if n % 4 == 3:
					await OptionsApply.press(_e, options)
		await _e.tap(KEY_ESCAPE)
	await OptionsApply.press(_e, options)
	for c in _rows(options, &"display") + _rows(options, &"graphics"):
		if c is OptionCycler:
			assert_eq(
				GameSettings.get_value(_main.profile, _key_of(c)),
				(c as OptionCycler).value(),
				_key_of(c) + " ends as shown"
			)
	assert_eq(get_errors().size(), 0, "no engine or script error")


func test_leaving_with_changes_waiting_asks_keep_or_discard() -> void:
	_e = E2e.new(self)
	_main = await _e.boot()
	var options := await _open_options()
	assert_true(await _key_to(KEY_DOWN, &"TabAccessibility"))
	await _e.tap(KEY_RIGHT)
	assert_true(await _key_to(KEY_DOWN, &"shake"))
	await _e.tap(KEY_RIGHT)  # On -> Off, waiting
	assert_eq(GameSettings.get_value(_main.profile, "shake"), "on")
	await _e.tap(KEY_ESCAPE)  # to the category
	await _e.tap(KEY_ESCAPE)  # out: asks
	await _e.frames(2)
	assert_not_null(options.find_child("ConfirmLeave", true, false), "it asks")
	assert_not_null(_main.get_node_or_null("UI/OptionsMenu"), "Options is still open")
	assert_eq(_focused().name, &"Keep", "the pad and keys land on Keep")
	await _e.tap(KEY_ESCAPE)  # back out of the question: stay
	await _e.frames(2)
	assert_null(options.find_child("ConfirmLeave", true, false))
	assert_true(options.has_staged(), "the change still waits")
	# Discard: down to Discard, Enter.
	await _e.tap(KEY_ESCAPE)
	await _e.frames(2)

	assert_true(await _key_to(KEY_DOWN, &"Discard"))
	await _e.tap(KEY_ENTER)
	await _e.frames(2)
	assert_not_null(_main.get_node_or_null("UI/MainMenu"), "discarding leaves")
	assert_eq(GameSettings.get_value(_main.profile, "shake"), "on", "and the old value stays")
	# Keep: the same again, Keep applies.
	options = await _open_options()
	assert_true(await _key_to(KEY_DOWN, &"TabAccessibility"))
	await _e.tap(KEY_RIGHT)
	assert_true(await _key_to(KEY_DOWN, &"shake"))
	await _e.tap(KEY_RIGHT)
	await _e.tap(KEY_ESCAPE)
	await _e.tap(KEY_ESCAPE)
	await _e.frames(2)
	await _e.tap(KEY_ENTER)  # Keep has the focus
	await _e.frames(2)
	assert_not_null(_main.get_node_or_null("UI/MainMenu"), "keeping leaves")
	assert_eq(GameSettings.get_value(_main.profile, "shake"), "off", "and applies the change")
	assert_eq(get_errors().size(), 0, "no engine or script error")
