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


func _assert_spent(view: EventPedestalViews, yaw: float) -> void:
	var mat := view._glyph_mats[0]
	assert_eq(mat.albedo_color, EventPedestalViews.GLOW)
	assert_eq(mat.emission, EventPedestalViews.GLOW)
	assert_almost_eq(view.glyph_energy(0), 0.15, 0.0001)
	assert_eq(view._lights[0].light_color, EventPedestalViews.GLOW)
	assert_almost_eq(view._lights[0].light_energy, 0.15 * 1.3 / 2.6, 0.0001)
	assert_almost_eq(view._glyphs[0].position.y, EventPedestalViews.GLYPH_Y - 0.2, 0.0001)
	assert_almost_eq(view._glyphs[0].rotation.y, yaw, 0.0001)


func test_a_pedestal_settles_once_per_choice_and_again_in_a_fresh_view() -> void:
	var w := EventLab.world(3)
	var reader := WorldReader.new(w)
	var view := EventPedestalViews.new()
	add_child_autofree(view)
	view.setup(reader)
	w.shards = 999
	var elapsed := 0.0
	for attempt in 2:
		EventLab.set_event(w, &"scrap_heap")
		view._process(0.13)
		elapsed += 0.13
		assert_almost_eq(view.glyph_energy(0), EventPedestalViews.GLYPH_ENERGY, 0.0001)
		var y := EventPedestalViews.GLYPH_Y + sin(elapsed * 2.0) * 0.06
		assert_almost_eq(view._glyphs[0].position.y, y, 0.0001, "the clock runs while spent")
		var yaw := view._glyphs[0].rotation.y
		EventLab.open(w)
		EventLab.pick(w, 1)
		assert_eq(reader.event_state(0), WorldReader.EVENT_DONE)
		view._process(0.07)  # No intervening sync.
		_assert_spent(view, yaw)
		# A test-only marker exposes a redundant setter even when the real value stays constant.
		view._glyph_mats[0].emission_energy_multiplier = 0.5
		view._process(0.29)
		assert_eq(view.glyph_energy(0), 0.5, "no rewrite after choice %d" % (attempt + 1))
		elapsed += 0.07 + 0.29
	var fresh := EventPedestalViews.new()
	add_child_autofree(fresh)
	fresh.setup(reader)
	fresh.sync(reader)
	fresh.sync(reader)
	fresh._process(0.19)
	_assert_spent(fresh, 0.0)


func test_a_spent_first_pedestal_keeps_the_next_drone_pulsing_and_turning() -> void:
	var w := EventLab.world(301)  # Two ordinary pedestals.
	var reader := WorldReader.new(w)
	EventLab.set_event(w, &"scrap_heap")
	w.shards = 999
	EventLab.open(w)
	EventLab.pick(w, 1)
	EventLab.set_event(w, &"wandering_drone", 1)
	EventLab.open(w, 1)
	EventLab.pick(w, 1)
	assert_eq(reader.event_state(0), WorldReader.EVENT_DONE)
	assert_eq(reader.event_state(1), WorldReader.EVENT_ACTIVE)
	var view := EventPedestalViews.new()
	add_child_autofree(view)
	view.setup(reader)
	view.sync(reader)
	view._process(0.11)
	var energy := view.glyph_energy(1)
	var yaw := view._glyphs[1].rotation.y
	# The Beacon's turn and pulse follow charge progress, including on a paused frame.
	w.ev.defend_ticks += 15
	view.sync(reader)
	view._process(0.17)
	_assert_spent(view, 0.0)
	assert_eq(view._lights[1].light_color, EventPedestalViews.GUARD)
	assert_ne(view.glyph_energy(1), energy, "the drone still pulses")
	assert_ne(view._glyphs[1].rotation.y, yaw, "the Beacon still turns")


