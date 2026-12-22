extends GutTest
## Contract between the saved campaign order, generated rooms and exclusive encounters.
const GUARDIANS := {
	&"wispwood": &"graftheart", &"belfry": &"tollmaster", &"hanging_market": &"silk_leviathan"
}


func test_five_floors_across_eight_biomes_and_loop() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var t := ContentCompiler.compile_run(def)
	var bosses := ContentCompiler.compile_bosses(repo)
	var pools := RunContentCompiler.compile_boss_pools(repo, t.floors)
	assert_eq(
		def.biomes.slice(0, 5),
		[&"ruins", &"night_rocks", &"red_canyon", &"frozen_shore", &"starfall"]
	)
	assert_eq(t.floors, 5)
	assert_eq(t.biome_count, 8)
	var covered := {}
	for seed_value in 40:
		var r := RunState.start(1470 + seed_value, t)
		for cycle in 2:
			if cycle > 0:
				r.loop += 1
				r._draw_loop_biomes()
				assert_ne(r.biome_order[4], r.biome_order[5])
			var picked := {}
			var met := {}
			for f in range(1, 6):
				r.floor_index = f
				var biome: BiomeDefinition = repo.get_def(&"biomes", def.biomes[r.biome_of()])
				var index := RunContentCompiler.floor_boss(r, biome, bosses, pools)
				var guardian := bosses[index].id
				assert_false(picked.has(biome.id))
				assert_false(met.has(guardian))
				picked[biome.id] = true
				met[guardian] = true
				if GUARDIANS.has(biome.id):
					assert_eq(guardian, GUARDIANS[biome.id])
					covered[[f, biome.id]] = true
				else:
					assert_false(guardian in GUARDIANS.values())
	assert_eq(covered.size(), 15)


func test_guardians_survive_a_real_floor_save() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var t := ContentCompiler.compile_run(def)
	for id: StringName in GUARDIANS:
		var s := 1050
		while def.biomes[RunState.start(s, t).biome_of()] != id:
			s += 1
		var plan := FloorPlan.new_run(RunSaver.RUN_ID, s, &"gun", false)
		plan.repo = repo
		plan.build()
		var w := plan.world
		assert_eq(w.boss_tables[w.boss_flow.boss_index].id, GUARDIANS[id])
		var payload := RunSaver.payload_of(w, plan.run, s, PackedByteArray())
		var again := FloorPlan.continued(RunSaver.RUN_ID, payload, false)
		again.repo = repo
		again.build()
		assert_eq(again.err, "")
		assert_eq(again.run.biome_order, plan.run.biome_order)
		assert_eq(again.world.floor_layout.rooms, w.floor_layout.rooms)
		assert_eq(again.world.boss_flow.boss_index, w.boss_flow.boss_index)
