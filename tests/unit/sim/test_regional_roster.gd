extends GutTest
## Reproducible spawn census. Exercise the live planners, including late arrivals
## that wait on a sealed room's cap. Drop the test actors between probes so waves
## can run independently without combat, drops or test-only gameplay switches.
const K := ActorStore.Kind
const R := SpawnDirector.Region
const LATE := 60 * 600
const SOURCES := [&"pack", &"arena", &"overrun", &"lockdown", &"chaos", &"surge", &"elite", &"boss"]
const CATEGORIES := [&"normal", &"signature", &"variant", &"swarm", &"elite", &"boss_add"]
var _repo: ContentRepository
var _run: RunDefinition
var _counts := {}
var _sources := {}


func before_all() -> void:
	_repo = SharedContent.repo()
	_run = _repo.get_def(&"run", RunSaver.RUN_ID)


func _plan(id: StringName, floor_index: int, seed_value: int) -> FloorPlan:
	var run := SaveLab.run_state(seed_value, floor_index)
	if id == &"void":
		run.routes[floor_index - 1] = Routes.Route.DEEP
	else:
		run.biome_order[floor_index - 1] = _run.biomes.find(id)
	var plan := FloorPlan.next_floor(run, _run.biomes, {}, false)
	plan.repo = _repo
	plan.build()
	assert_eq(plan.err, "")
	assert_eq(plan.biome.id, id)
	return plan


func _category(w: World, kind: int, source: StringName) -> int:
	if source == &"boss":
		return 5
	if EliteAi.is_elite_kind(kind):
		return 4
	if EnemyAi.is_critter(kind):
		return 3
	if Variants.is_variant(kind):
		return 2
	return 1 if w.roster_kinds.has(kind) else 0


func _count(w: World, source: StringName) -> void:
	var legal := SpawnDirector.unlocked(w, w.spawner, w.run_ticks)
	var indices := PackedInt32Array()
	for i in range(1, w.actors.size()):
		var kind := w.actors.kinds[i]
		var category := _category(w, kind, source)
		_counts[CATEGORIES[category]] += 1
		_sources[source][category] += 1
		if category < 3:
			assert_has(legal, w.spawner.kinds.find(kind), "%s %s" % [source, K.find_key(kind)])
			if w.roster_kinds.has(K.VOID_STALKER):
				assert_has(w.roster_kinds, kind)
		elif category == 3:
			assert_eq(kind, w.critter_kind)
		indices.append(i)
	w.actors.remove_sorted(indices)


func _ordinary(w: World) -> void:
	var gap := 0
	for n in 30:
		w.run_ticks = n * 180 if n < 8 else LATE + n * 180
		SpawnDirector._spawn_pack(w, w.spawner, w.run_ticks, 6)
		assert_between(w.actors.size(), 2, 7)
		if w.actors.size() < 2:
			continue
		var lead := w.actors.kinds[1]
		if n == 0:
			assert_has(R.INTRO, lead)
			if w.run_floor == 1:
				assert_eq(w.actors.size(), 2, "one skirmisher before the ramp")
		gap = 0 if w.roster_kinds.has(lead) else gap + 1
		assert_lte(gap, R.MAX_SHARED)
		_count(w, &"pack")


func _wave(
	w: World, source: StringName, spawn: Callable, refill: Callable, state: RefCounted
) -> void:
	spawn.call(w)
	assert_gt(w.actors.size(), 1, String(source))
	var seen := false
	for batch in 32:
		for i in range(1, w.actors.size()):
			if not EliteAi.is_elite_kind(w.actors.kinds[i]) and not seen:
				assert_has(w.roster_kinds, w.actors.kinds[i], String(source))
				seen = true
		_count(w, source)
		if state.later_kinds.is_empty():
			break
		refill.call(w)
	assert_true(seen)
	assert_true(state.later_kinds.is_empty())


func _side_rooms(w: World) -> void:
	var layout := w.floor_layout
	var rooms := PackedInt32Array()
	for room in layout.room_count():
		if room in [layout.start_room, layout.boss_room, layout.overrun_room, layout.shop_room]:
			continue
		if room < layout.spawn_points.size() and layout.spawn_points[room].size() >= 3:
			rooms.append(room)
	assert_gte(rooms.size(), 3)
	if rooms.size() < 3:
		return
	w.shrine = ShrineState.new()
	w.shrine.table = RunContentCompiler.compile_shrines(_repo.get_def(&"shrines", &"shrines"))
	w.shrine.pos = layout.rooms[rooms[0]].get_center()
	w.shrine.kind = ShrineTable.Kind.CHAOS
	_wave(w, &"chaos", Shrines._spawn_challenge, Shrines._refill, w.shrine)
	w.lockdown = LockdownState.new()
	w.lockdown.table = RunContentCompiler.compile_lockdown(_repo.get_def(&"lockdown", &"lockdown"))
	Lockdowns._seal(w, rooms[1])
	w.lockdown.kind = LockdownTable.Kind.NORMAL
	for k in 2:
		_wave(w, &"lockdown", Lockdowns._spawn_wave, Lockdowns._refill, w.lockdown)
	Arenas._seal(w, rooms[2])
	for k in 2:
		_wave(w, &"arena", Arenas._spawn_wave, Arenas._refill, w.arenas)
	if layout.overrun_room >= 0:
		Arenas._seal(w, layout.overrun_room)
		_wave(w, &"overrun", Arenas._spawn_wave, Arenas._refill, w.arenas)


