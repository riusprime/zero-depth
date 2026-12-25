extends GutTest
## Ordinary floor recovery and the signals that change combat intensity.

const KIND := ActorStore.Kind
const M := IntensityState.Mode


func _world() -> World:
	var w := World.new(11, PlayerTable.starting_values())
	w.set_enemy_tables(CombatLab.tables())
	w.spawner = ContentCompiler.compile_floor_spawning(SharedContent.repo(), 1)
	return w


func _tick(w: World, n: int = 1) -> void:
	for k in n:
		Intensity.advance(w)
		w.tick += 1


func test_only_a_crowded_return_eases_the_first_two_seconds() -> void:
	var w := _world()
	var t := w.spawner.intensity
	assert_eq([t.refill_ticks, t.refill_interval_permille], [120, 560])
	for k in t.pull_back_enemies:
		w.add_enemy(KIND.CHARGER, Vector2(5, k))
	w.intensity.mode = M.QUIET
	w.intensity.timer = 1
	_tick(w)
	assert_eq(Intensity.interval(w, 100), 40, "a clear return gets the full ramp")
	w.add_enemy(KIND.CHARGER, Vector2(6, 0))
	assert_eq(Intensity.interval(w, 100), 40, "an ongoing fight never starts a refill")
	w.intensity.mode = M.QUIET
	w.intensity.timer = 1
	w.spawn_cd = 0
	_tick(w)
	assert_eq(Intensity.interval(w, 100), 56)
	assert_eq(w.spawn_cd, SpawnTable.scale(w.spawner.interval_now(0), 560))
	_tick(w, 60)
	assert_eq(Intensity.interval(w, 100), 48)
	_tick(w, 60)
	assert_eq(Intensity.interval(w, 100), 40)
	w.surge_t = 0
	assert_eq(Intensity.interval(w, 100), 48, "a crowded live surge shares the load")
	w.intensity.mode = M.PEAK
	assert_eq(Intensity.interval(w, 100), 100)


func test_refill_round_trips_and_older_runs_resume_at_full_pace() -> void:
	var w := SaveLab.floor_world(3, 1)
	var old_hash := w.state_hash()
	w.intensity.refill_left = 127
	assert_ne(w.state_hash(), old_hash)
	var snap := w.to_snapshot()
	var base := SaveLab.floor_world(3, 1)
	assert_eq(WorldSnapshot.apply(base, snap), "")
	assert_eq(base.state_hash(), w.state_hash())
	assert_true(snap["world"][&"intensity"].erase(&"refill_left"))
	assert_eq(WorldSnapshot.apply(base, snap), "")
	assert_eq(base.intensity.refill_left, 0)
	assert_eq(base.state_hash(), old_hash)
	assert_true(snap["world"][&"intensity"].erase(&"level"))
	assert_ne(WorldSnapshot.apply(base, snap), "", "unrelated missing fields are still errors")


func test_moving_clear_cancels_the_taper_and_the_old_thresholds_still_hold() -> void:
	var w := _world()
	w.intensity.refill_left = 320
	_tick(w)
	assert_eq(w.intensity.refill_left, 0)
	assert_eq(Intensity.interval(w, 100), 40)
	w.intensity.level = 749999
	_tick(w)
	assert_eq(w.intensity.mode, M.BUILD_UP)
	w.intensity.level += 1
	_tick(w)
	assert_eq(w.intensity.mode, M.PEAK)


func test_diminishing_proximity_bonus_stops_after_four_bodies() -> void:
	var w := _world()
	for k in 6:
		w.add_enemy(KIND.CHARGER, Vector2(2, 0.1 * k))
		var before := w.intensity.level
		_tick(w)
		var rates := [500, 541, 562, 583, 583, 583]
		assert_eq(w.intensity.level - before, rates[k])
	w.actors.dead[1] = 1
	for i in range(2, w.actors.size()):
		w.actors.set_pos(i, Vector2(9, i))
	var level := w.intensity.level
	_tick(w)
	assert_eq(w.intensity.level, level, "dead and distant actors do not contribute")


func _shot(
	w: World, pos: Vector2, v: Vector2, team := ActorStore.TEAM_ENEMY, life := 60, damage := 5
) -> void:
	w.projectiles.add(w.take_id(), 2, team, pos, v, 0.12, life, damage)


func test_projectile_pressure_requires_a_real_near_pass_and_rotates_the_sample() -> void:
	var w := _world()
	var pos := Vector2(3, 0)
	var v := Vector2(-0.2, 0)
	_shot(w, pos, v, ActorStore.TEAM_PLAYER)
	_shot(w, pos, -v)
	_shot(w, pos, Vector2.ZERO)
	_shot(w, pos, v, ActorStore.TEAM_ENEMY, 2)
	_shot(w, pos, v, ActorStore.TEAM_ENEMY, 60, 0)
	_shot(w, Vector2(3, 2), v)
	_shot(w, Vector2(18, 0), v)
	assert_false(
		CombatPressure.incoming(w), "friendly, receding, idle, expired, harmless, missing and far"
	)
	while w.projectiles.size() < CombatPressure.SAMPLE_SHOTS:
		_shot(w, pos, v, ActorStore.TEAM_PLAYER)
	_shot(w, pos, v)
	assert_false(CombatPressure.incoming(w), "fixed work per sample")
	_tick(w, CombatPressure.SAMPLE_TICKS)
	assert_true(CombatPressure.incoming(w), "next slice")
	_tick(w)
	assert_eq(w.intensity.level, CombatPressure.VOLLEY_GAIN)
	w.set_walls([Obb.make(Vector2(1.5, 0), Vector2(0.1, 1), 0)])
	assert_false(CombatPressure.incoming(w), "a wall stops a near miss")


