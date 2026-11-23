extends GutTest
## The shop through real input (v0.5.0 SH): start a run (God and Blink from the dev panel, clicked with the mouse: the
## dev route, so the walk is safe and the build holds an ability you once could sell), walk with the left stick to the
## floor's shop (in a side room, on the minimap once seen; v0.8.0 SR: the biome's tent stall, its vendor behind the
## counter turning to you as you come up to it), see the prompt, press E: the shop panel opens with four priced cards
## and the world waits. Buy a card with the keyboard (arrows, Enter): it applies as a picked card, its slot reads Sold
## and the vendor nods. v0.10.5 W3-O9 (owner, 2026-11-04: "it should only show the heal, reroll and the 4 cards"): the
## panel holds exactly the 4 cards, the heal and the reroll, no salvage list and no curse lift; move down to the reroll
## with the pad (d-pad, A): its price shows on it and is paid, the unsold cards redraw, Blink stays. B closes the shop
## and play resumes.


func after_each() -> void:
	for a in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(a)


func _pad(e: E2e, button: JoyButton) -> void:
	e.joy_button(button, true)
	await e.frames(1)
	e.joy_button(button, false)
	await e.frames(2)


func test_walk_to_the_shop_buy_a_card_and_reroll() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	var layout := w.floor_layout
	assert_true(w.shop.present(), "the floor has a shop")
	assert_true(ShopPlacement.allowed(layout, w.shop.room), "in a side room")
	# v0.8.0 SR (O13): the shop is the biome's tent stall with its vendor, not the terminal.
	assert_true(main.driver.reader.shop_stall(), "the shop room has its stall")
	assert_eq(
		layout.shop_layout, StringName("shop_%s" % main.run_biome_id()), "the biome's shop room"
	)
	var stall: ShopStallView = main.view.shop_stall
	assert_not_null(stall, "the stall is drawn")
	assert_null(main.view.shop_terminal, "no terminal")
	assert_eq(stall.vendor.biome, main.run_biome_id(), "the biome's vendor")
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	while w.ability_tables[main.driver.debug.ability_choice].id != &"blink":
		await e.click_dev("NextAbility")
	await e.click_dev("GrantAbility")
	await e.frames(2)
	await e.tap(KEY_QUOTELEFT)
	var blink := Abilities.index_of_kind(w, AbilityTable.Kind.BLINK)
	assert_true(Abilities.owned(w, blink), "Blink in slot 2")
	assert_true(await e.walk_to(ShopPlacement.front(layout), 0.4), "walked up to the counter")
	await e.frames(40)
	assert_true(hud.minimap.state.is_discovered(w.shop.room), "its room is on the minimap")
	assert_eq(hud.shop.prompt_text(), tr("SHOP_PROMPT"), "the prompt by the counter")
	assert_true(stall.hot(), "the stall's lantern brightens in reach")
	assert_true(stall.vendor.has_target(), "the vendor looks at you")
	assert_true(stall.vendor.facing_target(), "and has turned to face you")
	# TEST HELPER (labelled): grant the shards directly. Earning them by input is test_e2e_rewards'
	# test_kills_earn_shards; this test is about spending them.
	w.shards = 400
	await e.tap(KEY_E)
	await e.frames(2)
	var panel := hud.shop.panel
	assert_true(w.shop.open, "E opened the shop")
	assert_true(panel.visible and panel.is_open(), "the panel shows")
	assert_eq(panel.title_text(), tr("SHOP_TITLE"))
	assert_eq(w.shop.offer.size(), 4, "four cards")
	var run := w.run_ticks
	await e.frames(20)
	assert_eq(w.run_ticks, run, "the world waits while shopping")
	# Buy the first card that can apply and that you can afford: arrows to it, Enter.
	var k := -1
	for i in w.shop.offer.size():
		if (
			k < 0
			and Shop.can_apply(w, w.shop.offer[i])
			and Shop.price(w, w.shop.offer[i]) <= w.shards
		):
			k = i
	assert_gte(k, 0, "a card to buy")
	var code := w.shop.offer[k]
	var cost := Shop.price(w, code)
	assert_eq(panel.card_price_text(k), str(cost), "the price under the card")
	for i in k:
		await e.tap(KEY_RIGHT)
	assert_eq(panel.focus_index(), k)
	var seq := w.last_event_seq()
	await e.tap(KEY_ENTER)
	await e.frames(2)
	assert_eq(w.shards, 400 - cost, "paid its price")
	assert_eq(w.shop.offer[k], ShopState.SOLD, "sold out")
	assert_eq(panel.card_price_text(k), tr("SHOP_SOLD"), "the slot reads Sold")
	var picked := false
	for ev in w.events_since(seq):
		picked = picked or (ev.kind == SimEvent.Kind.PICKUP and ev.amount == code)
	assert_true(picked, "it applied as a picked card")
	assert_true(stall.vendor.nodding(), "the vendor nods at the sale")
	gut.p("bought %s for %d" % [Offers.info(w, code)["id"], cost])
	# v0.10.5 W3-O9: only the 4 cards, the heal and the reroll.
	var values := []
	for i in 6:
		values.append(int(panel.entry(i)["value"]))
	assert_eq(values, [1, 2, 3, 4, InputFrame.PICK_SHOP_HEAL, InputFrame.PICK_SHOP_REROLL])
	assert_eq(panel.index_of_value(6), -1, "nothing after the reroll")
	assert_null(panel.find_child("ShopSalvage", true, false), "no salvage list")
	# Heal with the keyboard: the hero glows green (ShopHealGlow).
	w.actors.hp[0] = maxi(1, w.actors.hp[0] / 2)  # TEST HELPER (labelled): room for the heal
	w.shards += Shop.heal_price(w)  # TEST HELPER (labelled): the heal's price on top, so the reroll below still fits
	await _focus_to(e, panel, panel.index_of_value(InputFrame.PICK_SHOP_HEAL))
	await e.tap(KEY_ENTER)
	await e.frames(2)
	assert_eq(w.shop.last_action, ShopState.Action.HEAL, "healed")
	assert_eq(stall.heal_glow.played, 1, "the heal glows green on the hero")
	# Reroll with the pad: down to the services, along to the reroll, A.
	await _pad(e, JOY_BUTTON_DPAD_DOWN)
	await _pad(e, JOY_BUTTON_DPAD_DOWN)
	assert_eq(int(panel.entry(panel.focus_index())["row"]), 1, "down stays on the services row")
	var target := panel.index_of_value(InputFrame.PICK_SHOP_REROLL)
	while panel.focus_index() != target:
		await _pad(
			e, JOY_BUTTON_DPAD_RIGHT if panel.focus_index() < target else JOY_BUTTON_DPAD_LEFT
		)
	var price := Shop.reroll_price(w)
	assert_eq(panel.reroll_tile.price.text, str(price), "the reroll's price on its button")
	var before := w.shards
	await _pad(e, JOY_BUTTON_A)
	await e.frames(2)
	assert_eq(w.shards, before - price, "the reroll paid")
	assert_eq(w.shop.rerolls, 1)
	assert_eq(w.shop.offer[k], ShopState.SOLD, "the bought slot stays sold")
	assert_eq(w.shop.last_action, ShopState.Action.REROLL, "the unsold cards redrew")
	assert_true(Abilities.owned(w, blink), "Blink stays: nothing is sold")
	await _pad(e, JOY_BUTTON_B)
	await e.frames(2)
	assert_false(w.shop.open, "B closed the shop")
	assert_false(panel.visible)
	await e.frames(10)
	assert_gt(w.run_ticks, run, "play resumes")