func test_a_spent_power_beacon_keeps_its_shimmer_and_follows_motion_settings() -> void:
	var w := EventLab.world(4242)
	EventLab.set_event(w, &"wandering_drone")
	var reader := WorldReader.new(w)
	var view := EventPedestalViews.new()
	add_child_autofree(view)
	view.setup(reader)
	var crystal := view._crystals[0]
	EventLab.open(w)
	EventLab.pick(w, 1)
	w.ev.defend_ticks = w.ev.defend_total - 1
	view.sync(reader)
	view._process(0.1)
	assert_gt(crystal.get_shader_parameter("progress"), 0.9)
	Events.advance(w)
	view.sync(reader)
	view._process(0.1)
	assert_eq(reader.event_state(0), WorldReader.EVENT_DONE)
	assert_false(view.ring_visible())
	assert_eq(crystal.get_shader_parameter("progress"), 0.0)
	var dim := 0.15 / EventPedestalViews.GLYPH_ENERGY
	# A successful grant has a brief flash before the spent shimmer.
	assert_gt(crystal.get_shader_parameter("energy"), dim)
	w.tick += 26
	view._process(0.1)
	assert_almost_eq(crystal.get_shader_parameter("energy"), dim, 0.0001)
	assert_eq(view._lights[0].light_color, EventPedestalViews.GUARD)
	var motion := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = true
	view._process(0.1)
	assert_eq(crystal.get_shader_parameter("clock"), 0.0)
	ViewPrefs.reduced_motion = false
	view._process(0.2)
	var clock: float = crystal.get_shader_parameter("clock")
	view._process(0.3)
	assert_almost_eq(crystal.get_shader_parameter("clock"), clock + 0.3, 0.0001)
	ViewPrefs.reduced_motion = motion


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


func test_resume_mid_charge_pays_once_and_shows_the_actual_fallback_once() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var plan := FloorPlan.next_floor(SaveLab.run_state(3, 1), def.biomes, {}, true)
	plan.repo = repo
	plan.build()
	var w := plan.world
	w.boss_flow.arrive_left = 0
	var k := w.ev.size()
	w.ev.add(
		w.take_id(),
		w.player_pos(),
		w.floor_layout.start_room,
		EventLab.event_index(w, &"wandering_drone")
	)
	EventLab.open(w, k)
	EventLab.pick(w, 1)
	assert_eq(w.ev.defend, k)
	w.ev.roll_card[k * Events.MAX_CHOICES] = -1  # A legacy acceptance without a preview.
	w.ev.defend_ticks = w.ev.defend_total - 2
	var saver := RunSaver.new(RunSaveStore.new())
	saver.begin_floor(w, plan.run, plan.stage_seed)
	EventLab.idle(w, 1)
	saver.close()
	var back := FloorPlan.continued(plan.run_id, saver.usable(), true)
	back.repo = repo
	back.build()
	assert_eq(back.err, "")
	w = back.world
	assert_eq(w.ev.defend_ticks, w.ev.defend_total - 1)
	var reader := WorldReader.new(w)
	var hud := EventHud.new()
	add_child_autofree(hud)
	hud.sync(reader)
	assert_false(hud.payout.visible)
	saver.begin_floor(w, back.run, back.stage_seed)
	EventLab.idle(w, 1)
	assert_true(saver.after_tick(w, back.run, back.stage_seed))
	saver.close()
	hud.sync(reader)
	var paid := reader.beacon_received()
	assert_gte(paid, 0)
	assert_eq(RunPowers.copies(w, Offers.power_of(paid)), 1)
	assert_true(hud.payout.visible)
	assert_eq(hud.payout._title.text, tr(reader.card_info(paid).name_key))
	assert_not_null(hud.payout._icon.texture)
	var fresh := EventHud.new()
	add_child_autofree(fresh)
	var spent := FloorPlan.continued(plan.run_id, saver.usable(), true)
	spent.repo = repo
	spent.build()
	assert_eq(spent.err, "")
	assert_eq(spent.world.ev.defend, -1)
	assert_eq(RunPowers.copies(spent.world, Offers.power_of(paid)), 1)
	fresh.sync(WorldReader.new(spent.world))
	assert_false(fresh.payout.visible, "a spent floor must not replay its receipt")
	EventLab.idle(w, 110)
	hud.sync(reader)
	assert_true(hud.payout.visible)
	EventLab.idle(w, 13)
	hud.sync(reader)
	assert_false(hud.payout.visible)
	assert_eq(RunPowers.copies(w, Offers.power_of(paid)), 1)


