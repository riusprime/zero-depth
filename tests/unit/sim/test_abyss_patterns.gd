extends GutTest
## Validate moving hazards against actual player inputs, including melee range,
## optional overlaps and a deliberately blocked room.

const M := AbyssState.Move
const S := AbyssState.Mode
const ID := &"heart_of_the_abyss"


func _arena(phase := 0, cycle := 1) -> World:
	var w := BossLab.world()
	w.loop = cycle
	w.actors.set_pos(0, Vector2(6, 0))
	w.spawn_boss(BossLab.table_index(w, ID), Vector2.ZERO)
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 1)
	w.bosses.phase[0] = phase
	w.boss_fight.abyss.phase = phase
	w.boss_fight.abyss.cycle = 0  # Exercise the original director and overlapping wells.
	return w


func _aim(w: World, z: AbyssState, slot: int) -> void:
	AbyssAttacks.propose(w, z, slot)
	var a := z.data(w).attacks[slot]
	if slot == M.RAY:
		z.shift(S.LOCK, a.lock_ticks)
	else:
		z.shift(S.CHARGE, a.windup_ticks)


func test_proposals_have_walkable_routes_at_close_middle_and_rim() -> void:
	var w := _arena()
	var z := w.boss_fight.abyss
	var checks := 0
	for cycle in [1, 5]:
		w.loop = cycle
		for phase in 3:
			z.phase = phase
			w.bosses.phase[0] = phase
			for turn in [0, 546, 1024, 2791]:
				for distance in [2.82, 8.5, 17.55]:
					w.actors.set_pos(0, Kin.dir(turn) * distance)
					for slot in z.data(w).phase_attacks[phase]:
						z.quiet()
						AbyssAttacks.propose(w, z, slot)
						var path := AbyssSafety.path(w, z)
						var note := (
							"L%d phase%d %d at %.2f facing %d"
							% [cycle, phase, slot, distance, turn]
						)
						assert_false(path.is_empty(), note)
						if not path.is_empty():
							assert_eq(path[0], w.player_pos())
							assert_lte(Kin.length(path[-1]), 18.0 - w.player.radius_m + 0.001)
						checks += 1
	assert_eq(checks, 336)


func test_every_ranged_attack_can_actually_hit_a_stationary_hero_at_the_rim() -> void:
	for slot in [M.PULSE, M.SPIRAL, M.BARRAGE, M.RAY]:
		var w := _arena(2, 5)
		var z := w.boss_fight.abyss
		w.actors.set_pos(0, z.center + Vector2(17.55, 0.0))
		_aim(w, z, slot)
		var a := z.data(w).attacks[slot]
		var first_contact := a.lock_ticks
		if slot != M.RAY:
			# Follow one advertised radial lane, or the center round of the barrage.
			var j := 1 if slot == M.BARRAGE else 0
			if slot != M.BARRAGE:
				w.actors.set_pos(0, z.center + Kin.dir(z.launch_angles[j]) * 17.55)
			var travel := Kin.length(w.player_pos() - z.launch_pos[j])
			assert_lt(travel, a.length_m)
			first_contact = a.windup_ticks + ceili(travel / a.speed)
		CombatLab.idle(w, z.length - 1)
		assert_eq(w.damage_taken, 0)
		CombatLab.idle(w, first_contact - z.age + 3)
		assert_gt(w.damage_taken, 0, String(AbyssState.ATTACKS[slot]))


func test_melee_hero_on_a_launch_point_gets_a_gap_before_projectiles_exist() -> void:
	for slot in [M.PULSE, M.SPIRAL, M.BARRAGE]:
		var w := _arena(2, 5)
		var z := w.boss_fight.abyss
		_aim(w, z, slot)
		var first := z.launch_at.count(z.first_launch)
		w.actors.set_pos(0, z.launch_pos[0])
		CombatLab.idle(w, z.length)
		assert_eq(z.state, S.FIRE)
		assert_eq(z.next_launch, first)
		var queued := w.pending_projectiles_of(z.actor_id)
		var live := w.projectiles.team.count(ActorStore.TEAM_ENEMY)
		assert_between(live + queued, 1, first - 1)
		assert_eq(w.damage_taken, 0)


