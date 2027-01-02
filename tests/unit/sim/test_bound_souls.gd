extends GutTest

const Lab := preload("res://tests/support/forgotten_lab.gd")


func _fresh(soul: StringName, floor_number := 2) -> FloorPlan:
	var carry := {&"bound_soul": {"id": soul}} if soul != &"" else {}
	var p := Lab.plan(27, floor_number, &"gun", 1, carry, false, false)
	p.world.boss_flow.arrive_left = 0
	return p


func test_fallen_lifts_low_hp_without_negative_damage_and_saves_the_grace() -> void:
	var p := _fresh(&"fallen", 1)
	var w := p.world
	var saver := RunSaver.new(RunSaveStore.new())
	w.actors.hp[0] = 8
	w.actors.max_hp[0] = 100
	w.actors.invuln[0] = 0
	w.step(InputFrame.new())
	saver.begin_floor(w, p.run, p.stage_seed)
	var hp_lost := Damage.hit(w, 0, 500, 91, 91, w.take_root(), 0, w.player_pos(), w.player_pos())
	assert_eq(hp_lost, 0)
	assert_eq(w.damage_taken, 0)
	assert_eq(w.actors.hp[0], 35)
	assert_eq(w.actors.invuln[0], 60)
	assert_true(w.soul.spent)
	assert_eq(w.relic_pulse_tick, -1)
	assert_eq(Damage.tick_dot(w, 0, 500, 91, 91, &"poison"), 0)
	Lab.lethal(w, 0, 92)
	assert_eq(w.actors.hp[0], 35)
	w.step(InputFrame.new())
	assert_true(saver.after_tick(w, p.run, p.stage_seed))
	var restored := Lab.restore(saver.store.read()).world
	assert_eq(restored.state_hash(), w.state_hash())
	assert_true(restored.soul.spent)
	saver.close()
	CombatLab.idle(restored, restored.freeze_ticks + 60)
	Lab.lethal(restored, 0, 91)
	assert_true(restored.player_dead())


func test_city_heart_goes_first_and_dot_can_use_fallen_without_the_ring() -> void:
	var w := _fresh(&"fallen").world
	assert_true(Relics.take(w, Relics.CITY_HEART))
	w.actors.hp[0] = 9
	w.actors.invuln[0] = 0
	var enemy := w.add_dummy(w.player_pos() + Vector2(1.0, 0.0), 0.3, 10000)
	Lab.lethal(w, 0, enemy)
	assert_eq(w.actors.hp[0], 1)
	assert_eq(Relics.spent(w, Relics.CITY_HEART), 1)
	assert_false(w.soul.spent)
	var ring := w.relic_pulse_tick
	var after := w.actors.hp[1]
	w.step(InputFrame.new())
	w.actors.invuln[0] = 0
	Damage.tick_dot(w, 0, 40, enemy, enemy, &"burn")
	assert_true(w.soul.spent)
	assert_eq(w.actors.hp[0], w.actors.max_hp[0] * 35 / 100)
	assert_eq(w.actors.hp[1], after)
	assert_eq(w.relic_pulse_tick, ring)
	assert_false(w.player_dead())


func test_nonlethal_hits_and_practice_floor_never_spend_the_soul() -> void:
	var w := _fresh(&"fallen").world
	w.actors.invuln[0] = 0
	Damage.share(w, 0, 20, 99, w.player_pos(), &"test")
	assert_false(w.soul.spent)
	w.actors.invuln[0] = 0
	w.player_hp_floor = 1
	Lab.lethal(w, 0, 99)
	assert_false(w.soul.spent)
	assert_eq(w.actors.hp[0], 1)


