extends GutTest
## The offers rework (v0.4.0 BS, owner F8, F9, F13): an altar's first card is a new ability while a slot is free;
## once the four slots are full ability cards only level up; stat cards are most cards (chests roll more rare and
## epic); the 27 items are rarer mods; no card repeats in one offer; the roll is deterministic on the loot stream;
## picking applies the card; a world without abilities and stats rolls items exactly as before.

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _world(seed_value: int, build: StringName = &"blade") -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(t, _repo.get_def(&"build", build))
	var w := World.new(seed_value, t)
	w.set_item_tables(ContentCompiler.compile_items(_repo))
	w.reward_table = ContentCompiler.compile_rewards(_repo.get_def(&"rewards", &"floor"))
	w.ability_tables = ContentCompiler.compile_abilities(_repo)
	w.stat_tables = ContentCompiler.compile_stat_cards(_repo)
	Abilities.grant_start(w)
	Abilities.start_floor(w)
	return w


func _roll(w: World, kind: int) -> PackedInt32Array:
	var id := w.add_reward(kind, Vector2(100, 100), 0)
	return Offers.roll(w, w.rewards.index_of(id))


func test_every_altar_offers_a_new_ability_while_a_slot_is_free() -> void:
	for s in 40:
		var w := _world(s)
		var offer := _roll(w, RewardStore.Kind.ALTAR)
		assert_eq(offer.size(), 3, "three cards")
		assert_eq(
			Offers.type_of(offer[0]), Offers.ABILITY, "seed %d: the first card is an ability" % s
		)
		assert_false(Abilities.owned(w, Offers.ability_of(offer[0])), "a new one")
		var seen := {}
		for c in offer:
			var key := (
				c if Offers.type_of(c) != Offers.STAT else Offers.STAT_BASE + Offers.stat_of(c) * 10
			)
			assert_false(seen.has(key), "seed %d: no card repeats" % s)
			seen[key] = true


## v0.6.0 MX2: with the six ability modifiers held, an ability card is a level-up, or the utility (outside the slots).
func test_full_slots_offer_level_ups_or_the_utility() -> void:
	var w := _world(3)
	for kind in [
		AbilityTable.Kind.BOMB_LOBBER,
		AbilityTable.Kind.DRONE_BUDDY,
		AbilityTable.Kind.ORBIT_BLADES,
		AbilityTable.Kind.ARC_FIELD,
		AbilityTable.Kind.FROST_NOVA,
		AbilityTable.Kind.FLAME_TRAIL,
	]:
		Abilities.grant(w, Abilities.index_of_kind(w, kind))
	assert_true(BuildSlots.full(w))
	for s in 60:
		for c in _roll(w, RewardStore.Kind.ALTAR if s % 2 == 0 else RewardStore.Kind.CHEST):
			if Offers.type_of(c) == Offers.ABILITY:
				var t := w.ability_tables[Offers.ability_of(c)]
				assert_true(
					Abilities.owned(w, Offers.ability_of(c)) or t.is_utility(),
					"a level-up, or the utility"
				)


func test_the_mix_by_source() -> void:
	var counts := {RewardStore.Kind.ALTAR: {}, RewardStore.Kind.CHEST: {}}
	for s in 120:
		var w := _world(1000 + s)
		for kind in counts:
			for c in _roll(w, kind):
				var row: Dictionary = counts[kind]
				var family := Offers.type_of(c)
				row[family] = int(row.get(family, 0)) + 1
				if family == Offers.STAT and Offers.rarity_of(c) >= Stats.Rarity.RARE:
					row["rare_or_epic"] = int(row.get("rare_or_epic", 0)) + 1
	var altar: Dictionary = counts[RewardStore.Kind.ALTAR]
	var chest: Dictionary = counts[RewardStore.Kind.CHEST]
	gut.p("altar %s, chest %s" % [altar, chest])
	assert_gt(int(altar.get(Offers.POWER, 0)), 0, "ordinary altars can include a triggered passive")
	assert_false(chest.has(Offers.POWER), "a single-card chest keeps its original draw")
	assert_gt(altar[Offers.STAT], altar[Offers.MOD] * 3, "stat cards are most altar cards")
	assert_gt(chest[Offers.MOD], altar[Offers.MOD], "mods come mostly from chests")
	var altar_rare := float(altar["rare_or_epic"]) / maxi(1, altar[Offers.STAT])
	var chest_rare := float(chest["rare_or_epic"]) / maxi(1, chest[Offers.STAT])
	assert_gt(chest_rare, altar_rare + 0.15, "chests roll more rare and epic stat cards")