func test_only_a_committed_visible_unfrozen_attack_counts_and_shares_a_volley_cooldown() -> void:
	var w := _world()
	w.add_enemy(KIND.CHARGER, Vector2(5, 0))
	var a := w.actors
	a.state[1] = EnemyAi.State.WINDUP
	a.lock_a[1] = 0
	_tick(w, 6)
	assert_eq(w.intensity.level, 0, "locked away")
	a.lock_a[1] = 2048
	a.windup[1] = 60
	_tick(w, 6)
	assert_eq(w.intensity.level, 0, "early tell")
	a.windup[1] = 20
	a.frozen_t[1] = 20
	_tick(w, 6)
	assert_eq(w.intensity.level, 0, "frozen")
	a.frozen_t[1] = 0
	w.set_walls([Obb.make(Vector2(2, 0), Vector2(0.1, 1), 0)])
	_tick(w, 6)
	assert_eq(w.intensity.level, 0, "behind cover")
	w.set_walls([])
	_tick(w, 6)
	assert_eq(w.intensity.level, CombatPressure.VOLLEY_GAIN)
	a.state[1] = EnemyAi.State.ACTIVE
	for k in 60:
		_shot(w, Vector2(3, 0), Vector2(-0.2, 0))
	_tick(w, 24)
	assert_eq(w.intensity.level, CombatPressure.VOLLEY_GAIN, "a volley counts once")
	_tick(w)
	assert_eq(w.intensity.level, 2 * CombatPressure.VOLLEY_GAIN)


func test_a_real_dash_save_counts_once_and_never_changes_damage_or_immunity() -> void:
	var w := _world()
	_tick(w)
	w.dash_ticks_left = w.player.dash_ticks
	var hp := w.actors.hp[0]
	w.actors.invuln[0] = 1
	assert_eq(Damage.hit(w, 0, 10, 5, 2, 5, 0, Vector2(5, 0), Vector2.ZERO), 0)
	w.actors.invuln[0] = 0
	assert_eq(Damage.hit(w, 0, 0, 5, 2, 5, 0, Vector2(5, 0), Vector2.ZERO), 0)
	assert_eq(w.intensity.level, 0, "ordinary invulnerability and zero damage")
	for k in 5:
		assert_eq(Damage.hit(w, 0, 10, 5, 2, 5, 0, Vector2(5, 0), Vector2.ZERO), 0)
	assert_eq(w.actors.hp[0], hp)
	assert_eq(w.intensity.level, CombatPressure.EVADE_GAIN)
	_tick(w)
	assert_eq(w.intensity.calm, 0)
	w.dash_ticks_left = 0
	assert_eq(Damage.hit(w, 0, 10, 5, 2, 5, 0, Vector2(5, 0), Vector2.ZERO), 10)
	_tick(w)
	assert_eq(w.intensity.level, CombatPressure.EVADE_GAIN + 100000)


func test_engaged_far_kills_are_limited_and_secondary_gains_cannot_buy_a_quiet() -> void:
	var w := _world()
	w.add_enemy(KIND.CHARGER, Vector2(7, 0))
	w.add_enemy(KIND.CHARGER, Vector2(20, 0))
	_tick(w)
	Intensity.on_death(w, 1)
	assert_eq(w.intensity.level, 0)
	_shot(w, Vector2(3, 0), Vector2(-0.2, 0))
	_tick(w, 6)
	Intensity.on_death(w, 2)
	assert_eq(w.intensity.level, CombatPressure.VOLLEY_GAIN, "beyond local combat")
	for k in 40:
		Intensity.on_death(w, 1)
	assert_eq(w.intensity.level, CombatPressure.VOLLEY_GAIN + CombatPressure.FAR_GAIN)
	w.intensity.level += 400000
	_tick(w, 360)
	assert_eq(w.intensity.secondary_gain, 45000, "shared per-rise limit")
	assert_eq(w.intensity.level, 445000)
	assert_eq(w.intensity.mode, M.BUILD_UP)
	w.intensity.mode = M.QUIET
	w.intensity.timer = 1
	_tick(w)
	assert_eq(w.intensity.secondary_gain, 0, "only a new rise renews the allowance")


func test_pressure_timers_resume_and_pre_change_snapshots_get_neutral_values() -> void:
	var w := SaveLab.floor_world(5, 1)
	var old := w.to_snapshot()
	for key in IntensityState.OPTIONAL_FIELDS:
		assert_true(old["world"][&"intensity"].erase(key))
	var old_hash := w.state_hash()
	w.intensity.secondary_gain = 30000
	w.intensity.far_ready = 20
	w.intensity.evade_ready = 40
	w.intensity.volley_ready = 10
	var base := SaveLab.floor_world(5, 1)
	assert_ne(w.state_hash(), old_hash)
	assert_eq(WorldSnapshot.apply(base, w.to_snapshot()), "")
	assert_eq(base.state_hash(), w.state_hash())
	for k in 120:
		base.step(InputFrame.new())
		w.step(InputFrame.new())
	assert_eq(base.state_hash(), w.state_hash())
	# Continue always regenerates the base floor before applying a save. A stepped world
	# already has dynamic door slabs and cannot serve as that base.
	base = SaveLab.floor_world(5, 1)
	base.intensity.secondary_gain = 111
	base.intensity.volley_ready = 222
	assert_eq(WorldSnapshot.apply(base, old), "")
	assert_eq(base.state_hash(), old_hash)