func test_fallen_covers_a_deadline_hit_but_not_the_scripted_end_of_a_lost_defence() -> void:
	for collapse in [false, true]:
		var w := Lab.plan(27, 3, &"gun", 1, {&"bound_soul": {"id": &"fallen"}}).world
		var z := AbyssState.new()
		w.boss_fight.abyss = z
		z.actor_id = 920
		if collapse:
			z.trial = AbyssState.Trial.COLLAPSE
			z.fall_from = w.player_pos()
			z.age = AbyssSiege.FOLD - 1
			AbyssSiege.collapse(w, z)
		else:
			Damage.abyss_timeout(w, z.actor_id, w.actors.hp[0])
		assert_eq(w.player_dead(), collapse)
		assert_eq(w.soul.spent, not collapse)


func test_collector_gathers_once_and_rounds_the_combined_amount_down_on_a_loop() -> void:
	for soul in [&"collector", &""]:
		var p := _fresh(soul, 5)
		var w := p.world
		for amount in [0, 1, 2, 7, 103, 257]:
			w.shards = amount
			var carry := RunCarry.take(w, 600, 500)
			assert_eq(carry.shards, amount * (750 if soul != &"" else 500) / 1000)
			assert_eq(carry.shards + carry[RunCarry.LEFT], amount)
		w.shards = 81
		ShardDrops.drop(w, w.player_pos() + Vector2.RIGHT * 5.0, 8)
		ShardDrops.drop(w, w.player_pos() + Vector2.RIGHT * 3.0, 14)
		w.boss_flow.ascend_choice = Ascension.Choice.LOOP
		var next := Lab.next(p)
		assert_eq(next.err, "")
		assert_eq(next.run.loop, 2)
		assert_eq(next.run.carry[RunCarry.GATHERED], 22)
		assert_eq(ShardDrops.collect_all(w), 0)
		var kept := 77 if soul != &"" else 51
		assert_eq(next.world.shards, kept)
		assert_eq(next.world.shards_left_behind, 103 - kept)
		assert_eq(Lab.resume(next).world.shards, kept)


func test_forsaken_only_halves_the_remaining_deficit_after_ordinary_healing() -> void:
	var w := CombatLab.world()
	w.actors.max_hp[0] = 100
	BoundSoul.bind(w, &"forsaken")
	for hp in [10, 11, 50, 100]:
		w.actors.hp[0] = hp
		var carry := RunCarry.take(w, 600)
		var entry := CombatLab.world()
		RunCarry.apply(entry, carry)
		assert_eq(entry.actors.hp[0], mini(100, hp + 60))
		BoundSoul.recover(entry)
		assert_eq(entry.actors.hp[0], mini(100, 80 + (hp + 1) / 2))
		assert_eq(entry.soul.healed, entry.actors.hp[0] - carry.hp)
	var p := _fresh(&"forsaken", 1)
	p.world.actors.hp[0] = 9
	var next := Lab.next(p)
	assert_gt(next.world.actors.max_hp[0], p.world.actors.max_hp[0])
	var missing := next.world.actors.max_hp[0] - int(next.run.carry.hp)
	assert_eq(next.world.soul.healed, (missing + 1) / 2)
	assert_eq(next.world.actors.hp[0], next.world.actors.max_hp[0] - missing / 2)
	next.world.actors.hp[0] -= 18
	var restored := Lab.resume(next)
	assert_eq(restored.world.state_hash(), next.world.state_hash(), "Continue never heals again")
	var final_plan := _fresh(&"forsaken", 5)
	final_plan.world.actors.hp[0] = 3
	final_plan.world.boss_flow.ascend_choice = Ascension.Choice.ASCENSION
	var final := Lab.next(final_plan)
	assert_true(final.run.final_fight)
	assert_eq(final.world.soul.healed, 0)


