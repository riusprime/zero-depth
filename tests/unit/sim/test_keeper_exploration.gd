extends GutTest

const Gate := preload("res://src/presentation/world_view/void_barrier.gd")
const DEEP := Routes.Route.DEEP


func _floor(run: RunState, calm := true) -> FloorPlan:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var plan := FloorPlan.next_floor(run, def.biomes, {}, calm)
	plan.repo = repo
	plan.build()
	assert_eq(plan.err, "")
	return plan


func _resume(plan: FloorPlan) -> FloorPlan:
	var data := RunSaver.payload_of(plan.world, plan.run, plan.run.run_seed, PackedByteArray())
	var back := FloorPlan.continued(RunSaver.RUN_ID, bytes_to_var(var_to_bytes(data)), true)
	back.repo = plan.repo
	back.build()
	assert_eq(back.err, "")
	if back.world != null:
		assert_eq(back.world.state_hash(), plan.world.state_hash())
	return back


func test_void_chambers_keep_the_clear_circle_and_epic_reward() -> void:
	for seed_value in range(1, 13):
		var run := SaveLab.run_state(seed_value, 2 + seed_value % 3)
		run.routes[run.floor_index - 1] = DEEP
		var plan := _floor(run)
		var w := plan.world
		var f := w.floor_layout
		assert_eq(f.pillar_rooms.size(), 3)
		assert_gte(w.boss_flow.epic_altar_id, 0)
		var closed := PackedInt32Array([f.boss_room])
		closed.append_array(Secrets.hidden_rooms(w))
		closed.append_array(f.arena_rooms)
		closed.append_array(f.lockdown_rooms)
		closed.append(f.overrun_room)
		var reach := LockdownRooms.reached(f, closed)
		for room in f.pillar_rooms:
			assert_eq(f.pillar_rooms.count(room), 1)
			assert_eq(reach[room], 1)
			assert_false(w.ev.room.has(room))
			assert_ne(f.shop_room, room)
			var at := f.rooms[room].get_center()
			for i in 12:
				var p := at + Kin.dir(i * 341) * VoidPillars.RADIUS
				assert_true(EnemyAi.clear_of_walls(w, p, w.player.radius_m))
			for pos in w.solids.center:
				assert_gt(Kin.length(pos - at), VoidPillars.RADIUS)
		if w.breakables != null:
			for kind in w.breakables.kind:
				assert_false(kind in [Breakables.Kind.BARREL, Breakables.Kind.EXPLOSIVE])


func test_a_winning_roll_survives_a_full_map_and_the_variant_stays_on_its_floor() -> void:
	for pair in [[372194, 2], [380113, 3]]:
		var run := SaveLab.run_state(pair[0], 1, &"gun")
		var floor_no: int = pair[1]
		for earlier in range(1, floor_no):
			var normal := _floor(run)
			assert_null(normal.world.purple)
			assert_eq(run.layout_variant, 0)
			run.finish_floor(normal.world)
		var seed_before := run.floor_seed()
		var expected := RngStream.derive(seed_before, PurpleRooms.STREAM)
		assert_true(expected.chance_permille(350 if floor_no == 2 else 600))
		var plan := _floor(run)
		var f := plan.world.floor_layout
		assert_eq(f.seed_value, seed_before)
		assert_gt(run.layout_variant, 0, "the first map had no vacant side room")
		assert_not_null(plan.world.purple)
		assert_true(PurpleRooms.main_path_open(f, f.purple_room))
		var back := _resume(plan)
		assert_eq(back.run.layout_variant, run.layout_variant)
		assert_eq(back.world.floor_layout.purple_pos, f.purple_pos)
		back.run.finish_floor(back.world)
		assert_eq(back.run.layout_variant, 0)
		assert_eq(back.run.purple_floors, PackedInt32Array([floor_no]))
		assert_null(_floor(back.run).world.purple, "a declined offer also counts")