func test_the_roll_is_deterministic_and_draws_only_the_loot_stream() -> void:
	var a := _world(77)
	var b := _world(77)
	var crit := a.rng_crit.state
	var ability := a.rng_ability.state
	assert_eq(_roll(a, RewardStore.Kind.CHEST), _roll(b, RewardStore.Kind.CHEST))
	assert_eq([a.rng_crit.state, a.rng_ability.state], [crit, ability])


func test_picking_applies_each_card_type() -> void:
	var w := _world(5)
	var bomb := Abilities.index_of_kind(w, AbilityTable.Kind.BOMB_LOBBER)
	Offers.apply(w, Offers.ability_code(bomb))
	assert_true(Abilities.owned(w, bomb), "an ability card takes a slot")
	Offers.apply(w, Offers.ability_code(bomb))
	assert_eq(Abilities.level_of(w, bomb), 2, "and a second one levels it up")
	Offers.apply(w, Offers.stat_code(Stats.Stat.DAMAGE, Stats.Rarity.RARE))
	assert_eq(Stats.value(w, Stats.Stat.DAMAGE), 1150, "a stat card")
	Offers.apply(w, 4)
	assert_eq(w.items_owned, PackedInt32Array([4]), "a mod is an item, as before")
	var info := Offers.info(w, Offers.stat_code(Stats.Stat.DAMAGE, Stats.Rarity.EPIC))
	assert_eq(
		[info["type"], info["id"], info["rarity"], info["amount"]], [Offers.STAT, &"damage", 2, 250]
	)


func test_a_world_without_build_tables_rolls_items_as_before() -> void:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	var a := World.new(9, t)
	var b := World.new(9, t)
	for w in [a, b]:
		w.set_item_tables(ContentCompiler.compile_items(_repo))
		w.reward_table = ContentCompiler.compile_rewards(_repo.get_def(&"rewards", &"floor"))
	var offer := _roll(a, RewardStore.Kind.CHEST)
	assert_eq(
		offer,
		ItemPool.draw_weighted(b, Offers.CHEST_CARDS, b.reward_table.rare_weight_chest),
		"the v0.3.0 draw (v0.8.0 N7: one card for a chest)"
	)
	for c in offer:
		assert_eq(Offers.type_of(c), Offers.MOD)


func test_zero_weights_are_allowed_and_never_drawn() -> void:
	var w := _world(31)
	w.reward_table.chest_card_weights = PackedInt32Array([0, 1, 0])
	w.reward_table.chest_rarity_weights = PackedInt32Array([0, 0, 1])
	for s in 10:
		for c in _roll(w, RewardStore.Kind.CHEST):
			assert_eq(Offers.type_of(c), Offers.STAT, "only stat cards")
			assert_eq(Offers.rarity_of(c), Stats.Rarity.EPIC, "all epic")
	assert_eq(Offers.pick(w.rng_loot, PackedInt32Array([0, 0])), -1, "nothing to pick")


