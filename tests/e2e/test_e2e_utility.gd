extends GutTest
## The utility button with real input (Shift or the left bumper). v0.4.0 BS (owner F11, PD-01 flipped): a run starts
## without a utility; Blink and Aegis are ability cards. Here the dev panel's forced loadout grants them (its
## buttons clicked with the mouse); picking one from an altar is tests/e2e/test_e2e_abilities.gd. Blink goes the way
## you're moving and lands with a shock; Aegis raises a bubble that ends in a pulse.


func after_each() -> void:
	for a in [&"utility", &"move_right", &"move_up"]:
		Input.action_release(a)


## Opens the dev panel and grants the ability `id` (cycling the panel's choice to it).
func _grant(e: E2e, main: Main, id: StringName) -> void:
	if not main.is_dev_panel_open():
		await e.tap(KEY_QUOTELEFT)
	var w := e.world()
	for k in w.ability_tables.size():
		if w.ability_tables[main.driver.debug.ability_choice].id == id:
			break
		await e.click_dev("NextAbility")
	await e.click_dev("GrantAbility")
	await e.frames(2)


func test_a_run_starts_without_a_utility_and_shift_does_nothing() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var w := e.world()
	assert_eq(
		main.driver.reader.utility(), PlayerTable.Utility.NONE, "no utility at the start (F11)"
	)
	assert_eq(w.ability_owned.size(), 1, "only the weapon in slot 1")
	var start := w.player_pos()
	e.key(KEY_SHIFT, true)
	await e.frames(4)
	assert_false(Aegis.up(w), "Shift raises no bubble")
	e.key(KEY_SHIFT, false)
	await e.frames(2)
	assert_eq(w.blink_tick, -1, "nor blink")
	assert_lt(w.player_pos().distance_to(start), 0.01)
	var hud: Hud = main.get_node("UI/Hud")
	assert_false(hud.ability_squares.shown().has(&"blink"), "the HUD shows no utility square")


func test_aegis_raises_a_bubble_with_shift_or_the_left_bumper() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	await _grant(e, main, &"aegis")
	await e.tap(KEY_QUOTELEFT)  # close the panel
	var w := e.world()
	assert_eq(main.driver.reader.utility(), PlayerTable.Utility.BUBBLE, "Aegis is the bubble")
	e.key(KEY_SHIFT, true)
	e.key(KEY_SHIFT, false)
	await e.frames(3)
	assert_true(Aegis.up(w), "a press of Shift raises the bubble")
	assert_eq(w.ab.bubble_hp, 30, "it holds 30 at level 1")
	assert_true(PlayerKit.armed(w), "the hero may still attack")
	assert_ne(main.view.utility.bubble_look, "", "the bubble is drawn round the hero")
	var hud: Hud = main.get_node("UI/Hud")
	assert_true(hud.ability_squares.shown().has(&"blink"), "the HUD shows the utility square")
	await e.frames(100)
	assert_false(Aegis.up(w), "it lasts 1.5 s")
	assert_eq(w.ab.bubble_pulse_tick >= 0, true, "and ends in its pulse")
	assert_eq(main.view.utility.pulses, 1, "the pulse is drawn")
	assert_gt(w.ab.bubble_cd, 0, "the cooldown runs")
	w.ab.bubble_cd = 0  # (skip the 10 s wait)
	e.joy_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await e.frames(3)
	e.joy_button(JOY_BUTTON_LEFT_SHOULDER, false)
	assert_true(Aegis.up(w), "the left bumper raises it too")


func test_blink_follows_movement_and_lands_with_a_shock() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	await _grant(e, main, &"blink")
	await e.tap(KEY_QUOTELEFT)  # close the panel
	var w := e.world()
	assert_eq(main.driver.reader.utility(), PlayerTable.Utility.BLINK)
	e.key(KEY_D, true)  # move screen-right: sim angle 512
	await e.frames(3)
	var start := w.player_pos()
	e.key(KEY_SHIFT, true)
	e.key(KEY_SHIFT, false)
	await e.frames(3)
	e.key(KEY_D, false)
	var moved := w.player_pos() - start
	assert_gt(w.blink_cd, 0, "blinked: the cooldown runs")
	assert_gt(moved.length(), 3.0, "a full blink")
	assert_almost_eq(Kin.angle_of(moved), 512, 40, "the way you were moving")
	assert_eq(w.ab.shock_tick, w.blink_tick, "and landed with its shock")
	assert_eq(main.view.ability_fx.fx_count_of(&"shock"), 1, "the shock ring flashes")
