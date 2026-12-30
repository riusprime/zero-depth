extends GutTest
## Full story boundary. A profile stores permission. The run snapshot
## stores the exact current shot, gate lock and reward, never a camera.
const SEED := 2239


func _last(profile: ProfileStore, calm := false) -> World:
	var w := SaveLab.floor_world(SEED, SaveLab.floors(), &"gun")
	w.spawner = null
	w.actors.invuln[0] = 10000000
	LoopAccess.prepare(profile, w, calm)
	CombatLab.idle(w, w.boss_flow.arrive_left)
	return w


func _kill(w: World, on := Vector2.INF) -> void:
	var f := w.floor_layout
	w.actors.set_pos(0, f.boss_door_inside(2.4))
	CombatLab.idle(w, 4)
	assert_true(w.boss_alive())
	var boss := w.actors.index_of(w.boss_id)
	w.actors.invuln[boss] = 0
	if on != Vector2.INF:
		w.actors.set_pos(0, on)
	var p := w.actors.pos(boss)
	Damage.hit(w, boss, 999999, 0, 0, w.take_root(), 0, p, p)
	for tick in 32:
		w.step(InputFrame.new())
		if w.boss_flow.state == BossFlow.State.OPEN:
			break
	assert_eq(w.boss_flow.state, BossFlow.State.OPEN)
	assert_gt(w.legendary_id, 0)


func _earned() -> ProfileStore:
	var profile := ProfileStore.new("")
	profile.section("unlocks")[LoopAccess.KEY] = true
	return profile


func test_previewing_loop_access_does_not_add_empty_history_to_a_fresh_profile() -> void:
	var profile := ProfileStore.new("")
	var before := var_to_bytes(profile.data)
	assert_false(LoopAccess.earned(profile))
	assert_false(LoopAccess.earned(profile))
	assert_eq(var_to_bytes(profile.data), before)
	var codex := CodexStore.new(profile)
	assert_eq(codex.add(&"runs", &"ascended", &"times"), 1)
	assert_true(LoopAccess.earned(profile))


func test_no_profile_credit_for_visiting_the_approach_or_quitting_in_the_buildup() -> void:
	var p := ProfileStore.new("")
	var arena := FinalLab.approach(FinalLab.run_state(SEED))
	var reader := WorldReader.new(arena)
	var c := CodexStore.new(p)
	c.unlock(&"lore", &"crown")
	c.unlock(&"lore", &"ascension")
	assert_true(reader.final_arena())
	assert_false(reader.final_fight())
	for k in 2:
		arena.approach.press(arena, k)
		LoopAccess.observe(p, reader)
		assert_false(LoopAccess.earned(p))
	CombatLab.idle(arena, arena.approach.buildup_ticks - 2)
	LoopAccess.observe(p, reader)
	assert_false(LoopAccess.earned(p))
	assert_false(WorldReader.new(_last(p)).has_loop_device())


func test_first_loss_or_win_counts_on_the_first_combat_tick_and_survives_reload() -> void:
	for win in [false, true]:
		var path := "user://loop-attempt-%s.json" % str(win)
		var p := ProfileStore.new(path)
		var w := FinalLab.approach(FinalLab.run_state(SEED))
		var r := WorldReader.new(w)
		w.approach.press(w, 0)
		w.approach.press(w, 1)
		CombatLab.idle(w, w.approach.buildup_ticks + 2)
		assert_true(r.final_fight())
		LoopAccess.observe(p, r)
		assert_true(LoopAccess.earned(ProfileStore.open(path)))
		if win:
			w.actors.invuln[0] = 99999
			for i in w.final_fight.tables.size():
				FinalLab.past_rise(w)
				FinalLab.end_segment(w)
				if w.final_fight.won:
					break
				FinalLab.through_shatter(w)
			assert_true(r.final_won())
		else:
			w.actors.invuln[0] = 0
			Damage.hit(w, 0, 999999, 0, 0, w.take_root(), w.boss_id, w.player_pos(), w.player_pos())
			assert_true(w.player_dead())
		var back := ProfileStore.open(path)
		var fresh := _last(back)
		assert_true(WorldReader.new(fresh).has_loop_device())
		assert_eq(fresh.solids.find(Solids.Kind.LOOP_DEVICE, 0), -1)
		assert_eq(DirAccess.remove_absolute(path), OK)


