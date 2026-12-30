extends GutTest
## v0.8.0 FL (owner O91, "floor-paced loot"; docs/roadmap/v0.8.0/BALANCE_PASS.md "FL"; LootPacing), part 2 (part 1:
## test_loot_pacing.gd): the floor-1 compatible-card guarantee, the explicit jackpot, the boss altar's choices without
## a level-5 grant, and the new state's save round trip and hash. Mechanics only.

const SEEDS := 24

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


## A run's card world for `build` on floor `floor_index` (as Main: items, rewards, abilities, stat cards, heat, the
## wand, the legendary tier, the pacing table).
func _world(build: StringName = &"gun", seed_value: int = 7, floor_index: int = 1) -> World:
	var w := CardPoolSurvey.world(_repo, seed_value, build, [])
	w.floor_index = floor_index
	w.wand_table = WandCompiler.from_repo(_repo)
	w.legendary_table = RunContentCompiler.compile_legendary(
		_repo.get_def(&"legendary", &"boss"), w.stat_tables, w.item_tables
	)
	w.loot_pacing = RunContentCompiler.compile_loot_pacing(_repo.get_def(&"loot_pacing", &"pacing"))
	return w


func _it(w: World, id: StringName) -> int:
	return AttackScenario.item_index(w.item_tables, id)


func _hold(w: World, id: StringName, level: int) -> int:
	var k := _it(w, id)
	assert_true(BuildSlots.take(w, k), "takes %s" % id)
	if level > 1:
		assert_true(CardLevels.set_level(w, k, level))
	return k


# --- The guarantee -------------------------------------------------------------------------------------------------
func test_the_first_two_altars_of_floor_one_show_a_compatible_card() -> void:
	for build: StringName in [&"gun", &"blade"]:
		for s in SEEDS:
			var w := _world(build, 800 + s)
			for n in 2:
				var id := w.add_reward(RewardStore.Kind.ALTAR, Vector2(100 + n, 100), 0)
				var offer := Offers.roll(w, w.rewards.index_of(id))
				var fits := 0
				for c in offer:
					fits += 1 if LootPacing.compatible(w, c) else 0
				assert_gt(fits, 0, "%s seed %d altar %d: a compatible card" % [build, s, n])
				w.rewards.set_offer(w.rewards.index_of(id), offer)  # held in the offer, as interact does
			assert_eq(w.loot_guaranteed, 2, "two used")
			var third := w.add_reward(RewardStore.Kind.ALTAR, Vector2(110, 100), 0)
			Offers.roll(w, w.rewards.index_of(third))
			assert_eq(w.loot_guaranteed, 2, "the third altar has none")
	var later := _world(&"gun", 3, 2)
	Offers.roll(
		later, later.rewards.index_of(later.add_reward(RewardStore.Kind.ALTAR, Vector2.ONE, 0))
	)
	assert_eq(later.loot_guaranteed, 0, "floor 2 guarantees nothing")


func test_the_guarantee_replaces_a_card_when_none_fits() -> void:
	var w := _world(&"gun")
	var triggers := PackedInt32Array(
		[_it(w, &"wide_arc"), _it(w, &"double_slash"), _it(w, &"thrust")]
	)
	var out := LootPacing.guarantee(w, triggers.duplicate())
	assert_eq(out.slice(0, 2), triggers.slice(0, 2), "the first two cards stay")
	assert_true(LootPacing.compatible(w, out[2]), "the last one is a compatible card")
	assert_ne(out[2], triggers[2])
	var again := _world(&"gun")
	again.loot_guaranteed = 2
	assert_eq(LootPacing.guarantee(again, triggers.duplicate()), triggers, "used up: no change")


func test_the_other_weapons_card_is_not_compatible() -> void:
	var w := _world(&"gun")
	assert_false(LootPacing.compatible(w, _it(w, &"wide_arc")), "the Blade's card on a Gun run")
	assert_true(LootPacing.compatible(w, _it(w, &"gun_echo")), "Echo, nothing left of it")
	assert_true(w.wand_table.after_trigger_dead.has(&"gun_echo"))
	assert_true(LootPacing.compatible(w, _it(w, &"gun_big_shot")), "Big Shot still acts there")


