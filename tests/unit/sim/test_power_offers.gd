extends GutTest

const W := preload("res://tests/support/mx4_world.gd")
const K := RunPowers.Kind


func _world(build := &"gun", heat := true) -> World:
	var w := W.world(build, [], [], [], heat)
	var repo := W.repo()
	w.reward_table = ContentCompiler.compile_rewards(repo.get_def(&"rewards", &"floor"))
	w.gamble_table = ContentCompiler.compile_gamble(repo.get_def(&"gamble", &"shrine"))
	w.shop_table = ContentCompiler.compile_shop(repo.get_def(&"shop", &"terminal"))
	w.loot_pacing = RunContentCompiler.compile_loot_pacing(repo.get_def(&"loot_pacing", &"pacing"))
	w.spell_tables = SpellCompiler.compile(repo, w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(repo)
	w.wand_table = WandCompiler.from_repo(repo)
	w.slot_table = WandCompiler.slots(repo, w.item_tables)
	w.floor_index = 3
	return w


func test_exact_level_forecasts_and_capacity_at_every_rank_without_spending_an_auto_or_wand_slot(
) -> void:
	for k in RunPowers.IDS.size():
		var w := _world(&"blade" if k == K.CUT else &"gun")
		if k >= K.FLYWHEEL:
			assert_false(RunPowers.can_take(w, k), "The prize must be earned first")
			w.reward_powers |= 1 << k
		var code := Offers.power_code(k)
		var reader := WorldReader.new(w)
		var old_slots := w.mod_slots.duplicate()
		assert_eq(Offers.type_of(code), Offers.POWER)
		assert_eq(Offers.power_of(code), k)
		assert_true(RunPowers.can_take(w, k), String(RunPowers.IDS[k]))
		for level in RunPowers.CAP[k]:
			var info := reader.card_info(code)
			var forecast := reader.card_forecast(code)
			assert_eq(info.id, RunPowers.IDS[k])
			assert_eq(info.held_level, level)
			assert_eq(info.level, level + 1)
			assert_eq(info.amount, (level + 1) * RunPowers.UNIT[k])
			assert_eq(forecast.before_count, level * RunPowers.UNIT[k])
			assert_eq(forecast.after_count, info.amount)
			assert_eq([forecast.old, forecast.new], [level, level + 1])
			assert_false(BuildSlots.needs_swap(w, code))
			assert_true(Shop.can_apply(w, code))
			Offers.apply(w, code)
			assert_eq(RunPowers.copies(w, k), level + 1)
			assert_eq(reader.power_status()[RunPowers.IDS[k]].copies, level + 1)
			assert_eq(reader.power_cards_taken()[RunPowers.IDS[k]], level + 1)
		assert_false(Shop.can_apply(w, code))
		assert_false(RunPowers.can_take(w, k))
		assert_eq(w.mod_slots, old_slots)
		assert_true(w.spell_slots.is_empty())
		assert_eq(Spells.slots(w), 4)


func test_offer_filters_require_an_actual_trigger_and_respect_primary_cadence() -> void:
	var blade := _world(&"blade", false)
	assert_false(RunPowers.can_take(blade, K.NEEDLES))
	assert_false(RunPowers.can_take(blade, K.VALVE))
	assert_true(RunPowers.can_take(blade, K.CUT))
	var gun := _world()
	assert_false(RunPowers.can_take(gun, K.CUT))
	assert_true(RunPowers.can_take(gun, K.NEEDLES))
	assert_true(RunPowers.can_take(gun, K.CROSS))
	Offers.apply(gun, W.item(gun, &"gun_laser"))
	assert_true(RunPowers.can_take(gun, K.NEEDLES))
	assert_false(RunPowers.can_take(gun, K.CROSS), "Laser recovery exceeds one second")
	assert_true(RunPowers.can_take(gun, K.BELL))
	Offers.apply(gun, W.item(gun, &"gun_rune_explosion"))
	assert_false(RunPowers.can_take(gun, K.NEEDLES))
	gun.reward_table.chests_max = 0
	gun.reward_table.extra_chest_permille = 0
	gun.reward_table.heal_orb_meter = 0
	gun.gamble_table.fail_permille = 0
	assert_false(RunPowers.can_take(gun, K.FLEET))
	assert_false(RunPowers.can_take(gun, K.HOSPITAL))
	assert_false(RunPowers.can_take(gun, K.CHARM))
	gun.gamble_table = null
	assert_false(RunPowers.can_take(gun, K.CHARM))


func test_seeded_offers_preserve_other_rewards_and_all_nine_passives_are_reachable() -> void:
	var seen := {}
	var altars := 0
	var shops := 0
	var spells := 0
	var rerolls := 0
	for build: StringName in [&"gun", &"blade"]:
		var w := _world(build)
		var id := w.add_reward(RewardStore.Kind.ALTAR, Vector2(30, 30), 0)
		var at := w.rewards.index_of(id)
		for s in 400:
			w.seed_value = 4200 + s
			w.shop.offer.clear()
			var offer := Offers.roll(w, at)
			var n := 0
			for c in offer:
				if Offers.type_of(c) == Offers.POWER:
					n += 1
					assert_true(RunPowers.can_take(w, Offers.power_of(c)))
					seen[c] = true
				elif Offers.type_of(c) == Offers.SPELL:
					spells += 1
			assert_lte(n, 1)
			altars += n
			Shop.restock(w)
			n = 0
			for c in w.shop.offer:
				if Offers.type_of(c) == Offers.POWER:
					n += 1
					seen[c] = true
					assert_true(RunPowers.can_take(w, Offers.power_of(c)))
			assert_lte(n, 1)
			shops += n
			w.shop.rerolls += 1
			Shop.restock_unsold(w)
			for c in w.shop.offer:
				if Offers.type_of(c) == Offers.POWER:
					rerolls += 1
			var first := Offers.ability_code(0)
			var guaranteed := PackedInt32Array(
				[
					first,
					W.item(w, &"gun_laser" if build == &"gun" else &"ember_core"),
					Offers.spell_code(Spells.SECOND_HAND)
				]
			)
			var before := guaranteed.duplicate()
			var loot := w.rng_loot.state
			RunPowers.into_offer(w, at, guaranteed)
			assert_eq(guaranteed, before)
			assert_eq(w.rng_loot.state, loot)
	gut.p(
		(
			"800 draws per pool, powers at %d altars, %d shops, %d rerolls and spells at %d altars"
			% [altars, shops, rerolls, spells]
		)
	)
	assert_eq(seen.size(), 9)
	assert_between(altars, 35, 245)
	assert_between(shops, 100, 230)
	assert_between(rerolls, 100, 230)
	assert_between(spells, 210, 340)


func test_bought_power_and_a_different_offer_do_not_duplicate_dealt_or_shop_stock() -> void:
	var w := _world()
	var code := Offers.power_code(K.FLEET)
	w.shop.offer = PackedInt32Array([code])
	w.shards = 300
	var cost := Shop.price(w, code)
	assert_true(Shop.buy(w, 0))
	assert_eq(w.shards, 300 - cost)
	assert_eq(RunPowers.copies(w, K.FLEET), 1)
	assert_eq(w.shop.offer[0], ShopState.SOLD)
	assert_false(Shop.buy(w, 0))
	var id := w.add_reward(RewardStore.Kind.ALTAR, Vector2(50, 50), 0)
	w.rewards.set_offer(w.rewards.index_of(id), PackedInt32Array([code]))
	w.shop.offer = PackedInt32Array([Offers.power_code(K.CROSS)])
	for s in 100:
		w.seed_value = 550 + s
		var stock := PackedInt32Array([Offers.stat_code(Stats.Stat.MAX_HP, 0)])
		RunPowers.into_offer(w, w.rewards.index_of(id), stock)
		assert_false(stock.has(code))
		assert_false(stock.has(Offers.power_code(K.CROSS)))


func test_pre_expansion_snapshot_omits_power_fields_and_a_clean_base_stays_identical() -> void:
	var w := _world()
	var expected := w.state_hash()
	var old := w.to_snapshot()
	for k in [&"power_counts", &"power_bank", &"powers"]:
		old.world.erase(k)
	var next := _world()
	assert_eq(WorldSnapshot.apply(next, old), "")
	assert_eq(next.state_hash(), expected)
	assert_null(next.powers)
	assert_true(next.power_counts.is_empty())
	assert_true(next.power_bank.is_empty())