func test_invalid_codes_cannot_index_a_missing_face_or_replace_a_valid_sibling() -> void:
	var hp := Offers.stat_code(Stats.Stat.MAX_HP, 0)
	for old in [999, 1999, 2999, 3999, 4999, 5999, 6999, Offers.stat_code(Stats.Stat.DAMAGE, 9)]:
		var w := _world(63)
		w.shards = 42
		var id := w.add_reward(RewardStore.Kind.ALTAR, Vector2(0.7, 0), 10)
		w.rewards.set_offer(0, PackedInt32Array([old, hp]))
		w.choosing = id
		var back := _world(63)
		assert_eq(WorldSnapshot.apply(back, WorldSnapshot.take(w)), "")
		var cards := WorldReader.new(back).choice_items()
		assert_false(cards.has(old))
		assert_eq(cards[-1], hp)
		assert_eq(back.rng_loot.state, w.rng_loot.state)
		assert_eq(back.shards, w.shards)
		for c in cards:
			assert_false(Offers.info(back, c).is_empty())
		w.choosing = -1
		w.shop.open = true
		w.shop.rolled = true
		w.shop.offer = PackedInt32Array([ShopState.SOLD, old, hp])
		back = _world(63)
		assert_eq(WorldSnapshot.apply(back, WorldSnapshot.take(w)), "")
		assert_eq(back.shop.offer[0], ShopState.SOLD)
		assert_ne(back.shop.offer[1], old)
		assert_eq(back.shop.offer[2], hp)
		assert_true(Shop.can_apply(back, back.shop.offer[1]))
		assert_eq(back.shards, w.shards)
		assert_eq(back.shop.bought, 0)


func test_first_boss_epic_and_elite_deals_are_shown_and_granted_exactly_as_rolled() -> void:
	for kind in [RewardStore.Kind.LEGENDARY, RewardStore.Kind.ALTAR, RewardStore.Kind.DROP]:
		for k in 1 if kind == RewardStore.Kind.DROP else 3:
			var w := _world(25, &"gun")
			w.loot_pacing = RunContentCompiler.compile_loot_pacing(
				_repo.get_def(&"loot_pacing", &"pacing")
			)
			w.legendary_table = RunContentCompiler.compile_legendary(
				_repo.get_def(&"legendary", &"boss"), w.stat_tables, w.item_tables
			)
			var pos := Vector2(0.7, 0)
			var id := -1
			if kind == RewardStore.Kind.DROP:
				w.ev.rules = EventCompiler.compile_rules(_repo.get_def(&"event_rules", &"floor"))
				var code := CoreTheft.draw_card(w, w.rng_loot, Stats.Rarity.RARE)
				id = CoreTheft.grant(w, code, pos, CoreState.Drop.CORE)
			else:
				id = w.add_reward(kind, pos, 0)
				var first := (
					Offers.roll_epic(w)
					if kind == RewardStore.Kind.ALTAR
					else Offers.roll_legendary(w)
				)
				w.rewards.set_offer(0, first)
			var before := w.rewards.offer_of(0)
			var loot := w.rng_loot.state
			var open := InputFrame.new()
			open.pressed = InputFrame.INTERACT
			w.step(open)
			assert_eq(w.choosing, id)
			assert_eq(WorldReader.new(w).choice_items(), before)
			var choose := InputFrame.new()
			choose.pick = k + 1
			w.step(choose)
			assert_eq(w.choosing, -1)
			assert_eq(w.rewards.size(), 0)
			assert_eq(w.rng_loot.state, loot)
			match Offers.type_of(before[k]):
				Offers.MOD:
					assert_has(w.items_owned, before[k])
				Offers.STAT:
					assert_has(w.stat_cards, before[k])
				Offers.ABILITY:
					assert_true(Abilities.owned(w, Offers.ability_of(before[k])))


func test_no_eligible_replacement_leaves_the_empty_chest_unpaid() -> void:
	var w := _world(23)
	w.shards = 45
	w.player.crit_chance_permille = 750
	for s in w.stat_tables.size():
		if s != Stats.Stat.CRIT_CHANCE:
			w.stat_tables[s] = null
	var stale := Offers.stat_code(Stats.Stat.CRIT_CHANCE, 0)
	w.add_reward(RewardStore.Kind.CHEST, Vector2(0.7, 0), 40)
	w.rewards.set_offer(0, PackedInt32Array([stale]))
	var loot := w.rng_loot.state
	var open := InputFrame.new()
	open.pressed = InputFrame.INTERACT
	w.step(open)
	assert_eq(w.choosing, -1)
	assert_eq(w.shards, 45)
	assert_eq(w.rewards.size(), 1)
	assert_eq(w.rewards.rolled[0], 0)
	assert_eq(w.rng_loot.state, loot)
	assert_true(w.stat_cards.is_empty())
