extends GutTest
## The actual campaign data, deterministic preferences and Continue path.

const K := ActorStore.Kind
const S := RegionalPressure.Style
const A := PackFormation.Approach
const BUILDS: Array[StringName] = [&"blade", &"gun", &"summoner", &"engineer"]


func _repo() -> ContentRepository:
	return SharedContent.repo()


func _world() -> World:
	var w := World.new(88, PlayerTable.starting_values())
	w.set_enemy_tables(CombatLab.tables())
	w.spawner = BiomeCompiler.floor_spawning(_repo(), SaveLab.run_state(88, 1))
	return w


func test_all_eight_tables_validate_and_bad_weights_fail_closed() -> void:
	var regions := _repo().all_of(&"biomes")
	assert_eq(regions.size(), 8)
	for b: BiomeDefinition in regions:
		assert_eq(b.pressure_weights.size(), 6, String(b.id))
		assert_eq(b.pressure_weights[S.MIXED - 1], 30, String(b.id))
		assert_eq(b.validate(), [] as Array[ValidationIssue])
	var bad: BiomeDefinition = _repo().get_def(&"biomes", &"ruins").duplicate()
	for invalid in [[11], [10, 10, 10, 10, 10, 10], [0, 20, 20, 20, 20, 20]]:
		bad.pressure_weights = PackedInt32Array(invalid)
		var issues := bad.validate()
		assert_false(issues.is_empty())
		assert_eq(issues[0].code, &"pressure_weights")
	bad.pressure_weights = PackedInt32Array()
	assert_eq(bad.validate(), [] as Array[ValidationIssue], "optional for older custom content")


func test_the_draw_is_repeatable_softens_repeats_and_never_uses_shared_streams_or_the_boss(
) -> void:
	var w := _world()
	var weights := w.spawner.pressure_weights.duplicate()
	var shared := [w.rng_map.state, w.rng_ai.state, w.rng_enemy.state]
	var same := 0
	var softened := 0
	var distinct := {}
	for cycle in 512:
		w.intensity.cycle = cycle
		w.intensity.style = S.NONE
		w.boss_id = 1
		var draw := RegionalPressure.draw(w)
		distinct[draw] = true
		if draw == S.SIEGE:
			same += 1
		w.boss_id = 77
		assert_eq(RegionalPressure.draw(w), draw)
		w.intensity.style = S.SIEGE
		if RegionalPressure.draw(w) == S.SIEGE:
			softened += 1
	assert_eq(distinct.size(), 6)
	assert_gt(softened, 0)
	assert_lt(softened, same)
	assert_eq(w.spawner.pressure_weights, weights)
	assert_eq([w.rng_map.state, w.rng_ai.state, w.rng_enemy.state], shared)


func test_only_a_minority_of_packs_use_a_preference_and_mixed_leaves_every_pack_unbiased() -> void:
	var w := _world()
	var chosen := 0
	w.intensity.style = S.SIEGE
	for k in 900:
		w.run_ticks = k * 71 + 60
		var accent := RegionalPressure.for_pack(w)
		if accent != S.NONE:
			assert_eq(accent, S.SIEGE)
			chosen += 1
	assert_between(chosen, 240, 360)
	w.intensity.style = S.MIXED
	for k in 100:
		w.run_ticks = k * 60
		assert_eq(RegionalPressure.for_pack(w), S.NONE)
	w.intensity.style = S.NONE
	w.spawner.pressure_weights = PackedInt32Array()
	assert_eq(RegionalPressure.for_pack(w), S.NONE)


func test_bias_is_soft_and_control_saturation_wins_over_the_preference() -> void:
	var w := _world()
	var area := PackComposition.new()
	var examples := [K.CHARGER, K.NEEDLE, K.SWARMER, K.SHIELD_BEARER, K.ROOTBINDER]
	for k in examples.size():
		area.preference = k + 1
		assert_gt(area.bias(examples[k]), 100)
		for kind in w.spawner.kinds:
			assert_between(area.bias(kind), PackComposition.MIN_WEIGHT, PackComposition.MAX_WEIGHT)
	area.preference = S.UNSTABLE
	w.add_enemy(K.MINE_LAYER, Vector2(6, 0))
	w.add_enemy(K.STAR_WARPER, Vector2(3, 0))
	area.read_area(w)
	assert_lt(area.bias(K.ROOTBINDER), 100)
	assert_lt(area.bias(K.GRAVITY_NODE), 100)
	area.preference = S.CROSSFIRE
	assert_eq(PackFormation.approach_for(w, area, K.NEEDLE, 95), A.FLANK)
	assert_eq(PackFormation.approach_for(w, area, K.CHARGER, 95), A.FREE)
	area.preference = S.SWARM
	assert_eq(PackFormation.approach_for(w, area, K.SWARMER, 95), A.REINFORCE)


