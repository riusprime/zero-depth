extends GutTest
## The biome lighting in the real game (v0.5.9 Step 1): a run's floor is lit by its biome's mood, and Options >
## Display > Lighting quality, reached with the pad from the pause menu, turns contact shadow and bounce light off
## on the running floor at once. Input events only (Input.parse_input_event); reads of nodes are fine.


func after_each() -> void:
	for a in [&"pause", &"ui_accept", &"ui_down", &"ui_up", &"ui_left", &"ui_right", &"ui_cancel"]:
		Input.action_release(a)


func _press(e: E2e, button: JoyButton) -> void:
	e.joy_button(button, true)
	await e.frames(1)
	e.joy_button(button, false)
	await e.frames(2)


func _focused(main: Main) -> Control:
	return main.get_viewport().gui_get_focus_owner()


func _pad_to(e: E2e, main: Main, button: JoyButton, target: StringName, limit: int = 16) -> bool:
	for k in limit:
		if _focused(main) != null and _focused(main).name == target:
			return true
		await _press(e, button)
	return _focused(main) != null and _focused(main).name == target


func test_the_floor_is_lit_by_its_mood_and_options_lower_the_lighting() -> void:
	var e := E2e.new(self)
	# The default route now starts in clear Wispwood. Exercise the High to
	# Low change on Frozen Shore, which actually has a volumetric layer.
	var main: Main = await e.boot(null, null, 20261022)
	await e.start_from_menu()
	await e.frames(5)
	assert_eq(main.run_biome_id(), &"frozen_shore")
	var stage := main.view.stage
	assert_not_null(stage.mood, "the floor's biome gives the stage its mood")
	assert_eq(stage.environment.tonemap_mode, Environment.TONE_MAPPER_AGX)
	assert_true(stage.environment.ssao_enabled, "High by default: contact shadow on")
	# v0.8.0 GX (owner O86): the floor's air on High: volumetric fog, and the embers and dust over the kit.
	assert_true(stage.environment.volumetric_fog_enabled, "High: volumetric fog on")
	assert_not_null(stage.atmosphere, "the kit floor has its atmosphere")
	assert_true(stage.atmosphere.visible and stage.atmosphere.dust.emitting, "High: dust drifts")
	await _press(e, JOY_BUTTON_START)
	assert_true(await _pad_to(e, main, JOY_BUTTON_DPAD_DOWN, &"Options"), "d-pad to Options")
	await _press(e, JOY_BUTTON_A)
	assert_true(await _pad_to(e, main, JOY_BUTTON_DPAD_DOWN, &"TabDisplay"), "d-pad to Display")
	await _press(e, JOY_BUTTON_DPAD_RIGHT)
	assert_true(
		await _pad_to(e, main, JOY_BUTTON_DPAD_DOWN, &"lighting"), "down to Lighting quality"
	)
	await _press(e, JOY_BUTTON_A)
	await OptionsApply.press(e)
	assert_eq(GameSettings.get_value(main.profile, "lighting"), "low", "pad A steps High -> Low")
	assert_false(stage.environment.ssao_enabled, "the running floor drops SSAO at once")
	assert_false(stage.environment.ssil_enabled, "and SSIL")
	assert_false(stage.environment.volumetric_fog_enabled, "Low: no volumetric fog")
	assert_false(
		stage.atmosphere.visible or stage.atmosphere.dust.emitting, "Low: no embers or dust"
	)
	assert_eq(get_errors().size(), 0, "no engine or script error")
