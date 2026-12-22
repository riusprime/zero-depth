extends GutTest
## Pre-guardian saves had ten floor bosses followed by the three Hollow Crown bodies.


func test_a_saved_five_biome_shuffle_survives_the_expanded_pool() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", SaveLab.RUN_ID)
	var old := ContentCompiler.compile_run(def)
	old.biome_count = 5
	var run := RunState.start(31, old, &"blade")
	run.floor_index = 3
	run.routes.append_array(PackedInt32Array([0, 0]))
	var w := SaveLab.build_floor(run)
	var payload := RunSaver.payload_of(w, run, 31, PackedByteArray())
	payload.world.world.boss_fight.erase(&"regional")
	var again := RunSaver.run_from(payload, ContentCompiler.compile_run(def))
	assert_eq(again.table.biome_count, 8)
	assert_eq(again.biome_order, run.biome_order)
	assert_eq(def.biomes[again.biome_of()], &"red_canyon")
	var restored := SaveLab.build_floor(again)
	assert_eq(WorldSnapshot.apply(restored, payload.world), "")
	assert_eq(restored.state_hash(), w.state_hash())
	again.loop += 1
	again._draw_loop_biomes()
	assert_eq(again.biome_order.slice(0, 5), run.biome_order)
	assert_ne(again.biome_order[4], again.biome_order[5])


func test_an_old_approach_save_uses_the_final_bodies_after_the_new_guardians() -> void:
	var run := FinalLab.run_state(891)
	var w := FinalLab.approach(run)
	var snap := WorldSnapshot.take(w)
	snap.world.boss_fight.erase(&"regional")
	snap.world.approach.tables = PackedInt32Array([10, 11, 12])
	var again := FinalLab.approach(run)
	assert_eq(WorldSnapshot.apply(again, snap), "")
	assert_eq(again.approach.tables, w.approach.tables)
	assert_eq(again.state_hash(), w.state_hash())


func test_old_hollow_crown_saves_keep_the_correct_live_and_future_bodies() -> void:
	for phase in 3:
		var run := FinalLab.run_state(895)
		var w := FinalLab.arena(run, false)
		var current := FinalArenaScenario.body_tables(w, 3)
		FinalBoss.begin(w, current, 90, w.floor_layout.boss_spawn, phase)
		var snap := WorldSnapshot.take(w)
		snap.world.boss_fight.erase(&"regional")
		snap.world.final_fight.tables = PackedInt32Array([10, 11, 12])
		snap.world.bosses.table = PackedInt32Array([10 + phase])
		var again := FinalLab.arena(run, false)
		assert_eq(WorldSnapshot.apply(again, snap), "")
		assert_eq(again.final_fight.tables, current)
		assert_eq(again.bosses.table, w.bosses.table)
		assert_eq(
			BossAi.table_of(again, FinalBoss.body_index(again)).id, run.table.final_bosses[phase]
		)
		assert_eq(again.state_hash(), w.state_hash())
