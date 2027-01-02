extends GutTest

const W := preload("res://tests/support/mx4_world.gd")
const Screen := preload("res://src/presentation/menus/challenge_menu.gd")
const Draft := preload("res://src/presentation/hud/challenge_panel.gd")
const Signs := preload("res://src/presentation/world_view/challenge_signs.gd")
const SEED := 2239


func _plan(id: StringName, build := &"gun") -> FloorPlan:
	var plan := FloorPlan.of_profile(RunSaver.RUN_ID, SEED, ProfileStore.new(""), true, id)
	plan.build_id = build
	plan.repo = SharedContent.repo()
	plan.build()
	assert_eq(plan.err, "")
	return plan


func _next(current: FloorPlan) -> FloorPlan:
	current.run.finish_floor(current.world)
	var plan := FloorPlan.next_floor(current.run, current.run_biomes, {}, true)
	plan.repo = current.repo
	plan.build()
	assert_eq(plan.err, "")
	return plan


func _resume(plan: FloorPlan) -> World:
	var payload := RunSaver.payload_of(plan.world, plan.run, SEED, PackedByteArray())
	assert_true(RunSaver.is_usable(payload))
	var saved := FloorPlan.continued(RunSaver.RUN_ID, payload, true)
	saved.repo = plan.repo
	saved.build()
	assert_eq(saved.err, "")
	if saved.world != null:
		assert_eq(saved.world.state_hash(), plan.world.state_hash(), String(plan.run.challenge_id))
	return saved.world


func _answer(w: World, value: int) -> void:
	var f := InputFrame.new()
	f.pick = value
	w.step(f)


func _hit(w: World, target: int, n: int, root := -1) -> int:
	var id := w.actors.ids[0]
	if root < 0:
		root = w.take_root()
	return Damage.hit(w, target, n, id, id, root, 0, w.player_pos(), w.actors.pos(target))


