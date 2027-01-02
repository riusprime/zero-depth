extends GutTest

const W := preload("res://tests/support/mx4_world.gd")
const K := RunPowers.Kind


func _world(
	build := &"gun", items: Array = [], enemies: Array = [[Vector2(3, 0), 90000]], heat := false
) -> World:
	var w := W.world(build, items, enemies, [], heat, 72)
	w.reward_table = ContentCompiler.compile_rewards(W.repo().get_def(&"rewards", &"floor"))
	w.gamble_table = ContentCompiler.compile_gamble(W.repo().get_def(&"gamble", &"shrine"))
	return w


func _take(w: World, kind: int, n := 1) -> void:
	for j in n:
		Offers.apply(w, Offers.power_code(kind))


func _hit(w: World, i := 1, amount := 40, effect := &"", proc := 100) -> int:
	var pid := w.actors.ids[0]
	return Damage.hit(
		w,
		i,
		amount,
		pid,
		pid,
		w.take_root(),
		SimEvent.TAG_PROJECTILE,
		w.player_pos(),
		w.actors.pos(i),
		effect,
		proc
	)


func _rows(w: World, phase: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in WorldReader.new(w).power_effects():
		if row.phase == phase:
			out.append(row)
	return out


func _advance(w: World, n: int) -> void:
	for j in n:
		PowerCombat.advance(w)


func test_bellringer_times_quiet_primaries_and_counts_a_whole_volleys_first_hit_once() -> void:
	var w := _world(&"gun", [&"gun_laser", &"gun_twin", &"gun_homing"])
	_take(w, K.BELL, 3)
	W.run(w, 89)
	assert_false(WorldReader.new(w).power_status()[&"bellringer"].ready)
	W.run(w, 1, W.S, W.S)
	assert_eq(_rows(w, &"wave").size(), 1, "Twin consumes a single charge")
	assert_eq(W.damage(w, &"bellringer").size(), 1)
	W.run(w, 9)
	assert_eq(W.damage(w, &"bellringer").size(), 1)
	W.run(w, 11)
	assert_eq(W.damage(w, &"bellringer").size(), 3)
	W.run(w, 70)
	assert_true(WorldReader.new(w).power_status()[&"bellringer"].ready, "Laser recovery counts")
	PowerCombat.primary(w, 0, false)
	_hit(w, 1, 50, &"fusion_test", 0)
	assert_true(w.powers.bell_ready)
	_hit(w)
	assert_false(w.powers.bell_ready)
	assert_eq(_rows(w, &"wave").size(), 1)
	assert_eq(_rows(w, &"wave")[0].value, 16)


func test_eight_primary_actions_make_eight_side_shots_each_in_two_seconds() -> void:
	var w := _world()
	_take(w, K.CROSS, 6)
	for i in 7:
		PowerCombat.primary(w, 0, false)
		_advance(w, 59)
	assert_true(_rows(w, &"barrel").is_empty())
	_advance(w, 1)
	assert_eq(w.powers.sequence, 0, "a full second breaks the sequence")
	for i in 8:
		_advance(w, 1)
		PowerCombat.primary(w, 0, false)
	var angles := {}
	var muzzles := {}
	for b in _rows(w, &"barrel"):
		angles[b.angle] = true
		muzzles[b.uid] = b.pos
		assert_eq(b.start, w.player_pos())
		assert_eq(b.pos, b.end)
	assert_eq(angles.size(), 6)
	assert_eq(muzzles.size(), 6)
	var shots := 0
	for tick in 120:
		for shot in _rows(w, &"shot"):
			if shot.age == 0:
				shots += 1
		_advance(w, 1)
	assert_eq(shots, 48)
	assert_eq(w.powers.sequence, 0, "barrels never feed themselves")
	assert_true(_rows(w, &"barrel").is_empty())
	assert_gt(W.damage(w, &"crossfire").size(), 0)


func test_full_auto_primary_counts_once_per_held_volley() -> void:
	var w := _world(&"gun", [&"gun_twin"])
	_take(w, K.CROSS)
	W.run(w, 1, W.S, W.S)
	assert_eq(w.powers.sequence, 1)
	assert_true(_rows(w, &"barrel").is_empty())


func test_wall_needles_recall_through_the_target_stop_at_cover_and_leave_at_floor_end() -> void:
	var w := _world(&"gun", [], [[Vector2(3, 1), 90000]])
	_take(w, K.NEEDLES, 2)
	w.set_walls([Obb.make(Vector2(5, 0), Vector2(0.2, 4), 0)])
	W.run(w, 150, W.S, W.S)
	var lodged := _rows(w, &"embedded")
	assert_eq(lodged.size(), 8)
	for r in lodged:
		assert_eq(r.angle, 2048)
		assert_almost_eq(r.start.x, 4.8, 0.001)
		assert_lt(r.pos.x, 4.8)
	var fresh := _world()
	RunCarry.apply(fresh, RunCarry.take(w, 0))
	assert_eq(RunPowers.copies(fresh, K.NEEDLES), 2)
	assert_true(_rows(fresh, &"embedded").is_empty())
	_hit(w)
	assert_true(w.powers.needles.is_empty())
	_advance(w, 8)
	assert_eq(_rows(w, &"recall").size(), 8)
	assert_eq(W.damage(w, &"wall_of_needles").size(), 8)
	var blocked := _world()
	_take(blocked, K.NEEDLES)
	blocked.set_walls(
		[Obb.make(Vector2(5, 0), Vector2(0.2, 4), 0), Obb.make(Vector2(4, 0), Vector2(0.2, 4), 0)]
	)
	PowerSalvos._embed(blocked, 0, Vector2(4.7, 0))
	_hit(blocked)
	_advance(blocked, 1)
	assert_true(W.damage(blocked, &"wall_of_needles").is_empty())
	assert_gt(_rows(blocked, &"recall")[0].end.x, 4.2)


func test_laser_misses_embed_one_per_lane_and_a_piercing_hit_is_never_a_miss() -> void:
	var w := _world(&"gun", [&"gun_laser", &"gun_twin"], [])
	_take(w, K.NEEDLES)
	w.set_walls([Obb.make(Vector2(5, 0), Vector2(0.2, 4), 0)])
	W.run(w, 1, W.S, W.S)
	assert_eq(w.powers.needles.size(), 2)
	var landed := _world(&"gun", [&"gun_laser"])
	_take(landed, K.NEEDLES)
	landed.set_walls([Obb.make(Vector2(5, 0), Vector2(0.2, 4), 0)])
	W.run(landed, 1, W.S, W.S)
	assert_true(landed.powers.needles.is_empty())


func test_passing_sentence_remembers_distinct_targets_only_and_shares_just_once() -> void:
	var w := _world(
		&"gun", [], [[Vector2(3, 0), 90000], [Vector2(5, 0), 90000], [Vector2(7, 0), 90000]]
	)
	_take(w, K.SENTENCE, 2)
	_hit(w, 1)
	_hit(w, 2)
	assert_eq(w.actors.hp[1], 89950)
	_hit(w, 3)
	assert_eq([w.actors.hp[1], w.actors.hp[2], w.actors.hp[3]], [89940, 89950, 89960])
	assert_eq(W.damage(w, &"passing_sentence").size(), 3)
	assert_eq(_rows(w, &"seal").size(), 3)
	_hit(w, 3, 80)
	assert_eq(W.damage(w, &"passing_sentence").size(), 5)
	_hit(w, 2, 80, &"spell_second_hand", 0)
	assert_eq(W.damage(w, &"passing_sentence").size(), 5)
	_advance(w, 120)
	_hit(w, 1)
	assert_eq(W.damage(w, &"passing_sentence").size(), 5)
	assert_true(_rows(w, &"seal").is_empty())


func test_pressure_valve_requires_the_window_and_only_spends_once_per_primary() -> void:
	var w := _world(&"gun", [&"gun_twin"], [[Vector2(3, 0), 90000]], true)
	w.set_enemy_tables(ContentCompiler.compile_enemies(W.repo()))
	w.actors.kinds[1] = ActorStore.Kind.CHARGER
	_take(w, K.VALVE, 2)
	w.heat.milli = w.heat.table.perfect_vent_milli - 1
	assert_false(_rows(w, &"ready").size() > 0)
	assert_true(Heat.vent(w))
	assert_eq(w.powers.valve, 0)
	w.kit.vent_cd = 0
	w.heat.milli = w.heat.table.perfect_vent_milli
	assert_eq(_rows(w, &"ready").size(), 1)
	assert_true(Heat.vent(w))
	assert_eq(w.powers.valve, 2)
	PowerCombat.primary(w, 0, false)
	assert_eq(w.powers.valve, 1)
	_hit(w)
	_hit(w)
	assert_eq(_rows(w, &"steam").size(), 1)
	PowerCombat.primary(w, 0, false)
	PowerCombat.primary(w, 0, false)
	assert_eq(w.powers.valve, 0)
	assert_eq(_rows(w, &"steam").size(), 2)
	assert_eq(W.damage(w, &"pressure_valve").size(), 2)


func _bullet(w: World, i: int) -> int:
	var p := w.projectiles
	p.add(
		w.take_root(),
		w.actors.ids[i],
		ActorStore.TEAM_ENEMY,
		Vector2(3, 0),
		Vector2(-4, 0),
		0.1,
		5,
		8
	)
	return p.size() - 1


func test_prize_ownership_is_separate_from_firing_and_survives_continue() -> void:
	var w := _world()
	var profile := ProfileStore.new("")
	assert_eq(ChallengeRewards.available(ChallengeRewards.locked(profile)), 0)
	assert_eq(ChallengeRewards.available([]), 0)
	for id in ChallengeBook.IDS:
		ChallengeRewards.grant(profile, id)
		ChallengeRewards.grant(profile, id)
	var robes: Array = profile.section("unlocks").robes
	assert_eq(robes.size(), 4, "the original three robes and the Three of a Kind reward")
	assert_has(robes, "trinity")
	assert_eq(ChallengeRewards.available(ChallengeRewards.locked(null)), 0)
	w.reward_powers = ChallengeRewards.available(ChallengeRewards.locked(profile))
	for kind: int in [K.FLYWHEEL, K.MIRROR, K.LIGHT]:
		assert_true(RunPowers.can_take(w, kind))
		_take(w, kind)
	for k in 4:
		PowerCombat.primary(w, 0, false)
	assert_true(_rows(w, &"wheel").is_empty())
	var enemy := w.actors.ids[1]
	var damage := Damage.hit(
		w, 0, 7, enemy, enemy, w.take_root(), 0, w.actors.pos(1), w.player_pos()
	)
	assert_gt(damage, 0)
	var resumed := _world()
	assert_eq(WorldSnapshot.apply(resumed, WorldSnapshot.take(w)), "")
	assert_eq(resumed.powers.mirror, 2 * damage)
	PowerCombat.primary(resumed, 0, false)
	assert_eq(_rows(resumed, &"wheel").size(), 1)
	assert_eq(_rows(resumed, &"mirror").size(), 1)
	assert_eq(resumed.powers.mirror, 0)
	_advance(resumed, 479)
	assert_false(resumed.powers.light_ready)
	_advance(resumed, 1)
	assert_true(resumed.powers.light_ready)
	_bullet(resumed, 1)
	_bullet(resumed, 1)
	resumed.projectiles.set_cause(0, 4)
	PrizeCombat.intercept(resumed)
	assert_false(resumed.powers.light_ready)
	assert_eq(resumed.projectiles.size(), 1)
	assert_eq(resumed.projectiles.cause_of(0), 4)
	assert_eq(_rows(resumed, &"return").size(), 1)


func test_field_hospital_blocks_a_rolling_allowance_leaves_signatures_and_closes_on_heal() -> void:
	var w := _world()
	_take(w, K.HOSPITAL, 2)
	w.orbs.add(w.take_root(), w.player_pos())
	assert_eq(_rows(w, &"shelter").size(), 1, "full HP preserves the orb")
	for k in 4:
		_bullet(w, 1)
	w.projectiles.set_cause(0, 4)
	PowerGuard.intercept(w)
	assert_eq(w.projectiles.size(), 2)
	assert_eq(w.projectiles.cause_of(0), 4, "boss signature preserved")
	assert_eq(_rows(w, &"block").size(), 2)
	_advance(w, 59)
	PowerGuard.intercept(w)
	assert_eq(w.projectiles.size(), 2)
	_advance(w, 1)
	PowerGuard.intercept(w)
	assert_eq(w.projectiles.size(), 1)
	assert_eq(w.orbs.size(), 1)
	w.actors.hp[0] = 5
	assert_true(_rows(w, &"shelter").is_empty())
	HealOrbs.advance(w)
	assert_gt(w.actors.hp[0], 5)
	assert_eq(w.orbs.size(), 0)


func _sidestep() -> World:
	var w := _world(&"blade", [], [[Vector2(1.0, 0), 90000]])
	_take(w, K.CUT, 3)
	w.set_enemy_tables(ContentCompiler.compile_enemies(W.repo()))
	w.actors.kinds[1] = ActorStore.Kind.CHARGER
	w.actors.state[1] = EnemyAi.State.ACTIVE
	w.actors.radius[1] = 0.45
	w.actors.fire_cd[1] = 0
	w.move_intent = Vector2i(-127, 0)
	PowerGuard.sidestep(w, Vector2(0.5, 0))
	return w


func test_draw_cut_only_after_a_real_near_miss_and_respects_cover_damage_and_time() -> void:
	var w := _sidestep()
	assert_eq(_rows(w, &"ready").size(), 1)
	w.combo_step = 0
	PowerCombat.primary(w, 0, true)
	assert_gt(w.player_pos().x, 1.0)
	assert_eq(w.swing_angle, 2048)
	assert_true(_rows(w, &"ready").is_empty())
	_advance(w, 60)
	assert_eq(W.damage(w, &"draw_cut").size(), 3)
	var b := _sidestep()
	b.set_walls([Obb.make(Vector2(1.7, 0), Vector2(0.12, 4), 0)])
	assert_false(PowerGuard.cut(b))
	assert_eq(b.player_pos(), Vector2.ZERO)
	var c := _sidestep()
	_advance(c, 60)
	assert_false(PowerGuard.cut(c))
	var hurt := _sidestep()
	var id := hurt.actors.ids[1]
	Damage.hit(
		hurt, 0, 5, id, id, hurt.take_root(), SimEvent.TAG_MELEE, Vector2.RIGHT, Vector2.ZERO
	)
	assert_false(PowerGuard.cut(hurt))
	var near := _sidestep()
	near.powers.draw_id = -1
	near.powers.draw_history.clear()
	near.powers.draw_spent = -1
	PowerGuard.sidestep(near, near.player_pos())
	assert_eq(near.powers.draw_id, -1, "standing beside an attack does not count")


func test_ten_fleets_bank_thirty_rockets_on_a_paid_chest_and_fire_them_across_rooms() -> void:
	var w := _world()
	_take(w, K.FLEET, 10)
	w.shards = 50
	var id := w.add_reward(RewardStore.Kind.CHEST, Vector2.ZERO, 9)
	w.rewards.set_offer(
		w.rewards.index_of(id), PackedInt32Array([Offers.stat_code(Stats.Stat.MAX_HP, 0)])
	)
	var pick := InputFrame.new()
	pick.pick = InputFrame.PICK_CANCEL
	w.step(W.frame(InputFrame.INTERACT))
	w.step(pick)
	assert_eq(RunPowers.bank(w, RunPowers.ROCKET_BANK), 0)
	assert_eq(w.shards, 50)
	w.step(W.frame(InputFrame.INTERACT))
	pick.pick = 1
	w.step(pick)
	assert_eq(RunPowers.bank(w, RunPowers.ROCKET_BANK), 30)
	assert_eq(w.shards, 41)
	W.run(w, 70)
	var next := _world()
	RunCarry.apply(next, RunCarry.take(w, 0))
	assert_eq(RunPowers.bank(next, RunPowers.ROCKET_BANK), 30)
	_hit(next, 1, 25, &"bellringer", 0)
	assert_eq(next.powers.rockets, 0, "derived attacks preserve stock")
	_hit(next)
	assert_eq(next.powers.rockets, 30)
	var flights := {}
	var active := 0
	for k in 140:
		_advance(next, 1)
		var rows := _rows(next, &"rocket")
		active = maxi(active, rows.size())
		for row in rows:
			flights[row.uid] = row.index
	assert_eq(flights.size(), 30)
	assert_eq(active, 3)
	assert_eq(W.damage(next, &"treasure_fleet").size(), 30)
	assert_eq(next.powers.rockets, 0)
	assert_eq(RunPowers.bank(next, RunPowers.ROCKET_BANK), 0)
	assert_true(next.powers.tasks.is_empty())


func _gamble_world() -> World:
	var w := _world(&"gun", [], [[Vector2(3, 0), 90000], [Vector2(6, 0), 90000]])
	w.actors.kinds[2] = ActorStore.Kind.BREAKER
	w.gamble_id = w.take_root()
	w.gamble_pos = Vector2(0.5, 0)
	w.shards = 5000
	return w


func test_failed_shrine_banks_dice_only_a_special_hit_rolls_and_resume_never_rerolls() -> void:
	var w := _gamble_world()
	_take(w, K.CHARM, 12)
	w.gamble_table.fail_permille = 1000
	w.step(W.frame(InputFrame.INTERACT))
	assert_eq(RunPowers.bank(w, RunPowers.DIE_BANK), 12)
	w.gamble_table.fail_permille = 0
	w.step(W.frame(InputFrame.INTERACT))
	assert_eq(w.gamble_wins, 1)
	assert_eq(RunPowers.bank(w, RunPowers.DIE_BANK), 12)
	_hit(w)
	assert_eq(w.powers.die_left, 0)
	_hit(w, 2)
	_advance(w, 15)
	var rows := _rows(w, &"die")
	assert_eq(rows.size(), 2)
	var resumed := _gamble_world()
	resumed.gamble_table.fail_permille = 0
	var errors := PackedStringArray()
	var snap := WorldSnapshot.take(w, errors)
	assert_true(errors.is_empty(), str(errors))
	assert_eq(WorldSnapshot.apply(resumed, snap), "")
	assert_eq(resumed.state_hash(), w.state_hash())
	assert_eq(_rows(resumed, &"die"), rows)
	var rolls := {}
	for k in 204:
		for row in _rows(w, &"die"):
			assert_between(int(row.value), 1, 6)
			rolls[row.uid] = row.value
		_advance(w, 1)
		_advance(resumed, 1)
		if k % 7 == 0:
			assert_eq(w.state_hash(), resumed.state_hash())
			assert_eq(_rows(w, &"die"), _rows(resumed, &"die"))
	assert_eq(rolls.size(), 12)
	var total := 0
	for v: int in rolls.values():
		total += v
	assert_eq(W.damage(w, &"bad_luck_charm").size(), total)
	assert_eq(RunPowers.bank(w, RunPowers.ROLL_SERIAL), 12)
	assert_eq(w.actors.hp[2], resumed.actors.hp[2])
	assert_true(w.powers.tasks.is_empty())


func test_power_read_api_is_a_copy_has_stable_keys_and_pauses_in_a_shop() -> void:
	var w := _world()
	assert_null(w.powers)
	assert_true(WorldReader.new(w).power_effects().is_empty())
	assert_true(WorldReader.new(w).power_status().is_empty())
	_take(w, K.CROSS)
	for j in 8:
		PowerCombat.primary(w, 0, false)
	var reader := WorldReader.new(w)
	var before := w.state_hash()
	var first := reader.power_effects()
	var copy := reader.power_effects()
	for row in first:
		for key in [
			"uid",
			"id",
			"phase",
			"start",
			"end",
			"pos",
			"age",
			"duration",
			"radius",
			"angle",
			"index",
			"value",
			"elements"
		]:
			assert_true(row.has(key))
		row.pos = Vector2(987, 654)
		row.elements.append("test")
	assert_eq(reader.power_effects(), copy)
	assert_eq(w.state_hash(), before, "reading cannot mutate gameplay")
	var clock := w.powers.clock
	w.shop.open = true
	W.run(w, 20)
	assert_eq(w.powers.clock, clock)
	assert_eq(reader.power_effects(), copy)


func test_perfect_steam_moves_a_charger_and_cannot_move_a_boss_or_spend_the_wrong_die() -> void:
	var w := _world(&"gun", [], [], true)
	w.set_enemy_tables(CombatLab.tables())
	w.set_boss_tables(BossLab.tables())
	var boss := BossLab.ready_boss(w, &"gatekeeper", Vector2(3.2, 0))
	# Outside the initial lethal vent, inside the following steam cone.
	var charger := w.add_enemy(ActorStore.Kind.CHARGER, Vector2(3.2, 1.5))
	w.actors.invuln[w.actors.index_of(charger)] = 0
	_take(w, K.VALVE)
	_take(w, K.CHARM)
	RunPowers.deposit(w, RunPowers.DIE_BANK, 1)
	w.heat.milli = w.heat.table.perfect_vent_milli
	assert_true(Heat.vent(w))
	assert_eq(w.actors.dead[w.actors.index_of(charger)], 0)
	w.blade.k_ids.clear()
	w.blade.k_dirs.clear()
	w.blade.k_step.clear()
	w.blade.k_left.clear()
	PowerCombat.primary(w, 0, false)
	assert_false(w.blade.k_ids.has(w.actors.ids[boss]))
	assert_true(w.blade.k_ids.has(charger))
	assert_eq(RunPowers.bank(w, RunPowers.DIE_BANK), 1)
	_hit(w, boss)
	assert_eq(RunPowers.bank(w, RunPowers.DIE_BANK), 0)
	_advance(w, 50)
	assert_between(W.damage(w, &"bad_luck_charm").size(), 1, 6)


func test_all_powers_at_maximum_keep_derived_hits_separate_and_resume_mid_salvo() -> void:
	var targets := []
	for i in 14:
		targets.append([Vector2(1.6 + i * 0.75, (i % 3 - 1) * 0.35), 900000])
	var w := _world(&"gun", [&"gun_laser", &"gun_twin", &"gun_homing"], targets)
	var next := _world(&"gun", [&"gun_laser", &"gun_twin", &"gun_homing"], targets)
	for world: World in [w, next]:
		world.loop = 5
		world.spell_tables = SpellCompiler.compile(W.repo(), world.item_tables)
		world.spell_rules = SpellCompiler.compile_rules(W.repo())
	for k in RunPowers.IDS.size():
		_take(w, k, RunPowers.CAP[k])
	for spell in [Spells.RUNE_BEETLE, Spells.FAULT_LINE, Spells.SECOND_HAND]:
		for j in 5:
			Spells.take(w, spell)
	W.run(w, 1)
	assert_eq(w.spell_cd, PackedInt32Array([720, 600, 840]))
	# Exercise simultaneous salvos, vent stock, high links, a full wall and repeated hits.
	w.set_walls([Obb.make(Vector2(15, 0), Vector2(0.25, 4), 0)])
	w.actors.kinds[1] = ActorStore.Kind.BREAKER
	for n in 64:
		PowerSalvos._embed(w, 0, Vector2(14.55, n * 0.04))
	assert_eq(w.powers.needles.size(), 32)
	RunPowers.deposit(w, RunPowers.ROCKET_BANK, 60)
	RunPowers.deposit(w, RunPowers.DIE_BANK, 12)
	_advance(w, 90)
	w.powers.valve = 8
	for j in 8:
		PowerCombat.primary(w, 0, false)
	_hit(w)
	for n in 15:
		_advance(w, 1)
		_hit(w, 1 + n % 14)
	var encoded := RunSaveStore.encode({"snap": w.to_snapshot()})
	var decoded := RunSaveStore.decode(encoded)
	assert_eq(decoded[1], "")
	assert_eq(WorldSnapshot.apply(next, decoded[0].payload.snap), "")
	assert_eq(w.state_hash(), next.state_hash())
	var fx_peak := 0
	var jobs_peak := 0
	for tick in 272:
		if tick < 100:
			_hit(w, 1 + tick % 14)
			_hit(next, 1 + tick % 14)
		_advance(w, 1)
		_advance(next, 1)
		fx_peak = maxi(w.powers.fx.size(), fx_peak)
		jobs_peak = maxi(w.powers.tasks.size(), jobs_peak)
		if tick % 30 == 0:
			assert_eq(w.state_hash(), next.state_hash())
	assert_lte(fx_peak, PowerState.FX_LIMIT)
	assert_lte(jobs_peak, 48)
	assert_true(w.powers.tasks.is_empty())
	assert_eq(w.powers.sequence, 0)
	assert_eq(w.powers.die_left, 0)
	assert_eq(w.powers.rockets, 0)
	assert_eq(RunPowers.bank(w, RunPowers.ROLL_SERIAL), 12)
	assert_eq(w.state_hash(), next.state_hash())
	gut.p("Concurrent stress peak %d effects and %d pending jobs" % [fx_peak, jobs_peak])
