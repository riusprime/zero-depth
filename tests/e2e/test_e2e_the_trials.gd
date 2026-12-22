extends GutTest
## Walk the live hall into The Trials and back, using real keyboard and pad events.

const Session := preload("res://src/app/the_trials/trial_session.gd")


func after_each() -> void:
	E2e.center_sticks()
	for input in [
		&"ui_accept",
		&"interact",
		&"pause",
		&"dash",
		&"shoot",
		&"primary",
		&"ui_down",
		&"move_up",
		&"move_left"
	]:
		Input.action_release(input)


func test_the_three_knocks_unlock_a_separate_keeper_session() -> void:
	var profile := ProfileStore.new("")
	for def in CollectibleBook.defs(ContentRepository.load_all()):
		if def.id != &"aligned_key":
			CollectibleBook.record(profile, def.id, 1)
	var e := E2e.new(self)
	e.real_start = true
	var saves := RunSaveStore.new("")
	var main: Main = await e.boot(profile, saves, 114)
	var walk := HubWalk.new(e)
	assert_true(await walk.enter())
	await _approach_pedestal(main, walk)
	assert_true(main.hub.pedestal_ready())
	assert_false(main.hub.trials_ready())
	for i in 3:
		await e.tap(KEY_E)
	assert_true(CollectibleBook.found(profile, &"aligned_key"))
	assert_false(main.hub.trials_ready(), "the third knock has its own reply")
	await e.frames(HubSession.FOUND_LINE_TICKS + 3)
	assert_true(main.hub.trials_ready())
	assert_eq(main.hub.hud.prompt_text(), tr("TR_ENTER"))
	var fragments := MetaProgress.fragments(profile)
	await e.tap(KEY_E)
	await e.frames(36)
	var session := main.trials as Session
	assert_not_null(session)
	if session == null:
		return
	assert_null(main.hub)
	assert_null(main.run)
	assert_true(session.altars.visible)
	assert_eq(session.view.encounter_bosses, PackedInt32Array(session.sim.CHAMPIONS))
	assert_false(session.draft.visible)
	assert_eq(session.sim.combat_ticks, 0)
	var campaign := IsoRig.new()
	assert_eq(session.view.rig.view_size, campaign.view_size)
	assert_eq(session.view.rig.pitch_deg, campaign.pitch_deg)
	assert_eq(session.view.rig.dead_zone_m, campaign.dead_zone_m)
	campaign.free()
	await e.tap(KEY_E)
	assert_true(session.sim.at_altars(), "Cannot claim from across the room")
	await _walk_to_center(e, session)
	assert_false(session.altars.visible)
	assert_true(session.sim.ledger.mutations.has(&"fork"))
	assert_eq(session.sim.phase_number, 1)
	assert_gt(session.view.rig.position.distance_to(SimPlane.to_3d(session.sim.centre)), 0.1)
	e.mouse_button(MOUSE_BUTTON_RIGHT, true)
	await e.frames(12)
	e.mouse_button(MOUSE_BUTTON_RIGHT, false)
	assert_gt(session.sim.shot_count, 0, "Keeper can fire the Pulse Gun")
	await e.tap(KEY_SPACE)
	await e.frames(2)
	assert_true(session.sim.is_dashing())
	await e.tap(KEY_ESCAPE)
	assert_true(session.menu.visible)
	var now := session.sim.tick
	var description := session.menu._description.text
	await e.tap(KEY_RIGHT)
	assert_ne(session.menu._description.text, description, "Inspect a power while paused")
	await e.tap(KEY_LEFT)
	assert_eq(session.menu._description.text, description)
	await e.frames(20)
	assert_eq(session.sim.tick, now)
	await e.tap(KEY_ESCAPE)
	await e.frames(2)
	assert_gt(session.sim.tick, now)
	e.joy_button(JOY_BUTTON_START, true)
	e.joy_button(JOY_BUTTON_START, false)
	await e.frames(3)
	assert_true(session.menu.visible)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_ENTER)
	for i in 10000:
		if session.ready_to_play:
			break
		await e.frames(1)
	assert_true(session.ready_to_play)
	assert_eq(session.sim.ledger.crowns, 0)
	assert_eq(session.sim.phase_number, 0, "restart goes back to the opening relic")
	assert_eq(session.sim.seed_value, 115)
	await _play_champion(e, session)
	await e.tap(KEY_ESCAPE)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_ENTER)
	await e.frames(6)
	assert_null(main.trials)
	assert_not_null(main.hub)
	if main.hub != null:
		assert_true(main.hub.trials_ready(), "the key works on a return visit")
	assert_eq(MetaProgress.fragments(profile), fragments)
	assert_false(saves.has_save())