func test_legacy_evidence_and_unfinished_loops_are_kept() -> void:
	for k in range(7):
		var p := ProfileStore.new("")
		match k:
			0:
				CodexStore.new(p).add(&"bosses", &"colossus", &"fights")
			1:
				CodexStore.new(p).add(&"bosses", &"nemesis", &"deaths")
			2:
				AchievementStore.new(p).add_stat(&"final:won")
			3:
				RunRecords.note_loop(p, &"summoner", 2, SEED)
			4:
				RunRecords.note_win(p, &"engineer", 4321, SEED)
			5:
				AchievementStore.new(p).unlock(&"ascend_1")
			6:
				CodexStore.new(p).add(&"runs", &"ascended", &"times")
		assert_true(LoopAccess.earned(p), "legacy evidence %d" % k)
	var blank := ProfileStore.new("")
	var live := _last(blank)
	live.loop = 2
	LoopAccess.prepare(blank, live, false)
	assert_true(WorldReader.new(live).has_loop_device())
	assert_true(LoopAccess.earned(blank))


func test_first_visit_hides_both_then_only_offers_the_final_encounter() -> void:
	var p := ProfileStore.new("")
	var w := _last(p)
	var r := WorldReader.new(w)
	assert_false(r.has_loop_device())
	assert_false(r.loop_device_active())
	assert_false(r.portal_active())
	_kill(w)
	var reward := w.legendary_id
	assert_eq(r.reveal_tick(), 0)
	assert_false(r.portal_active())
	CombatLab.idle(w, Ascension.PORTAL_AT)
	assert_true(r.portal_active())
	assert_eq(r.portal_form_progress(WorldReader.ROUTE_NORMAL), 0.0)
	CombatLab.idle(w, Ascension.HOLD + Ascension.RETURN)
	assert_eq(r.reveal_tick(), -1)
	assert_eq(w.legendary_id, reward)
	assert_eq(w.solids.find(Solids.Kind.LOOP_DEVICE, 0), -1)
	w.actors.set_pos(0, w.floor_layout.loop_pos)
	CombatLab.idle(w, 5)
	w.boss_flow.enter_ascension(w, Ascension.Choice.LOOP)
	assert_eq(r.ascension_choice(), WorldReader.ASCEND_NONE)
	w.actors.set_pos(0, w.floor_layout.portal_pos)
	CombatLab.idle(w, 2)
	assert_eq(r.ascension_choice(), WorldReader.ASCEND_PORTAL)
	assert_false(LoopAccess.earned(p))


func test_reveal_holds_the_world_and_separates_the_two_entrances_by_two_seconds() -> void:
	var w := _last(_earned())
	var r := WorldReader.new(w)
	_kill(w)
	var before := w.player_pos()
	var clock := w.run_ticks
	var held := InputFrame.make(Vector2i(850, 0), 0, 200, InputFrame.DASH, InputFrame.DASH)
	for i in Ascension.PORTAL_AT:
		w.step(held)
	assert_true(r.portal_active())
	assert_false(r.loop_device_active())
	for j in 119:
		w.step(held)
	assert_false(r.loop_device_active())
	w.step(held)
	assert_true(r.loop_device_active())
	assert_eq(w.player_pos(), before)
	assert_eq(w.run_ticks, clock)
	assert_eq(w.solids.find(Solids.Kind.LOOP_DEVICE, 0), -1)
	assert_eq(r.ascension_choice(), WorldReader.ASCEND_NONE)
	CombatLab.idle(w, Ascension.HOLD + Ascension.RETURN)
	assert_eq(r.reveal_tick(), -1)
	assert_gte(w.solids.find(Solids.Kind.LOOP_DEVICE, 0), 0)
	assert_eq(w.actors.pos(0), before)


