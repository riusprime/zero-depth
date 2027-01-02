extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const R := FusionRecipes.Recipe
const LASER := [&"gun_laser", &"storm_core"]
const HEAVY := [&"heavy", &"fissure"]
const LIVE_RAIL := &"fusion_live_rail"
const EARTHBREAKER := &"fusion_earthbreaker"


func test_commit_unlocks_a_real_element_slot_and_preserves_every_other_card() -> void:
	var w := (
		F
		. world(
			&"gun",
			[
				&"gun_twin",
				&"gun_laser",
				&"gun_homing",
				&"storm_core",
				&"frost_core",
				&"gun_echo",
			]
		)
	)
	var a := W.item(w, &"gun_laser")
	var b := W.item(w, &"storm_core")
	var c := W.item(w, &"ember_core")
	assert_true(BuildSlots.full(w))
	assert_true(BuildSlots.needs_swap(w, c))
	assert_true(CardLevels.set_level(w, b, 3))
	Spells.take(w, Spells.SKY_STRIKE)
	var before := w.mod_slots.duplicate()
	var reader := WorldReader.new(w)
	w.step(W.frame(InputFrame.INTERACT))
	assert_true(reader.fusion_open())
	var rows := reader.fusion_recipes()
	assert_eq(rows.size(), 2)
	assert_eq(rows[1].id, &"fusion_afterimage")
	assert_eq(rows[0].id, LIVE_RAIL)
	assert_eq(rows[0].reason, &"")
	assert_eq(rows[0].secondary.level, 3)
	assert_eq(rows[0].pairs, 1)
	assert_eq(rows[0].spells, 1)
	assert_eq(rows[0].slot, &"UI_SLOT_ELEMENT")
	var ticks := w.run_ticks
	F.pick(w, InputFrame.wand_move(0, 3))
	F.pick(w, InputFrame.PICK_CANCEL)
	assert_eq(w.run_ticks, ticks)
	assert_eq(w.mod_slots, before)
	assert_true(w.fusions.is_empty())
	assert_false(reader.fusion_open())
	w.shop.offer = PackedInt32Array([b])
	F.fuse(w, R.LIVE_RAIL)
	assert_false(reader.fusion_open())
	assert_eq(reader.fusion_shrine().result, LIVE_RAIL)
	assert_eq(w.shop.offer[0], a)
	assert_eq(Offers.info(w, a).id, LIVE_RAIL)
	assert_eq(reader.item_id(a), LIVE_RAIL)
	before.remove_at(before.find(b))
	assert_eq(w.mod_slots, before)
	assert_eq(reader.items_owned(), before)
	assert_eq(reader.item_count(), before.size())
	assert_false(CardLevels.can_take(w, b))
	assert_false(Shop.can_apply(w, b))
	assert_false(BuildSlots.take(w, b))
	assert_true(Spells.can_offer(w, Spells.SKY_STRIKE))
	assert_true(Spells.held(w, Spells.SKY_STRIKE))
	assert_true(ElementPairs.on(w, ElementPairs.X5))
	assert_false(BuildSlots.needs_swap(w, c))
	assert_true(BuildSlots.take(w, c))
	assert_true(BuildSlots.full(w))
	assert_eq(AttackSlots.held_of(w, AttackSlots.ELEMENT).size(), 2)
	assert_eq(ElementPairs.mask(w), (1 << ElementPairs.X5) | (1 << ElementPairs.X3) | 1)
	assert_eq(reader.wand().cards[1].fusion.secondary_level, 3)
	F.pick(w, InputFrame.PICK_FUSION_BASE + R.LIVE_RAIL)
	assert_eq(w.fusions.size(), Fusions.STRIDE)
	assert_eq(W.events(w, SimEvent.Kind.PICKUP, LIVE_RAIL).size(), 1)


func test_no_match_wrong_weapon_disabled_item_or_stale_commit_spends_nothing() -> void:
	var w := F.world(&"blade", [])
	w.step(W.frame(InputFrame.INTERACT))
	assert_true(w.forge.open)
	F.pick(w, InputFrame.PICK_FUSION_BASE + R.LIVE_RAIL)
	assert_true(w.forge.open)
	assert_true(w.fusions.is_empty())
	F.pick(w, InputFrame.PICK_CANCEL)
	for id in HEAVY:
		BuildSlots.take(w, W.item(w, id))
	w.step(W.frame(InputFrame.INTERACT))
	w.boss_fight.fl_tk_code.append(W.item(w, &"heavy"))
	F.pick(w, InputFrame.PICK_FUSION_BASE + R.EARTHBREAKER)
	assert_true(w.fusions.is_empty())
	assert_eq(w.forge.used_tick, -1)
	w.boss_fight.fl_tk_code.clear()
	F.pick(w, InputFrame.PICK_FUSION_BASE + R.EARTHBREAKER)
	assert_eq(w.mod_slots.size(), 1)
	assert_eq(w.forge.result, R.EARTHBREAKER)
	assert_true(BuildSlots.take(w, W.item(w, &"wide_arc")))
	assert_eq(w.mod_slots.size(), 2)


