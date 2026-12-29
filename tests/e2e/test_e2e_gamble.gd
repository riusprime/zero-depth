extends GutTest
## The gamble shrine through real input (v0.3.0 L19; v0.8.0 N14, owner O72: rarer, 3 wins, 30 % to fail). Run seed
## SEED draws a shrine on floor 1, in a combat room two rooms from the start hall (never the start hall). v0.9.0 SH:
## the player knows it as the Fortune Shrine; run seed 2's floor-1 shrine is now drawn as another kind (Shrines), so
## the test moved to seed 385, the first whose floor-1 shrine is Fortune with the same five rolls.
## God from the dev panel (clicked with the mouse: the dev route, so the walk is safe), then walking up to the shrine
## with the stick shows its price above it and the prompt (red with no shards, and E then pays nothing; v0.8.0 N18,
## owner O76: no odds line under it); with shards, E on the keyboard pays 25 and wins a stat (v0.11.0 F13: a symbol
## cycles above the shrine, stops on it and flies into the corner panel, whose row updates on arrival; no centre
## card); X on the pad pays 38 and fails (the shrine fizzles, a cracked symbol above it, no line, no stat, the price
## still rises to 57);
## after the 3rd win the shrine is spent: dimmed, "Spent" above it, the prompt says so, and E pays nothing.

## Run seed 385's floor-1 shrine (Fortune): uses 1 and 2 fail, 0, 3 and 4 win (Gamble.fails on its floor seed).
const SEED := 385


func after_each() -> void:
	for a in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(a)
	TranslationServer.set_locale("en")


func _pad_x(e: E2e) -> void:
	e.joy_button(JOY_BUTTON_X, true)
	await e.frames(1)
	e.joy_button(JOY_BUTTON_X, false)
	await e.frames(2)


func _total(w: World) -> int:
	var total := 0
	for s in GambleTable.STAT_COUNT:
		total += Gamble.stacks(w, s)
	return total


