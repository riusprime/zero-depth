extends GutTest
## v0.5.0 EV views: the pedestals (glow and state change no shader; v0.8.0 N17: no floating name), the drone's ring
## and the elite crowns; the event panel's cards for all seven events (cost, reward, curse mark, refusals, Leave)
## in the pick cards' look; the cursed chest card's mark; the threat panel; the recap line; and every event and
## curse string in en and es with matching placeholders.

## v0.9.0 EL (owner Q25): the Ambush Cache is deleted.
const EVENTS: Array[StringName] = [
	&"blood_price",
	&"cleansing_font",
	&"echo_mirror",
	&"overclock_vent",
	&"scrap_heap",
	&"unstable_core",
	&"wandering_drone",
]


func test_pedestals_glow_and_go_dark_without_changing_a_shader() -> void:
	var w := EventLab.world(3)
	var reader := WorldReader.new(w)
	var view := EventPedestalViews.new()
	add_child_autofree(view)
	view.setup(reader)
	view.sync(reader)
	assert_eq(view.pedestal_count(), w.ev.size())
	var before := DamageFlashKeys.of(view)
	assert_gt(before.size(), 4, "the pedestal has its pieces")
	w.actors.set_pos(0, w.ev.pos(0))
	view.sync(reader)
	assert_eq(view.label_count(), 0, "v0.8.0 N17 (O75): no name floats over it, even near")
	view._process(0.1)
	var lit := view.glyph_energy(0)
	EventLab.set_event(w, &"scrap_heap")
	w.shards = 999
	EventLab.open(w)
	EventLab.pick(w, 1)
	view.sync(reader)
	view._process(0.1)
	assert_lt(view.glyph_energy(0), lit * 0.2, "spent: it goes dark")
	assert_eq(DamageFlashKeys.of(view), before, "no shader changed")


func test_the_drone_ring_and_elite_crowns_follow_the_sim() -> void:
	var w := EventLab.world(3)
	var reader := WorldReader.new(w)
	var view := EventPedestalViews.new()
	add_child_autofree(view)
	view.setup(reader)
	EventLab.set_event(w, &"wandering_drone")
	EventLab.open(w)
	EventLab.pick(w, 1)
	view.sync(reader)
	assert_true(view.ring_visible(), "the ring shows while you defend")
	var v := EventLab.world(3)
	var rv := WorldReader.new(v)
	var crowns := EventPedestalViews.new()
	add_child_autofree(crowns)
	crowns.setup(rv)
	for k in 2:  # v0.9.0 EL: two elite archetypes (the dev route's spawn)
		Elites.spawn(v, Elites.KINDS[k], v.player_pos() + Vector2(4 + k * 2, 0), Elites.Source.DEV)
	crowns.sync(rv)
	assert_eq(crowns.crown_count(), 2, "a crown under each elite")
	assert_false(crowns.ring_visible())


func test_the_panel_shows_every_event_with_costs_rewards_curses_and_leave() -> void:
	for id in EVENTS:
		var w := EventLab.world(4242, 1, &"blade", [&"heavy_hands"])
		Stats.add_card(w, Stats.Stat.DAMAGE, 0)  # test setup: a raised stat for Echo Mirror
		EventLab.set_event(w, id)
		EventLab.open(w)
		var reader := WorldReader.new(w)
		var panel := EventPanel.new()
		add_child_autofree(panel)
		panel.sync(reader)
		var n := Events.table(w, 0).choice_count()
		assert_true(panel.is_open(), "%s opens" % id)
		assert_eq(panel.card_count(), n + 1, "%s: choices and Leave" % id)
		assert_eq(panel.card_text(n, "Title"), tr("UI_EVENT_LEAVE"))
		for c in n:
			assert_false(panel.card_text(c, "Title").is_empty(), "%s %d title" % [id, c])
			assert_false(panel.card_text(c, "Cost").is_empty(), "%s %d cost" % [id, c])
			assert_false(panel.card_text(c, "Reward").is_empty(), "%s %d reward" % [id, c])
			var cursed := reader.event_choice_curse(0, c) >= 0
			assert_eq(
				not panel.card_text(c, "Curse").is_empty(), cursed, "%s %d curse mark" % [id, c]
			)
			var ok := reader.event_choice_block(0, c) == WorldReader.EVENT_BLOCK_OK
			assert_eq(panel.card_enabled(c), ok)
			assert_eq(
				panel.card_text(c, "Block").is_empty(), ok, "%s %d says why it's refused" % [id, c]
			)
			assert_true(panel.card_fits(c), "%s %d fits its plaque (v0.6.1 R1)" % [id, c])
		gut.p("%s: %s / %s" % [id, panel.card_text(0, "Cost"), panel.card_text(0, "Reward")])