func test_all_pillars_are_reached_with_a_multi_door_overrun_shut() -> void:
	for pair in [[126705, 2], [324680, 3], [324680, 4]]:
		var run := SaveLab.run_state(pair[0], pair[1], &"gun")
		run.routes[run.floor_index - 1] = DEEP
		var plan := _floor(run)
		var w := plan.world
		var f := w.floor_layout
		assert_gt(f.overrun_doors.size(), 1, "preserve the optional fight")
		var shut := PackedInt32Array([f.boss_room, f.overrun_room])
		shut.append_array(Secrets.hidden_rooms(w))
		shut.append_array(f.arena_rooms)
		shut.append_array(f.lockdown_rooms)
		var reached := LockdownRooms.reached(f, shut)
		assert_eq(f.pillar_rooms.size(), 3)
		for room in f.pillar_rooms:
			assert_eq(reached[room], 1, "the route cannot require Overrun")
		_resume(plan)


func test_timed_secrets_never_claim_a_required_pillar_or_its_host() -> void:
	# Both floors used to hide one chamber at the end of a timed switch puzzle.
	for pair in [[174219, 3], [300923, 4]]:
		var run := SaveLab.run_state(pair[0], pair[1], &"gun")
		run.routes[run.floor_index - 1] = DEEP
		var plan := _floor(run)
		var w := plan.world
		var f := w.floor_layout
		assert_eq(f.pillar_rooms.size(), 3)
		var rooms := TimedDoorRooms.candidates(f, PackedInt32Array())
		for room in f.pillar_rooms:
			assert_false(rooms.has(room), "a pillar cannot be selected as a secret dead end")
			assert_false(Secrets.hidden_rooms(w).has(room), "every required chamber is open")
			assert_false(f.timed_switch_rooms.has(room))
			assert_ne(f.timed_host, room)
			assert_ne(f.rune_host, room)
		_resume(plan)


func test_pause_resume_light_once_and_release_only_after_the_third_charge() -> void:
	var plan := _floor(SaveLab.run_state(42, 2, &"blade", DEEP))
	var w := plan.world
	var f := w.floor_layout
	w.boss_flow.arrive_left = 0
	w.actors.invuln[0] = 10000
	w.step(InputFrame.new())
	assert_eq(w.boss_flow.door, BossFlow.Door.SHUT)
	assert_false(w.boss_flow.door_in_reach(f, f.boss_door_outside(1.0)))
	var a := f.rooms[f.pillar_rooms[2]].get_center() + Vector2.RIGHT * 1.5
	w.actors.set_pos(0, a)
	CombatLab.idle(w, 45)
	w.actors.set_pos(0, f.start_pos)
	CombatLab.idle(w, 6)
	assert_eq(w.boss_flow.pillar_ticks[2], 45)
	plan = _resume(plan)
	w = plan.world
	var r := WorldReader.new(w)
	var map := MinimapState.new()
	map.update(r)
	var barrier := Gate.new()
	var rig := IsoRig.new()
	barrier.setup(r)
	barrier.sync(r, rig)
	assert_eq(barrier.get_child_count(), 4)
	for index in [2, 0, 0, 1]:
		var center := f.rooms[f.pillar_rooms[index]].get_center()
		var before := r.pillars_lit()
		w.actors.set_pos(0, center + Vector2.RIGHT * 1.5)
		w.vel = Vector2.ZERO
		map.update(r)
		assert_true(map.is_discovered(f.pillar_rooms[index]))
		CombatLab.idle(w, VoidPillars.CHARGE_TICKS)
		assert_eq(r.pillar_charge(index), 1.0)
		if r.pillars_lit() != before:
			assert_true(map.update(r), "the completed map icon invalidates the static map")
		if index != 1:
			assert_eq(w.boss_flow.door, BossFlow.Door.SHUT)
		barrier.sync(r, rig)
	assert_eq(r.pillars_lit(), 3)
	assert_false(r.pillar_pan())
	assert_eq(w.boss_flow.door, BossFlow.Door.OPENING)
	barrier.free()
	rig.free()
	w = _resume(plan).world
	CombatLab.idle(w, VoidPillars.PAN_TICKS + 1)
	assert_eq(w.boss_flow.door, BossFlow.Door.OPEN)
	assert_true(EnemyAi.clear_of_walls(w, f.boss_door_center, w.player.radius_m))


