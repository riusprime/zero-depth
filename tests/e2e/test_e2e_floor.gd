extends GutTest
## The floor through real input (PLAN v0.2.0 F; v0.3.0 E replaced the pedestals): it has free altars and shard
## chests on the item spots (v0.9.0 FV: as many as its room band gives, floor 1 two altars and 1-2 chests; one
## per room outside the sealed arena, which is filled first; none in the start hall) and the sealed gate. Walking
## (left stick only) to the nearest altar shows the interact prompt; pad X opens it, the 3-card pick appears, d-pad
## right and A take the 2nd card: the item is owned, the altar is gone, the HUD card names the item and the icon row
## gains one (v0.11.0 F12: the HUD names the card as a ticker line).


func after_each() -> void:
	for a in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(a)


func test_the_floor_has_altars_chests_and_a_gate() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	assert_not_null(e.world().floor_layout, "the game runs on a generated floor")
	var w := e.world()
	var layout := w.floor_layout
	assert_eq(w.pickups.size(), 0, "no v0.2.0 pedestals")
	var altars := 0
	var chests := 0
	var rooms := {}
	for i in w.rewards.size():
		var room := layout.room_of(w.rewards.pos(i))
		assert_ne(room, layout.start_room, "no altar or chest in the start hall")
		# v0.5.5 AR: the sealed arenas' spots are filled first (all of them) and stay locked until cleared; every
		# other room holds one.
		if layout.arena_rooms.has(room):
			assert_true(Arenas.locked(w, i), "a reward in the sealed arena is locked")
		else:
			assert_false(rooms.has(room), "one per room outside the arenas")
		rooms[room] = true
		if w.rewards.kind[i] == RewardStore.Kind.ALTAR:
			altars += 1
		else:
			chests += 1
	# v0.9.0 FV (owner Q24, "Scale with floor size"): the counts are the floor's room band's (floor 1: 2 altars,
	# 1-2 chests; the boss room not counted).
	var counts := w.reward_table.counts_for(
		layout.room_count() - (1 if layout.boss_room >= 0 else 0)
	)
	assert_eq(counts, PackedInt32Array([2, 2, 1, 2]), "floor 1's band")
	assert_between(altars, counts[0], counts[1], "the band's free altars")
	assert_between(chests, counts[2], counts[3], "the band's chests")
	assert_eq(main.view.rewards.count(), w.rewards.size(), "each one is drawn")
	assert_true(main.view.stage.covers_ground(layout.start_pos), "ground under the start")
	var b := layout.bounds
	var void_found := false
	for k in 400:
		var p := (
			b.position
			+ Vector2(b.size.x * float(k % 20) / 20.0, b.size.y * float(k - k % 20) / 400.0)
		)
		if layout.room_of(p) == -1 and not main.view.stage.covers_ground(p):
			void_found = true
	assert_true(void_found, "the space between rooms has no ground (v0.2.0 I)")
	assert_not_null(main.view.gate, "the gate is placed")
	assert_true(main.view.gate.is_sealed())


