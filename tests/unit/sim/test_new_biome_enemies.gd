extends GutTest
## Playable roster checks. Use the real native think, collision and strike path throughout.

const K := ActorStore.Kind
const STATE := EnemyAi.State
const ROSTERS := {
	&"wispwood": [K.ACORN_BEETLE, K.BRIAR_CHARGER, K.ROOTBINDER, K.THORNBACK],
	&"belfry": [K.BRASS_TICK, K.ECHO_WARDEN, K.BELL_KEEPER, K.CHAIN_WRAITH],
	&"hanging_market": [K.CLAY_SCARAB, K.SLING_NEEDLE, K.CARPET_RIDER, K.GLASSBLOWER],
}


func _duel(kind: int, distance: float) -> World:
	var w := CombatLab.world()
	w.add_enemy(kind, Vector2(-distance, 0))
	w.actors.invuln[0] = 0
	w.actors.invuln[1] = 0
	w.actors.state[1] = STATE.MOVE
	w.actors.facing[1] = 0
	return w


func _wait(w: World, state: int) -> int:
	var ticks := CombatLab.until(w, func(g: World) -> bool: return g.actors.state[1] == state, 240)
	assert_gte(ticks, 0, "kind %s reaches state %d" % [w.actors.kinds[1], state])
	return ticks


func _wall(w: World, x: float) -> void:
	var walls: Array[Obb] = [Obb.make(Vector2(x, 0), Vector2(0.2, 4), 0)]
	w.set_walls(walls)


func test_only_the_local_roster_unlocks_on_each_campaign_floor() -> void:
	var repo := SharedContent.repo()
	var w := CombatLab.world()
	for floor_i in range(1, 6):
		var spawns := ContentCompiler.compile_floor_spawning(repo, floor_i)
		for biome: BiomeDefinition in repo.all_of(&"biomes"):
			w.roster_kinds = VariantCompiler.roster_kinds(repo, biome)
			var open := SpawnDirector.unlocked(w, spawns, 60 * 300)
			for key: StringName in ROSTERS:
				var kinds: Array = ROSTERS[key]
				if key == biome.id:
					assert_eq(FloorPlan.critter_kind_of(repo, biome), kinds[0])
				for k: int in kinds.slice(1):
					assert_eq(
						open.has(spawns.kinds.find(k)), key == biome.id, "%s %d" % [biome.id, k]
					)


func test_three_new_surge_bodies_use_the_contact_rule() -> void:
	for kinds: Array in ROSTERS.values():
		var kind: int = kinds[0]
		var w := _duel(kind, 0.6)
		assert_true(EnemyAi.is_critter(kind))
		assert_true(CritterAi.takes(kind))
		CombatLab.idle(w, 6)
		assert_eq(CombatLab.player_damage(w), [w.enemy_table(kind).damage])
		assert_true(EnemyAi.telegraph(w, 1).is_empty())


func test_the_two_roots_meet_on_the_mark_and_only_hit_once() -> void:
	for dodge in [false, true]:
		var w := _duel(K.ROOTBINDER, 6.0)
		_wait(w, STATE.WINDUP)
		var tg := EnemyAi.telegraph(w, 1)
		assert_eq(tg.get("shape"), &"lanes")
		assert_eq(tg.get("obbs", []).size(), 2)
		for lane: Obb in tg.get("obbs", []):
			assert_ne(Collide.circle_vs_obb(Vector2.ZERO, w.player.radius_m, lane), Vector2.ZERO)
		if dodge:
			w.actors.set_pos(0, Vector2(0, 3))
		_wait(w, STATE.RECOVER)
		assert_eq(CombatLab.player_damage(w).size(), 0 if dodge else 1)


func test_thornback_and_sling_fire_their_forecast_as_one_volley() -> void:
	for kind: int in [K.THORNBACK, K.SLING_NEEDLE, K.GLASSBLOWER]:
		var w := _duel(kind, 4.0)
		_wait(w, STATE.WINDUP)
		var t := w.enemy_table(kind)
		assert_eq(EnemyAi.telegraph(w, 1).get("obbs", []).size(), t.burst_count)
		_wait(w, STATE.ACTIVE)
		assert_eq(w.projectiles.size(), t.burst_count)
		for j in w.projectiles.size():
			var vel := Vector2(w.projectiles.vel_x[j], w.projectiles.vel_y[j])
			var angle := EnemyAi.burst_angle(t, w.actors.lock_a[1], j)
			assert_lt(Kin.angle_diff(angle, Kin.angle_of(vel)), 3)
		_wait(w, STATE.RECOVER)


func test_a_direct_hit_interrupts_the_glassblower() -> void:
	var w := _duel(K.GLASSBLOWER, 6.0)
	_wait(w, STATE.WINDUP)
	CombatLab.idle(w, w.actors.windup[1] - 1)
	Damage.hit(w, 1, 4, 1, 1, 1, SimEvent.TAG_PROJECTILE, Vector2.ZERO, w.actors.pos(1))
	CombatLab.idle(w, 1)  # The last windup tick still counts.
	assert_eq(w.actors.state[1], STATE.RECOVER)
	CombatLab.idle(w, 65)
	assert_eq(w.projectiles.size(), 0)


