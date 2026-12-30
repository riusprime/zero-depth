extends GutTest


func after_each() -> void:
	E2e.center_sticks()
	for a in [&"ui_accept", &"ui_cancel", &"ui_down", &"ui_up", &"pause", &"interact"]:
		Input.action_release(a)


func _press(e: E2e, button: JoyButton) -> void:
	e.joy_button(button, true)
	e.joy_button(button, false)
	await e.frames(2)


func test_challenge_station_pick_back_start_and_resume() -> void:
	var profile := ProfileStore.new("")
	AchievementStore.new(profile).add_stat(&"final:won")
	var e := E2e.new(self)
	e.real_start = true
	var main := await e.boot(profile)
	var regular := main.saves
	var walk := HubWalk.new(e)
	assert_true(await walk.enter())
	await walk.use(&"trophy")
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"overdrive")
	await e.tap(KEY_DOWN)
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"double_edge")
	await _press(e, JOY_BUTTON_A)
	assert_not_null(main.get_node_or_null("UI/BuildPicker"))
	await _press(e, JOY_BUTTON_B)
	assert_not_null(main.get_node_or_null("UI/ChallengeMenu"))
	assert_eq(main.saves, regular, "Back before choosing a hero leaves saves untouched")
	await e.tap(KEY_DOWN)
	await e.tap(KEY_ENTER)
	await e.tap(KEY_ENTER)
	await e.loaded()
	if not main.is_playing():
		fail_test("The challenge did not start")
		return
	assert_true(await e.landed())
	assert_eq(main.run.challenge_id, &"double_edge")
	assert_eq(main.driver.reader.challenge_id(), &"double_edge")
	assert_ne(main.saves, regular)
	assert_false(regular.store.has_save())
	var run_seed := main.run.run_seed
	assert_true(await walk.from_run())
	assert_eq(main.saves, regular)
	await walk.use(&"trophy")
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"Resume")
	await e.tap(KEY_ENTER)
	await e.loaded()
	if not main.is_playing():
		fail_test("The challenge did not resume")
		return
	assert_eq(main.run.run_seed, run_seed)
	assert_eq(main.driver.reader.challenge_id(), &"double_edge")
	assert_false(regular.store.has_save())