## Moves the panel's focus to entry `target` with the arrow keys (rows with up / down, then along the row).
func _focus_to(e: E2e, panel: ShopPanel, target: int) -> void:
	var guard := 0
	while panel.focus_index() != target and guard < 40:
		guard += 1
		var row := int(panel.entry(panel.focus_index())["row"])
		var want := int(panel.entry(target)["row"])
		if row < want:
			await e.tap(KEY_DOWN)
		elif row > want:
			await e.tap(KEY_UP)
		else:
			await e.tap(KEY_RIGHT if panel.focus_index() < target else KEY_LEFT)


## v0.5.5 EC (owner S2, S3), real input only: buy a card, reroll (the bought slot stays Sold, only the others are
## drawn again), buy until the floor's four buys are used: the panel shows the buys left, then says the limit is
## reached, and the reroll no longer does anything.
func test_rerolls_keep_sold_slots_and_four_buys_per_floor() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	assert_true(
		await e.walk_to(ShopPlacement.front(w.floor_layout), 0.4), "walked up to the counter"
	)
	# TEST HELPER (labelled): grant the shards directly, as in the test above.
	w.shards = 5000
	await e.tap(KEY_E)
	await e.frames(2)
	var panel := hud.shop.panel
	assert_true(panel.is_open(), "the shop is open")
	assert_eq(panel.buys_text(), tr("SHOP_BUYS_LEFT") % 4, "four buys on this floor")
	var guard := 0
	var rerolled := false
	while w.shop.bought < 4 and guard < 12:
		guard += 1
		var k := -1
		for i in w.shop.offer.size():
			if k < 0 and w.shop.offer[i] >= 0 and Shop.can_apply(w, w.shop.offer[i]):
				k = i
		if k >= 0 and (rerolled or w.shop.bought == 0):
			await e.tap([KEY_1, KEY_2, KEY_3, KEY_4][k])
			await e.tap(KEY_ENTER)
			await e.frames(2)
			assert_eq(w.shop.offer[k], ShopState.SOLD, "bought slot %d" % (k + 1))
			assert_eq(panel.card_price_text(k), tr("SHOP_SOLD"))
			if w.shop.bought < 4:
				assert_eq(panel.buys_text(), tr("SHOP_BUYS_LEFT") % (4 - w.shop.bought))
			continue
		# Reroll with the keyboard: the sold slots must stay sold.
		var sold := []
		for i in w.shop.offer.size():
			if w.shop.offer[i] == ShopState.SOLD:
				sold.append(i)
		var rolls := w.shop.rerolls
		await _focus_to(e, panel, panel.index_of_value(InputFrame.PICK_SHOP_REROLL))
		await e.tap(KEY_ENTER)
		await e.frames(2)
		assert_eq(w.shop.rerolls, rolls + 1, "rerolled")
		for i: int in sold:
			assert_eq(w.shop.offer[i], ShopState.SOLD, "S2: slot %d stays sold" % (i + 1))
			assert_eq(panel.card_price_text(i), tr("SHOP_SOLD"))
		rerolled = true
		await _focus_to(e, panel, 0)
	assert_true(rerolled, "a reroll happened")
	assert_eq(w.shop.bought, 4, "four cards bought")
	assert_true(panel.buys_at_limit(), "S3: the limit is reached")
	assert_eq(panel.buys_text(), tr("SHOP_BUYS_DONE") % [4, 4], "the panel says so")
	var r := panel.index_of_value(InputFrame.PICK_SHOP_REROLL)
	assert_false(panel.entry(r)["enabled"], "the reroll is off")
	var before := w.shards
	var rolls := w.shop.rerolls
	await _focus_to(e, panel, r)
	await e.tap(KEY_ENTER)
	await e.frames(2)
	assert_eq([w.shards, w.shop.rerolls], [before, rolls], "nothing happens")
	await e.tap(KEY_ESCAPE)
	await e.frames(2)
	assert_false(w.shop.open, "Esc closes the shop")


