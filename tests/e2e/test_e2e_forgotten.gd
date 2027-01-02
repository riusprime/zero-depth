extends GutTest
## A real Continue at the reveal checkpoint, then only player input through
## the pause menu and Build. The store is private to this test.

const Lab := preload("res://tests/support/forgotten_lab.gd")
const Driver := preload("res://tests/support/forgotten_driver.gd")


func after_each() -> void:
	E2e.center_sticks()
	for a in [&"pause", &"ui_accept", &"ui_cancel", &"shoot", &"primary"]:
		Input.action_release(a)


func _pad(e: E2e, button: JoyButton) -> void:
	await e.joy_button(button, true)
	await e.joy_button(button, false)


func _build(e: E2e) -> BuildPage:
	await e.tap(KEY_ESCAPE)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_ENTER)
	await e.frames(3)
	return e.main.get_node_or_null("UI/BuildPage") as BuildPage


func test_continue_reveal_pause_cancel_reorder_and_confirm_save_the_same_build() -> void:
	var p := Lab.plan(2)
	var w := p.world
	var split := FusionRecipes.code(w, &"split_shot")
	var ember := FusionRecipes.code(w, &"ember_core")
	for code in [ember, split]:
		w.add_item(code)
	CardLevels.set_level(w, split, 2)
	Lab.duel(w)
	Lab.finish(w)
	assert_eq(w.forgotten.pending, &"devourer")
	var store := RunSaveStore.new("")
	assert_true(store.write(RunSaver.payload_of(w, p.run, p.stage_seed, PackedByteArray())))
	var e := E2e.new(self)
	var main := await e.boot(null, store)
	assert_eq(main.get_viewport().gui_get_focus_owner().name, &"Continue")
	await e.tap(KEY_ENTER)
	await e.frames(4)
	assert_true(main.is_playing())
	if not main.is_playing():
		return
	w = e.world()
	assert_eq(w.forgotten.phase, ForgottenState.Phase.REVEAL)
	await e.tap(KEY_ESCAPE)
	var frozen := w.state_hash()
	await e.frames(9)
	assert_eq(w.state_hash(), frozen)
	await e.tap(KEY_ESCAPE)
	await e.frames(ForgottenState.REVEAL_TICKS + 6)
	assert_eq(w.forgotten.phase, ForgottenState.Phase.CLEAR)
	assert_eq(w.soul.id, &"devourer")
	assert_true(main.view.forgotten.follower.visible)
	assert_true(main._hud.soul_hud.occupies_title())
	var page := await _build(e)
	assert_not_null(page)
	if page == null:
		return
	var before := w.state_hash()
	var old := w.shards
	var panel := page.soul
	assert_true(panel.visible)
	assert_true(main.driver.paused)
	await e.tap(KEY_2)
	assert_false(panel.action.disabled, panel._why.text)
	await e.tap(KEY_D)
	assert_true(panel.modal.visible)
	assert_true(panel.cancel.has_focus())
	assert_true(panel._ask.text.contains(tr("UI_WAND_LEVEL") % 2))
	assert_true(panel._loss.text.contains(tr("ITEM_SPLIT_SHOT_DESC")))
	await e.tap(KEY_ENTER)
	assert_false(panel.modal.visible)
	await e.click_at(panel.action.get_global_rect().get_center())
	assert_true(panel.modal.visible)
	await e.click_at(panel.cancel.get_global_rect().get_center())
	assert_false(panel.modal.visible)
	await _pad(e, JOY_BUTTON_Y)
	assert_true(panel.cancel.has_focus())
	await _pad(e, JOY_BUTTON_B)
	assert_false(panel.modal.visible)
	assert_eq(w.state_hash(), before, "Every cancellation leaves the whole snapshot untouched")
	await e.tap(KEY_ENTER)
	assert_true(panel.action.disabled, "carried")
	await e.tap(KEY_LEFT)
	await e.tap(KEY_ENTER)
	assert_eq(page.order(), PackedInt32Array([split, ember]))
	assert_eq(w.mod_slots, PackedInt32Array([ember, split]))
	assert_false(panel.action.disabled)
	var credit := int(panel._quote.credit)
	await _pad(e, JOY_BUTTON_Y)
	await _pad(e, JOY_BUTTON_DPAD_RIGHT)
	assert_true(panel.consume.has_focus())
	await _pad(e, JOY_BUTTON_A)
	await e.frames(6)
	assert_false(main.driver.paused)
	assert_eq(w.mod_slots, PackedInt32Array([ember]))
	assert_eq(w.shards, old + credit)
	assert_false(main.driver.reader.bound_soul().ready)
	assert_true(main.run_recap().has("soul"))
	var next_page := await _build(e)
	assert_not_null(next_page)
	if next_page != null:
		assert_true(next_page.soul.action.disabled)
		assert_eq(next_page.soul._why.text, tr("DEVOUR_SPENT"))
	main.saves.close()
	var restored := Lab.restore(store.read()).world
	assert_eq(restored.shards, old + credit)
	assert_eq(restored.mod_slots, w.mod_slots)
	assert_eq(restored.soul.last_devour, w.run_floor_index())
	assert_eq(restored.forgotten.phase, ForgottenState.Phase.CLEAR)
	assert_true(restored.forgotten.barriers.is_empty())


