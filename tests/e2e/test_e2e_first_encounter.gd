extends GutTest
## Verify the first attempt through Main on a fresh profile. Test setup
## skips the intervening floors and kills the normal floor boss once.
## Input, reveals, Continue, both pylons, combat, death and restart all
## use the live scene. No test helper writes Loop access.

const IdleDeath := preload("res://tests/support/idle_death.gd")
const MOVE_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D]
var _profile_path := ""
var _quiet := false


func before_each() -> void:
	_quiet = ViewPrefs.reduced_motion


func after_each() -> void:
	E2e.center_sticks()
	for action: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
		Input.action_release(action)
	ViewPrefs.reduced_motion = _quiet
	if _profile_path != "" and FileAccess.file_exists(_profile_path):
		assert_eq(DirAccess.remove_absolute(_profile_path), OK)
	_profile_path = ""


func _new_run(e: E2e) -> Main:
	_profile_path = "user://first-attempt-%d.json" % Time.get_ticks_usec()
	var main := await e.boot(ProfileStore.new(_profile_path))
	await e.start_from_menu()
	assert_eq(main.run.floor_index, 1)
	assert_false(LoopAccess.earned(main.profile))
	assert_false(MetaHooks._tweaked(main))
	return main


func _device_room(e: E2e, both: bool, calm := false) -> bool:
	var main := e.main
	ViewPrefs.reduced_motion = calm
	# TEST HELPER, as test_e2e_ascension. Keep the hero, seed, menus and
	# profile from Play. F10's Restart Floor builds Floor 5 in this run.
	main.run.floor_index = main.run.table.floors
	main.run.routes.resize(main.run.floor_index)
	await e.tap(KEY_F10)
	var panel := main.get_node("UI/DevMasterPanel") as DevMasterPanel
	var restart: Button
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.text == "UI_DEVM_RESTART":
			restart = button
	assert_not_null(restart)
	if restart == null:
		return false
	restart.grab_focus()
	await e.tap(KEY_ENTER)
	await e.frames(4)
	assert_true(await e.landed())
	var w := e.world()
	var r := main.driver.reader
	assert_true(r.ascension_floor())
	assert_eq(r.has_loop_device(), both)
	assert_false(r.portal_active())
	assert_false(r.loop_device_active())
	assert_false(main.view.ascension.visible)
	if main.view.loop_device != null:
		assert_false(main.view.loop_device.visible)
	assert_eq(w.solids.find(Solids.Kind.LOOP_DEVICE, 0), -1)
	assert_eq(r.portal_form_progress(WorldReader.ROUTE_NORMAL), 0.0)
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	assert_true(await e.open_boss_door())
	assert_true(await e.walk_to(w.floor_layout.boss_door_inside(2.4), 0.6))
	assert_true(w.boss_alive())
	if not w.boss_alive():
		return false
	await e.frames(20)
	await e.click_dev("KillBoss")
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	assert_true(main.driver.debug == null or not main.driver.debug.god)
	for j in 35:
		await e.frames(1)
		if w.boss_flow.state == BossFlow.State.OPEN:
			break
	assert_eq(w.boss_flow.state, BossFlow.State.OPEN)
	assert_gt(w.legendary_id, 0)
	return w.boss_flow.state == BossFlow.State.OPEN


func _skip(e: E2e, pad: bool, both: bool) -> void:
	var main := e.main
	var r := main.driver.reader
	var hold := e.world().player_pos()
	var prize := e.world().legendary_id
	assert_false(r.portal_active())
	e.key(KEY_W, true)
	await e.frames(Ascension.SKIP_AFTER + 2)
	e.key(KEY_W, false)
	assert_eq(e.world().player_pos(), hold)
	assert_eq(r.ascension_choice(), WorldReader.ASCEND_NONE)
	if pad:
		e.joy_button(JOY_BUTTON_X, true)
		await e.frames(1)
		e.joy_button(JOY_BUTTON_X, false)
	else:
		await e.tap(KEY_E)
	await e.frames(3)
	assert_eq(r.reveal_tick(), -1)
	assert_eq(e.world().legendary_id, prize)
	assert_eq(e.world().choosing, -1)
	assert_eq(r.ascension_choice(), WorldReader.ASCEND_NONE)
	assert_true(r.portal_active())
	assert_true(main.view.ascension.visible)
	assert_eq(r.loop_device_active(), both)
	assert_eq(main.view.loop_device != null and main.view.loop_device.visible, both)
	assert_eq(e.world().solids.find(Solids.Kind.LOOP_DEVICE, 0) >= 0, both)


func _walk(e: E2e, dir: Vector2, stick: bool) -> void:
	if stick:
		e.stick_toward(dir)
		return
	var screen := Vector2(dir.x + dir.y, dir.y - dir.x) * InputLatch.C45
	for i in MOVE_KEYS.size():
		var component: float = [screen.y, -screen.x, -screen.y, screen.x][i]
		e.key(MOVE_KEYS[i], component > 0.38)