func test_every_cast_has_a_real_walk_only_solution_at_melee_midrange_and_rim() -> void:
	for phase in 3:
		var w := _arena(phase, 5)
		var z := w.boss_fight.abyss
		for slot in z.data(w).phase_attacks[phase]:
			for distance in [2.82, 8.5, 17.55]:
				w = _arena(phase, 5)
				z = w.boss_fight.abyss
				w.actors.set_pos(0, Vector2(distance, 0.0))
				_aim(w, z, slot)
				var trial := AbyssSafety.new()
				trial._setup(w, z)
				var heading := -2
				for d: int in AbyssSafety.DIRECTIONS:
					if not trial._walk(w, z, d).is_empty():
						heading = d
						break
				var note := "phase %d slot %d radius %.2f" % [phase, slot, distance]
				assert_ne(heading, -2, note)
				var live := mini(140, trial.limit) if slot == M.WELLS else trial.limit
				for tick in range(0, live, AbyssSafety.STEP):
					var frame := InputFrame.new()
					frame.move = trial.walk_input(z, w.player_pos(), heading)
					for k in mini(live - tick, AbyssSafety.STEP):
						w.step(frame)
				assert_eq(w.damage_taken, 0, note)
				assert_eq(w.dash_cooldown_left, 0)
				assert_eq(z.center, w.actors.pos(1))


func test_walking_corridors_use_the_real_stick_and_acceleration_on_fast_builds() -> void:
	for slot in [M.PULSE, M.SPIRAL, M.RAY]:
		var w := _arena(2, 5)
		var z := w.boss_fight.abyss
		w.item_mods.move_speed_bonus_permille = 1000
		_aim(w, z, slot)
		var trial := AbyssSafety.new()
		trial._setup(w, z)
		assert_almost_eq(trial.stick, 0.5, 0.001)
		var heading := -2
		for d: int in AbyssSafety.DIRECTIONS:
			if not trial._walk(w, z, d).is_empty():
				heading = d
				break
		assert_ne(heading, -2)
		for tick in range(0, trial.limit, AbyssSafety.STEP):
			var frame := InputFrame.new()
			frame.move = trial.walk_input(z, w.player_pos(), heading)
			assert_lte(Vector2(frame.move).length(), 65.0)
			for k in mini(trial.limit - tick, AbyssSafety.STEP):
				w.step(frame)
		assert_eq(w.damage_taken, 0, String(AbyssState.ATTACKS[slot]))


func test_failed_commit_rolls_back_provisional_wells_and_all_trajectories() -> void:
	var w := _arena(2)
	var z := w.boss_fight.abyss
	w.set_walls([Obb.make(w.player_pos(), Vector2.ONE, 0)])
	var rng_before := w.rng_ai.state
	AbyssBattle._schedule(w, z)
	assert_eq(z.state, S.IDLE)
	assert_eq(z.length, AbyssBattle.RETRY)
	assert_eq(z.series, 0)
	assert_eq(z.attack, -1)
	assert_eq(z.well_pos.size(), 0)
	assert_eq(z.well_born.size(), 0)
	assert_eq(z.launch_at.size(), 0)
	assert_eq(w.rng_ai.state, rng_before)
	w.set_walls([])
	AbyssBattle._schedule(w, z)
	assert_eq(z.state, S.CHARGE)
	assert_eq(z.attack, M.WELLS)
	assert_eq(z.well_pos.size(), 3)


func test_sustained_ray_has_distinct_charge_target_lock_release_and_recovery() -> void:
	var w := _arena(2)
	var z := w.boss_fight.abyss
	z.cursor = 1
	CombatLab.idle(w, 24)
	assert_eq(z.state, S.CHARGE)
	assert_eq(z.attack, M.RAY)
	assert_eq(z.length, 90)
	var previous := z.heading
	w.actors.set_pos(0, Vector2(0, 6))
	CombatLab.idle(w, 45)
	assert_ne(z.heading, previous)
	CombatLab.idle(w, 45)
	assert_eq(z.state, S.TARGET)
	assert_eq(z.length, 48)
	CombatLab.idle(w, 48)
	assert_eq(z.state, S.LOCK)
	assert_eq(z.length, 30)
	var lock := z.heading
	var sweep := z.sweep
	assert_eq(absi(sweep), 2 * z.data(w).attacks[M.RAY].spread)
	w.actors.set_pos(0, Vector2(-6, 0))
	CombatLab.idle(w, 29)
	assert_eq(z.heading, lock)
	assert_eq(w.damage_taken, 0)
	CombatLab.idle(w, 1)
	assert_eq(z.state, S.FIRE)
	assert_eq(z.length, 120)
	assert_eq(AbyssReader.read(w).ray.angle, lock)
	CombatLab.idle(w, 119)
	assert_eq(AbyssReader.read(w).ray.angle, (lock + sweep) & 4095)
	assert_eq(w.damage_taken, 0)
	w.step(InputFrame.new())
	assert_eq(z.state, S.RECOVER)
	assert_eq(z.length, 150)
	assert_eq(AbyssReader.read(w).ray.angle, (lock + sweep) & 4095)
	CombatLab.idle(w, 149)
	assert_eq(z.state, S.RECOVER)
	assert_eq(z.age, 149)
	w.step(InputFrame.new())
	assert_eq(z.state, S.IDLE)


