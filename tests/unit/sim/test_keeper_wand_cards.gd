extends GutTest

const W := preload("res://tests/support/mx4_world.gd")
const CARDS := KeeperWandCards.IDS


func _world(weapon := &"gun") -> World:
	var w := W.world(weapon)
	var repo := W.repo()
	w.wand_table = WandCompiler.from_repo(repo)
	w.slot_table = WandCompiler.slots(repo, w.item_tables)
	w.loot_pacing = RunContentCompiler.compile_loot_pacing(repo.get_def(&"loot_pacing", &"pacing"))
	w.floor_index = 5
	w.run_floor = 5
	return w


func test_all_pairs_and_ranks_survive_every_form_swap() -> void:
	var w := _world()
	assert_false(KeeperWandCards.active(w))
	for id in CARDS:
		var code := W.item(w, id)
		assert_true(BuildSlots.take(w, code))
		var secondary := id in [&"gun_shotgun", &"gun_rewind"]
		assert_eq(AttackSlots.category(w, code), AttackSlots.SECONDARY if secondary else 0)
	for row in w.slot_table.form_ids.size():
		if row > 0:
			assert_true(BuildSlots.take(w, w.slot_table.form_cards[row]))
		assert_eq(AttackSlots.form_id(w), w.slot_table.form_ids[row])
		for id in CARDS:
			var code := W.item(w, id)
			assert_true(ItemPool.usable(w, code))
			for rank in range(1, 4):
				assert_true(CardLevels.set_level(w, code, rank))
				assert_eq(KeeperWandCards.rank(w, id), rank)
				assert_eq(
					Modifiers.bolt(w).get(id), rank, "%s on %s" % [id, AttackSlots.form_id(w)]
				)
	assert_eq(w.mod_slots.size(), 6)
	var restored := World.from_snapshot(w.to_snapshot(), _world())
	assert_not_null(restored)
	if restored != null:
		assert_eq(Wand.read(restored), Wand.read(w))
		for id in CARDS:
			assert_eq(KeeperWandCards.rank(restored, id), 3)


func test_third_secondary_requires_a_swap_and_free_cards_cannot_pay_for_it() -> void:
	var w := _world()
	for id: StringName in [&"gun_shotgun", &"gun_expansion", &"gun_rewind"]:
		assert_true(BuildSlots.take(w, W.item(w, id)))
	var split := W.item(w, &"split_shot")
	assert_true(BuildSlots.needs_swap(w, split))
	assert_eq(AttackSlots.choices(w, split), PackedInt32Array([0, 2]))
	assert_false(BuildSlots.take(w, split, 1))
	assert_true(BuildSlots.take(w, split, 0))
	assert_eq(KeeperWandCards.rank(w, &"gun_shotgun"), 0)
	assert_eq(KeeperWandCards.rank(w, &"gun_rewind"), 1)
	w.boss_fight.fl_tk_code.append(W.item(w, &"gun_rewind"))
	assert_eq(KeeperWandCards.rank(w, &"gun_rewind"), 0)


func test_keeper_only_offers_and_legacy_blocks() -> void:
	var w := _world()
	var blade := _world(&"blade")
	for id in CARDS:
		var code := W.item(w, id)
		assert_has(ItemPool.available(w), code)
		assert_false(ItemPool.usable(blade, code))
		assert_false(AttackSlots.compiles(blade, code))
		assert_true(BuildSlots.take(w, code))
	assert_true(BuildSlots.take(w, W.item(w, &"gun_void")))
	assert_false(ItemPool.usable(w, W.item(w, &"gun_echo")))
	assert_true(AttackSlots.compiles(w, W.item(w, &"gun_echo")))
	assert_false(AttackSlots.compiles(w, W.item(w, &"gun_pierce")))
	assert_false(ItemPool.usable(w, W.item(w, &"gun_spiral")))


func test_overlevels_cap_and_do_not_also_multiply_weapon_damage() -> void:
	var w := _world()
	w.loop = 2
	var fourth := [[8696], [8696], [19200, 5500], [11725], [9200, 17500]]
	for i in CARDS.size():
		var id := CARDS[i]
		var code := W.item(w, id)
		assert_true(BuildSlots.take(w, code))
		assert_true(CardLevels.set_level(w, code, 3))
		assert_eq(CardForecast.of(w, code)["percent_bp"], fourth[i])
		assert_true(CardLevels.level_up(w, code))
		assert_eq(KeeperWandCards.rank(w, id), 3)
		assert_eq(KeeperWandCards.multiplier(w, id), 1150)
		assert_false(CardLevels.can_take(w, code))
	assert_eq(CardLevels.weapon_overlevel_permille(w), 1000)
	w.loop = 20
	for twin in [false, true]:
		if twin:
			w.constellations.append(Constellations.TWIN_STAR)
		var limits := [7, 7, 4, 6, 4] if twin else [10, 10, 5, 8, 5]
		for i in CARDS.size():
			var code := W.item(w, CARDS[i])
			assert_eq(CardLevels.cap(w, code), limits[i])
			assert_true(CardLevels.set_level(w, code, 4))
			assert_eq(KeeperWandCards.multiplier(w, CARDS[i]), 1300 if twin else 1150)
			assert_true(CardLevels.set_level(w, code, limits[i]))
			assert_false(CardLevels.can_take(w, code, 5))
			assert_false(CardLevels.level_up(w, code))