func test_a_saved_duelist_can_visit_the_trials_as_keeper_then_continue() -> void:
	var profile := ProfileStore.new("")
	for def in CollectibleBook.defs(ContentRepository.load_all()):
		CollectibleBook.record(profile, def.id, 1)
	FloorPlan.Roster.remember(profile, &"blade")
	var saves := RunSaveStore.new("")
	var e := E2e.new(self)
	e.real_start = true
	var main: Main = await e.boot(profile, saves, 114)
	await e.start_from_menu(&"blade")
	assert_eq(main.run.build_id, &"blade")
	var seed_value := e.world().seed_value
	var floor_number := main.run.floor_index
	var saved_tick := int(main.saves.last["tick"])
	var walk := HubWalk.new(e)
	assert_true(await walk.from_run())
	var saved := saves.read()
	assert_false(saved.is_empty())
	await _approach_pedestal(main, walk)
	assert_true(main.hub.trials_ready())
	await e.tap(KEY_E)
	await e.frames(36)
	var session := main.trials as Session
	assert_not_null(session)
	if session == null:
		return
	await _walk_to_center(e, session)
	assert_eq(session.sim.phase_number, 1)
	await e.tap(KEY_ESCAPE)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_ENTER)
	await e.frames(6)
	assert_null(main.trials)
	assert_true(saves.read() == saved, "Trial play leaves the whole campaign save intact")
	assert_true(await walk.to_main_menu())
	var focus := main.get_viewport().gui_get_focus_owner()
	assert_not_null(focus)
	if focus == null:
		return
	assert_eq(focus.name, &"Continue")
	if focus.name != &"Continue":
		return
	# Read the rebuilt room before its first tick.
	e.key(KEY_ENTER, true)
	e.key(KEY_ENTER, false)
	await main.loads.finished
	assert_true(main.is_playing())
	assert_eq(main.run.build_id, &"blade")
	assert_eq(main.run.floor_index, floor_number)
	assert_eq(e.world().seed_value, seed_value)
	assert_eq(e.world().tick, saved_tick)
	assert_true(await e.landed())
	await e.frames(3)
	assert_gt(e.world().tick, saved_tick)


func _approach_pedestal(main: Main, walk: HubWalk) -> void:
	var path: Array[Vector2] = [
		Vector2(-6, -6), Vector2(-6, 6), Vector2(-1.2, 12.5), Vector2(0, 15), main.hub.hub.alcove_at
	]
	await walk.walk_through(path, 0.9)


func _walk_to_center(e: E2e, session: Session) -> void:
	e.key(KEY_W, true)
	await e.frames(33)
	e.key(KEY_W, false)
	await e.frames(5)
	assert_eq(session.sim.nearby, 1)
	await e.tap(KEY_E)
	await e.frames(4)


func _play_blade(e: E2e, session: Session) -> void:
	e.key(KEY_W, true)
	e.key(KEY_A, true)
	for _i in 100:
		await e.frames(1)
		if session.sim.nearby == 0:
			break
	e.key(KEY_A, false)
	e.key(KEY_W, false)
	assert_eq(session.sim.nearby, 0)
	await e.tap(KEY_E)
	assert_true(session.sim.equipment.melee)
	e.mouse_button(MOUSE_BUTTON_LEFT, true)
	await e.frames(125)
	e.mouse_button(MOUSE_BUTTON_LEFT, false)
	assert_gt(session.sim.shot_count, 0, "holding left mouse reached the blade finisher")


func _finish_survival(e: E2e, session: Session) -> void:
	var w := session.sim
	var revealed: Array[int] = []
	var collect := func(tier: int) -> void: revealed.append(tier)
	session.draft.revealed.connect(collect)
	w.combat_ticks = w.director.duration - 1
	await e.frames(3)
	assert_true(session.draft.visible)
	assert_eq(w.ledger.phase, &"draft")
	# A school preview is still interactive until we take the fifth attack.
	var preview := w.ledger.school_offers[posmod(w.ledger.default_school + 1, 5)].id
	await e.tap(KEY_DOWN)
	var best := 0
	for offer in w.ledger.offers:
		if offer.tier != 3:
			best = maxi(best, offer.tier)
	await e.tap(KEY_ESCAPE)
	assert_true(session.menu.visible)
	await e.tap(KEY_ESCAPE)
	assert_true(session.draft.visible)
	assert_eq(w.ledger.school_offers[session.draft.school].id, preview)
	await e.tap(KEY_ENTER)
	await e.frames(3)
	assert_eq(revealed, [best])
	session.draft.revealed.disconnect(collect)
	assert_true(preview in w.ledger.spells)
	assert_eq(w.spell_slots.size(), w.ledger.spells.size())


