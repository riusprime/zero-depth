extends GutTest
## Exercise real loading and teardown with controlled portal and death outcomes.


func _check_floor(e: E2e) -> void:
	assert_true(await e.landed(), "arrival finishes")
	var walls := e.main.view.stage.structural_wall_stats()
	assert_gt(int(walls["tris"]), 0, "the live floor has structural wall geometry")
	var tick := e.world().tick
	await e.frames(3)
	assert_gt(e.world().tick, tick, "simulation resumes")


func test_continue_transition_and_restart() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var seed_value := e.world().seed_value
	var first := main.run.floor_index
	assert_true(main.saves.store.has_save())
	main.show_main_menu()
	await e.frames(2)
	await e.tap(KEY_ENTER)
	await e.loaded()
	assert_true(main.is_playing(), "Continue returns to play")
	if not main.is_playing():
		return
	assert_eq(e.world().seed_value, seed_value)
	await _check_floor(e)

	# Supply the normal portal outcome. Main handles the cover, carry and next floor.
	var before := e.world()
	var old_view: WeakRef = weakref(main.view)
	before.boss_flow.route_taken = Routes.Route.NORMAL
	before.boss_flow.state = BossFlow.State.EXITED
	await e.frames(3)
	assert_ne(e.world(), before)
	assert_eq(main.run.floor_index, first + 1, "advance exactly one floor")
	await _check_floor(e)
	assert_null(old_view.get_ref(), "the previous view was released")

	# Supply a lethal hit instead of depending on damage tuning or spawn timing.
	var w := e.world()
	old_view = weakref(main.view)
	Damage.hit(w, 0, w.actors.hp[0] * 10, 5, 2, 5, 0, w.player_pos(), Vector2.ZERO)
	assert_true(w.player_dead())
	await e.frames(Main.END_PANEL_DELAY_TICKS + 5)
	assert_false(main.saves.store.has_save(), "death clears the active save")
	await e.tap(KEY_ENTER)
	await e.frames(3)
	assert_ne(e.world(), w)
	assert_eq(main.run.floor_index, first, "restart returns to the first floor")
	await _check_floor(e)
	assert_null(old_view.get_ref(), "restart released the previous view")
	assert_true(main.saves.store.has_save(), "the fresh run can be resumed")
