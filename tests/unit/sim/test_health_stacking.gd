extends GutTest
## Late vitality, floor gifts, migration and removing a reward all use the same earned-HP ledger.
const W := preload("res://tests/support/mx4_world.gd")
const CC := Stats.Stat.CRIT_CHANCE
const AS := Stats.Stat.ATTACK_SPEED


func _loop_five_tank(old_save := false, armour := false, glass := false) -> World:
	var repo := W.repo()
	var run := RunState.start(1, ContentCompiler.compile_run(repo.get_def(&"run", RunSaver.RUN_ID)))
	run.loop = 5
	run.loop_floors = 20
	run.floor_index = 5
	run.routes.resize(25)
	run.routes.fill(Routes.Route.NORMAL)
	var w := W.world(&"gun", [&"gun_laser", &"gun_twin", &"gun_homing", &"gun_rapid_fire"])
	run.prepare(w)
	w.catch_up_table = ContentCompiler.compile_catch_up(repo.get_def(&"scaling", &"catch_up"))
	for i in 31:
		Stats.add_card(w, AS, Stats.Rarity.EPIC)
	for i in 25:
		Stats.add_card(w, Stats.Stat.DAMAGE, Stats.Rarity.EPIC)
	for i in 20:
		Stats.add_card(w, CC, Stats.Rarity.EPIC)
	if old_save:
		w.legacy_hp_rewards = 5
	for i in 5:
		var code := Offers.stat_code(Stats.Stat.MAX_HP, Stats.Rarity.LEGENDARY)
		var forecast := CardForecast.of(w, code)
		Stats.add_card(w, Stats.Stat.MAX_HP, Stats.Rarity.LEGENDARY)
		assert_eq(w.actors.max_hp[0], int(forecast["new"]))
		assert_eq(w.actors.hp[0], int(forecast["hp_new"]))
	if armour:
		Stats.add_card(w, Stats.Stat.ARMOUR, Stats.Rarity.EPIC)
	if glass:
		Stats.add_card(w, Stats.Stat.GLASS_CANNON, Stats.Rarity.EPIC)
	var bosses := ContentCompiler.compile_bosses(repo)
	run.scale_bosses(bosses)
	CatchUp.read_boss(w)
	var heavy := 0
	for boss in bosses:
		if not boss.mimic:
			for attack in boss.attacks:
				heavy = maxi(heavy, attack.damage)
	var scaled := heavy * CatchUp.damage_permille(w.catch_up.boss) / 1000
	var src := w.add_dummy(Vector2(4, 0), 0.4, 9999)
	var taken := Damage.hit(
		w,
		0,
		scaled,
		src,
		src,
		w.take_root(),
		SimEvent.TAG_PROJECTILE,
		Vector2(4, 0),
		w.player_pos()
	)
	var hits := (w.actors.max_hp[0] - 1) / taken
	gut.p(
		(
			"L5 %s. Free HP %d, max %d, hit %d / %d / %d, full hits survived %d"
			% [
				[old_save, armour, glass],
				w.floor_hp_bonus,
				w.actors.max_hp[0],
				heavy,
				scaled,
				taken,
				hits
			]
		)
	)
	assert_gt(taken, 0)
	if not old_save and not armour and not glass:
		assert_between(hits, 3, 5)
	return w


func test_late_health_rewards_survive_several_scaled_boss_hits() -> void:
	var w := _loop_five_tank()
	var old := _loop_five_tank(true)
	var armoured := _loop_five_tank(false, true)
	var glass := _loop_five_tank(false, false, true)
	assert_gt(old.actors.max_hp[0], w.actors.max_hp[0])
	assert_gt(armoured.actors.hp[0], w.actors.hp[0])
	assert_lt(glass.actors.max_hp[0], w.actors.max_hp[0])


func test_vitality_keeps_earned_legacy_health_on_restore_shop_rebuild_and_next_floor() -> void:
	var w := _loop_five_tank(true)
	var old := WorldSnapshot.take(w)
	(old["world"] as Dictionary).erase(&"legacy_hp_rewards")
	(old["world"] as Dictionary).erase(&"floor_hp_core_cap")
	var fresh := _loop_five_tank()
	assert_eq(WorldSnapshot.apply(fresh, old), "")
	assert_eq(fresh.legacy_hp_rewards, 5)
	assert_eq(Stats.max_hp(fresh), w.actors.max_hp[0])
	Shop.rebuild_stats(fresh, fresh.stat_cards.duplicate())
	assert_eq(fresh.actors.max_hp[0], w.actors.max_hp[0])
	var code := Offers.stat_code(Stats.Stat.MAX_HP, Stats.Rarity.LEGENDARY)
	var gain := CardForecast.of(fresh, code)
	Stats.add_card(fresh, Stats.Stat.MAX_HP, Stats.Rarity.LEGENDARY)
	assert_eq(fresh.actors.max_hp[0], int(gain["new"]))
	assert_eq(fresh.actors.hp[0], int(gain["hp_new"]))
	Shop.remove_stat_card(fresh, code)
	assert_eq(fresh.actors.max_hp[0], w.actors.max_hp[0])
	var carry := RunCarry.take(w, 0)
	carry.erase(&"legacy_hp_rewards")
	RunCarry.apply(fresh, carry)
	assert_eq(fresh.legacy_hp_rewards, 5)
	assert_eq(fresh.actors.max_hp[0], w.actors.max_hp[0])