func test_a_crown_offer_puts_the_gain_left_and_the_red_curse_right() -> void:
	for id in [&"wound_spiral", &"wraith_pact", &"whispering_deep", &"echo_mirror"]:
		var w := EventLab.world(4242, 1, &"gun")
		Stats.add_card(w, Stats.Stat.DAMAGE, 1)
		EventLab.set_event(w, id)
		EventLab.open(w)
		var panel := EventPanel.new()
		add_child_autofree(panel)
		panel.sync(WorldReader.new(w))
		await wait_process_frames(4)
		assert_eq(panel.card_count(), 2)
		assert_true(panel.card_fits(0))
		assert_null(panel._beacon)
		assert_true(panel._trade.pact)
		var gain := panel._trade.find_child("RewardHead", true, false) as Label
		var price := panel._trade.find_child("CursedHead", true, false) as Label
		assert_lt(gain.global_position.x, price.global_position.x)
		var curse := panel._trade.find_child("Curse", true, false) as Label
		assert_not_null(curse)
		if curse:
			var red := curse.get_theme_color("font_color")
			assert_gt(red.r, red.g * 2)
			assert_gt(red.r, red.b * 2)
		assert_eq(panel.card_text(0, "Title"), tr("UI_PACT_SEAL"))
		assert_true(panel.card_box(0).focused)
		panel._set_focus(1)
		assert_true(panel.card_box(1).focused)
		assert_false(panel.card_box(0).focused)


func test_the_power_beacon_has_its_own_short_charge_prompt() -> void:
	var w := EventLab.world(4242, 1, &"gun")
	EventLab.set_event(w, &"wandering_drone")
	EventLab.open(w)
	var reader := WorldReader.new(w)
	var panel := EventPanel.new()
	add_child_autofree(panel)
	panel.sync(reader)
	await wait_process_frames(4)
	assert_null(panel._trade)
	assert_not_null(panel._beacon)
	assert_false(panel._head.visible or panel._desc.visible or panel._hint.visible)
	assert_eq(panel.card_count(), 2)
	assert_eq(panel.title_text(), tr("UI_BEACON_TIME") % 20)
	var face := PickPanel.card_face(panel, reader, reader.event_choice_card(0, 0))
	assert_eq(panel.card_text(0, "Reward"), face.title)
	assert_eq(panel.card_text(0, "Title"), tr("EVENT_WANDERING_DRONE_DEFEND"))
	assert_eq(panel.card_text(1, "Title"), tr("UI_EVENT_LEAVE"))
	assert_lte(panel._row.size.y, 240.0)
	assert_lte(panel._row.size.x, 560.0)


func test_a_cursed_chest_shows_both_effects_on_the_card_in_both_languages() -> void:
	var w := EventLab.world(4242)
	var chest := E2e.nearest_reward(w, RewardStore.Kind.CHEST)
	w.ev.force_curse = true
	w.shards = 999
	w.actors.set_pos(0, w.rewards.pos(chest))
	var f := InputFrame.new()
	f.pressed = InputFrame.INTERACT
	w.step(f)
	var reader := WorldReader.new(w)
	var curse := EventLab.curse_index(w, &"glass_heart")
	w.ev.cursed_curse[0] = curse
	var offer := w.rewards.offer_of(chest)
	offer[0] = Offers.curse_code(curse)
	w.rewards.set_offer(chest, offer)
	var old_locale := TranslationServer.get_locale()
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		var panel := PickPanel.new()
		add_child_autofree(panel)
		panel.sync(reader)
		panel.skip_deal()
		await wait_process_frames(3)
		assert_eq(panel.card_count(), 2)
		var slot := panel.slot(0)
		var stone := slot.card
		var drawback := stone.fx.face.get_node("Curse") as Label
		assert_eq(slot.get_child_count(), 1, "no elements below the card")
		assert_eq(drawback.text, CurseLook.sentence(panel, reader, curse))
		assert_eq(stone.desc_text(), CurseLook.up_sentence(panel, reader, curse))
		assert_string_contains(drawback.text, "−30%")
		assert_string_contains(stone.desc_text(), "+15%")
		assert_true(stone.text_fits())
		assert_gt(drawback.position.y, stone._desc.position.y)
		assert_lte(drawback.position.y + drawback.size.y, stone.gem.position.y)
		assert_true(drawback.is_visible_in_tree())
		var key := InputEventKey.new()
		key.physical_keycode = KEY_2
		key.pressed = true
		panel._input(key)
		assert_true(panel.slot(1).focused, "keyboard shortcuts still select")
		assert_true(drawback.is_visible_in_tree(), "unfocused cards still show the curse")
		for k in range(1, panel.card_count()):
			assert_eq(panel.slot(k).curse_text(), "", "card %d is clean" % k)
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_DPAD_LEFT
		pad.pressed = true
		panel._input(pad)
		assert_true(slot.focused, "the D-pad still selects")
		watch_signals(panel)
		var take := InputEventJoypadButton.new()
		take.button_index = JOY_BUTTON_A
		take.pressed = true
		panel._input(take)
		assert_signal_emitted_with_parameters(panel, "picked", [1])
		panel.hide()
	TranslationServer.set_locale(old_locale)