func test_devourer_paid_once_without_vendor_at_full_level_and_receipt_saved() -> void:
	var p := Lab.plan(27)
	var w := p.world
	Lab.duel(w)
	Lab.finish(w)
	CombatLab.idle(w, ForgottenState.REVEAL_TICKS)
	var reader := WorldReader.new(w)
	assert_eq(reader.bound_soul().id, &"devourer")
	assert_false(Shop.present(w))
	assert_eq(SoulDevour.reason(w, -1), &"DEVOUR_EMPTY")
	var split := FusionRecipes.code(w, &"split_shot")
	w.add_item(split)
	CardLevels.set_level(w, split, 2)
	var slot := w.mod_slots.find(split)
	var before := w.state_hash()
	var q := reader.devour_quote(split, slot)
	assert_eq(q.reason, &"")
	assert_eq(q.level, 2)
	assert_eq(w.state_hash(), before, "preview and cancel are free")
	var value := Shop.price(w, split) / 2
	assert_eq(q.credit, value)
	var wallet := w.shards
	var saver := RunSaver.new(RunSaveStore.new())
	saver.begin_floor(w, p.run, p.stage_seed)
	var frame := InputFrame.new()
	frame.pick = q.pick
	w.step(frame)
	assert_true(saver.after_tick(w, p.run, p.stage_seed))
	assert_eq(w.shards, wallet + value)
	assert_eq(w.soul.credit, value)
	assert_false(w.mod_slots.has(split))
	assert_false(w.items_owned.has(split))
	assert_false(reader.bound_soul().ready)
	var saved := Lab.restore(saver.store.read()).world
	assert_eq(saved.state_hash(), w.state_hash())
	assert_eq(saved.shards, wallet + value)
	saver.close()
	w.step(frame)
	assert_eq(w.shards, wallet + value)
	w.add_item(split)
	assert_eq(CardLevels.level(w, split), 1)
	assert_eq(SoulDevour.reason(w, split), &"DEVOUR_SPENT")
	var next := Lab.next(p)
	assert_true(WorldReader.new(next.world).bound_soul().ready)
	assert_false(Shop.present(next.world))
	next.world.boss_flow.arrive_left = 0
	assert_false(SoulDevour.consume(next.world, frame.pick), "different floor")
	assert_eq(SoulDevour.reason(next.world, split), &"")


func test_devourer_declines_pending_combat_stale_and_fused_choices_atomically() -> void:
	var w := _fresh(&"devourer").world
	var a := FusionRecipes.code(w, &"gun_laser")
	var b := FusionRecipes.code(w, &"storm_core")
	var c := FusionRecipes.code(w, &"split_shot")
	for code in [a, b, c]:
		w.add_item(code)
	assert_eq(SoulDevour.reason(w, a), &"DEVOUR_PROTECTED")
	var q := SoulDevour.quote(w, c, w.mod_slots.find(c))
	assert_eq(q.reason, &"")
	var total := w.shards
	w.swap_code = a
	assert_false(SoulDevour.consume(w, q.pick))
	w.swap_code = -1
	w.boss_flow.arrive_left = 3
	assert_false(SoulDevour.consume(w, q.pick))
	w.boss_flow.arrive_left = 0
	w.arenas.room = 1
	assert_false(SoulDevour.consume(w, q.pick))
	w.arenas.room = -1
	w.forge.open = true
	assert_false(SoulDevour.consume(w, q.pick))
	w.forge.open = false
	w.build_state.combat_tick = w.tick
	assert_false(SoulDevour.consume(w, q.pick))
	w.build_state.combat_tick = -1
	CardLevels.set_level(w, c, 2)
	assert_false(SoulDevour.consume(w, q.pick))
	var slot := w.mod_slots.find(c)
	q = SoulDevour.quote(w, c, slot)
	Wand.move(w, slot, 0)
	assert_false(SoulDevour.consume(w, q.pick))
	var other := SoulDevour.quote(w, b, w.mod_slots.find(b))
	Fusions.fold(w, FusionRecipes.Recipe.LIVE_RAIL, a, b)
	assert_eq(SoulDevour.reason(w, a), &"DEVOUR_FUSED")
	assert_eq(SoulDevour.reason(w, b), &"DEVOUR_FUSED")
	assert_false(SoulDevour.consume(w, other.pick))
	assert_eq(w.shards, total)
	assert_eq(w.soul.last_devour, -1)
	assert_true(w.items_owned.has(a) and w.items_owned.has(b) and w.items_owned.has(c))