# --- The jackpot ---------------------------------------------------------------------------------------------------
func test_a_jackpot_lifts_a_card_past_the_ceiling_and_says_so() -> void:
	var w := _world(&"gun")
	w.loot_pacing.jackpot_permille = 1000
	w.loot_pacing.guaranteed_altars = PackedInt32Array([0, 0, 0, 0])
	var big := _hold(w, &"gun_twin", 2)  # v0.9.5 CLV: Twin levels (1–3); Big Shot no longer does
	var pool := LootPacing.jackpot_pool(w, PackedInt32Array())
	assert_has(pool, big, "the held card at the ceiling")
	for c in pool:
		assert_true(
			c == big or LootPacing.category(w, c) == LootPacing.Category.MUTATION, "only those"
		)
	var id := w.add_reward(RewardStore.Kind.ALTAR, w.player_pos() + Vector2(0.5, 0), 0)
	var f := InputFrame.new()
	f.pressed = InputFrame.INTERACT
	w.step(f)
	assert_eq(w.choosing, id, "it opens")
	var r := w.rewards.index_of(id)
	var offer := w.rewards.offer_of(r)
	var reader := WorldReader.new(w)
	var marked := -1
	for k in offer.size():
		if reader.choice_jackpot(k):
			marked = k
	assert_gte(marked, 0, "one card is the jackpot's")
	assert_has(pool, offer[marked])
	assert_eq(w.loot_jackpots, PackedInt32Array([id, offer[marked]]), "stored with the offer")
	if offer[marked] == big:
		var pick := InputFrame.new()
		pick.pick = marked + 1
		w.step(pick)
		assert_eq(CardLevels.level(w, big), 3, "one level past floor 1's ceiling")


func test_no_jackpot_draw_without_its_chance() -> void:
	var w := _world(&"gun")
	w.loot_pacing.jackpot_permille = 0
	for n in 8:
		var id := w.add_reward(RewardStore.Kind.CHEST, Vector2(100 + n, 100), 0)
		Offers.roll(w, w.rewards.index_of(id))
	assert_true(w.loot_jackpots.is_empty())


func test_the_shipped_jackpot_is_rare() -> void:
	var hits := 0
	var offers := 0
	for s in 200:
		var w := _world(&"blade", 1000 + s)
		for n in 3:
			var id := w.add_reward(RewardStore.Kind.CHEST, Vector2(100 + n, 100), 0)
			Offers.roll(w, w.rewards.index_of(id))
			offers += 1
		hits += w.loot_jackpots.size() / 2
	gut.p("jackpots: %d in %d chest offers (shipped 15 per mille)" % [hits, offers])
	assert_lt(hits, offers / 20, "rare (under 1 in 20)")


# --- The boss's altar ----------------------------------------------------------------------------------------------
func test_the_boss_altar_offers_an_upgrade_an_advanced_or_trigger_card_and_a_legendary_stat(
) -> void:
	var w := _world(&"gun")
	w.legendary_table.card_permille = 0
	var big := _hold(w, &"gun_twin", 2)  # v0.9.5 CLV: a 3-level card
	var offer := Offers.roll_legendary(w)
	assert_eq(offer.size(), 3)
	assert_eq(
		offer[0], big, "the upgrade: the only held wand card, past floor 1's ceiling to floor 2's"
	)
	var cat := LootPacing.category(w, offer[1])
	assert_true(
		cat == LootPacing.Category.ADVANCED or cat == LootPacing.Category.TRIGGER,
		"an advanced or trigger card"
	)
	assert_ne(w.item_tables[offer[1]].rarity, ItemTable.LEGENDARY, "never a Legendary one here")
	assert_eq(Offers.type_of(offer[2]), Offers.STAT)
	assert_eq(Offers.rarity_of(offer[2]), Offers.LEGENDARY, "a legendary stat card")
	BuildSlots.take(w, offer[0])
	assert_eq(CardLevels.level(w, big), 3, "one level up, no level-5 grant")
	BuildSlots.take(w, offer[1])
	if CardLevels.is_card(w, offer[1]):
		assert_eq(CardLevels.level(w, offer[1]), 1, "a new card at level 1")
	var top := _world(&"gun")
	top.legendary_table.card_permille = 0
	_hold(top, &"gun_twin", 3)
	for c in Offers.roll_legendary(top):
		assert_ne(c, _it(top, &"gun_twin"), "at floor 2's ceiling: no upgrade from floor 1's boss")