func _enter(e: E2e, loop: bool, stick := false) -> bool:
	var w := e.world()
	var f := w.floor_layout
	var r := e.main.driver.reader
	var dest := f.loop_pos if loop else f.portal_pos
	var forward := Kin.dir(f.loop_angle) if loop else f.portal_facing()
	var want := WorldReader.ASCEND_LOOP if loop else WorldReader.ASCEND_PORTAL
	# Approach on physical WASD or the left stick for the entire walk.
	var goal := dest if loop else dest + forward
	var nav := NavField.new()
	nav.build(E2e.walk_walls(w, goal))
	nav.flood(E2e._free_goal(nav, goal))
	assert_eq(r.ascension_choice(), WorldReader.ASCEND_NONE)
	var start := w.player_pos()
	for t in 900:
		var dir := nav.direction(w.player_pos())
		if w.player_pos().distance_to(goal) < 1.5 or dir == Vector2.ZERO:
			dir = (dest - w.player_pos()).normalized()
		_walk(e, dir, stick)
		await e.frames(1)
		if r.ascension_choice() != WorldReader.ASCEND_NONE:
			break
	_walk(e, Vector2.ZERO, stick)
	assert_gt(w.player_pos().distance_to(start), 0.8)
	assert_eq(r.ascension_choice(), want)
	if r.ascension_choice() != want:
		return false
	for t in 300:
		await e.frames(1)
		if e.main.driver != null and e.world() != w:
			break
	await e.frames(3)
	assert_true(await e.landed())
	assert_eq(e.main.run.final_fight, not loop)
	assert_eq(e.main.run.loop, 2 if loop else 1)
	return e.world() != w


func _resume(e: E2e) -> bool:
	var main := e.main
	var seed_value := main.run.run_seed
	assert_true(main.saves.store.has_save())
	assert_true(await HubWalk.new(e).from_run())
	if main.hub == null:
		return false
	assert_true(await HubWalk.new(e).to_main_menu())
	var focus := main.get_viewport().gui_get_focus_owner()
	assert_not_null(focus)
	if focus == null:
		return false
	assert_eq(focus.name, &"Continue")
	if focus.name != &"Continue":
		return false
	await e.tap(KEY_ENTER)
	await e.loaded()
	await e.frames(3)
	assert_true(main.is_playing())
	if not main.is_playing():
		return false
	assert_eq(main.run.run_seed, seed_value)
	assert_true(await e.landed())
	return true


func test_a_fresh_loss_and_continue_earn_both_choices_on_the_next_run() -> void:
	var e := E2e.new(self)
	var main := await _new_run(e)
	var seed_value := main.run.run_seed
	if not await _device_room(e, false):
		return
	await _skip(e, false, false)
	if not await _enter(e, false):
		return
	assert_true(main.driver.reader.final_approach())
	assert_false(LoopAccess.earned(main.profile))
	assert_false(LoopAccess.earned(ProfileStore.open(_profile_path)))
	if not await _resume(e):
		return
	assert_true(main.driver.reader.final_approach())
	assert_false(LoopAccess.earned(main.profile))
	var w := e.world()
	for k in 2:
		assert_true(await e.walk_to(w.floor_layout.pylons[k], 1.2))
		await e.tap(KEY_E)
		await e.frames(2)
		assert_true(main.driver.reader.approach_pylon_lit(k))
		assert_false(LoopAccess.earned(main.profile))
	for k in FinalApproach.BUILDUP_TICKS + 4:
		if w.final_fight != null:
			break
		assert_false(LoopAccess.earned(main.profile))
		await e.frames(1)
	assert_true(main.driver.reader.final_fight())
	assert_true(LoopAccess.earned(main.profile))
	assert_true(ProfileStore.open(_profile_path).section("unlocks").get(LoopAccess.KEY, false))
	assert_eq(main.saves.last.world.world.final_fight.phase, 0)
	if not await _resume(e):
		return
	assert_true(main.driver.reader.final_fight())
	assert_true(LoopAccess.earned(main.profile))
	# The actual boss must land the killing blow, with no health edits.
	var before := e.world().damage_taken
	var recap := await IdleDeath.wait_for_end(e)
	assert_not_null(recap)
	if recap == null:
		return
	assert_gt(e.world().damage_taken, before)
	assert_eq(recap.recap.damage_taken, e.world().damage_taken)
	assert_false(main.saves.store.has_save())
	assert_true(LoopAccess.earned(ProfileStore.open(_profile_path)))
	await e.tap(KEY_ENTER)
	await e.loaded()
	await e.frames(3)
	assert_ne(main.run.run_seed, seed_value)
	assert_eq(main.run.floor_index, 1)
	if not await _device_room(e, true):
		return
	await _skip(e, true, true)
	assert_true(await _enter(e, true))
	assert_eq(main.run.floor_index, 1)
	assert_eq(main.run.loop, 2)


func test_restart_before_combat_never_grants_access() -> void:
	var e := E2e.new(self)
	var main := await _new_run(e)
	if not await _device_room(e, false, true):
		return
	assert_eq(main.driver.reader.reveal_tick(), -1)
	assert_true(main.driver.reader.portal_active())
	assert_false(main.driver.reader.loop_device_active())
	if not await _enter(e, false, true):
		return
	assert_false(LoopAccess.earned(main.profile))
	var seed_value := main.run.run_seed
	await e.tap(KEY_ESCAPE)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_DOWN)
	await e.tap(KEY_ENTER)
	await e.loaded()
	await e.frames(3)
	assert_ne(main.run.run_seed, seed_value)
	assert_eq(main.run.floor_index, 1)
	assert_false(LoopAccess.earned(main.profile))
	assert_false(LoopAccess.earned(ProfileStore.open(_profile_path)))
	if await _device_room(e, false):
		await _skip(e, false, false)