func test_late_floors_contribute_full_hp_and_mixed_rewards_share_the_same_base() -> void:
	var w := _loop_five_tank()
	var before := w.actors.hp[0]
	var carry := RunCarry.take(w, 0)
	RunCarry.grow(w, carry, w.floor_hp_bonus, w.floor_hp_bonus + 15)
	assert_eq(int(carry[RunCarry.HP]), before + 15)
	var code := Offers.stat_code(Stats.Stat.MAX_HP, Stats.Rarity.LEGENDARY)
	var f := CardForecast.of(w, code)
	assert_eq(
		int(Offers.info(w, code)["amount"]),
		(int(f["heal"]) * 1000 + int(f["old"]) / 2) / int(f["old"])
	)
	var old_max := w.actors.max_hp[0]
	Stats.add_card(w, Stats.Stat.MAX_HP, Stats.Rarity.EPIC)
	assert_eq(w.actors.max_hp[0], old_max + 40, "25% of 160 early HP")


func _health_track(ranks: Array, old := false) -> World:
	var w := W.world(&"gun")
	w.loop = 5
	w.floor_hp_core_cap = 60
	w.floor_hp_bonus = 360
	w.actors.hp[0] = 405
	w.actors.max_hp[0] = 460
	if old:
		w.legacy_hp_rewards = ranks.count(Stats.Rarity.LEGENDARY)
		w.legacy_hp_ordinary = ranks.size() - w.legacy_hp_rewards
	for r in ranks:
		var code := Offers.stat_code(Stats.Stat.MAX_HP, r)
		var gain := CardForecast.of(w, code)
		assert_eq(gain.old, w.actors.max_hp[0])
		assert_eq(gain.hp_old, w.actors.hp[0])
		Stats.add_card(w, Stats.Stat.MAX_HP, r)
		assert_eq(gain.new, w.actors.max_hp[0])
		assert_eq(gain.hp_new, w.actors.hp[0])
		assert_eq(Stats.max_hp(w), w.actors.max_hp[0])
		assert_eq(w.actors.max_hp[0] - w.actors.hp[0], 55)
	return w


func test_health_tracks_have_distinct_counters_and_mixing_cannot_multiply_the_gains() -> void:
	var cases := [
		[[2, 2, 2, 2, 2], 661],
		[[3, 3, 3, 3, 3], 853],
		[[2, 2, 3, 3, 3], 787],
		[[3, 2, 3, 2, 3], 787],
		[[3, 2, 3, 2, 3, 2, 3, 2, 3, 2], 1054],
		[[2, 2, 2, 2, 2, 3, 3, 3, 3, 3], 1054],
		[[3, 3, 3, 3, 3, 3, 3, 3, 3, 3], 1203],
	]
	for row in cases:
		var w := _health_track(row[0])
		var max_hp := w.actors.max_hp[0]
		assert_eq(max_hp, row[1])
		Shop.rebuild_stats(w, w.stat_cards.duplicate())
		assert_eq(w.actors.max_hp[0], max_hp)
		assert_eq(w.actors.hp[0], max_hp - 55)
		var ordinary := Stats.hp_picks(w.stat_cards, false)
		var bosses := Stats.hp_picks(w.stat_cards)
		gut.p(
			(
				"L5 %d epic + %d boss. HP %d, survived %d hits of 193"
				% [ordinary, bosses, max_hp, (max_hp - 1) / 193]
			)
		)
	var common := _health_track([0, 1, 2, 3])
	assert_eq(Stats.hp_picks(common.stat_cards, false), 3)
	assert_eq(Stats.hp_picks(common.stat_cards), 1)
	assert_eq(Stats.card_amount(common, Stats.Stat.MAX_HP, Stats.Rarity.EPIC), 125)
	assert_eq(Stats.card_amount(common, Stats.Stat.MAX_HP, Stats.Rarity.LEGENDARY), 400)


func test_migrated_mixed_health_survives_rebuild_floor_carry_and_sale_of_an_old_rarity() -> void:
	var earned := _health_track([0, 2, 1, 3, 3, 3, 2], true)
	var old := WorldSnapshot.take(earned)
	for field in [&"legacy_hp_rewards", &"legacy_hp_ordinary", &"floor_hp_core_cap"]:
		old.world.erase(field)
	var fresh := _health_track([])
	assert_eq(WorldSnapshot.apply(fresh, old), "")
	assert_eq(fresh.legacy_hp_ordinary, 4)
	assert_eq(fresh.legacy_hp_rewards, 3)
	var before := earned.actors.max_hp[0]
	assert_eq(Stats.max_hp(fresh), before)
	Shop.rebuild_stats(fresh, fresh.stat_cards.duplicate())
	assert_eq(fresh.actors.max_hp[0], before)
	assert_eq(fresh.actors.hp[0], before - 55)
	var carry := RunCarry.take(earned, 0)
	carry.erase(&"legacy_hp_ordinary")
	carry.erase(&"legacy_hp_rewards")
	var next := _health_track([])
	RunCarry.apply(next, carry)
	assert_eq(next.actors.max_hp[0], before)
	assert_eq(next.actors.hp[0], before - 55)
	var hp := Stats.Stat.MAX_HP
	assert_eq(Stats.card_amount(next, hp, Stats.Rarity.EPIC), 100)
	Stats.add_card(next, hp, Stats.Rarity.EPIC)
	Shop.remove_stat_card(next, Offers.stat_code(hp, Stats.Rarity.COMMON))
	assert_eq(next.legacy_hp_ordinary, 3)
	var expected := _health_track([2, 1, 3, 3, 3, 2], true)
	Stats.add_card(expected, hp, Stats.Rarity.EPIC)
	assert_eq(next.actors.max_hp[0], expected.actors.max_hp[0])
	var carried := _health_track([])
	RunCarry.apply(carried, RunCarry.take(next, 0))
	assert_eq(carried.legacy_hp_ordinary, 3)
	assert_eq(carried.actors.max_hp[0], expected.actors.max_hp[0])