func test_stick_crosses_the_threshold_pause_holds_the_intro_and_death_pays_nothing() -> void:
	var p := Lab.plan(27)
	var w := p.world
	var split := FusionRecipes.code(w, &"split_shot")
	var ember := FusionRecipes.code(w, &"ember_core")
	for code in [ember, split]:
		w.add_item(code)
	var door: Dictionary = WorldReader.new(w).forgotten().doors[0]
	var axis: Vector2 = door["in"]
	var entry: Vector2 = door.pos + axis * (door.depth * 0.5 + 1.1)
	w.actors.hp[0] = 1
	w.boss_flow.arrive_left = 0
	w.actors.set_pos(0, door.pos - axis * (door.depth * 0.5 + 1.0))
	var store := RunSaveStore.new("")
	assert_true(store.write(RunSaver.payload_of(w, p.run, p.stage_seed, PackedByteArray())))
	var e := E2e.new(self)
	var main := await e.boot(null, store)
	await e.tap(KEY_ENTER)
	await e.frames(4)
	assert_true(main.is_playing())
	if not main.is_playing():
		return
	w = e.world()
	var z := w.forgotten
	assert_eq(z.phase, ForgottenState.Phase.WAIT)
	assert_true(main.view.forgotten.grave.is_visible_in_tree())
	assert_true(await e.walk_to(entry, 0.28))
	assert_eq(z.phase, ForgottenState.Phase.INTRO)
	assert_true(main._hud.soul_hud.is_visible_in_tree())
	var page := await _build(e)
	assert_not_null(page)
	if page == null:
		return
	var frozen := w.state_hash()
	await e.tap(KEY_2)
	await e.tap(KEY_ENTER)
	await e.tap(KEY_LEFT)
	await e.tap(KEY_ENTER)
	assert_eq(page.order(), PackedInt32Array([split, ember]))
	await e.tap(KEY_ESCAPE)
	await e.frames(22)
	assert_eq(w.state_hash(), frozen)
	assert_false(main.view.forgotten.follower.visible)
	await e.tap(KEY_ESCAPE)
	await e.frames(3)
	assert_eq(z.phase, ForgottenState.Phase.INTRO)
	assert_eq(w.mod_slots, PackedInt32Array([split, ember]), "Resume applies the Build preview")
	await e.frames(ForgottenState.INTRO_TICKS)
	assert_eq(z.phase, ForgottenState.Phase.DUEL)
	assert_true(main.view.forgotten.reflection.is_visible_in_tree())
	await e.frames(180 + Main.END_PANEL_DELAY_TICKS)
	assert_true(w.player_dead())
	assert_eq(main.driver.reader.killer_cause_key(), &"FORGOTTEN_NAME")
	assert_not_null(main._end)
	assert_false(main.run_recap().has("soul"))
	assert_null(w.soul)
	assert_false(z.sealed())
	assert_false(main.view.forgotten.follower.visible)
	assert_false(store.has_save())


## Begin outside. Both sticks and the trigger drive the actual SimDriver from
## there through victory. No teleport, developer command or forced damage.
func test_aim_fire_bind_and_walk_back_through_the_open_door() -> void:
	var p := Lab.plan(15, 2)
	var w := p.world
	var door: Dictionary = WorldReader.new(w).forgotten().doors[0]
	var axis: Vector2 = door["in"]
	var entry: Vector2 = door.pos + axis * (door.depth * 0.5 + 1.1)
	var outside: Vector2 = door.pos - axis * (door.depth * 0.5 + 1.0)
	w.boss_flow.arrive_left = 0
	w.actors.set_pos(0, outside)
	Driver.equip(w, &"strong")
	var store := RunSaveStore.new("")
	assert_true(store.write(RunSaver.payload_of(w, p.run, p.stage_seed, PackedByteArray())))
	var e := E2e.new(self)
	var main := await e.boot(null, store)
	await e.tap(KEY_ENTER)
	await e.frames(4)
	assert_true(main.is_playing())
	if not main.is_playing():
		return
	w = e.world()
	var z := w.forgotten
	assert_true(await e.walk_to(entry, 0.28))
	await e.frames(ForgottenState.INTRO_TICKS)
	assert_eq(z.phase, ForgottenState.Phase.DUEL)
	e.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	for t in 2400:
		if z.phase != ForgottenState.Phase.DUEL or w.player_dead() or main.driver.paused:
			break
		var frame := Driver.frame(w, t)
		e.stick_toward(Vector2(frame.move) / SimTick.MOVE_MAX)
		var aim := Kin.dir(frame.aim_angle)
		e.joy_axis(JOY_AXIS_RIGHT_X, (aim.x + aim.y) * InputLatch.C45)
		e.joy_axis(JOY_AXIS_RIGHT_Y, (aim.x - aim.y) * InputLatch.C45)
		await e.frames(1)
	e.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	E2e.center_sticks()
	assert_false(main.vent_lesson.waiting, "The Vent lesson waits for the sealed duel to end")
	assert_eq(z.phase, ForgottenState.Phase.REVEAL)
	if z.phase != ForgottenState.Phase.REVEAL:
		return
	assert_null(w.soul)
	assert_eq(z.pending, BoundSoul.CARTOGRAPHER)
	assert_true(z.sealed())
	await e.frames(ForgottenState.REVEAL_TICKS + 3)
	assert_eq(z.phase, ForgottenState.Phase.CLEAR)
	assert_eq(w.soul.id, BoundSoul.CARTOGRAPHER)
	assert_true(main.view.forgotten.follower.is_visible_in_tree())
	assert_true(main.driver.reader.secret_spots().is_empty())
	var awarded := w.soul.bound_tick
	assert_true(await e.walk_to(outside, 0.38))
	assert_true(await e.walk_to(entry, 0.38))
	assert_eq(w.soul.bound_tick, awarded)
	assert_false(z.sealed())
	assert_eq(w.boss_flow.pillar_ticks.count(0), 3)
	assert_eq(w.boss_flow.door, BossFlow.Door.SHUT)
	assert_eq(get_errors().size(), 0)