func test_echo_and_bells_give_each_beat_a_full_warning_and_resume() -> void:
	for kind: int in [K.ECHO_WARDEN, K.BELL_KEEPER]:
		var w := _duel(kind, 2.0)
		w.actors.invuln[0] = 99999
		_wait(w, STATE.WINDUP)
		var first := EnemyAi.telegraph(w, 1)
		CombatLab.idle(w, w.actors.windup[1])
		assert_eq(w.actors.pick[1], 1)
		assert_eq(w.actors.state[1], STATE.WINDUP)
		var second := EnemyAi.telegraph(w, 1)
		assert_eq(second.get("progress"), 0)
		if kind == K.ECHO_WARDEN:
			assert_eq(first.get("shape"), &"disc")
			assert_eq(second.get("shape"), &"ring")
			assert_eq(first.get("radius"), second.get("inner"))
		else:
			assert_eq(first.get("shape"), &"arc")
			assert_ne(first.get("angle"), second.get("angle"))
		var restored := CombatLab.world()
		assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
		var ticks := _wait(w, STATE.RECOVER)
		assert_gte(ticks, SimTick.MIN_TELEGRAPH_TICKS)
		CombatLab.idle(restored, ticks)
		assert_eq(restored.state_hash(), w.state_hash())


func test_native_second_beat_hits_only_its_displayed_side_or_outer_ring() -> void:
	for kind: int in [K.ECHO_WARDEN, K.BELL_KEEPER]:
		for dodge in [false, true]:
			var w := _duel(kind, 2.0)
			_wait(w, STATE.WINDUP)
			var first := EnemyAi.telegraph(w, 1)
			var center: Vector2 = first["center"]
			w.actors.set_pos(0, center + Vector2(0, 7))
			CombatLab.idle(w, w.actors.windup[1])
			var second := EnemyAi.telegraph(w, 1)
			var target: Vector2
			if kind == K.ECHO_WARDEN:
				var inner: float = second["inner"]
				var outer: float = second["outer"]
				target = Vector2.RIGHT * (inner * 0.5 if dodge else (inner + outer) * 0.5)
			else:
				target = Kin.dir(first["angle"] if dodge else second["angle"]) * 3.0
			w.actors.set_pos(0, center + target)
			_wait(w, STATE.RECOVER)
			assert_eq(CombatLab.player_damage(w).size(), 0 if dodge else 1)


func test_the_chain_pulls_smoothly_on_hit_and_cover_blocks_it() -> void:
	for block in [false, true]:
		var w := _duel(K.CHAIN_WRAITH, 6.0)
		_wait(w, STATE.WINDUP)
		if block:
			_wall(w, -3.0)
		_wait(w, STATE.ACTIVE)
		assert_eq(CombatLab.player_damage(w).size(), 0 if block else 1)
		CombatLab.idle(w, 16)
		if block:
			assert_eq(w.player_pos(), Vector2.ZERO)
		else:
			assert_lt(w.player_pos().x, -0.1)
			assert_gt(w.player_pos().x, -0.8)


func test_a_chain_that_hits_invulnerability_never_pulls() -> void:
	var w := _duel(K.CHAIN_WRAITH, 6.0)
	w.actors.invuln[0] = 100
	_wait(w, STATE.ACTIVE)
	CombatLab.idle(w, 8)
	assert_eq(w.actors.fire_cd[1], 0)
	assert_eq(w.player_pos(), Vector2.ZERO)


func test_a_landed_chain_breaks_permanently_on_cover_dash_or_freeze() -> void:
	for effect in [&"cover", &"dash", &"freeze"]:
		var w := _duel(K.CHAIN_WRAITH, 6.0)
		_wait(w, STATE.ACTIVE)
		assert_eq(w.actors.fire_cd[1], 1)
		match effect:
			&"cover":
				_wall(w, -3.0)
			&"dash":
				w.dash_ticks_left = 2
			&"freeze":
				w.actors.frozen_t[1] = 2
		CombatLab.idle(w, w.freeze_ticks + 3)
		assert_eq(w.actors.fire_cd[1], 0, effect)
		var empty: Array[Obb] = []
		w.set_walls(empty)
		var after := w.player_pos()
		CombatLab.idle(w, 8)
		assert_eq(w.player_pos(), after, effect)


func test_a_blocked_fan_neither_fires_through_a_wall_nor_waits_on_the_missing_bolts() -> void:
	var w := _duel(K.SLING_NEEDLE, 6.0)
	_wait(w, STATE.WINDUP)
	_wall(w, w.actors.lock_x[1] + w.actors.radius[1] + 0.21)
	_wait(w, STATE.ACTIVE)
	assert_eq(w.projectiles.size(), 0)
	_wait(w, STATE.RECOVER)


func test_wall_shortens_the_briar_charge_and_extends_recovery() -> void:
	var recovery: Array[int] = []
	for blocked in [false, true]:
		var w := _duel(K.BRIAR_CHARGER, 4.0)
		if blocked:
			_wall(w, 1.5)
		_wait(w, STATE.WINDUP)
		assert_eq(w.actors.pick[1], int(blocked))
		w.actors.set_pos(0, Vector2(0, 3))
		_wait(w, STATE.RECOVER)
		recovery.append(_wait(w, STATE.MOVE))
	assert_gt(recovery[1], recovery[0] + 30)


func test_rider_runs_its_marked_lane_without_tracking() -> void:
	var w := _duel(K.CARPET_RIDER, 7.0)
	_wait(w, STATE.WINDUP)
	var tg := EnemyAi.telegraph(w, 1)
	assert_true(tg.get("ground", false))
	assert_eq(tg.get("shape"), &"lane")
	w.actors.set_pos(0, Vector2(0, 3))
	_wait(w, STATE.RECOVER)
	assert_gt(w.actors.pos_x[1], 3.0)
	assert_almost_eq(w.actors.pos_y[1], 0.0, 0.01)
	assert_eq(CombatLab.player_damage(w).size(), 0)
