extends GutTest
## Derived reads must respond to a change made during combat as well as a new floor.

const Hero := preload("res://src/app/character_trial/hero_world.gd")


func _hero():
	var w := Hero.new(14, PlayerTable.starting_values())
	w.card_base = 0
	var tables: Array[ItemTable] = []
	for i in 9:
		var t := ItemTable.new()
		t.tags = PackedStringArray(["wand"])
		tables.append(t)
	tables[7].mark_radius_m = 4
	tables[8].mark_radius_m = 6
	w.set_item_tables(tables)
	w.items_owned = PackedInt32Array([0, 6, 7, 8])
	w.mod_slots = PackedInt32Array([0, 6, 7])
	w.card_levels.resize(9)
	w.card_levels.fill(1)
	w.refresh_forms(true)
	return w


func test_forms_reuse_the_same_read_and_invalidate_on_live_inputs() -> void:
	var w = _hero()
	var was: Dictionary = w.step_cache[&"forms"]
	w.refresh_forms()
	assert_same(was, w.step_cache[&"forms"])
	assert_eq(w.cached_row, PackedInt32Array([0, 6, 7]))
	w.card_levels[6] = 3
	w.refresh_forms()
	assert_eq(w.ranks[0], 3)
	w.items_owned.remove_at(1)
	w.refresh_forms()
	assert_eq(w.ranks[0], 1, "an unowned slot's card reads as level one")
	w.boss_fight.fl_tk_code.append(7)
	w.refresh_forms()
	assert_eq(w.cached_row, PackedInt32Array([0, 6]))
	w.boss_fight.fl_tk_code.clear()
	w.mod_slots[2] = 8
	w.refresh_forms()
	assert_eq(w.cached_row, PackedInt32Array([0, 6, 8]))
	w.constellations.append(Constellations.TWIN_STAR)
	w.loop += 1
	w.refresh_forms()
	assert_eq(w.rank_key[0], 1)
	assert_eq(w.rank_key[1], w.loop)
	was = w.step_cache[&"forms"]
	w.refresh_forms(true)
	assert_false(is_same(was, w.step_cache[&"forms"]), "a forced read replaces the cached values")


func test_marks_follow_ownership_order_stolen_cards_and_table_rebuild() -> void:
	var w = _hero()
	assert_eq(StressMarks.card(w), 7)
	w.items_owned.reverse()
	assert_eq(StressMarks.card(w), 8)
	w.boss_fight.fl_tk_code.append(8)
	assert_eq(StressMarks.card(w), 7)
	w.item_tables[7].mark_radius_m = 0
	w.set_item_tables(w.item_tables)
	assert_eq(StressMarks.card(w), -1)
	w.boss_fight.fl_tk_code.clear()
	assert_eq(StressMarks.card(w), 8)
	w.items_owned.clear()
	assert_eq(StressMarks.card(w), -1)


func test_pickup_filter_preserves_late_ties_and_collection_sequence() -> void:
	var w := World.new(7, PlayerTable.starting_values())
	var api := NativeWorld.make()
	var xs := PackedFloat32Array([3, -3, 5, 6])
	var ys := PackedFloat32Array([4, -4, 9, 8])
	assert_false(api.pickup_possible(xs, ys, Vector2.ZERO, 2.0))
	assert_true(api.pickup_possible(xs, ys, Vector2.ZERO, 5.0))
	assert_true(api.pickup_possible(xs, ys, Vector2(3, 4), 0.0))
	assert_true(api.pickup_possible(xs, ys, Vector2.ZERO, 4.0), "allow corner false positives")
	var rng := RngStream.derive(314, "reach")
	for k in 300:
		var at := Vector2(rng.range_int(-100, 100), rng.range_int(-100, 100)) * 0.77
		var point := Vector2(xs[k % 4], ys[k % 4])
		assert_true(api.pickup_possible(xs, ys, at, Kin.length(point - at)))
	w.reward_table.heal_orb_reach_m = 1.0
	w.reward_table.heal_orb_heal_permille = 100
	w.actors.hp[0] = 1
	for point: Vector2 in [Vector2(7, 1), Vector2(-1, 0), Vector2(8, 1), Vector2(1, 0)]:
		HealOrbs.drop(w, point)
		w.shard_drops.add(point, w.orbs.size())
	var last := w.orbs.ids[3]
	var start := w.last_event_seq()
	HealOrbs.advance(w)
	ShardDrops.advance(w)
	var events := w.events_since(start)
	assert_eq(events.size(), 3)
	if events.size() == 3:
		assert_eq(events[0].source_id, last)
		assert_eq(events[1].amount, 2)
		assert_eq(events[2].amount, 4)
	assert_eq(w.shard_drops.amounts, PackedInt32Array([1, 3]))


func test_an_empty_status_pass_still_prunes_the_proc_ledger() -> void:
	var w := World.new(7, PlayerTable.starting_values())
	w.proc_ledger.try_mark(12, 4, 20, w.tick)
	w.tick += ProcLedger.KEEP_TICKS
	Engines.tick_statuses(w)
	assert_eq(w.proc_ledger.size(), 1)
	w.tick += 1
	Engines.tick_statuses(w)
	assert_eq(w.proc_ledger.size(), 0)