func _others(w: World) -> void:
	var arrived := 0
	for k in 9:
		if Surges._spawn_member(w, 1, k):
			arrived += 1
	_count(w, &"surge")
	assert_gt(arrived, 0)
	for table in w.boss_tables:
		for attack in table.attacks:
			if attack.move not in [BossAttackTable.Move.BROOD, BossAttackTable.Move.DEPLOY]:
				continue
			BossAi._hatch(w, attack, PackedVector2Array([w.player_pos() + Vector2.UP * 4]))
			w._apply_spawns()
			assert_eq(w.actors.size(), 2)
			assert_eq(w.actors.kinds[-1], attack.enemy_kind, "authored summons are unchanged")
			_count(w, &"boss")
	if w.floor_index >= 4:
		var rng := RngStream.derive(w.seed_value, "roster-census")
		var kind := Elites.draw_kind(rng, w.elite_rules)
		Elites.spawn(w, kind, w.player_pos() + Vector2.LEFT * 10, Elites.Source.ROOM)
		_count(w, &"elite")


func test_all_regions_keep_local_leads_in_the_open_and_through_late_waves() -> void:
	for source in SOURCES:
		_sources[source] = [0, 0, 0, 0, 0, 0]
	var regions := _run.biomes.duplicate()
	regions.append(&"void")
	for id in regions:
		for category in CATEGORIES:
			_counts[category] = 0
		for depth in [2 if id == &"void" else 1, 4]:
			var w := _plan(id, depth, 411 + depth).world
			_ordinary(w)
			_others(w)
			_side_rooms(w)
		assert_gt(_counts.signature, 0)
		assert_gt(_counts.variant, 0)
		assert_gt(_counts.boss_add, 0)
		if id == &"void":
			assert_eq(_counts.normal, 0)
		print("REGIONAL_SPAWNS ", id, " ", _counts)
	print("REGIONAL_SOURCES ", CATEGORIES, " ", _sources)


func test_local_replacement_is_phase_safe_and_pairings_use_the_same_variant() -> void:
	for biome: BiomeDefinition in _repo.all_of(&"biomes"):
		var w := CombatLab.world()
		w.roster_kinds = VariantCompiler.roster_kinds(_repo, biome)
		var variant := (
			ContentCompiler.compile_enemy(_repo.get_def(&"enemies", biome.variant_id)).kind
		)
		var shared: int = EnemyAi.VARIANT_BASE[variant]
		for depth in range(1, 6):
			var t := ContentCompiler.compile_floor_spawning(_repo, depth)
			for tick in [0, 60 * 33, 60 * 46, 60 * 84, LATE]:
				var kinds := PackedInt32Array()
				for slot in SpawnDirector.unlocked(w, t, tick):
					kinds.append(t.kinds[slot])
				assert_false(kinds.has(shared))
				assert_eq(kinds.has(variant), t.row_open(t.kinds.find(variant), tick))
				assert_eq(R.partner(shared, kinds), variant if kinds.has(variant) else -1)


func test_resume_keeps_the_next_pack_and_skipped_spots_do_not_count() -> void:
	var w := _plan(&"ruins", 4, 7822).world
	var t := w.spawner
	var points := w.spawn_points
	w.spawn_points = PackedVector2Array()
	SpawnDirector._spawn_pack(w, t, 0, 6)
	assert_eq(w.intensity.regional_packs, 0)
	w.spawn_points = points
	SpawnDirector._spawn_pack(w, t, 0, 6)
	R.landed(w, K.CHARGER)
	R.landed(w, K.NEEDLE)
	assert_eq(w.intensity.regional_packs, 3)
	var other := _plan(&"ruins", 4, 7822).world
	assert_eq(WorldSnapshot.apply(other, WorldSnapshot.take(w)), "")
	assert_eq(other.state_hash(), w.state_hash())
	SpawnDirector._spawn_pack(w, t, LATE, 3)
	SpawnDirector._spawn_pack(other, other.spawner, LATE, 3)
	assert_eq(other.state_hash(), w.state_hash())
	assert_eq(w.intensity.regional_packs, 1)
	assert_ne(w.intensity.regional_last, K.SCRAP_HOUND)