func test_the_boss_altars_legendary_chance_takes_the_cards_place() -> void:
	var w := _world(&"gun")
	w.legendary_table.card_permille = 1000
	var offer := Offers.roll_legendary(w)
	assert_eq(w.item_tables[offer[0]].rarity, ItemTable.LEGENDARY, "the Legendary card first")
	for k in range(1, offer.size()):
		assert_eq(Offers.type_of(offer[k]), Offers.STAT, "no upgrade held: legendary stat cards")


func test_the_boss_data_retires_the_level_five_grant() -> void:
	var def: LegendaryDefinition = _repo.get_def(&"legendary", &"boss")
	assert_eq(def.wand_level, 0, "retired")
	assert_true(def.upgrade_choice)
	assert_eq(def.card_categories, [&"advanced", &"trigger"] as Array[StringName])
	var bad := def.duplicate() as LegendaryDefinition
	bad.wand_level = 5
	assert_gt(bad.validate().size(), 0, "a level-5 grant is refused")


# --- Saves and the hash --------------------------------------------------------------------------------------------
func test_the_guarantee_and_jackpots_are_saved_and_hashed() -> void:
	var w := _world()
	var h := w.state_hash()
	w.loot_guaranteed = 1
	assert_ne(w.state_hash(), h, "hashed once used")
	w.loot_jackpots = PackedInt32Array([4, 9])
	var snap := WorldSnapshot.take(w)
	var back := _world()
	assert_eq(WorldSnapshot.apply(back, snap), "")
	assert_eq(back.loot_guaranteed, 1)
	assert_eq(back.loot_jackpots, PackedInt32Array([4, 9]))
	assert_eq(back.state_hash(), w.state_hash())


# Pending offers are commitments. Reopening does not reroll valid cards or advance a shared stream.
func _offer(w: World, kind: int, codes: Array, price := 0, pos := Vector2(0.75, 0)) -> int:
	var id := w.add_reward(kind, pos, price)
	w.rewards.set_offer(w.rewards.index_of(id), PackedInt32Array(codes))
	return id


func _open(w: World, id: int) -> void:
	var f := InputFrame.new()
	f.pressed = InputFrame.INTERACT
	w.step(f)
	assert_eq(w.choosing, id)


func _answer(w: World, choice: int) -> void:
	var f := InputFrame.new()
	f.pick = choice
	w.step(f)


func test_cancelled_chest_keeps_the_rarity_after_a_second_altar_caps_crit() -> void:
	var w := _world()
	w.player.crit_chance_permille = 740
	w.shards = 50
	var crit := Offers.stat_code(Stats.Stat.CRIT_CHANCE, Offers.EPIC)
	var id := _offer(w, RewardStore.Kind.CHEST, [crit], 40)
	var other := _offer(w, RewardStore.Kind.ALTAR, [crit], 0, Vector2(10.75, 0))
	var loot := w.rng_loot.state
	_open(w, id)
	assert_eq(WorldReader.new(w).choice_items(), PackedInt32Array([crit]))
	_answer(w, InputFrame.PICK_CANCEL)
	w.actors.set_pos(0, Vector2(10, 0))
	_open(w, other)
	_answer(w, 1)
	assert_eq(Stats.crit_chance(w), 750)
	w.actors.set_pos(0, Vector2.ZERO)
	_open(w, id)
	var next := WorldReader.new(w).choice_items()[0]
	assert_ne(next, crit)
	assert_eq(Offers.type_of(next), Offers.STAT)
	assert_eq(Offers.rarity_of(next), Offers.EPIC)
	assert_false(Stats.at_cap(w, Offers.stat_of(next)))
	assert_eq(w.rewards.rolled[0], RewardStore.DEALT)
	_answer(w, InputFrame.PICK_CANCEL)
	_open(w, id)
	assert_eq(WorldReader.new(w).choice_items(), PackedInt32Array([next]))
	assert_eq(w.rng_loot.state, loot)
	assert_eq(w.shards, 50)
	_answer(w, 1)
	assert_eq(w.shards, 10)
	assert_eq(w.stat_cards, PackedInt32Array([crit, next]))
	assert_eq(w.rewards.size(), 0)