func test_find_the_shrine_win_fail_and_spend_it_with_keyboard_and_pad() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot(null, null, SEED)
	await e.start_from_menu()
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	var layout := w.floor_layout
	assert_ne(w.gamble_id, -1, "this floor has a shrine")
	var room := layout.room_of(w.gamble_pos)
	assert_ne(room, layout.start_room, "not in the start hall")
	assert_ne(room, layout.boss_room, "nor the boss room")
	assert_false(layout.arena_rooms.has(room), "nor an arena")
	var fails := []
	for k in 5:
		fails.append(Gamble.fails(w, k))
	assert_eq(fails, [false, true, true, false, false], "the seed's rolls this test walks through")
	var shrine := main.view.gamble_shrine
	assert_not_null(shrine, "the shrine is drawn")
	assert_eq(shrine.root.position, SimPlane.to_3d(w.gamble_pos), "at the sim's shrine position")
	# No God here: it outlasts the panel now, and a hero who can't be hurt is shoved off the shrine by the room's
	# enemies for the whole test. The panel still opens and closes, so the walk starts on the tick it always did.
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	var front := Gamble.front(w.gamble_pos, layout.door_approaches(room, 1.0)[0])
	assert_true(await e.walk_to(front, 0.35), "walked up to the shrine")
	await e.frames(2)
	assert_eq(w.shards, 0, "no shards yet")
	assert_true(shrine.price_label.visible, "the price floats above it")
	assert_eq(shrine.price_label.text, "25")
	assert_eq(shrine.price_label.modulate, GambleShrineView.PRICE_POOR, "red: can't afford it")
	assert_eq(hud.gamble.prompt_text(), tr("UI_GAMBLE_USE") % 25)
	assert_true(hud.gamble.prompt_poor(), "v0.9.5 PR: the price shows red, not a sentence")
	assert_null(hud.gamble.find_child("GambleOdds", true, false), "v0.8.0 N18: no odds line")
	await e.tap(KEY_E)
	await e.frames(2)
	assert_eq(w.gamble_uses, 0, "E paid nothing")
	assert_gt(w.gamble_denied_tick, -1, "the refusal reached the sim")
	assert_true(shrine.shaking(), "the shrine shakes")
	# TEST HELPER (labelled): grant the shards directly. Earning them by input is test_e2e_rewards'
	# test_kills_earn_shards; this test is about spending them, and fighting for 300+ shards would be slow and flaky.
	w.shards = 1000
	await e.frames(2)
	assert_eq(shrine.price_label.modulate, GambleShrineView.PRICE_OK, "white once you can pay")
	assert_eq(hud.gamble.prompt_text(), tr("UI_GAMBLE_USE") % 25)
	# Use 1: the keyboard pays 25 and wins.
	await e.tap(KEY_E)
	await e.frames(2)
	assert_eq(w.shards, 975, "the keyboard paid 25")
	assert_eq([w.gamble_uses, w.gamble_wins], [1, 1])
	var first := w.gamble_last_stat
	assert_eq(Gamble.stacks(w, first), 1, "and won a stat")
	var roll := hud.gamble.roll
	assert_eq(roll.count(), 1, "a symbol rolls above the shrine")
	assert_null(hud.find_child("GambleCard", true, false), "no centre card")
	assert_true(shrine.spinning(), "the core spins with it")
	var cam := main.get_viewport().get_camera_3d()
	var shrine_px := cam.unproject_position(SimPlane.to_3d(w.gamble_pos))
	assert_lt(roll.center_of(0).y, shrine_px.y, "above the shrine on the screen")
	assert_lt(roll.center_of(0).distance_to(shrine_px), 600.0, "and near it")
	assert_eq(hud.gamble.stats.row_count(), 0, "the corner panel waits for the symbol")
	assert_true(hud.gamble.stats.visible, "but is up for it")
	await e.frames(int(GambleRoll.SPIN_S * 60.0) + 6)
	assert_eq(roll.shown_id(0), w.gamble_table.STAT_IDS[first], "stopped on the real result")
	assert_eq(hud.gamble.stats.row_count(), 0, "not updated before the flight")
	await e.frames(int((GambleRoll.HOLD_S + GambleRoll.FLY_S) * 60.0) + 8)
	assert_eq(roll.count(), 0, "the symbol arrived")
	assert_eq(hud.gamble.stats.row_count(), 1, "the corner panel updated")
	assert_eq(
		hud.gamble.stats.row_text(0),
		GambleIcons.prize(hud, main.driver.reader, first, Gamble.stacks(w, first))
	)
	assert_eq(shrine.price_label.text, "38", "the next use costs more")
	# Use 2: the pad's X pays 38 and fails.
	await _pad_x(e)
	assert_eq(w.shards, 937, "the pad's X paid 38")
	assert_eq([w.gamble_uses, w.gamble_wins], [2, 1], "a try, no win")
	assert_eq(_total(w), 1, "no stat")
	assert_gt(w.gamble_fail_tick, -1, "the failure reached the sim")
	assert_true(shrine.fizzling(), "the shrine cracks and fizzles")
	assert_eq(roll.count(), 1, "a broken symbol above the shrine")
	await e.frames(int(GambleRoll.SPIN_S * 60.0) + 6)
	assert_true(roll.is_broken(0), "it stops on the cracked symbol")
	assert_null(hud.find_child("GambleFailed", true, false), "no line")
	assert_eq(shrine.price_label.text, "57", "the price still rises after a miss")
	# Use 3 fails, uses 4 and 5 win: the third win spends the shrine.
	# Nearby enemies can shove the hero clear of the counter during a long
	# roll. Return with movement input before trying to pay for each spin.
	for k in 3:
		if not Gamble.in_reach(w):
			assert_true(await e.walk_to(front, 0.35), "walk back after knockback")
		assert_true(Gamble.in_reach(w))
		await e.tap(KEY_E)
		await e.frames(int((GambleRoll.SPIN_S + GambleRoll.HOLD_S + GambleRoll.FLY_S) * 60.0) + 8)
	if not Gamble.in_reach(w):
		assert_true(await e.walk_to(front, 0.35), "return to inspect the spent shrine")
		await e.frames(2)
	assert_eq([w.gamble_uses, w.gamble_wins], [5, 3], "five tries, three wins")
	assert_eq(w.shards, 1000 - 25 - 38 - 57 - 86 - 129, "every try was paid")
	assert_eq(_total(w), 3, "three stats")
	assert_true(Gamble.spent(w), "spent")
	assert_true(shrine.dimmed(), "drawn dim")
	assert_eq(shrine.price_label.text, tr("UI_GAMBLE_SPENT_TAG"), "'Spent' above it")
	assert_eq(shrine.price_label.modulate, GambleShrineView.PRICE_SPENT)
	assert_eq(hud.gamble.prompt_text(), tr("UI_GAMBLE_BLOCKED"), "the prompt says so")
	assert_eq(hud.gamble.prompt_text(), "Spent")
	var shards := w.shards
	var denied := w.gamble_denied_tick
	await e.tap(KEY_E)
	await e.frames(2)
	assert_eq(w.shards, shards, "a spent shrine takes nothing")
	assert_eq(w.gamble_uses, 5)
	assert_gt(w.gamble_denied_tick, denied, "and refuses")
	TranslationServer.set_locale("es")
	await e.frames(2)
	assert_eq(shrine.price_label.text, "Agotado", "Spanish")
	assert_eq(hud.gamble.prompt_text(), "Agotado")
	TranslationServer.set_locale("en")
	await e.frames(2)
	await e.tap(KEY_ESCAPE)
	await e.frames(2)
	var pause := main.get_node_or_null("UI/PauseMenu")
	assert_not_null(pause, "paused")
	var panel: GambleStatsPanel = pause.get_node_or_null("GambleStats")
	assert_not_null(panel, "the pause menu lists the shrine's stats")
	assert_gt(panel.row_count(), 0)
	await e.tap(KEY_ESCAPE)
	await e.frames(2)