func test_can_reorder_before_fusing_but_not_steal_a_trigger_payload() -> void:
	var w := F.world(&"gun", [&"gun_laser", &"gun_echo", &"storm_core"])
	var op := ModifierOp.new()
	op.op = ModifierOp.Op.TRIGGER
	op.trigger = AttackSpec.Trigger.ON_HIT
	var code := W.item(w, &"gun_echo")
	w.item_tables[code].modifiers = [WandLab.mod(&"test_cut", [], [op])]
	F.fuse(w, R.LIVE_RAIL)
	assert_true(w.fusions.is_empty())
	var rail := FusionShrine.recipes(w).filter(
		func(row: Dictionary) -> bool: return row.id == LIVE_RAIL
	)
	assert_eq(rail.size(), 1)
	assert_eq(rail[0].reason, &"FUSION_REORDER")
	F.pick(w, InputFrame.PICK_CANCEL)
	F.pick(w, InputFrame.wand_move(2, 1))
	F.fuse(w, R.LIVE_RAIL)
	assert_eq(w.mod_slots, PackedInt32Array([W.item(w, &"gun_laser"), code]))
	assert_eq(Wand.read(w).cuts, PackedInt32Array([1]))


func test_upgrades_keep_ingredients_and_form_swap_loses_exactly_the_result() -> void:
	var w := F.world(&"gun", LASER)
	var a := W.item(w, &"gun_laser")
	var b := W.item(w, &"storm_core")
	var wave := W.item(w, &"gun_wave")
	F.fuse(w, R.LIVE_RAIL)
	assert_eq(CardForecast.of(w, a).new, 2)
	assert_true(BuildSlots.take(w, a))
	assert_eq(BuildSlots.level_at(w, 0), 2)
	assert_eq(Offers.info(w, a).fusion.upgrades, 1)
	assert_eq(Offers.info(w, a).fusion.level, 2)
	assert_eq(Offers.info(w, a).held_level, 2)
	assert_eq(Offers.info(w, a).level, 3)
	assert_eq(CardLevels.level_after(w, a), 3)
	assert_eq(CardLevels.level_after(w, b), 1)
	assert_eq(CardLevels.offer_cap(w, b), 0)
	assert_false(CardLevels.can_take(w, a, 2))
	assert_true(CardLevels.can_take(w, a, 3))
	assert_eq(Offers.info(w, a).fusion.gain_key, &"FUSION_LIVE_RAIL_UP")
	assert_eq(CardLevels.level(w, a), 1)
	assert_eq(CardLevels.level(w, b), 1)
	assert_eq(Offers.info(w, wave).replaces, a)
	assert_true(BuildSlots.take(w, wave))
	assert_eq(w.mod_slots, PackedInt32Array([wave]))
	assert_false(w.items_owned.has(b))
	assert_false(w.items_owned.has(a))
	assert_false(Spells.can_offer(w, Spells.SKY_STRIKE))
	assert_true(w.fusions.is_empty())


func test_live_rail_timing_damage_and_wall_clipping() -> void:
	var w := (
		F
		. world(
			&"gun",
			LASER,
			[
				[Vector2(4, 1), 5000],
				[Vector2(4, -1.5), 5000],
				[Vector2(7, 0), 5000],
			]
		)
	)
	w.set_walls([Obb.make(Vector2(5, 0), Vector2(0.1, 3), 0)])
	F.fuse(w, R.LIVE_RAIL)
	assert_eq(Modifiers.bolt(w).period_ticks, 108)
	assert_eq(Modifiers.bolt(w).beam_permille, 600)
	W.run(w, 1, 0, W.S)
	var rails := F.marks(w, &"rail")
	assert_eq(rails.size(), 1)
	if rails.is_empty():
		return
	assert_lt(rails[0].b.x, 5.0)
	W.run(w, 107, 0, W.S)
	assert_eq(W.damage(w, LIVE_RAIL).size(), 0)
	W.run(w, 1, 0, W.S)
	assert_eq(W.targets(W.damage(w, LIVE_RAIL)), [w.actors.ids[1], w.actors.ids[2]])
	assert_eq(F.marks(w, &"rail").size(), 1)
	W.run(w, 119)
	assert_eq(F.marks(w, &"rail").size(), 1)
	W.run(w, 1)
	assert_true(w.forge.marks.is_empty())