func test_walk_to_an_altar_and_take_the_second_card_with_the_pad() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	var target_i := E2e.nearest_reward(w, RewardStore.Kind.ALTAR)
	var altar_id := w.rewards.ids[target_i]
	assert_eq(hud.prompt_text(), "", "no prompt far from the altars")
	assert_eq(hud.item_icon_count(), 0)
	var reached: bool = await e.walk_to(
		w.rewards.pos(target_i), w.reward_table.interact_radius_m * 0.6
	)
	assert_true(reached, "walked up to the altar")
	assert_false(w.player_dead(), "survived the walk")
	await e.frames(2)
	assert_eq(hud.prompt_text(), tr("REWARD_OPEN_ALTAR"), "the prompt says how to open it")
	e.joy_button(JOY_BUTTON_X, true)
	await e.frames(1)
	e.joy_button(JOY_BUTTON_X, false)
	await e.frames(2)
	var panel := hud.pick_panel()
	assert_eq(w.choosing, altar_id, "pad X opened the altar")
	assert_true(panel.is_open(), "the 3-card pick shows")
	assert_eq(panel.card_count(), 3)
	assert_eq(panel.title_text(), tr("PICK_TITLE_ALTAR"))
	var offer := w.rewards.offer_of(w.rewards.index_of(altar_id))
	var reader := main.driver.reader
	for k in 3:  # v0.4.0 BS: a card is a mod, an ability or a stat card (PickPanel.card_face)
		assert_eq(
			panel.slot(k).card.title_text(),
			PickPanel.card_face(self, reader, offer[k])["title"],
			"card %d" % k
		)
		var info := reader.card_info(offer[k])  # v0.8.0 MU: a stone tablet in the card family's colour
		var fam := CardFrames.family(info["id"], int(info["type"]), panel.slot(k).tier)
		assert_eq(
			panel.slot(k).colour_id(),
			CardFrames.frame_of(fam),
			"card %d wears its family's colour" % k
		)
		assert_true(panel.slot(k).card is StoneCard, "card %d is a carved stone tablet" % k)
		assert_true(panel.slot(k).card.text_fits(), "card %d: its text fits the tablet" % k)
	var tick := w.tick
	var hp := w.actors.hp[0]
	await e.frames(30)
	assert_eq(w.tick, tick + 30, "the clock runs while choosing")
	assert_eq(w.actors.hp[0], hp, "nothing hurts you while you choose")
	assert_eq(panel.focus_index(), 0)
	e.joy_button(JOY_BUTTON_DPAD_RIGHT, true)
	e.joy_button(JOY_BUTTON_DPAD_RIGHT, false)
	await e.frames(1)
	assert_eq(panel.focus_index(), 1, "d-pad right moved to the 2nd card")
	e.joy_button(JOY_BUTTON_A, true)
	e.joy_button(JOY_BUTTON_A, false)
	await e.frames(3)
	assert_eq(w.choosing, -1, "the pick closed the choice")
	assert_false(panel.is_open())
	var face := PickPanel.card_face(self, reader, offer[1])
	match Offers.type_of(offer[1]):
		Offers.MOD:
			assert_eq(w.items_owned, PackedInt32Array([offer[1]]), "the 2nd card's item is owned")
		Offers.ABILITY:
			assert_true(Abilities.owned(w, Offers.ability_of(offer[1])), "the 2nd card's ability")
		Offers.STAT:
			assert_ne(
				Stats.value(w, Offers.stat_of(offer[1])), Stats.BASE[Offers.stat_of(offer[1])]
			)
	assert_eq(w.rewards.index_of(altar_id), -1, "the altar is consumed")
	assert_eq(main.view.rewards.node_of(altar_id), null, "and gone from the view")
	assert_true(hud.notices.texts().has(face["title"]), "the ticker names the card taken")
	assert_ne(hud.card_mode(), &"pickup", "no pickup card in the centre any more")
	var mod := Offers.type_of(offer[1]) == Offers.MOD
	assert_eq(hud.item_icon_count(), 1 if mod else 0, "a mod joins the carried-items row")


## v0.11.0 F12 (owner: "it is just a notification"): a pickup makes a line in the ticker under the top plate, with
## no card in the centre, and the line is gone after its hold. Real input only (the pad walks, opens and picks).
func test_a_pickup_is_a_ticker_line_that_goes_after_its_hold() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	var target_i := E2e.nearest_reward(w, RewardStore.Kind.ALTAR)
	var reached: bool = await e.walk_to(
		w.rewards.pos(target_i), w.reward_table.interact_radius_m * 0.6
	)
	assert_true(reached, "walked up to the altar")
	await e.frames(2)
	assert_true(hud.notices.is_empty(), "nothing yet")
	e.joy_button(JOY_BUTTON_X, true)
	await e.frames(1)
	e.joy_button(JOY_BUTTON_X, false)
	await e.frames(2)
	e.joy_button(JOY_BUTTON_A, true)
	e.joy_button(JOY_BUTTON_A, false)
	await e.frames(3)
	assert_eq(w.choosing, -1, "the pick closed")
	assert_eq(hud.notices.line_count(), 1, "the card taken is one ticker line")
	var plate := main.get_node("UI/Hud/TopPlate") as Control
	assert_gte(
		hud.notices.get_global_rect().position.y,
		plate.get_global_rect().end.y,
		"under the top plate"
	)
	assert_ne(hud.card_mode(), &"pickup", "no pickup card")
	# The ticker waits behind the outgoing cards. Measure the hold from its first visible frame.
	assert_false(hud.notices.is_visible_in_tree(), "no text behind the card animation")
	for frame in ceili(PickPanel.OUTRO_S * 60.0) + 2:
		if hud.notices.is_visible_in_tree():
			break
		await e.frames(1)
	assert_true(hud.notices.is_visible_in_tree(), "the ticker returns with the HUD")
	await e.frames(int(NoticeTicker.HOLD * 60.0) - 3)
	assert_eq(hud.notices.line_count(), 1, "the entire hold is readable")
	var line := hud.notices.get_child(0) as Control
	assert_eq(line.modulate.a, 1.0, "the hidden interval did not eat into the hold")
	await e.frames(int(NoticeTicker.FADE_OUT * 30.0) + 3)
	assert_between(line.modulate.a, 0.3, 0.7, "the notice fades after its hold")
	await e.frames(ceili(NoticeTicker.FADE_OUT * 30.0) + 3)
	assert_true(hud.notices.is_empty(), "never permanent: gone after its hold")