## Audit P-12, real input only: holding Enter on Reroll rerolls once (the OS key-repeat echoes act on nothing), two
## presses inside one tick send one action, and the arrows still repeat.
func test_held_enter_on_reroll_rerolls_once() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	assert_true(
		await e.walk_to(ShopPlacement.front(w.floor_layout), 0.4), "walked up to the counter"
	)
	# TEST HELPER (labelled): grant the shards directly, as in the tests above.
	w.shards = 5000
	await e.tap(KEY_E)
	await e.frames(2)
	var panel := hud.shop.panel
	assert_true(panel.is_open(), "the shop is open")
	var r := panel.index_of_value(InputFrame.PICK_SHOP_REROLL)
	await _focus_to(e, panel, r)
	assert_eq(panel.focus_index(), r, "Reroll focused")
	var rolls := w.shop.rerolls
	# Hold Enter: one press, then the OS's key-repeat echoes over many frames.
	e.key(KEY_ENTER, true)
	await e.frames(2)
	for i in 12:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_ENTER
		ev.keycode = KEY_ENTER
		ev.pressed = true
		ev.echo = true
		e.send(ev)
		await e.frames(2)
	e.key(KEY_ENTER, false)
	await e.frames(2)
	assert_eq(w.shop.rerolls, rolls + 1, "a held Enter rerolls once")
	# Two separate presses inside one frame: one action.
	await e.tap(KEY_ENTER)
	await e.frames(2)
	assert_eq(w.shop.rerolls, rolls + 2, "a fresh press rerolls again")
	e.key(KEY_ENTER, true)
	e.key(KEY_ENTER, false)
	e.key(KEY_ENTER, true)
	e.key(KEY_ENTER, false)
	await e.frames(3)
	assert_eq(w.shop.rerolls, rolls + 3, "two presses in one tick send one action")
	# The arrows still repeat: a held Left's echoes move the focus.
	var f := panel.focus_index()
	e.key(KEY_LEFT, true)
	await e.frames(1)
	var echo := InputEventKey.new()
	echo.physical_keycode = KEY_LEFT
	echo.keycode = KEY_LEFT
	echo.pressed = true
	echo.echo = true
	e.send(echo)
	await e.frames(1)
	e.key(KEY_LEFT, false)
	await e.frames(1)
	assert_eq(panel.focus_index(), f - 2, "the arrow's echo moved the focus too")
	await e.tap(KEY_ESCAPE)
	await e.frames(2)
	assert_false(w.shop.open, "Esc closes the shop")
