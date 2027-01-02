extends GutTest
## A Void visit occupies the next real floor, including its seed, boss, route history and ending.
## These tests build the same plans that Main uses for a new floor, Continue and the next loop.

const K := ActorStore.Kind
const NORMAL := Routes.Route.NORMAL
const DEEP := Routes.Route.DEEP
var _repo: ContentRepository
var _definition: RunDefinition


func before_all() -> void:
	_repo = SharedContent.repo()
	_definition = _repo.get_def(&"run", RunSaver.RUN_ID)


func _floor(run: RunState) -> FloorPlan:
	var plan := FloorPlan.next_floor(run, _definition.biomes, {}, false)
	plan.repo = _repo
	plan.build()
	assert_eq(plan.err, "")
	return plan


func _save(plan: FloorPlan) -> Dictionary:
	return RunSaver.payload_of(plan.world, plan.run, plan.run.floor_seed(), PackedByteArray())


func _restore(payload: Dictionary) -> FloorPlan:
	var plan := FloorPlan.continued(RunSaver.RUN_ID, bytes_to_var(var_to_bytes(payload)), false)
	plan.repo = _repo
	plan.build()
	assert_eq(plan.err, "", "the saved room entry fits the regenerated floor")
	return plan


func _enter(plan: FloorPlan, route: int) -> void:
	var w := plan.world
	var f := w.floor_layout
	var b := w.boss_flow
	b.arrive_left = 0
	if route == DEEP:
		assert_not_null(w.purple, "a Deep exit requires an eligible floor with a rune puzzle")
		if w.purple == null:
			return
		PurpleRunes.press(w, w.purple.entry)
		assert_eq(b.route_taken, -1, "an awakening never commits the choice")
	b.state = BossFlow.State.OPEN
	b.opened_tick = w.tick
	w.tick += BossFlow.PORTAL_FORM_TICKS
	w.actors.set_pos(0, f.deep_portal_pos if route == DEEP else f.portal_pos)
	b.advance(w)
	assert_eq(b.route_taken, route)
	w.tick += b.enter_ticks
	b.advance_transit(w)
	assert_true(b.exited())
	plan.run.finish_floor(w)


func test_resuming_the_void_leaves_only_the_exit_to_the_original_schedule() -> void:
	assert_false(_definition.biomes.has(&"void"))
	var run := SaveLab.run_state(42, 3)
	run.routes[2] = DEEP
	run.purple_floors.append(2)
	var order := run.biome_order.duplicate()
	var normal := _definition.biomes[order[4]]
	var third := _floor(run)
	assert_eq(third.biome.id, &"void")
	assert_eq(third.world.deep_threat, 1)
	assert_gte(third.world.boss_flow.epic_altar_id, 0)
	assert_eq(third.world.critter_kind, K.VOID_MOTE)
	assert_eq(third.world.seed_value, run.floor_seed(3))
	assert_eq(
		third.world.spawner.pressure_weights,
		BiomeCompiler.floor_spawning(_repo, run).pressure_weights
	)
	for clock: int in [0, 3600, 18000]:
		var open := SpawnDirector.unlocked(third.world, third.world.spawner, clock)
		assert_gt(open.size(), 0, "playable from tick zero")
		for row in open:
			assert_has(
				[
					K.VOID_STALKER,
					K.VOID_SENTRY,
					K.VOID_KNIGHT,
					K.VOID_RAY,
					K.VOID_BLOOM,
					K.VOID_WEAVER
				],
				third.world.spawner.kinds[row]
			)
		var before := third.world.actors.size()
		SpawnDirector._spawn_pack(third.world, third.world.spawner, clock, 4)
		assert_gt(third.world.actors.size(), before, "a real native pack appears")
		for i in range(before, third.world.actors.size()):
			assert_has(third.world.roster_kinds, third.world.actors.kinds[i])
	var resumed := _restore(_save(third))
	assert_eq(resumed.biome.id, &"void")
	assert_eq(resumed.world.state_hash(), third.world.state_hash())
	assert_eq(resumed.world.state_hash(), _restore(_save(resumed)).world.state_hash())
	assert_null(resumed.world.purple)
	assert_false(WorldReader.new(resumed.world).has_deep_portal())
	_enter(resumed, NORMAL)
	var fourth := _floor(resumed.run)
	assert_eq(fourth.biome.id, _definition.biomes[order[3]])
	assert_eq(fourth.world.deep_threat, 1)
	assert_eq(fourth.world.floor_index, 4)
	assert_eq(fourth.world.seed_value, run.floor_seed(4))
	assert_null(fourth.world.purple, "the loop's puzzle has already been used")
	_enter(fourth, NORMAL)
	var fifth := _floor(fourth.run)
	assert_eq(fifth.biome.id, normal)
	assert_eq(fifth.run.biome_order, order)
	assert_eq(fifth.run.routes, PackedInt32Array([NORMAL, NORMAL, DEEP, NORMAL, NORMAL]))
	assert_eq(fifth.world.deep_threat, 1)
	assert_false(fifth.world.boss_flow.deep)
	assert_true(fifth.world.boss_flow.ascension)
	var restart := FloorPlan.new_run(RunSaver.RUN_ID, 42, &"blade", false)
	restart.repo = _repo
	restart.build()
	assert_eq(restart.run.routes, PackedInt32Array([NORMAL]))
	assert_eq(restart.run.biome_order, order)
	assert_false(restart.run.is_void())