func test_twin_lays_a_rail_per_lane_and_snapshot_replays_the_same_cast() -> void:
	var ids := [&"gun_laser", &"storm_core", &"gun_twin", &"gun_homing"]
	var enemies := [[Vector2(4, 1), 5000], [Vector2(4, -1), 5000]]
	var w := F.world(&"gun", ids, enemies)
	F.fuse(w, R.LIVE_RAIL)
	W.run(w, 1, 0, W.S)
	assert_eq(F.marks(w, &"rail").size(), 2)
	assert_true(W.damage(w, LIVE_RAIL).is_empty())
	var errors := PackedStringArray()
	var save := WorldSnapshot.take(w, errors)
	assert_eq(errors, PackedStringArray())
	var other := F.world(&"gun", ids, enemies)
	assert_eq(WorldSnapshot.apply(other, save), "")
	W.run(w, 108, 0, W.S)
	W.run(other, 108, 0, W.S)
	assert_eq(other.state_hash(), w.state_hash())
	assert_false(W.damage(w, LIVE_RAIL).is_empty())
	var carried := F.world(&"gun", [])
	RunCarry.apply(carried, RunCarry.take(w, 0))
	assert_eq(carried.mod_slots, w.mod_slots)
	assert_eq(carried.fusions, w.fusions)
	assert_true(carried.forge.marks.is_empty())
	assert_eq(Modifiers.bolt(carried).period_ticks, 108)


func test_crossed_cracks_repeat_once_only_and_ignore_echoes() -> void:
	var w := F.world(&"blade", HEAVY)
	F.fuse(w, R.EARTHBREAKER)
	PlayerKit.swing_arc(w, 0, 10, w.take_root(), &"", 0)
	PlayerKit.swing_arc(w, 0, 10, w.take_root(), ItemEffects.EFFECT_TWIN_ARC, 0)
	assert_eq(F.marks(w, &"crack").size(), 1)
	w.actors.set_pos(0, Vector2(2, -2))
	PlayerKit.swing_arc(w, 1024, 10, w.take_root(), &"", 1)
	assert_eq(F.marks(w, &"crack").size(), 2)
	assert_true(W.damage(w, EARTHBREAKER).is_empty())
	# Enter the crossing after the two swings, outside their native Blade knockback.
	w.add_dummy(Vector2(2, 0), 0.35, 5000)
	w.actors.set_pos(0, Vector2(4, -2))
	PlayerKit.swing_arc(w, 0, 10, w.take_root(), &"", w.player.combo.size() - 1)
	assert_eq(W.damage(w, EARTHBREAKER).size(), 2)
	W.run(w, FusionCombat.AFTERSHOCK - 1)
	assert_eq(W.damage(w, EARTHBREAKER).size(), 2)
	W.run(w, 1)
	assert_eq(W.damage(w, EARTHBREAKER).size(), 4)
	W.run(w, 22)
	assert_eq(W.damage(w, EARTHBREAKER).size(), 4)
	assert_true(w.forge.marks.is_empty())


func test_aftershock_hits_only_bodies_still_in_the_crack() -> void:
	var w := F.world(&"blade", HEAVY)
	F.fuse(w, R.EARTHBREAKER)
	PlayerKit.swing_arc(w, 0, 10, w.take_root(), &"", 0)
	w.actors.set_pos(0, Vector2(2, -2))
	PlayerKit.swing_arc(w, 1024, 10, w.take_root(), &"", 1)
	w.add_dummy(Vector2(2, 0), 0.35, 5000)
	w.actors.set_pos(0, Vector2(4, -2))
	PlayerKit.swing_arc(w, 0, 10, w.take_root(), &"", w.player.combo.size() - 1)
	assert_eq(W.damage(w, EARTHBREAKER).size(), 2)
	w.actors.set_pos(1, Vector2(2, 1.5))
	W.run(w, FusionCombat.AFTERSHOCK)
	assert_eq(W.damage(w, EARTHBREAKER).size(), 3)


func test_opposite_beams_with_only_a_shared_muzzle_keep_both_rails_charged() -> void:
	var w := F.world(&"gun", LASER, [[Vector2(3, 1), 5000]])
	F.fuse(w, R.LIVE_RAIL)
	var old := w.forge.add(R.LIVE_RAIL, &"rail", Vector2.ZERO, Vector2(4, 0), 120, 25, 2.25)
	old.points = PackedVector2Array([old.a, old.b])
	var rays: Array[Dictionary] = [
		{"kind": LaserMods.K_MAIN, "lane": 0, "from": Vector2.ZERO, "to": Vector2(-4, 0)}
	]
	LiveRail.cast(w, Modifiers.bolt(w), rays, 45)
	assert_eq(F.marks(w, &"rail").size(), 2)
	assert_true(W.damage(w, LIVE_RAIL).is_empty())
	rays[0].from = Vector2(2, -2)
	rays[0].to = Vector2(2, 2)
	LiveRail.cast(w, Modifiers.bolt(w), rays, 45)
	assert_eq(W.damage(w, LIVE_RAIL).size(), 1)
	assert_eq(F.marks(w, &"rail").size(), 2)