func test_core_and_beacon_have_distinct_models_and_charge_freezes_outside() -> void:
	var w := EventLab.world(3)
	EventLab.set_event(w, &"unstable_core")
	var reader := WorldReader.new(w)
	var saved := ViewPrefs.effects_density
	for level: String in ["low", "high"]:
		ViewPrefs.effects_density = level
		var core := EventPedestalViews.new()
		add_child_autofree(core)
		core.setup(reader)
		assert_true(core.pedestal_root(0).has_node("UnstableCore"))
		assert_false(core.pedestal_root(0).has_node("PowerBeacon"))
	ViewPrefs.effects_density = saved
	EventLab.set_event(w, &"wandering_drone")
	var view := EventPedestalViews.new()
	add_child_autofree(view)
	view.setup(reader)
	assert_true(view.pedestal_root(0).has_node("PowerBeacon"))
	EventLab.open(w)
	EventLab.pick(w, 1)
	w.ev.defend_ticks = 600
	w.actors.set_pos(0, w.ev.pos(0) + Vector2.RIGHT * (reader.event_defend_radius_m() + 2))
	view.sync(reader)
	view._process(0.01)
	var angle := view._glyphs[0].rotation.y
	var energy := view.glyph_energy(0)
	EventLab.idle(w, 8)
	view.sync(reader)
	view._process(0.2)
	assert_eq(view._glyphs[0].rotation.y, angle)
	assert_eq(view.glyph_energy(0), energy)
	assert_eq(reader.event_defend_progress(), 0.5)


func test_beacon_gets_one_clear_row_between_notices_and_the_phase_change() -> void:
	var w := EventLab.world(3)
	w.spawner.curve = ContentCompiler.compile_floor_spawning(EventLab.repo(), 1).curve
	w.actors.invuln[0] = 1000
	EventLab.set_event(w, &"wandering_drone")
	var reader := WorldReader.new(w)
	var hud := Hud.new()
	add_child_autofree(hud)
	hud.sync(reader)
	EventLab.open(w)
	w.ev.roll_card[0] = Offers.power_code(RunPowers.Kind.BELL)
	EventLab.pick(w, 1)
	w.ev.defend_ticks = w.ev.defend_total - 1
	hud.sync(reader)
	assert_false(hud.events.status_text().is_empty())
	var status := hud.events.get_node("EventStatus") as Label
	assert_gte(hud.phase_hud.offset_top, status.position.y + status.get_combined_minimum_size().y)
	assert_true(reader.has_curve())
	w.run_ticks += w.spawner.curve.ticks_to_next(w.run_ticks)
	EventLab.idle(w, 1)
	hud.sync(reader)
	var payout := hud.events.payout
	assert_true(payout.visible)
	assert_true(hud.notices.is_empty(), "the Beacon card replaces the small pickup line")
	assert_true(hud.phase_hud.banner.visible)
	assert_false(hud.phase_hud.phase_label.visible, "announce a phase only once")
	assert_gte(hud.phase_hud.offset_top, payout.position.y + payout.size.y + Hud.STACK_GAP)
	# A simultaneous normal pickup stays visible, even with the same card and tick.
	var paid := reader.beacon_received()
	var pickup := w.emit_event(SimEvent.Kind.PICKUP, w.take_id(), 0, 0, w.player_pos())
	pickup.tick = reader.event_done_tick()
	pickup.amount = paid
	hud.sync(reader)
	assert_eq(hud.notices.line_count(), 1)
	hud.notices.add_item(&"ember_core", Color.WHITE, "Fire")
	hud.notices.add_item(&"frost_core", Color.WHITE, "Frost")
	for ticks in [0, 12, 85, 16]:
		EventLab.idle(w, ticks)
		hud.sync(reader)
		var lower := hud.notices.position.y + hud.notices.stack_height() + Hud.STACK_GAP
		assert_gte(payout.position.y, lower, "the card clears unrelated pickups")
		assert_gte(hud.phase_hud.offset_top, payout.position.y + payout.size.y + Hud.STACK_GAP)
	hud.phase_hud._process(5.0)
	hud.notices.clear()
	await wait_process_frames(2)
	EventLab.idle(w, 8)
	hud.sync(reader)
	assert_false(payout.visible)
	assert_true(hud.phase_hud.phase_label.visible)
	assert_eq(hud.phase_hud.offset_top, PhaseHud.TOP, "the freed row closes")