func test_final_void_floor_keeps_its_boss_and_loop_boundary() -> void:
	var run := SaveLab.run_state(332, 5)
	run.routes[4] = DEEP
	var fifth := _floor(run)
	assert_eq(fifth.biome.id, &"void")
	assert_true(fifth.world.boss_flow.ascension)
	assert_true(fifth.world.boss_flow.deep)
	assert_gte(fifth.world.boss_flow.boss_index, 0)
	assert_null(fifth.world.purple)
	assert_false(fifth.world.floor_layout.has_deep_portal)
	var back := _restore(_save(fifth))
	assert_eq(back.world.state_hash(), fifth.world.state_hash())
	back.world.boss_flow.enter_ascension(back.world, Ascension.Choice.LOOP)
	back.run.finish_floor(back.world)
	assert_eq(back.run.loop, 2)
	assert_eq(back.run.floor_index, 1)
	assert_eq(back.run.run_floor(), 6)
	assert_true(back.run.is_void(5))
	assert_false(back.run.is_void(6))
	assert_ne(_floor(back.run).biome.id, &"void")


func test_final_arena_inherits_history_without_a_second_deep_modifier() -> void:
	var run := SaveLab.run_state(332, 5)
	run.routes[4] = DEEP
	var fifth := _floor(run)
	fifth.world.boss_flow.enter_ascension(fifth.world, Ascension.Choice.ASCENSION)
	run.finish_floor(fifth.world)
	assert_true(run.final_fight)
	assert_true(run.is_void(5))
	var arena := _floor(run)
	assert_eq(arena.biome.id, run.table.final_arena)
	assert_eq(arena.world.deep_threat, 1)
	assert_false(arena.world.boss_flow.deep)
	assert_true(arena.world.roster_kinds.is_empty())
	assert_null(arena.world.purple)
	var back := _restore(_save(arena))
	assert_eq(back.biome.id, run.table.final_arena)
	assert_eq(back.run.routes, run.routes)
	assert_eq(back.world.state_hash(), arena.world.state_hash())
	var standard := SaveLab.run_state(332, 5)
	standard.final_fight = true
	var control := _floor(standard)
	assert_eq(control.world.boss_tables.size(), arena.world.boss_tables.size())
	for k in arena.world.boss_tables.size():
		assert_eq(arena.world.boss_tables[k].hp, control.world.boss_tables[k].hp)
	assert_eq(arena.world.enemy_table(K.CHARGER).hp, control.world.enemy_table(K.CHARGER).hp)


func test_pre_void_deep_save_preserves_current_biome_and_upgrades_at_exit() -> void:
	var run := SaveLab.run_state(54, 3)
	run.routes[2] = DEEP
	run.void_from_floor = 4
	var plan := _floor(run)
	var payload := _save(plan)
	payload["run"].erase("void_from_floor")
	var resumed := _restore(payload)
	assert_true(resumed.run.is_deep())
	assert_false(resumed.run.is_void())
	assert_eq(resumed.biome.id, _definition.biomes[run.biome_of()])
	assert_eq(resumed.world.state_hash(), plan.world.state_hash())
	var again := _restore(_save(resumed))
	assert_eq(again.world.state_hash(), plan.world.state_hash())
	assert_eq(again.run.void_from_floor, 4)
	again.world.boss_flow.route_taken = DEEP
	again.run.finish_floor(again.world)
	assert_true(again.run.is_void())
	assert_eq(_floor(again.run).biome.id, &"void")


func test_conditional_routes_cover_early_middle_late_declined_and_absent_sites() -> void:
	for pair in [[305, 1], [304, 2], [300, 3], [301, 0]]:
		var source: int = pair[1]
		var run := SaveLab.run_state(pair[0], 1)
		var plan := _floor(run)
		for n in range(1, 5):
			var w := plan.world
			assert_eq(w.purple != null, n == source)
			assert_false(w.boss_flow.routes)
			if n == source:
				var copy := _restore(_save(plan))
				PurpleRunes.press(copy.world, copy.world.purple.entry)
				var awake := _restore(_save(copy))
				assert_true(PurpleRunes.earned(awake.world))
				assert_eq(awake.world.boss_flow.route_taken, -1)
				_enter(awake, NORMAL)
				var declined := _floor(awake.run)
				assert_false(declined.run.is_void())
				assert_null(declined.world.purple)
				assert_eq(declined.run.purple_floors, PackedInt32Array([source]))
				_enter(plan, DEEP)
			else:
				_enter(plan, NORMAL)
			plan = _floor(run)
			assert_eq(run.is_void(), n == source)
		assert_eq(run.floor_index, 5)
		assert_false(run.is_void())
		assert_true(plan.world.boss_flow.ascension)
		assert_null(plan.world.purple)
		assert_eq(run.routes.count(DEEP), int(source > 0))


func test_pre_keeper_void_and_fixed_shrine_continue_without_new_blockers() -> void:
	var run := SaveLab.run_state(42, 3)
	run.routes[2] = DEEP
	run.exploration_from = 4
	var plan := _floor(run)
	var payload := _save(plan)
	for key in ["exploration_from", "fusion_floor", "fusion_site", "fusion_room", "pact_floors"]:
		payload.run.erase(key)
	for key in [&"pillar_ticks", &"pillar_lit_tick", &"pillar_pan"]:
		payload.world.world.boss_flow.erase(key)
	var copy := _restore(payload)
	assert_eq(copy.world.state_hash(), plan.world.state_hash())
	assert_true(copy.world.floor_layout.pillar_rooms.is_empty())
	assert_gte(copy.world.forge.entry, 0)
	assert_eq(copy.run.fusion_floor, 0)
	assert_eq(_restore(_save(copy)).world.state_hash(), copy.world.state_hash())