func test_a_cycle_survives_a_gap_and_a_save_and_changes_only_at_quiet_end() -> void:
	var w := SaveLab.floor_world(42, 2)
	RegionalPressure.for_pack(w)
	var first := w.intensity.style
	assert_between(first, S.HUNT, S.MIXED)
	w.tick += 110
	Intensity.advance(w)
	assert_eq(w.intensity.style, first)
	w.intensity.mode = IntensityState.Mode.QUIET
	w.intensity.timer = 2
	w.intensity.quiet_len = 2
	var base := SaveLab.floor_world(42, 2)
	assert_eq(WorldSnapshot.apply(base, w.to_snapshot()), "")
	assert_eq(base.intensity.style, first)
	assert_eq(w.state_hash(), base.state_hash())
	for other in [w, base]:
		other.tick += 1
		Intensity.advance(other)
		assert_eq(other.intensity.cycle, 0)
		assert_eq(other.intensity.style, first)
		other.tick += 1
		Intensity.advance(other)
		assert_eq(other.intensity.cycle, 1)
		assert_between(other.intensity.style, S.HUNT, S.MIXED)
	assert_eq(w.state_hash(), base.state_hash())
	base.intensity.style = S.NONE
	assert_ne(w.state_hash(), base.state_hash())


func test_real_floor_plans_keep_their_roster_on_all_regions_builds_and_floor_depths() -> void:
	var repo := _repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var depths := [1, 2, 3, 4, 5, 1, 4, 5]
	var fits := PackedInt32Array([0, 0, 0, 0, 0])
	var attempts := 0
	for i in def.biomes.size():
		var depth: int = depths[i]
		var run := SaveLab.run_state(110 + i, depth, BUILDS[i % BUILDS.size()])
		run.biome_order[depth - 1] = i
		var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
		plan.repo = repo
		plan.build()
		var w := plan.world
		assert_not_null(w, String(def.biomes[i]))
		assert_eq(plan.biome.id, def.biomes[i])
		assert_true(Surges.enabled(w))
		assert_eq(w.spawner.pressure_weights, plan.biome.pressure_weights)
		assert_eq(
			BiomeCompiler.floor_spawning(repo, run).pressure_weights, plan.biome.pressure_weights
		)
		attempts += _sample_shapes(w, fits)
		var t := w.spawner
		for ticks in [0, 60 * 300]:
			var legal := SpawnDirector.unlocked(w, t, ticks)
			var before := w.actors.size()
			SpawnDirector._spawn_pack(w, t, ticks, 3)
			assert_between(w.actors.size() - before, 1, 3, String(plan.biome.id))
			for j in range(before, w.actors.size()):
				var row := t.kinds.find(w.actors.kinds[j])
				assert_has(legal, row)
				assert_true(SpawnDirector.in_roster(w, t, row))
				assert_gte(Kin.length(w.actors.pos(j) - w.player_pos()), t.min_distance_m)
				assert_false(
					Surges.barred_room(w.floor_layout, w.floor_layout.room_of(w.actors.pos(j)))
				)
		assert_between(w.intensity.style, S.HUNT, S.MIXED)
	print("FORMATION_SAMPLES points=%d line/wedge/file/loose=%s" % [attempts, fits.slice(1)])
	for shape in range(1, fits.size()):
		assert_gt(fits[shape], 0, "each shape can fit in real generated rooms")


func _sample_shapes(w: World, fits: PackedInt32Array) -> int:
	var pts := SpawnDirector.anchor_points(w, true)
	var n := mini(pts.size(), PackFormation.MAX_PROBES)
	for j in n:
		var anchor := pts[j * pts.size() / n]
		var home := w.floor_layout.room_of(anchor)
		for shape in range(PackFormation.Shape.LINE, PackFormation.Shape.LOOSE + 1):
			var count := 8 if shape == PackFormation.Shape.LOOSE else 4
			var ring := SpawnDirector.pack_spots(w, anchor, count)
			var placed := PackFormation.spots(w, anchor, count, shape, j % 2 == 0)
			assert_gte(placed.size(), ring.size(), "a pattern cannot shrink the ordinary pack")
			if placed == ring:
				continue
			fits[shape] += 1
			assert_eq(placed.size(), count)
			for q in placed:
				assert_true(SpawnDirector.spot_ok(w, q, home, w.spawner.min_distance_m))
	return n


func test_an_unassigned_custom_region_keeps_the_ordinary_curve_and_no_preference() -> void:
	var run := SaveLab.run_state(88, 1)
	for order in [PackedInt32Array(), PackedInt32Array([-1]), PackedInt32Array([999])]:
		run.biome_order = order
		var t := BiomeCompiler.floor_spawning(_repo(), run)
		assert_not_null(t.curve)
		assert_not_null(t.intensity)
		assert_true(t.pressure_weights.is_empty())
