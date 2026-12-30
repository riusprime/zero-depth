extends GutTest
## Exercise RunSaver's actual checkpoint decisions and asynchronous encode.
## Re-enter through FloorPlan exactly where Continue resumes the run.
const SEED := 2239


func _open(profile: ProfileStore, plan: FloorPlan, saver: RunSaver) -> World:
	var w := plan.world
	LoopAccess.prepare(profile, w, false)
	w.actors.invuln[0] = 100000
	CombatLab.idle(w, w.boss_flow.arrive_left)
	w.actors.set_pos(0, w.floor_layout.boss_door_inside(2.4))
	CombatLab.idle(w, 4)
	assert_true(w.boss_alive())
	saver.after_tick(w, plan.run, plan.stage_seed)  # Room-entry checkpoint before the kill.
	var boss := w.actors.index_of(w.boss_id)
	w.actors.invuln[boss] = 0
	var at := w.actors.pos(boss)
	Damage.hit(w, boss, 999999, 0, 0, w.take_root(), 0, at, at)
	for k in 32:
		w.step(InputFrame.new())
		if w.boss_flow.state == BossFlow.State.OPEN:
			break
	assert_eq(w.boss_flow.reveal_tick, 0)
	return w


func _check(earned: bool, skip: bool) -> void:
	var profile := ProfileStore.new("")
	if earned:
		profile.section("unlocks")[LoopAccess.KEY] = true
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := SaveLab.run_state(SEED, SaveLab.floors(), &"gun")
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.repo = repo
	plan.build()
	assert_eq(plan.err, "")
	var saver := RunSaver.new(RunSaveStore.new(""))
	saver.begin_floor(plan.world, plan.run, plan.stage_seed)
	var w := _open(profile, plan, saver)
	var prize := w.legendary_id
	assert_gt(prize, 0)
	var saves: Array[int] = []
	for t in Ascension.length_ticks(true) + 1:
		if saver.after_tick(w, plan.run, plan.stage_seed):
			var progress := w.boss_flow.reveal_tick
			saves.append(progress)
			var payload := saver.usable()
			assert_false(payload.is_empty())
			assert_eq(saver.store.last_error, "")
			if payload.is_empty():
				saver.close()
				return
			var restored := FloorPlan.continued(RunSaver.RUN_ID, payload, false)
			restored.repo = repo
			restored.build()
			assert_eq(restored.err, "")
			assert_not_null(restored.world)
			if restored.world == null:
				saver.close()
				return
			LoopAccess.prepare(profile, restored.world, false)
			var snapshot := restored.world
			assert_eq(snapshot.tick, w.tick)
			assert_eq(snapshot.boss_flow.reveal_tick, progress)
			assert_eq(snapshot.legendary_id, prize)
			assert_eq(snapshot.state_hash(), w.state_hash())
			assert_eq(
				snapshot.solids.find(Solids.Kind.LOOP_DEVICE, 0) >= 0, earned and progress < 0
			)
			assert_eq(LoopAccess.earned(profile), earned)
			# Hand subsequent saves to the resumed instance. It should not
			# immediately save the same room or reroll its legendary item.
			plan = restored
			w = snapshot
			saver.begin_floor(w, plan.run, plan.stage_seed, saver.rooms)
		if w.boss_flow.reveal_tick < 0:
			break
		var frame := InputFrame.new()
		if skip and w.boss_flow.reveal_tick == Ascension.SKIP_AFTER:
			frame.pressed = InputFrame.INTERACT
		w.step(frame)
	saver.close()
	var expected: Array[int] = [0]
	if not skip:
		expected.append(Ascension.PORTAL_AT)
		if earned:
			expected.append(Ascension.LOOP_AT)
	expected.append(-1)
	assert_eq(saves, expected)
	assert_eq(w.legendary_id, prize)
	assert_eq(w.boss_flow.reveal_tick, -1)
	assert_eq(w.boss_flow.ascend_choice, WorldReader.ASCEND_NONE)
	assert_eq(WorldReader.new(w).loop_device_active(), earned)


func test_continue_reopens_each_checkpoint_of_the_first_and_returning_floor() -> void:
	_check(false, false)
	_check(true, false)


func test_skipping_anchors_a_single_ready_checkpoint_with_the_same_reward() -> void:
	_check(false, true)
	_check(true, true)
