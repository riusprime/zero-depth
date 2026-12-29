extends GutTest
## Live native think, strike, mine, projectile and support paths. No test-only attack logic.

const K := ActorStore.Kind
const S := EnemyAi.State
const REGIONS := {
	&"frozen_shore": &"ice",
	&"red_canyon": &"cinder",
	&"ruins": &"rubble",
	&"night_rocks": &"shade",
	&"starfall": &"orbit",
	&"wispwood": &"briar",
	&"belfry": &"toll",
	&"hanging_market": &"glass",
}
const FAMILIES: Array[int] = [
	K.CHARGER,
	K.NEEDLE,
	K.SWARMER,
	K.WARDEN,
	K.ARC_CASTER,
	K.SNIPER,
	K.BOMB_DRONE,
	K.MINE_LAYER,
	K.MENDER,
	K.SHIELD_BEARER,
	K.SPLITTER,
	K.SPLITLING,
	K.HATCHLING,
	K.LENS_DRONE
]


func _duel(kind: int, motion: StringName, distance := 1.0) -> World:
	var w := World.new(11, PlayerTable.starting_values())
	var tables := CombatLab.tables()
	if motion != &"":
		RegionalAttacks.install(tables, REGIONS.find_key(motion), motion)
	w.set_enemy_tables(tables)
	w.add_enemy(kind, Vector2(-distance, 0.0))
	w.actors.state[1] = S.MOVE
	w.actors.invuln[1] = 0
	w.actors.invuln[0] = 240
	return w


func _wait(w: World, state: int) -> int:
	return CombatLab.until(w, func(g: World) -> bool: return g.actors.state[1] == state, 150)


func test_only_the_fourteen_shared_actors_get_the_eight_authored_attacks() -> void:
	var repo := SharedContent.repo()
	var base := CombatLab.world()
	assert_eq(RegionalAttacks.SHARED, FAMILIES)
	for biome: BiomeDefinition in repo.all_of(&"biomes"):
		var motion: StringName = REGIONS.get(biome.id, &"")
		assert_eq(biome.ordinary_motion, motion)
		var data := CombatLab.tables()
		RegionalAttacks.install(data, biome.id, biome.ordinary_motion)
		var changed := 0
		for t in data:
			var prior := base.enemy_table(t.kind)
			assert_eq(t.regional_motion, motion if FAMILIES.has(t.kind) else &"")
			assert_eq(t.radius_m, prior.radius_m)
			assert_eq(t.damage, prior.damage)
			assert_eq(t.hp, prior.hp)
			if t.regional_motion != &"":
				changed += 1
			else:
				assert_eq(t.charge_turn, prior.charge_turn)
				assert_eq(t.active_ticks, prior.active_ticks)
				assert_eq(t.charge_distance_m, prior.charge_distance_m)
				assert_eq(
					NativeKindTable.hooks_of(t.kind, t), NativeKindTable.hooks_of(t.kind, prior)
				)
		assert_eq(changed, 0 if biome.id == &"void" else 14)


func test_native_windups_and_real_releases_keep_the_same_warning() -> void:
	for biome: StringName in REGIONS:
		var motion: StringName = REGIONS[biome]
		for kind in FAMILIES:
			if kind == K.MENDER:
				continue
			# Needles and Lens Drones back out to their firing distance first.
			var distance := 6.0 if kind == K.NEEDLE or kind == K.LENS_DRONE else 1.0
			var w := _duel(kind, motion, distance)
			var key := "%s %s" % [biome, K.find_key(kind)]
			var reader := WorldReader.new(w)
			assert_eq(reader.regional_biome(), biome, key)
			assert_eq(reader.regional_motion(1), motion, key)
			assert_eq(reader.regional_motion(0), &"")
			assert_eq(_wait(w, S.WINDUP), 1, key)
			var h := w.state_hash()
			var cue := reader.telegraph_cue(1)
			var full := reader.telegraph(1)
			if kind != K.MINE_LAYER:
				assert_eq(cue.get(&"regional_motion"), motion, key)
				assert_eq(full.get(&"regional_motion"), motion, key)
				assert_eq(cue.get("shape"), full.get("shape"), key)
			assert_eq(w.state_hash(), h, key)
			var ticks := w.actors.windup[1]
			assert_gte(ticks, w.enemy_table(kind).windup_ticks, key)
			assert_eq(_wait(w, S.ACTIVE), ticks, key)
			if motion == &"toll":
				assert_eq((w.tick - 1) % RegionalAttacks.BEAT, 0, key)
			if kind == K.BOMB_DRONE:
				CombatLab.idle(w, EnemyAi.pattern_of(w, 1).lob_ticks)
			if RegionalAttacks.terrain(motion):
				assert_eq(w.variants.trail_count(), 1, key)
				assert_eq(w.variants.trail_owner[0], w.actors.ids[1], key)
			else:
				assert_eq(w.variants.trail_count(), 0, key)
			if kind == K.MINE_LAYER:
				_check_mine(w, reader, motion)


func _check_mine(w: World, reader: WorldReader, motion: StringName) -> void:
	assert_eq(w.mines.size(), 1)
	var at := w.mines.pos(0)
	if motion in [&"shade", &"orbit", &"briar", &"glass"]:
		assert_ne(at, w.actors.pos(1), motion)
	w.actors.set_pos(0, at)
	CombatLab.idle(w, 1)
	var cue := reader.telegraph_cue(1)
	assert_eq(cue.get(&"regional_motion"), motion)
	assert_eq(cue.get("centers", []), [at])
	assert_eq(cue.get("radius"), w.mines.radius[0])
	assert_gte(w.mines.fuse_total[0], w.enemy_table(K.MINE_LAYER).fuse_ticks)
	if motion == &"toll":
		var t := w.tick - 1 + w.mines.fuse_total[0] - w.mines.fuse[0]
		assert_eq(t % RegionalAttacks.BEAT, 0)