func test_beacon_waits_for_a_three_of_a_kind_exchange_and_honours_a_skip() -> void:
	for delay in [0, 156]:
		_check_beacon_swap(delay, false)
		_check_beacon_swap(delay, true)


func _check_beacon_swap(delay: int, accept: bool) -> void:
	var w := EventLab.world(3)
	EventLab.set_event(w, &"wandering_drone")
	w.challenge_id = &"three_of_a_kind"
	for k in [RunPowers.Kind.BELL, RunPowers.Kind.VALVE, RunPowers.Kind.HOSPITAL]:
		assert_true(RunPowers.take(w, k))
	var reader := WorldReader.new(w)
	var hud := EventHud.new()
	add_child_autofree(hud)
	hud.sync(reader)
	EventLab.open(w)
	w.ev.roll_card[0] = Offers.power_code(RunPowers.Kind.SENTENCE)
	EventLab.pick(w, 1)
	w.ev.defend_ticks = w.ev.defend_total - 1
	EventLab.idle(w, 1)
	assert_true(reader.challenge_swap())
	hud.sync(reader)
	assert_false(hud.payout.visible)
	var resumed := EventHud.new()
	add_child_autofree(resumed)
	resumed.sync(reader)
	assert_false(resumed.payout.visible)
	for i in delay:
		EventLab.idle(w, 1)
		hud.sync(reader)
	assert_false(hud.payout.visible, "no grant while the player reads the choice")
	EventLab.pick(w, InputFrame.PICK_SWAP_BASE if accept else InputFrame.PICK_CANCEL)
	hud.sync(reader)
	resumed.sync(reader)
	assert_eq(resumed.payout.visible, accept, "a HUD opened at the choice sees the grant")
	assert_eq(hud.payout.visible, accept)
	assert_eq(RunPowers.copies(w, RunPowers.Kind.SENTENCE), int(accept))
	EventLab.idle(w, 116)
	hud.sync(reader)
	assert_eq(hud.payout.visible, accept, "the two seconds start at acceptance")
	EventLab.idle(w, 5)
	hud.sync(reader)
	assert_false(hud.payout.visible)


func test_beacon_all_powers_capped_shows_the_epic_stat_granted_instead() -> void:
	var w := EventLab.world(3)
	EventLab.set_event(w, &"wandering_drone")
	var reader := WorldReader.new(w)
	var hud := EventHud.new()
	add_child_autofree(hud)
	hud.sync(reader)
	EventLab.open(w)
	EventLab.pick(w, 1)
	w.power_counts = PackedInt32Array(RunPowers.CAP)
	w.ev.defend_ticks = w.ev.defend_total - 1
	EventLab.idle(w, 1)
	hud.sync(reader)
	var paid := reader.beacon_received()
	assert_eq(Offers.type_of(paid), Offers.STAT)
	assert_eq(Offers.rarity_of(paid), Stats.Rarity.EPIC)
	assert_true(hud.payout.visible)
	assert_eq(hud.payout._title.text, tr(reader.card_info(paid).name_key))
	assert_not_null(hud.payout._icon.texture)


func test_spent_core_keeps_the_same_model_after_return_and_continue() -> void:
	var w := EventLab.world(3)
	EventLab.set_event(w, &"unstable_core")
	EventLab.open(w)
	EventLab.pick(w, 1)
	w.actors.set_pos(0, w.floor_layout.start_pos)
	EventLab.idle(w, 5)
	var back := EventLab.world(3)
	assert_eq(WorldSnapshot.apply(back, w.to_snapshot()), "")
	var reader := WorldReader.new(back)
	var view := EventPedestalViews.new()
	add_child_autofree(view)
	view.setup(reader)
	EventLab.open(back)
	view.sync(reader)
	view._process(0.1)
	assert_eq(back.ev.open, -1)
	assert_eq(reader.event_state(0), WorldReader.EVENT_DONE)
	assert_true(view.pedestal_root(0).has_node("UnstableCore"))
	assert_lt(view.glyph_energy(0), 0.3)