func test_devouring_a_ranked_character_modifier_refreshes_the_kit_after_a_loop() -> void:
	const Hero := preload("res://src/app/character_trial/hero_world.gd")
	for hero in [&"summoner", &"engineer"]:
		var p := Lab.plan(27, 3, hero, 2, {&"bound_soul": {"id": &"devourer", "last_devour": 3}})
		var w := p.world as Hero
		w.boss_flow.arrive_left = 0
		var form := w.card_base
		var modifier := w.card_base + Hero.BASE
		w.add_item(form)
		w.add_item(modifier)
		CardLevels.set_level(w, modifier, CardLevels.cap(w, modifier))
		w.refresh_forms()
		assert_true(w.ranks.has(0))
		assert_eq(SoulDevour.reason(w, form), &"DEVOUR_PROTECTED")
		var q := SoulDevour.quote(w, modifier, w.mod_slots.find(modifier))
		assert_eq(q.reason, &"")
		assert_gt(int(q.level), CardLevels.max_level(w, modifier))
		var frame := InputFrame.new()
		frame.pick = q.pick
		w.step(frame)
		assert_eq(w.soul.last_devour, w.run_floor_index())
		assert_true(w.items_owned.has(form))
		assert_false(w.items_owned.has(modifier))
		assert_false(w.ranks.has(0))
		assert_false(w.payloads.has(0))
		assert_eq(w.power_scale, CardLevels.weapon_overlevel_permille(w))
		var again := Lab.resume(p)
		assert_eq(again.world.state_hash(), w.state_hash())


func test_devourer_loses_the_real_combo_and_ignores_modified_prices() -> void:
	var w := _fresh(&"devourer").world
	var frost := FusionRecipes.code(w, &"frost_core")
	w.add_item(frost)
	w.add_item(FusionRecipes.code(w, &"kinetic_dash"))
	assert_eq(w.combos_owned.size(), 1)
	w.shop_table = ShopTable.new()
	w.shop_table.late_floor_permille = 1000
	w.shop_table.rarity_prices.fill(90)
	w.shop_table.floor_price_step_permille = 0
	var q := SoulDevour.quote(w, frost, w.mod_slots.find(frost))
	assert_eq(q.reason, &"")
	assert_eq(q.combos.size(), 1)
	assert_eq(q.credit, 45)
	assert_true(SoulDevour.consume(w, q.pick))
	assert_eq(w.shards, 45)
	assert_true(w.combos_owned.is_empty())


func _pins(w: World) -> MinimapState:
	w.step(InputFrame.new())
	var r := WorldReader.new(w)
	var map := MinimapState.new()
	map.update(r)
	var known := map.discovered.duplicate()
	var hidden := r.hidden_rooms().duplicate()
	assert_true(map.soul_pins.is_empty())
	w.affinity = AffinityState.new()
	w.affinity.table = AffinityTable.new()
	w.affinity.table.map_secrets = true
	map.update(r)
	BoundSoul.bind(w, &"cartographer")
	var before := w.state_hash()
	assert_true(map.update(r))
	assert_eq(map.discovered, known)
	assert_eq(r.hidden_rooms(), hidden)
	assert_eq(map.soul_pins.size(), r.secret_spots().size())
	assert_eq(w.state_hash(), before)
	for spot in r.secret_spots():
		assert_true(map.soul_pins.has(spot.pos))
		assert_false(map.is_discovered(spot.room))
	return map