func test_a_stale_live_click_never_charges_grants_or_deposits_chest_rockets() -> void:
	var w := _world()
	w.shards = 80
	assert_true(RunPowers.take(w, RunPowers.Kind.FLEET))
	var crit := Offers.stat_code(Stats.Stat.CRIT_CHANCE, Stats.Rarity.COMMON)
	var id := _offer(w, RewardStore.Kind.CHEST, [crit], 30)
	_open(w, id)
	w.player.crit_chance_permille = 750
	_answer(w, 1)
	assert_eq(w.shards, 80)
	assert_eq(w.rewards.size(), 1)
	assert_eq(w.choosing, -1)
	assert_true(w.stat_cards.is_empty())
	assert_eq(RunPowers.bank(w, RunPowers.ROCKET_BANK), 0)
	_open(w, id)
	var next := WorldReader.new(w).choice_items()[0]
	assert_ne(next, crit)
	_answer(w, 1)
	assert_eq(w.shards, 50)
	assert_eq(w.stat_cards, PackedInt32Array([next]))
	assert_eq(RunPowers.bank(w, RunPowers.ROCKET_BANK), 3)


func test_refresh_preserves_the_cursed_slot_and_never_charges_for_the_other_card() -> void:
	for choice in [1, 2, 3]:
		var w := _world()
		w.ev.curses = EventCompiler.compile_curses(_repo)
		var curse := -1
		for c in w.ev.curses.size():
			if w.ev.curses[c].is_trade_off():
				curse = c
				break
		assert_gte(curse, 0)
		w.shards = 60
		w.player.crit_chance_permille = 750
		var first := Offers.curse_code(curse)
		var stale := Offers.stat_code(Stats.Stat.CRIT_CHANCE, 1)
		var last := Offers.stat_code(Stats.Stat.DAMAGE, 1)
		var id := _offer(w, RewardStore.Kind.CHEST, [first, stale, last], 30)
		w.ev.cursed_ids.append(id)
		w.ev.cursed_slot.append(0)
		w.ev.cursed_curse.append(curse)
		_open(w, id)
		var cards := WorldReader.new(w).choice_items()
		assert_eq(cards.size(), 3)
		assert_eq(cards[0], first)
		assert_eq(cards[2], last)
		assert_ne(cards[1], stale)
		assert_ne(Offers.stat_of(cards[1]), Stats.Stat.DAMAGE)
		assert_eq(Curses.offer_curse(w, id, 0), curse)
		assert_eq(Curses.offer_curse(w, id, 1), -1)
		assert_eq(w.shards, 60)
		_answer(w, choice)
		assert_eq(w.shards, 30)
		assert_eq(w.curses_owned.size(), 1 if choice == 1 else 0)
		assert_true(w.ev.cursed_ids.is_empty())
		if choice > 1:
			assert_eq(w.stat_cards, PackedInt32Array([cards[choice - 1]]))


func test_repaired_jackpot_retains_its_ceiling_and_only_changes_its_own_receipt() -> void:
	var w := _world()
	var old := _hold(w, &"gun_homing", 1)
	var twin := _hold(w, &"gun_twin", 2)
	for idx in w.item_tables.size():
		if LootPacing.category(w, idx) == LootPacing.Category.MUTATION:
			w.locked_items.append(idx)
	var id := _offer(w, RewardStore.Kind.ALTAR, [old])
	w.loot_jackpots = PackedInt32Array([777, old, id, old])
	var loot := w.rng_loot.state
	_open(w, id)
	assert_eq(WorldReader.new(w).choice_items(), PackedInt32Array([twin]))
	assert_true(WorldReader.new(w).choice_jackpot(0))
	assert_eq(w.loot_jackpots, PackedInt32Array([777, old, id, twin]))
	_answer(w, InputFrame.PICK_CANCEL)
	_open(w, id)
	assert_true(WorldReader.new(w).choice_jackpot(0))
	_answer(w, 1)
	assert_eq(CardLevels.level(w, twin), 3)
	assert_eq(CardLevels.level(w, old), 1)
	assert_eq(w.rng_loot.state, loot)