func test_reserved_partner_codes_are_changed_per_offer_with_their_own_jackpots() -> void:
	var w := F.world(&"gun", LASER)
	var a := W.item(w, &"gun_laser")
	var b := W.item(w, &"storm_core")
	for id in [21, 22, 23]:
		w.rewards.add(id, Vector2(8, 8), 0, 100)
	w.rewards.set_offer(0, PackedInt32Array([a, b]))
	w.rewards.set_offer(1, PackedInt32Array([b]))
	w.rewards.set_offer(2, PackedInt32Array([b]))
	w.loot_jackpots = PackedInt32Array([21, b, 22, b, 777, b])
	w.ev.add(81, Vector2(8, 8), 1, 0)
	w.ev.add(82, Vector2(9, 9), 2, 0)
	w.ev.roll_card[0] = a
	w.ev.roll_card[Events.MAX_CHOICES] = b
	w.shop.offer = PackedInt32Array([a, ShopState.SOLD, b])
	w.cores.add(99, b, false)
	w.add_pickup(b, Vector2(9, 9))
	var coins := w.shards
	F.fuse(w, R.LIVE_RAIL)
	assert_eq(w.shards, coins)
	var alt := w.rewards.offer_of(0)[1]
	assert_ne(alt, a)
	assert_ne(alt, b)
	assert_true(ItemPool.usable(w, alt))
	assert_eq(w.rewards.offer_of(1), PackedInt32Array([a]))
	assert_eq(w.rewards.offer_of(2), PackedInt32Array([a]))
	assert_eq(w.loot_jackpots, PackedInt32Array([21, alt, 22, a, 777, b]))
	assert_eq(w.ev.roll_card[Events.MAX_CHOICES], a)
	assert_eq(w.cores.card[0], a)
	assert_eq(w.pickups.item[0], a)
	assert_eq(w.shop.offer[1], ShopState.SOLD)
	assert_ne(w.shop.offer[2], a)
	assert_ne(w.shop.offer[2], b)
	assert_eq(w.rewards.price[0], 100)


func test_snapshot_during_preview_keeps_the_pair_and_can_still_cancel() -> void:
	var w := F.world(&"gun", LASER)
	w.step(W.frame(InputFrame.INTERACT))
	var snapshot := WorldSnapshot.take(w)
	var old := F.world(&"gun", LASER)
	assert_eq(WorldSnapshot.apply(old, snapshot), "")
	assert_eq(old.state_hash(), w.state_hash())
	assert_true(old.forge.open)
	assert_true(old.fusions.is_empty())
	F.pick(old, InputFrame.PICK_CANCEL)
	assert_eq(old.mod_slots, w.mod_slots)
	assert_eq(old.forge.used_tick, -1)
	F.fuse(old, R.LIVE_RAIL)
	assert_eq(old.fusions.size(), Fusions.STRIDE)
	assert_eq(old.mod_slots.size(), 1)


func test_all_shipped_pairs_resolve_with_either_ingredient_first() -> void:
	var ids := {}
	for k in FusionRecipes.ROWS.size():
		var pair := [FusionRecipes.secondary(k), FusionRecipes.primary(k)]
		assert_false(ids.has(FusionRecipes.id(k)))
		ids[FusionRecipes.id(k)] = true
		for pass_index in 2:
			if pass_index == 1:
				pair.reverse()
			var w := F.world(&"gun" if FusionRecipes.gun(k) else &"blade", pair)
			var rows := FusionShrine.recipes(w)
			assert_eq(rows[0].reason, &"", "recipe %d" % k)
			assert_eq(rows[0].recipe, k)
			F.fuse(w, k)
			assert_eq(w.mod_slots.size(), 1)
			assert_eq(w.forge.result, k)
			var a := W.item(w, FusionRecipes.primary(k))
			var b := W.item(w, FusionRecipes.secondary(k))
			assert_eq(w.mod_slots[0], a)
			assert_false(ItemPool.available(w).has(b))
			assert_eq(Offers.info(w, a).id, FusionRecipes.id(k))
			assert_true(BuildSlots.take(w, a))
			assert_eq(BuildSlots.level_at(w, 0), 2)
			assert_eq(CardLevels.level(w, b), 1)
			var w2 := F.world(&"gun" if FusionRecipes.gun(k) else &"blade", [])
			w2.loop = 2
			RunCarry.apply(w2, RunCarry.take(w, 0))
			assert_eq(w2.fusions, w.fusions)
			assert_eq(w2.mod_slots, w.mod_slots)
			assert_true(w2.forge.marks.is_empty())