func test_safe_pan_holds_the_player_for_its_entire_duration() -> void:
	var plan := _floor(SaveLab.run_state(21, 2, &"gun", DEEP), false)
	var w := plan.world
	var f := w.floor_layout
	var b := w.boss_flow
	b.arrive_left = 0
	b.pillar_ticks = PackedInt32Array([150, 150, 149])
	w.actors.set_pos(0, f.rooms[f.pillar_rooms[2]].get_center() + Vector2.RIGHT * 1.5)
	w.step(InputFrame.new())
	assert_true(b.pillar_pan)
	var start := w.player_pos()
	var frame := InputFrame.new()
	frame.move = Vector2i(SimTick.MOVE_MAX, 0)
	for i in VoidPillars.PAN_TICKS:
		w.step(frame)
	assert_eq(w.player_pos(), start)
	assert_false(b.pillar_pan)
	assert_eq(b.door, BossFlow.Door.OPEN)


func test_pact_offers_are_spaced_including_across_loops() -> void:
	var doubles := 0
	var run := SaveLab.run_state(1, 1)
	for seed_value in 1000:
		run.run_seed = seed_value
		run.pact_floors.clear()
		var last := -10
		for loop in [1, 2, 3]:
			run.loop = loop
			run.loop_floors = (loop - 1) * 5
			var count := 0
			for floor_no in range(1, 6):
				run.floor_index = floor_no
				if FloorCadence.pact_due(run):
					assert_gte(run.run_floor() - last, 3 if count > 0 else 2)
					last = run.run_floor()
					run.pact_floors.append(last)
					count += 1
			assert_between(count, 1, 2)
			doubles += int(count == 2)
	assert_between(doubles, 480, 720)


func test_decline_and_continue_preserve_the_same_offer_and_schedule() -> void:
	var run := SaveLab.run_state(123, 1)
	for floor_no in range(1, 6):
		var plan := _floor(run)
		var w := plan.world
		var k := w.ev.curse_k
		if k >= 0:
			Events.roll(w, k)
			assert_eq(Events.block(w, k, 0), Events.OK)
			w.ev.open = k
			var cancel := InputFrame.new()
			cancel.pick = InputFrame.PICK_CANCEL
			Events.choose(w, cancel)
			var again := _resume(plan)
			assert_eq(again.world.ev.curse_k, k)
			assert_eq(again.run.fusion_floor, run.fusion_floor)
			run = again.run
			w = again.world
		run.finish_floor(w)
		if k >= 0:
			assert_eq(run.pact_floors.count(floor_no), 1)
	assert_between(run.pact_floors.size(), 1, 2)


func test_pact_acceptance_checkpoints_the_curse_and_reward_before_leaving_the_room() -> void:
	var run := SaveLab.run_state(123, 1)
	for floor_no in range(1, 6):
		var plan := _floor(run)
		var w := plan.world
		var k := w.ev.curse_k
		if k < 0:
			run.finish_floor(w)
			continue
		var store := RunSaveStore.new()
		var saver := RunSaver.new(store)
		saver.begin_floor(w, run, plan.stage_seed)
		w.boss_flow.arrive_left = 0
		w.actors.set_pos(0, w.ev.pos(k) + Vector2.RIGHT)
		w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
		assert_eq(w.ev.open, k)
		saver.after_tick(w, run, plan.stage_seed)
		var cost := w.ev.roll_curse[k * Events.MAX_CHOICES]
		EventLab.pick(w, 1)
		assert_eq(w.ev.state[k], Events.State.DONE)
		assert_true(saver.after_tick(w, run, plan.stage_seed))
		saver.close()
		var saved := RunSaver.new(store).usable()
		var back := FloorPlan.continued(RunSaver.RUN_ID, saved, true)
		back.repo = plan.repo
		back.build()
		assert_eq(back.err, "")
		assert_true(Curses.owned(back.world, cost))
		assert_eq(back.world.ev.state[k], Events.State.DONE)
		assert_eq(back.world.state_hash(), w.state_hash())
		return
	fail_test("seed 123 should offer a Pact")