func _play_champion(e: E2e, session: Session) -> void:
	# Use the actual inputs for two altars, both kinds of modal choice and the
	# transition into a second cycle. Skip the wait, as the unit walks a full timer.
	var w := session.sim
	w.ledger.wave = 3
	w.ledger.crowns = 9
	await _play_blade(e, session)
	assert_eq(w.phase_number, 4)
	await _finish_survival(e, session)
	assert_true(w.at_altars())
	assert_true(session.altars.visible)
	assert_false(session.driver.paused)
	await e.tap(KEY_ESCAPE)
	assert_true(session.menu.visible)
	await e.tap(KEY_ESCAPE)
	assert_false(session.menu.visible)
	assert_false(session.draft.visible)
	await _walk_to_center(e, session)
	assert_eq(w.ledger.relics.size(), 2)
	await _finish_survival(e, session)
	assert_eq(w.phase_number, 6)
	var actors := session.view.actors
	var stock := actors.bosses._stock
	var kind := w.director.star_kind
	assert_eq(stock.size(), w.CHAMPIONS.size())
	var staged := stock.get(kind) as BossAvatar
	assert_not_null(staged)
	if staged != null:
		assert_false(staged.is_visible_in_tree())
		assert_false(staged.can_process())
	w.combat_ticks = w.Director.STAR_AT - w.Director.TELL - 1
	await e.frames(w.Director.TELL + 3)
	assert_true(w.boss_alive())
	var active := actors.actor_node(w.star_id)
	assert_not_null(active)
	if active != null:
		assert_true(active.get_meta(&"enemy_avatar") == staged, "the prepared model enters combat")
		assert_false(stock.has(kind))
	var i := w.actors.index_of(w.star_id)
	if i < 1:
		return
	var p := w.actors.pos(i)
	w.actors.invuln[i] = 0
	Damage.hit(w, i, 100000, 0, 0, w.take_root(), SimEvent.TAG_AREA, p, p)
	await e.frames(8)
	assert_false(session.draft.visible, "killing a champion does not skip the timer")
	w.combat_ticks = w.director.duration - 1
	await e.frames(3)
	assert_true(session.draft.visible)
	assert_false(session.menu.visible)
	assert_eq(w.ledger.phase, &"draft")
	assert_eq(stock.size(), w.CHAMPIONS.size())
	var next := stock.get(kind) as BossAvatar
	assert_not_null(next)
	assert_true(next != staged, "a new champion waits for the next rotation")
	assert_eq(w.ledger.crowns, 18)
	assert_true(session.draft._description.text.contains(tr("TR_PICK_CONTINUE") % 7))
	assert_eq(w.ledger.spells.size(), 3)
	await e.tap(KEY_UP)
	var fourth := w.ledger.school_offers[session.draft.school].id
	await e.tap(KEY_ENTER)
	assert_eq(w.ledger.spells[3], fourth)
	assert_eq(w.ledger.phase, &"shop")
	await e.tap(KEY_ESCAPE)
	await e.frames(3)
	assert_eq(w.phase_number, 7)
	assert_eq(w.cycle(), 2)
	assert_eq(w.spell_slots[3], w.SPELL_IDS[fourth])
	assert_true(w.ledger.relics.has(&"thorn_guard"))
	assert_eq(w.ledger.crowns, 18)
	assert_false(session.driver.paused)
	assert_true(session.hud.visible)
	await _finish_survival(e, session)
	await _upgrade_only(e, session)


func _upgrade_only(e: E2e, session: Session) -> void:
	var w := session.sim
	var spells := w.ledger.spells.duplicate()
	assert_eq(spells.size(), 5)
	var squares := session.hud.spells
	assert_eq(squares.slot_count(), 5)
	for slot in spells.size():
		var id := squares.spell_id(slot)
		assert_eq(id, StringName("spell_" + String(spells[slot])))
		assert_not_null(squares.artwork.get(id))
		if slot > 0:
			assert_false(squares.rect_of(slot - 1).intersects(squares.rect_of(slot)))
	assert_eq(w.phase_number, 8)
	w.combat_ticks = w.director.duration - 1
	await e.frames(3)
	assert_true(session.draft.visible)
	assert_true(w.ledger.school_offers.is_empty())
	assert_false(session.draft._schools.visible)
	var id := w.ledger.offers[2].id
	assert_true(id in spells)
	var rank := w.ledger.spell_rank(id)
	await e.tap(KEY_DOWN)
	assert_eq(session.draft.school, -1, "no hidden school choice after reaching the cap")
	await e.tap(KEY_3)
	await e.tap(KEY_ENTER)
	await e.frames(3)
	assert_eq(w.ledger.spells, spells)
	assert_eq(w.ledger.spell_rank(id), rank + 1)
	assert_true(w.at_altars())
	await _walk_to_center(e, session)
	assert_eq(w.phase_number, 9)
	assert_eq(w.spell_slots.size(), 5)
	assert_eq(w.trial_spells.ranks.get(w.SPELL_IDS[id], 0), rank + 1)
	var caption := Session.TrialHud.spell_label(w, id)
	assert_string_contains(caption, tr("UI_PG_LV") % (rank + 2))
	assert_string_contains(caption, "+%d%%" % ((rank + 1) * w.Ledger.SPELL_RANK_POWER))
