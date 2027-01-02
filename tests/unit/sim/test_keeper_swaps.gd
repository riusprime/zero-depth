extends GutTest

const Roster := preload("res://src/app/character_trial/roster.gd")
const W := preload("res://tests/support/mx4_world.gd")


func test_personal_card_indices_survive_continue_from_before_keeper_additions() -> void:
	# Rebuild the previous catalogue in isolation. Never mutate SharedContent.
	var old := ContentRepository.load_all()
	for id in KeeperWandCards.IDS:
		old.by_category.items.erase(String(id))
		old.by_category.modifiers.erase(String(id))
	for hero in Roster.IDS:
		var plan := FloorPlan.new_run(RunSaver.RUN_ID, 4404, hero, true)
		plan.repo = old
		plan.build()
		assert_eq(plan.err, "")
		var w := plan.world as Roster.Hero
		var part := w.card_base + Roster.FORMS
		for code in [w.card_base, part, part]:
			assert_true(BuildSlots.take(w, code))
		w.refresh_forms()
		var save := RunSaver.payload_of(w, plan.run, plan.stage_seed, PackedByteArray())
		var back := FloorPlan.continued(RunSaver.RUN_ID, bytes_to_var(var_to_bytes(save)), true)
		back.repo = W.repo()
		back.build()
		assert_eq(back.err, "")
		var loaded := back.world as Roster.Hero
		assert_eq(Wand.read(loaded), Wand.read(w))
		assert_eq(loaded.item_tables[part].id, w.item_tables[part].id)
		assert_eq(CardLevels.level(loaded, part), 2)
		assert_eq(ItemPool.available(loaded), ItemPool.available(w))
		assert_eq(ItemPool.draw(loaded, 6), ItemPool.draw(w, 6))


func test_void_swap_keeps_echo_active_and_disables_pierce_until_orbs() -> void:
	for id in KeeperWandCards.IDS:
		for partner: StringName in [&"gun_echo", &"gun_pierce"]:
			var w := W.world(&"gun")
			w.wand_table = WandCompiler.from_repo(W.repo())
			w.slot_table = WandCompiler.slots(W.repo(), w.item_tables)
			var other := W.item(w, partner)
			assert_true(ItemPool.usable(w, other))
			assert_true(BuildSlots.take(w, other))
			assert_true(BuildSlots.take(w, W.item(w, id)))
			assert_true(BuildSlots.take(w, W.item(w, &"gun_void")))
			assert_false(ItemPool.usable(w, other))
			assert_eq(Wand.read(w).cards[0].form_dead, partner == &"gun_pierce")
			assert_eq(KeeperWandCards.rank(w, id), 1)
			BuildSlots.drop(w, 2)
			assert_true(ItemPool.usable(w, other))
			assert_false(Wand.read(w).cards[0].form_dead)