func test_the_threat_line_has_no_window_a_red_tier_and_one_icon_per_curse() -> void:
	var w := EventLab.world(5, 1, &"blade", [&"rooted", &"tunnel_vision"])
	var reader := WorldReader.new(w)
	var line := ThreatLine.new()
	add_child_autofree(line)
	line.sync(reader)
	assert_false(line.is_class("PanelContainer"), "no window")
	assert_eq(line.title_text(), tr("UI_THREAT") % 2)
	assert_eq(line.icon_count(), 2)
	assert_eq(line.icon_texture(0), AstralCardArt.icon(&"rooted"))
	assert_eq(line.icon_texture(1), AstralCardArt.icon(&"tunnel_vision"))
	assert_eq(line.get_child(0).get_theme_color("font_color"), ThreatLine.COLOR, "the word is red")
	Curses.add(w, EventLab.curse_index(w, &"heavy_hands"))
	line.sync(reader)
	assert_eq(line.icon_count(), 3)


func test_the_threat_panel_lists_curses_and_the_recap_counts_t() -> void:
	var w := EventLab.world(5, 1, &"blade", [&"rooted", &"tunnel_vision"])
	var reader := WorldReader.new(w)
	var panel := ThreatPanel.new()
	add_child_autofree(panel)
	panel.sync(reader)
	assert_eq(panel.title_text(), tr("UI_THREAT") % 2)
	assert_eq(panel.row_count(), 2)
	Curses.add(w, EventLab.curse_index(w, &"heavy_hands"))
	panel.sync(reader)
	assert_eq(panel.row_count(), 3)
	assert_true(panel.note_text().begins_with(tr("UI_CURSE_GAINED")), "a new curse flashes a note")
	var end := EndPanel.new(false, 0, &"", {"floor": 1, "threat": 3, "threat_peak": 3})
	add_child_autofree(end)
	assert_eq(end.recap_line("Threat"), tr("UI_RECAP_THREAT") % [3, 3])


func test_every_event_and_curse_string_is_in_both_languages() -> void:
	var rows := ReadableCause.locale_rows()
	var keys: Array[String] = []
	var repo := EventLab.repo()
	for d: EventDefinition in repo.all_of(&"events"):
		keys.append_array([String(d.name_key), String(d.desc_key)])
		for c in d.choices:
			keys.append(String(c.label_key))
	for d: CurseDefinition in repo.all_of(&"curses"):
		keys.append_array([String(d.name_key), String(d.desc_key)])
		if d.is_trade_off():
			keys.append(String(d.up_desc_key))  # v0.6.0 CU: the upside's sentence
	# v0.5.5 DS: Whispering Deep and its two choices; v0.6.0 CU: 13 curses, 8 of them with an upside
	# v0.9.0 EL: the Ambush Cache (2 keys and its choice) and Marked (3) deleted; v0.10.5 O1: the five plain curses
	assert_eq(keys.size(), 10 * 2 + 12 + 8 * 3)
	for k in keys:
		assert_true(rows.has(k), "%s is in strings.csv" % k)
		if rows.has(k):
			var en := String(rows[k][0])
			var es := String(rows[k][1])
			assert_false(en.is_empty() or es.is_empty(), "%s en and es" % k)
			assert_eq(en.count("%s"), es.count("%s"), "%s: same placeholders" % k)