func test_boss_keeps_next_floor_upgrade_and_legendary_reward_count() -> void:
	var w := _world()
	var twin := _hold(w, &"gun_twin", 2)
	w.player.crit_chance_permille = 750
	w.legendary_picks = 1
	var old := Offers.stat_code(Stats.Stat.CRIT_CHANCE, Offers.LEGENDARY)
	var id := _offer(w, RewardStore.Kind.LEGENDARY, [twin, old])
	_open(w, id)
	var row := WorldReader.new(w).choice_items()
	assert_eq(row[0], twin)
	assert_ne(row[1], old)
	assert_eq(Offers.rarity_of(row[1]), Offers.LEGENDARY)
	assert_has(w.legendary_table.stats, Offers.stat_of(row[1]))
	assert_eq(w.legendary_picks, 1)
	_answer(w, 1)
	assert_eq(CardLevels.level(w, twin), 3)
	assert_eq(w.legendary_picks, 0)
	assert_eq(w.rewards.ids, PackedInt32Array([id]))
	assert_eq(w.rewards.rolled[0], 0)


func _legacy(w: World) -> int:
	w.loop = 8
	var idx := _hold(w, &"gun_homing", 1)
	w.card_levels.resize(w.item_tables.size())
	w.card_levels[idx] = 6  # A packed pre-0.15 inventory, intentionally bypassing the new grant cap.
	assert_eq(CardLevels.level(w, idx), 6)
	return idx


func test_continue_repairs_an_open_legacy_swap_and_retains_all_earned_homing_levels() -> void:
	var w := _world()
	var old := _legacy(w)
	w.shards = 50
	var id := _offer(w, RewardStore.Kind.CHEST, [old], 30)
	w.choosing = id
	w.rewards.rolled[0] = RewardStore.DEALT
	BuildSlots.open_swap(w, old, BuildSlots.Source.REWARD, 0)
	var loot := w.rng_loot.state
	var snap := WorldSnapshot.take(w)
	var back := _world()
	assert_eq(WorldSnapshot.apply(back, snap), "")
	assert_false(BuildSlots.swapping(back))
	assert_eq(back.shards, 50)
	assert_eq(back.rewards.rolled[0], RewardStore.DEALT)
	assert_eq(back.rng_loot.state, loot)
	assert_eq(back.items_owned, w.items_owned)
	assert_eq(back.card_levels, w.card_levels)
	assert_eq(CardLevels.level(back, old), 6)
	assert_false(CardLevels.can_take(back, old))
	var next := back.rewards.offer_of(0)[0]
	assert_ne(next, old)
	assert_true(Shop.can_apply(back, next))
	var again := _world()
	assert_eq(WorldSnapshot.apply(again, snap), "")
	assert_eq(again.state_hash(), back.state_hash())
	assert_eq(back.choosing, -1)
	_answer(back, InputFrame.PICK_SWAP_BASE)
	assert_eq(back.shards, 50)
	_open(back, id)
	assert_eq(WorldReader.new(back).choice_items(), PackedInt32Array([next]))
	_answer(back, 1)
	assert_eq(back.shards, 20)
	assert_eq(CardLevels.level(back, old), 6)
	assert_eq(back.rewards.size(), 0)


func test_closed_legacy_stock_waits_for_the_terminal_and_keeps_sold_positions() -> void:
	for opened in [false, true]:
		var w := _world()
		var old := _legacy(w)
		var hp := Offers.stat_code(Stats.Stat.MAX_HP, 0)
		w.shop_table = ContentCompiler.compile_shop(_repo.get_def(&"shop", &"terminal"))
		w.shop.id = w.take_root()
		w.shop.pos = Vector2(1, 0)
		w.shop.rolled = true
		w.shop.open = opened
		w.shop.offer = PackedInt32Array([ShopState.SOLD, old, hp])
		if opened:
			BuildSlots.open_swap(w, old, BuildSlots.Source.SHOP, 1)
		var back := _world()
		back.shop_table = w.shop_table
		assert_eq(WorldSnapshot.apply(back, WorldSnapshot.take(w)), "")
		if not opened:
			assert_eq(back.state_hash(), w.state_hash())
			assert_eq(back.shop.offer, w.shop.offer)
			var f := InputFrame.new()
			f.pressed = InputFrame.INTERACT
			back.step(f)
		assert_true(back.shop.open)
		assert_false(BuildSlots.swapping(back))
		assert_eq(back.shop.offer[0], ShopState.SOLD)
		assert_eq(back.shop.offer[2], hp)
		assert_ne(back.shop.offer[1], old)
		assert_true(Shop.can_apply(back, back.shop.offer[1]))
		assert_eq(back.shop.bought, 0)
		assert_eq(back.rng_loot.state, w.rng_loot.state)
		assert_eq(back.shards, w.shards)
		assert_eq(CardLevels.level(back, old), 6)