func test_menders_keep_one_visible_beam_with_local_choices() -> void:
	for motion: StringName in REGIONS.values():
		var w := _duel(K.MENDER, motion, 3.8)
		var reader := WorldReader.new(w)
		var a := w.actors
		var expected := 3  # Most wounded by fraction.
		for spec: Array in [[1, 45, 60], [3, 10, 90], [6, 90, 120], [4, 145, 240]]:
			w.add_enemy(K.WARDEN, Vector2(-spec[0], 1.2))
			var j := a.size() - 1
			a.frozen_t[j] = 300
			a.hp[j] = spec[1]
			a.max_hp[j] = spec[2]
		match motion:
			&"shade":
				expected = 4
			&"briar":
				expected = 2
			&"glass":
				expected = 5
		assert_eq(reader.regional_motion(1), motion)
		var found := CombatLab.until(
			w, func(_g: World) -> bool: return reader.actor_heal_target(1) > 0, 60
		)
		assert_gte(found, 0, motion)
		assert_eq(reader.actor_heal_target(1), a.ids[expected], motion)
		var before := a.hp[expected]
		var clock := a.cd[1]
		assert_gte(clock, w.enemy_table(K.MENDER).heal_period_ticks)
		CombatLab.idle(w, clock)
		assert_eq(a.hp[expected], before + w.enemy_table(K.MENDER).heal_amount, motion)
		assert_eq(w.variants.trail_count(), 1 if RegionalAttacks.terrain(motion) else 0)
		if motion == &"orbit":
			assert_ne(reader.actor_heal_target(1), a.ids[expected])
		if motion == &"toll":
			assert_eq((w.tick - 1) % RegionalAttacks.BEAT, 0)


func test_shade_cancels_when_you_get_behind_the_tell() -> void:
	var w := _duel(K.CHARGER, &"shade", 4.0)
	assert_eq(_wait(w, S.WINDUP), 1)
	var locked := w.actors.lock_a[1]
	w.actors.set_pos(0, Vector2(-7.0, 0))
	CombatLab.idle(w, w.actors.windup[1])
	assert_eq(w.actors.state[1], S.RECOVER)
	assert_eq(w.actors.lock_a[1], locked)
	assert_eq(w.actors.pos(1), Vector2(-4.0, 0.0))


func test_shoulder_glass_and_root_locks_survive_until_the_strike() -> void:
	for motion: StringName in [&"orbit", &"glass", &"briar"]:
		var w := _duel(K.SPLITLING, motion)
		assert_eq(_wait(w, S.WINDUP), 1)
		var tell := EnemyAi.locked_disc(w, 1)
		assert_ne(tell[0], Vector2(-1 + w.enemy_table(K.SPLITLING).reach_m, 0))
		CombatLab.idle(w, w.actors.windup[1])
		assert_eq(EnemyAi.locked_disc(w, 1), tell)
		var needle := _duel(K.NEEDLE, motion, 6.0)
		assert_eq(_wait(needle, S.WINDUP), 1)
		var heading := needle.actors.lock_a[1]
		needle.actors.set_pos(0, Vector2(0, 5))
		CombatLab.idle(needle, needle.actors.windup[1])
		assert_eq(needle.actors.lock_a[1], heading)


func test_a_briar_charge_and_a_mine_still_respect_cover() -> void:
	var w := _duel(K.CHARGER, &"briar", 3.0)
	var walls: Array[Obb] = [Obb.make(Vector2(2, 0), Vector2(0.25, 4), 0)]
	w.set_walls(walls)
	assert_eq(_wait(w, S.WINDUP), 1)
	assert_lt(w.actors.lock_len[1], 5.0)
	assert_gt(w.enemy_table(K.CHARGER).charge_distance_m, 7.0)
	assert_gte(_wait(w, S.RECOVER), 1)
	assert_lt(w.actors.pos(1).x, 1.75)
	var layer := _duel(K.MINE_LAYER, &"briar")
	layer.set_walls([Obb.make(Vector2(-0.2, 0), Vector2(0.15, 2), 0)])
	Mines.drop(layer, 1)
	assert_eq(layer.mines.pos(0), layer.actors.pos(1))


func test_single_burn_never_hits_during_its_half_second_warning() -> void:
	var w := _duel(K.CHARGER, &"cinder")
	var t := w.enemy_table(K.CHARGER)
	RegionalAttacks.patch(w, 1, t, w.player_pos())
	RegionalAttacks.patch(w, 1, t, w.player_pos())
	assert_eq(w.variants.trail_count(), 1)
	var hp := w.actors.hp[0]
	for k in 61:
		w.tick = k
		w.actors.invuln[0] = 0
		Variants.advance(w)
		assert_eq(w.actors.hp[0], hp if k < 30 else hp - 3)
	assert_eq(w.variants.trail_count(), 0)


func test_patch_budget_preserves_local_signature_trails() -> void:
	var w := _duel(K.CHARGER, &"ice")
	w.variants.add_trail(Variants.TRAIL_SLICK, Vector2.ZERO, 0.8, 0, 360, 0, 100, 0, 999)
	var t := w.enemy_table(K.CHARGER)
	for k in 40:
		w.add_enemy(K.CHARGER, Vector2(-k - 1, 0))
		RegionalAttacks.patch(w, k + 1, t, w.actors.pos(k + 1))
	assert_eq(w.variants.trail_count(), RegionalAttacks.MAX_PATCHES)
	assert_eq(w.variants.trail_owner[0], 999)
	assert_eq(w.variants.trail_until[0], 360)
