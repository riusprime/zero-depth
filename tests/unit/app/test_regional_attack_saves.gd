extends GutTest
## Regional locks and old payloads both resume on the real campaign builder.

const K := ActorStore.Kind
const S := EnemyAi.State


func _campaign(save: Dictionary = {}) -> FloorPlan:
	var plan := FloorPlan.new_run(RunSaver.RUN_ID, 42, &"gun", false)
	if not save.is_empty():
		plan = FloorPlan.continued(RunSaver.RUN_ID, save, false)
	plan.repo = SharedContent.repo()
	plan.build()
	assert_eq(plan.err, "")
	return plan


func _save(plan: FloorPlan) -> Dictionary:
	return RunSaver.payload_of(plan.world, plan.run, plan.stage_seed, PackedByteArray())


func test_continue_keeps_the_current_floor_revision_through_a_second_save() -> void:
	var start := _campaign()
	var reader := WorldReader.new(start.world)
	assert_eq(reader.regional_biome(), start.biome.id)
	var data := _save(start)
	assert_eq(data.attack_revision, RegionalAttacks.REVISION)
	var resumed := _campaign(data)
	assert_eq(resumed.world.state_hash(), start.world.state_hash())
	assert_eq(resumed.world.enemy_table(K.SPLITLING).regional_motion, start.biome.ordinary_motion)
	var old := _save(start)
	old.erase("attack_revision")
	var legacy := _campaign(old)
	assert_eq(WorldReader.new(legacy.world).regional_biome(), &"")
	assert_eq(legacy.world.enemy_table(K.SPLITLING).regional_motion, &"")
	assert_eq(legacy.world.state_hash(), start.world.state_hash())
	var again := _save(legacy)
	assert_eq(again.attack_revision, 0)
	var twice := _campaign(again)
	CombatLab.idle(twice.world, 120)
	CombatLab.idle(legacy.world, 120)
	assert_eq(twice.world.state_hash(), legacy.world.state_hash())
	assert_eq(twice.world.enemy_table(K.HATCHLING).regional_motion, &"")
	var next := FloorPlan.next_floor(twice.run, twice.run_biomes, {}, false)
	next.repo = start.repo
	next.build()
	assert_eq(next.err, "")
	assert_eq(next.world.enemy_table(K.HATCHLING).regional_motion, next.biome.ordinary_motion)


func test_live_balance_recompile_keeps_the_active_mode() -> void:
	var fresh := _campaign()
	var old := _save(fresh)
	old.erase("attack_revision")
	var legacy := _campaign(old)
	for p: FloorPlan in [fresh, legacy]:
		var expected := p.world.enemy_table(K.CHARGER)
		LiveTuning.apply(p.world, p.run, p.repo)
		var actual := p.world.enemy_table(K.CHARGER)
		assert_eq(actual.regional_biome, expected.regional_biome)
		assert_eq(actual.regional_motion, expected.regional_motion)
		assert_eq(actual.charge_distance_m, expected.charge_distance_m)
		assert_eq(actual.charge_turn, expected.charge_turn)
		assert_eq(actual.active_ticks, expected.active_ticks)


func _fresh(biome: BiomeDefinition) -> World:
	var w := World.new(841, PlayerTable.starting_values())
	var tables := CombatLab.tables()
	RegionalAttacks.install(tables, biome.id, biome.ordinary_motion)
	w.set_enemy_tables(tables)
	return w


func test_a_saved_live_lock_and_its_following_hits_match_on_all_eight_floors() -> void:
	var repo := SharedContent.repo()
	for biome: BiomeDefinition in repo.all_of(&"biomes"):
		if biome.ordinary_motion == &"":
			continue
		var w := _fresh(biome)
		for kind: int in [K.CHARGER, K.MINE_LAYER, K.ARC_CASTER, K.NEEDLE]:
			w.add_enemy(kind, Vector2(-4.0, w.actors.size() - 3.0))
			var i := w.actors.size() - 1
			w.actors.state[i] = S.MOVE
			w.actors.invuln[i] = 0
		CombatLab.idle(w, 10)
		assert_eq(w.actors.state[1], S.WINDUP, biome.id)
		var restored := _fresh(biome)
		assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
		assert_eq(restored.state_hash(), w.state_hash(), biome.id)
		CombatLab.idle(w, 60)
		CombatLab.idle(restored, 60)
		assert_eq(restored.state_hash(), w.state_hash(), biome.id)
		var later := _fresh(biome)
		assert_eq(WorldSnapshot.apply(later, WorldSnapshot.take(w)), "")
		CombatLab.idle(w, 60)
		CombatLab.idle(later, 60)
		assert_eq(later.state_hash(), w.state_hash(), biome.id)