func test_cartographer_respects_timers_puzzles_cracks_and_astral_without_discovery() -> void:
	var timed := TimedLab.world()
	var a := _pins(timed)
	assert_true(a.soul_pins.has(timed.floor_layout.door_centers[timed.floor_layout.timed_door]))
	assert_eq(timed.timed.state, TimedDoor.State.SHUT)
	TimedLab.switch(timed, 0)
	TimedLab.switch(timed, 1)
	assert_eq(timed.timed.state, TimedDoor.State.OPEN)
	CombatLab.idle(timed, timed.timed.open_ticks + 1)
	assert_eq(timed.timed.state, TimedDoor.State.SHUT)
	a.update(WorldReader.new(timed))
	assert_false(a.soul_pins.has(WorldReader.new(timed).timed_door_center()))
	var rune := RuneLab.world()
	var b := _pins(rune)
	assert_eq(rune.runes.solved, 0)
	RuneLab.solve(rune)
	b.update(WorldReader.new(rune))
	assert_false(b.soul_pins.has(rune.floor_layout.door_centers[rune.floor_layout.rune_door]))
	var crack := CrackLab.world(&"blade")
	var c := _pins(crack)
	assert_eq(crack.breakables.crack_broken, 0)
	CrackLab.dash(crack)
	c.update(WorldReader.new(crack))
	assert_false(c.soul_pins.has(crack.floor_layout.door_centers[crack.floor_layout.crack_door]))
	var none := Lab.plan(27).world
	var empty := _pins(none)
	assert_true(empty.soul_pins.is_empty())


## Spend between room-entry and boss checkpoints, then quit immediately.
func test_devour_after_the_ascension_reveal_is_in_the_disk_checkpoint() -> void:
	var p := _fresh(&"devourer", 5)
	var w := p.world
	var split := FusionRecipes.code(w, &"split_shot")
	w.add_item(split)
	w.actors.set_pos(0, w.floor_layout.boss_door_inside(2.4))
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 8)
	var i := w.actors.index_of(w.boss_id)
	assert_gt(i, 0)
	if i < 1:
		return
	w.actors.invuln[i] = 0
	Lab.lethal(w, i, 0)
	CombatLab.until(w, func(x: World) -> bool: return x.boss_flow.state == BossFlow.State.OPEN, 40)
	CombatLab.idle(w, Ascension.length_ticks(true) + 60)
	assert_eq(w.boss_flow.reveal_tick, -1)
	var q := SoulDevour.quote(w, split, w.mod_slots.find(split))
	assert_eq(q.reason, &"")
	if q.reason != &"":
		return
	var before := w.shards
	var path := "user://forgotten_devour_%d.save" % Time.get_ticks_usec()
	var saver := RunSaver.new(RunSaveStore.new(path))
	saver.begin_floor(w, p.run, p.stage_seed)
	saver.after_tick(w, p.run, p.stage_seed)  # Remember this room before spending.
	var frame := InputFrame.new()
	frame.pick = q.pick
	w.step(frame)
	assert_eq(w.shards, before + int(q.credit))
	assert_true(saver.after_tick(w, p.run, p.stage_seed))
	saver.close()
	var disk := RunSaveStore.new(path)
	var restored := Lab.restore(disk.read())
	disk.delete()
	assert_eq(restored.err, "")
	assert_eq(restored.world.state_hash(), w.state_hash())
	assert_false(restored.world.mod_slots.has(split))
	assert_eq(restored.world.soul.last_devour, 5)


func test_fallen_cannot_be_reused_by_continuing_the_same_final_body() -> void:
	var p := _fresh(&"fallen", 5)
	p.world.boss_flow.ascend_choice = Ascension.Choice.ASCENSION
	var final := Lab.next(p)
	var w := final.world
	w.boss_flow.arrive_left = 0
	w.approach.press(w, 0)
	w.approach.press(w, 1)
	CombatLab.idle(w, w.approach.buildup_ticks + 3)
	assert_not_null(w.final_fight)
	var saver := RunSaver.new(RunSaveStore.new(""))
	saver.begin_floor(w, final.run, final.stage_seed)
	saver.after_tick(w, final.run, final.stage_seed)
	w.actors.invuln[0] = 0
	Lab.lethal(w, 0, w.boss_id)
	w.step(InputFrame.new())
	assert_true(w.soul.spent)
	assert_true(saver.after_tick(w, final.run, final.stage_seed))
	saver.close()
	var restored := Lab.restore(saver.store.read())
	assert_eq(restored.err, "")
	assert_eq(restored.world.state_hash(), w.state_hash())
	assert_true(restored.world.soul.spent)
	assert_gt(restored.world.actors.invuln[0], 0)