func test_capped_spell_power_and_starbound_cards_are_replaced_in_their_own_slots() -> void:
	var w := _world()
	w.loop = 2
	w.slot_table = WandCompiler.slots(_repo, w.item_tables)
	w.starbound_tables = ContentCompiler.compile_starbound(_repo)
	w.spell_tables = SpellCompiler.compile(_repo, w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(_repo)
	var old := [
		Offers.power_code(RunPowers.Kind.NEEDLES),
		Offers.spell_code(Spells.RUNE_BEETLE),
		Offers.starbound_code(Starbound.ECHO_CAST)
	]
	var id := _offer(w, RewardStore.Kind.ALTAR, old)
	_open(w, id)
	assert_eq(WorldReader.new(w).choice_items(), PackedInt32Array(old))
	_answer(w, InputFrame.PICK_CANCEL)
	assert_true(BuildSlots.take(w, _it(w, &"gun_rune_explosion")))
	for n in Spells.cap(w):
		Spells.take(w, Spells.RUNE_BEETLE)
	for n in 40:
		Starbound.take(w, Starbound.ECHO_CAST)
	assert_false(RunPowers.can_take(w, RunPowers.Kind.NEEDLES))
	assert_false(Spells.can_offer(w, Spells.RUNE_BEETLE))
	assert_false(Starbound.can_take(w, Starbound.ECHO_CAST))
	var loot := w.rng_loot.state
	_open(w, id)
	var cards := WorldReader.new(w).choice_items()
	assert_eq(cards.size(), 3)
	for k in 3:
		assert_ne(cards[k], old[k])
		assert_eq(Offers.type_of(cards[k]), Offers.type_of(old[k]))
	assert_eq(w.rng_loot.state, loot)
	var back := _world()
	back.slot_table = w.slot_table
	back.starbound_tables = w.starbound_tables
	back.spell_tables = w.spell_tables
	back.spell_rules = w.spell_rules
	assert_eq(WorldSnapshot.apply(back, WorldSnapshot.take(w)), "")
	assert_eq(back.state_hash(), w.state_hash())
	assert_eq(WorldReader.new(back).choice_items(), cards)


func test_valid_paid_swap_and_hidden_stale_sibling_keep_their_exact_hash_on_continue() -> void:
	var w := _world(&"blade")
	w.player.crit_chance_permille = 750
	w.shards = 50
	for item: StringName in [
		&"ember_core", &"storm_core", &"frost_core", &"venom_core", &"shared_bleed", &"echo_slash"
	]:
		if BuildSlots.full(w):
			break
		_hold(w, item, 1)
	assert_true(BuildSlots.full(w))
	var card := _it(w, &"blade_orbit")
	var id := _offer(w, RewardStore.Kind.CHEST, [card], 30)
	var stale := Offers.stat_code(Stats.Stat.CRIT_CHANCE, 0)
	var other := _offer(w, RewardStore.Kind.CHEST, [stale], 40, Vector2(9, 0))
	_open(w, id)
	_answer(w, 1)
	assert_true(BuildSlots.swapping(w))
	assert_eq(w.shards, 50)
	var back := _world(&"blade")
	back.player.crit_chance_permille = 750
	assert_eq(WorldSnapshot.apply(back, WorldSnapshot.take(w)), "")
	assert_eq(back.state_hash(), w.state_hash())
	assert_eq(back.rng_loot.state, w.rng_loot.state)
	assert_eq(back.swap_code, card)
	assert_eq(back.choosing, id)
	assert_eq(back.rewards.offer_of(back.rewards.index_of(other)), PackedInt32Array([stale]))
	_answer(back, InputFrame.PICK_SWAP_BASE + 1)
	assert_eq(back.shards, 20)
	assert_eq(back.mod_slots[1], card)
	assert_eq(back.rewards.ids, PackedInt32Array([other]))