func test_skip_and_calm_never_take_a_device_underfoot() -> void:
	for calm in [false, true]:
		for loop in [false, true]:
			var w := _last(_earned(), calm)
			var r := WorldReader.new(w)
			var target := r.loop_device_pos() if loop else r.portal_pos()
			_kill(w, target)
			if not calm:
				CombatLab.idle(w, Ascension.SKIP_AFTER)
				w.step(
					InputFrame.make(Vector2i.ZERO, 0, 0, InputFrame.INTERACT, InputFrame.INTERACT)
				)
			assert_eq(r.reveal_tick(), -1)
			assert_true(r.portal_active() and r.loop_device_active())
			CombatLab.idle(w, 15)
			assert_eq(r.ascension_choice(), WorldReader.ASCEND_NONE)
			assert_eq(w.choosing, -1, "skip did not also open the boss reward")
			w.actors.set_pos(0, w.floor_layout.boss_door_inside(2.4))
			CombatLab.idle(w, 2)
			w.actors.set_pos(0, target)
			CombatLab.idle(w, 2)
			assert_eq(
				r.ascension_choice(), WorldReader.ASCEND_LOOP if loop else WorldReader.ASCEND_PORTAL
			)


func test_continue_in_each_half_preserves_the_reward_and_camera_clock() -> void:
	var p := _earned()
	var w := _last(p)
	_kill(w)
	for t: int in [12, Ascension.PORTAL_AT + 18, Ascension.LOOP_AT + 20]:
		CombatLab.idle(w, t - w.boss_flow.reveal_tick)
		var snap := WorldSnapshot.take(w)
		var back := _last(p)
		assert_eq(WorldSnapshot.apply(back, snap), "")
		LoopAccess.prepare(p, back, false)
		assert_eq(back.state_hash(), w.state_hash())
		assert_eq(back.boss_flow.reveal_tick, t)
		var original := w.legendary_id
		CombatLab.idle(back, Ascension.length_ticks(true) - t)
		assert_eq(back.legendary_id, original)
		assert_eq(back.boss_flow.reveal_tick, -1)
		assert_true(WorldReader.new(back).loop_device_active())
		var calm_copy := _last(p)
		assert_eq(WorldSnapshot.apply(calm_copy, snap), "")
		LoopAccess.prepare(p, calm_copy, true)
		assert_eq(calm_copy.boss_flow.reveal_tick, -1)
		assert_true(WorldReader.new(calm_copy).loop_device_active())


func test_an_older_floor_has_its_invisible_gate_and_dormant_device_removed_once() -> void:
	var p := ProfileStore.new("")
	var w := _last(p)
	var gate := FloorScenario.gate_collider(w.floor_layout)
	var pos := w.floor_layout.walls.size()
	w.walls.insert(pos, gate)
	var pad := Ascension.loop_footprint(w.floor_layout)
	w.solids.add(Solids.Kind.LOOP_DEVICE, 0, pad.center, pad.half, pad.angle)
	var saved := WorldSnapshot.take(w)
	var old: Dictionary = saved.world[&"boss_flow"]
	for field: StringName in [&"loop_unlocked", &"gate_underfoot", &"reveal_tick"]:
		old.erase(field)
	var fresh := _last(p)
	var want := fresh.walls.size()
	assert_eq(WorldSnapshot.apply(fresh, saved), "")
	LoopAccess.prepare(p, fresh, false)
	assert_eq(fresh.walls.size(), want)
	assert_eq(fresh.solids.find(Solids.Kind.LOOP_DEVICE, 0), -1)
	assert_eq((saved.world[&"walls"].center as PackedVector2Array).size(), want + 1)
	assert_false(WorldReader.new(fresh).has_loop_device())
	var next := _last(p)
	assert_eq(WorldSnapshot.apply(next, WorldSnapshot.take(fresh)), "")
	assert_eq(fresh.state_hash(), next.state_hash())