func test_roster_focus_and_every_contract_resumes() -> void:
	assert_eq(ChallengeRules.IDS.size(), 12)
	var seen := {}
	var screen := Screen.new(ChallengeRules.IDS, true, [])
	add_child_autofree(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	screen.focus_first()
	assert_eq(get_viewport().gui_get_focus_owner().name, &"overdrive")
	for id in ChallengeRules.IDS:
		assert_false(seen.has(id))
		seen[id] = true
		var b := screen.find_child(String(id), true, false) as Button
		assert_not_null(b)
		b.grab_focus()
		assert_eq(screen._title.text, "CHALLENGE_" + String(id).to_upper())
		assert_not_null(screen._crest.texture)
		var plan := _plan(id)
		assert_eq(plan.world.challenge_id, id)
		_resume(plan)
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll := screen.find_child("Contracts", true, false) as ScrollContainer
	assert_gt(scroll.scroll_vertical, 0)
	assert_lt(screen.slab.size.y, 1081.0)


func test_overdrive_excludes_alternate_forms_from_all_four_heroes() -> void:
	for hero: StringName in [&"gun", &"blade", &"summoner", &"engineer"]:
		var plan := _plan(&"overdrive", hero)
		var w := plan.world
		var count := 0
		for i in w.item_tables.size():
			if ChallengeRules.is_form(w, i):
				assert_false(ItemPool.usable(w, i))
				assert_false(BuildSlots.take(w, i))
				count += 1
		assert_gt(count, 0)
		assert_gt(ItemPool.available(w).size(), 0)
		assert_eq(w.mod_slots.size(), 0)
	var old := W.world(&"gun", [&"gun_laser", &"gun_twin"])
	old.challenge_id = &"overdrive"
	ChallengeLoadout.basic_only(old)
	assert_false(old.items_owned.has(W.item(old, &"gun_laser")))
	assert_true(old.items_owned.has(W.item(old, &"gun_twin")))


func test_three_slots_reserve_the_form_and_offer_passive_replacements() -> void:
	var w := _plan(&"three_of_a_kind").world
	w.boss_flow.arrive_left = 0
	for id in [&"gun_twin", &"gun_big_shot", &"ember_core"]:
		assert_true(BuildSlots.take(w, W.item(w, id)))
	assert_true(BuildSlots.full(w))
	var form := W.item(w, &"gun_laser")
	assert_true(BuildSlots.take(w, form))
	assert_eq(Wand.slots(w), 4)
	var other := W.item(w, &"frost_core")
	assert_true(BuildSlots.needs_swap(w, other))
	assert_false(BuildSlots.can_replace(w, other, w.mod_slots.find(form)))
	assert_false(BuildSlots.take(w, other))
	assert_true(BuildSlots.take(w, other, 2))
	for k in [RunPowers.Kind.BELL, RunPowers.Kind.SENTENCE, RunPowers.Kind.FLEET]:
		assert_true(RunPowers.take(w, k))
	assert_true(RunPowers.take(w, RunPowers.Kind.BELL))
	var incoming := Offers.power_code(RunPowers.Kind.VALVE)
	Offers.apply(w, incoming)
	var reader := WorldReader.new(w)
	assert_true(reader.challenge_swap())
	assert_eq(reader.challenge_choices().size(), 3)
	var panel := Draft.new()
	add_child_autofree(panel)
	panel.sync(reader)
	assert_true(panel.is_open())
	_answer(w, InputFrame.PICK_SWAP_BASE + 1)
	assert_eq(RunPowers.copies(w, RunPowers.Kind.VALVE), 1)
	assert_eq(RunPowers.copies(w, RunPowers.Kind.BELL), 2)
	assert_eq(RunPowers.copies(w, RunPowers.Kind.SENTENCE), 0)
	assert_false(reader.challenge_swap())


func test_close_quarters_guard_crest_and_stillwater() -> void:
	var w := W.world(
		&"gun", [], [[Vector2(2, 0), 2000], [Vector2(5, 0), 2000], [Vector2(9, 0), 2000]]
	)
	w.challenge_id = &"close_quarters"
	assert_eq(_hit(w, 1, 100), 160)
	assert_eq(_hit(w, 2, 100), 100)
	assert_eq(_hit(w, 3, 100), 55)
	var signs := Signs.new()
	add_child_autofree(signs)
	var reader := WorldReader.new(w)
	signs.sync(reader, SimPlane.to_3d)
	assert_true(signs.visible)
	w.challenge_id = &"kings_guard"
	ChallengeCombat.advance(w)
	assert_eq(int(reader.challenge_signs()["actor"]), w.actors.ids[1])
	signs.sync(reader, SimPlane.to_3d)
	assert_eq(_hit(w, 2, 100), 50)
	assert_eq(_hit(w, 3, 100), 100)
	_hit(w, 1, 9999)
	assert_gt(w.actors.frozen_t[2], 0)
	assert_eq(w.actors.frozen_t[3], 0)
	assert_eq(_hit(w, 2, 100), 100)
	w.challenge_id = &"stillwater"
	w.challenge_combat.clear()
	for i in ChallengeCombat.CHARGE_TICKS:
		ChallengeCombat.advance(w)
	signs.sync(reader, SimPlane.to_3d)
	var root := w.take_root()
	assert_eq(_hit(w, 2, 100, root), 250)
	assert_eq(_hit(w, 3, 100, root), 250)
	assert_eq(_hit(w, 3, 100), 75)
	for i in ChallengeCombat.CHARGE_TICKS:
		ChallengeCombat.advance(w)
	w.move_intent = Vector2i.RIGHT
	ChallengeCombat.advance(w)
	assert_eq(AttackRate.auto_rate(w), 2000)
	for i in ChallengeCombat.BURST_TICKS:
		ChallengeCombat.advance(w)
	assert_eq(AttackRate.auto_rate(w), 1000)
	var boss := W.world(&"gun", [], [[Vector2(2, 0), 1000]])
	boss.actors.kinds[1] = ActorStore.Kind.CLOCKWORK_JUDGE
	boss.challenge_id = &"kings_guard"
	ChallengeCombat.advance(boss)
	assert_eq(ChallengeCombat.damage(boss, 1, 120, 1, 0), 60)
	assert_eq(ChallengeCombat.damage(boss, 1, 120, 2, 0), 80)
	ChallengeCombat.advance(boss)
	assert_eq(ChallengeCombat.damage(boss, 1, 120, 3, 0), 120)


func test_borrowed_power_is_temporary_but_later_investment_is_permanent() -> void:
	var p := _plan(&"borrowed_power")
	var w := p.world
	assert_eq(w.challenge_offer.size(), 3)
	var k := Offers.power_of(w.challenge_offer[0])
	var arrival := w.boss_flow.arrive_left
	_answer(w, 1)
	assert_gt(arrival, 0)
	assert_eq(RunPowers.copies(w, k), 0, "No invisible pick during arrival")
	w.boss_flow.arrive_left = 0
	_answer(w, InputFrame.PICK_CANCEL)
	assert_eq(w.challenge_offer.size(), 3)
	var panel := Draft.new()
	add_child_autofree(panel)
	panel.sync(WorldReader.new(w))
	assert_true(panel.is_open())
	_answer(w, 1)
	assert_eq(RunPowers.copies(w, k), 3)
	RunPowers.take(w, k)
	_resume(p)
	var next := _next(p)
	assert_eq(RunPowers.copies(next.world, k), 1)
	assert_false(next.world.challenge_offer.has(Offers.power_code(k)))
	assert_gt(next.world.challenge_offer.size(), 0)


func test_black_ribbon_keeps_only_the_boon_of_the_selected_curse() -> void:
	var p := _plan(&"black_ribbon")
	var w := p.world
	w.boss_flow.arrive_left = 0
	assert_eq(w.challenge_offer.size(), 2)
	var panel := Draft.new()
	add_child_autofree(panel)
	panel.sync(WorldReader.new(w))
	assert_true(panel.is_open())
	var c := Offers.curse_of(w.challenge_offer[0])
	var t := w.ev.curses[c]
	assert_ne(t.effect, Curses.Effect.NO_DASH)
	_answer(w, 1)
	assert_true(w.curses_owned.has(c))
	assert_eq(Curses.total(w, t.up_effect), t.up_amount)
	var n := _next(p)
	assert_false(n.world.curses_owned.has(c))
	assert_eq(Curses.total(n.world, t.effect), 0)
	assert_eq(Curses.total(n.world, t.up_effect), t.up_amount)
	assert_eq(n.world.challenge_offer.size(), 2)
	_resume(n)


func test_glass_upgrades_then_decays_only_on_a_fresh_floor() -> void:
	var p := _plan(&"glass_arsenal")
	var w := p.world
	var card := W.item(w, &"ember_core")
	assert_true(BuildSlots.take(w, card))
	assert_eq(CardLevels.level_after(w, card), 3)
	assert_true(BuildSlots.take(w, card))
	var blink := Abilities.index_of_kind(w, AbilityTable.Kind.BLINK)
	for i in 2:
		Abilities.grant(w, blink)
		Spells.take(w, Spells.FAULT_LINE)
		RunPowers.take(w, RunPowers.Kind.BELL)
	assert_eq(RunPowers.copies(w, RunPowers.Kind.BELL), 3)
	assert_eq(Abilities.level_of(w, blink), 3)
	assert_eq(Spells.level(w, Spells.FAULT_LINE), 3)
	var n := _next(p)
	var saved := _resume(n)
	assert_eq(CardLevels.level(saved, card), 2)
	assert_eq(RunPowers.copies(saved, RunPowers.Kind.BELL), 2)
	assert_eq(Abilities.level_of(saved, blink), 2)
	assert_eq(Spells.level(saved, Spells.FAULT_LINE), 2)
	ChallengeRules.enter(n.world, true)
	assert_eq(CardLevels.level(n.world, card), 2)


func test_inheritance_preview_and_result_agree_through_saves() -> void:
	var p := _plan(&"inheritance")
	assert_eq(ChallengeRules.powers(p.world).size(), 2)
	for k in [
		RunPowers.Kind.BELL, RunPowers.Kind.SENTENCE, RunPowers.Kind.FLEET, RunPowers.Kind.VALVE
	]:
		RunPowers.take(p.world, k)
	var n := _next(p)
	var w := n.world
	w.boss_flow.arrive_left = 0
	assert_gt(w.challenge_offer.size(), 3)
	var reader := WorldReader.new(w)
	var before := w.state_hash()
	var keep := Offers.power_of(w.challenge_offer[0])
	var expected := ChallengeLoadout.draft(w, keep)
	assert_eq(
		reader.challenge_draft(w.challenge_offer[0]).size(), ChallengeRules.powers(w).size() - 1
	)
	var panel := Draft.new()
	add_child_autofree(panel)
	panel.sync(reader)
	assert_eq(panel.offer()[2], -1)
	panel._send(3)
	assert_eq(panel.offer()[0], w.challenge_offer[2])
	assert_eq(w.state_hash(), before, "Preview is read-only")
	var restored := _resume(n)
	_answer(w, 1)
	_answer(restored, 1)
	assert_eq(w.power_counts, expected)
	assert_eq(w.state_hash(), restored.state_hash())


func test_reshuffle_preserves_ranks_and_leaves_the_starting_weapon_intact() -> void:
	var p := _plan(&"reshuffle")
	var w := p.world
	var weapon := w.ability_owned[0]
	var blink := Abilities.index_of_kind(w, AbilityTable.Kind.BLINK)
	Abilities.grant(w, blink)
	Abilities.grant(w, blink)
	for id in [&"gun_laser", &"ember_core", &"gun_twin"]:
		BuildSlots.take(w, W.item(w, id))
	CardLevels.set_level(w, W.item(w, &"ember_core"), 3)
	Spells.take(w, Spells.FAULT_LINE)
	Spells.take(w, Spells.FAULT_LINE)
	RunPowers.take(w, RunPowers.Kind.BELL)
	var n := _next(p)
	var changed := n.world
	assert_eq(changed.ability_owned[0], weapon)
	assert_ne(changed.ability_owned[1], blink)
	assert_eq(changed.ability_levels[1], 2)
	assert_eq(changed.mod_slots.size(), 3)
	assert_ne(changed.mod_slots, w.mod_slots)
	assert_eq(BuildSlots.level_at(changed, 1), 3)
	assert_ne(changed.spell_slots[0], Spells.FAULT_LINE)
	assert_eq(changed.spell_levels[0], 2)
	assert_eq(ChallengeRules.powers(changed).size(), 1)
	assert_ne(changed.power_counts, w.power_counts)
	_resume(n)