func test_ray_hits_are_bounded_by_live_time_and_only_crossed_wells_collapse() -> void:
	var w := _arena()
	var z := w.boss_fight.abyss
	_aim(w, z, M.RAY)
	w.actors.hp[0] = 1000
	w.actors.max_hp[0] = 1000
	z.well_pos.append(Vector2(4, 0))
	z.well_pos.append(Vector2(0, 5))
	z.well_born.append(z.clock - 150)
	z.well_born.append(z.clock - 150)
	w.actors.set_pos(0, Vector2(9, 0))
	CombatLab.idle(w, 29)
	assert_eq(z.well_pos.size(), 2)
	assert_eq(w.damage_taken, 0)
	w.step(InputFrame.new())
	assert_eq(z.well_pos.size(), 1)
	assert_eq(z.well_pos[0], Vector2(0, 5))
	assert_gt(w.damage_taken, 0)
	assert_gt(CombatLab.until(w, func(_w: World) -> bool: return z.state == S.RECOVER, 220), 0)
	var hits := CombatLab.player_damage(w)
	assert_gte(hits.size(), 2)
	assert_lte(hits.size(), 4, "120 active ticks, at least 39 ticks between hits")


func test_wells_warn_then_pull_and_expire_with_dash_immunity_and_a_shared_cap() -> void:
	var w := _arena(2)
	var z := w.boss_fight.abyss
	_aim(w, z, M.WELLS)
	assert_eq(z.well_pos.size(), 3)
	var data := AbyssReader.read(w)
	assert_eq(data.wells[0].warning, 90)
	assert_eq(data.wells[0].length, 810)
	assert_eq(data.wells[0].radius, 3.5)
	assert_eq(data.wells[0].core, 0.8)
	CombatLab.idle(w, 89)
	assert_eq(w.damage_taken, 0)
	assert_eq(AbyssBattle.pull(w), Vector2.ZERO)
	w.step(InputFrame.new())
	assert_gt(w.damage_taken, 0)
	var p := z.well_pos[0]
	var near := Kin.length(AbyssAttacks.pull(w, z, p + Vector2(1.0, 0.0)))
	var far := Kin.length(AbyssAttacks.pull(w, z, p + Vector2(2.0, 0.0)))
	assert_gt(near, far)
	z.well_pos.fill(p)
	var total := Kin.length(AbyssAttacks.pull(w, z, p + Vector2(0.1, 0.0)))
	assert_almost_eq(total, 0.30 * w.player.move_speed, 0.00001)
	AbyssAnchors.touch(w, p, p + Vector2.RIGHT)
	assert_eq(AbyssAttacks.pull(w, z, p + Vector2.RIGHT), Vector2.ZERO)
	z.clock = z.well_born[0] + 809
	AbyssAttacks.expire(w, z)
	assert_eq(z.well_pos.size(), 3)
	z.clock += 1
	AbyssAttacks.expire(w, z)
	assert_eq(z.well_pos.size(), 0)


func test_no_orbs_while_multiple_wells_or_lingering_shots_remain() -> void:
	var w := _arena(2)
	var z := w.boss_fight.abyss
	z.well_pos = PackedVector2Array([Vector2(7, 3), Vector2(-7, 3)])
	z.well_born = PackedInt32Array([-50, -50])
	z.cursor = 2
	AbyssBattle._schedule(w, z)
	assert_eq(z.attack, M.RAY)
	z.quiet()
	w.queue_projectile(
		z.actor_id,
		ActorStore.TEAM_ENEMY,
		Vector2(0, 3),
		Vector2.RIGHT,
		5,
		0.2,
		20,
		SimEvent.TAG_PROJECTILE
	)
	AbyssBattle._schedule(w, z)
	assert_eq(z.state, S.IDLE)
	assert_eq(z.attack, -1)
	w._apply_spawns()
	AbyssBattle._schedule(w, z)
	assert_eq(z.state, S.IDLE)
	assert_eq(z.series, 1)


func test_each_rupture_clears_a_live_volley_and_queued_hits_before_traversal() -> void:
	var w := _arena(1, 3)
	var z := w.boss_fight.abyss
	_aim(w, z, M.PULSE)
	CombatLab.idle(w, 63)
	assert_false(z.launch_at.is_empty())
	assert_gt(w.projectiles.size(), 0)
	w.queue_projectile(
		z.actor_id,
		ActorStore.TEAM_ENEMY,
		Vector2(0, 3),
		Vector2.RIGHT,
		5,
		0.2,
		20,
		SimEvent.TAG_PROJECTILE
	)
	z.well_pos.append(w.player_pos())
	z.well_born.append(z.clock - 150)
	Damage.share(w, 1, 99999, w.actors.ids[0], z.center, &"echo")
	assert_eq(z.state, S.CONSUME)
	assert_true(z.launch_at.is_empty())
	assert_true(z.well_pos.is_empty())
	CombatLab.idle(w, 2)
	assert_false(AbyssAttacks.hostiles(w, z))
	assert_eq(w.damage_taken, 0)
