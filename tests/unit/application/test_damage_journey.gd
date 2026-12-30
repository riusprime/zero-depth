extends GutTest
## Reconcile credited damage against observed HP loss, including ownership
## that differs from a hit's source. Use the same carry and save APIs as play.

const W := preload("res://tests/support/mx4_world.gd")
const Roster := preload("res://src/app/character_trial/roster.gd")
const SEED := 2239
const WIDE := 9007199254740993  # The first odd integer beyond exact double precision.


func _hit(w: World, i: int, amount: int, owner: int) -> int:
	var p := w.actors.pos(i)
	return Damage.hit(
		w, i, amount, 987654, owner, w.take_root(), SimEvent.TAG_PROJECTILE, w.player_pos(), p
	)


func test_damage_only_tracks_paid_hp_after_armour_shields_and_invulnerability() -> void:
	var w := W.world(&"blade", [], [[Vector2(3, 0), 90000]], [&"aegis"])
	var enemy := w.actors.ids[1]
	var before := w.actors.hp[0]
	w.actors.invuln[0] = 100
	assert_eq(_hit(w, 0, 100, enemy), 0)
	assert_eq(w.damage_taken, 0)
	w.actors.invuln[0] = 0
	W.run(w, 1, InputFrame.UTILITY, InputFrame.UTILITY)
	assert_true(Aegis.up(w))
	assert_eq(_hit(w, 0, 5, enemy), 0)
	assert_eq(w.damage_taken, 0)
	var shield := w.ab.bubble_hp
	var paid := _hit(w, 0, 2 * shield + 20, enemy)
	assert_gt(paid, 0)
	assert_lt(paid, shield + 20, "Blade mitigation is applied before the shield")
	assert_eq(w.damage_taken, before - w.actors.hp[0])
	assert_eq(w.damage_taken, paid)
	assert_eq(_hit(w, 0, 999999, enemy), 0, "hurt immunity")
	w.actors.invuln[0] = 0
	w.player_hp_floor = 3
	_hit(w, 0, 999999, enemy)
	assert_eq(w.actors.hp[0], 3)
	assert_eq(w.damage_taken, before - 3)
	w.player_hp_floor = 0
	w.actors.invuln[0] = 0
	_hit(w, 0, 999999, enemy)
	assert_eq(w.damage_taken, before, "include the killing blow, exclude overkill")
	assert_eq(w.damage_dealt, 0)


func test_player_ownership_drives_direct_ticks_and_shared_hits_with_no_credit_for_other_actors(
) -> void:
	var w := W.world(&"gun", [], [[Vector2(3, 0), 900], [Vector2(5, 0), 3]])
	var a := w.actors
	var hero := a.ids[0]
	var other := a.ids[2]
	assert_gt(_hit(w, 1, 23, other), 0)
	assert_gt(_hit(w, 1, 17, 0), 0)
	assert_gt(Damage.tick_dot(w, 1, 30, hero, other, &"burn"), 0)
	assert_gt(Damage.share(w, 1, 11, 0, a.pos(1), &"siege"), 0)
	assert_eq(w.damage_dealt, 0)
	var before := a.hp[1]
	assert_gt(_hit(w, 1, 30, hero), 0)
	assert_gt(Damage.tick_dot(w, 1, 12, other, hero, &"burn"), 0)
	assert_gt(Damage.share(w, 1, 21, hero, a.pos(1), &"siege"), 0)
	assert_eq(w.damage_dealt, before - a.hp[1])
	assert_eq(Damage.tick_dot(w, 2, 200, other, hero, &"burn"), 3)
	assert_eq(_hit(w, 2, 5000, hero), 0)
	assert_eq(w.damage_dealt, before - a.hp[1] + 3)
	assert_eq(w.damage_taken, 0)


func test_a_blood_purchase_and_fountain_healing_leave_the_counters_alone() -> void:
	var blood := ShrineLab.with_kind(ShrineTable.Kind.BLOOD)
	ShrineLab.stand_by(blood, blood.shrine.pos)
	var before := blood.actors.hp[0]
	var old := blood.damage_taken
	ShrineLab.press(blood)
	assert_lt(blood.actors.hp[0], before)
	assert_eq(blood.damage_taken, old)
	var water := ShrineLab.with_fountain()
	ShrineLab.stand_by(water, water.shrine.fountain_pos)
	water.actors.invuln[0] = 0
	assert_gt(_hit(water, 0, 40, 0), 0)
	var after := water.actors.hp[0]
	var paid := water.damage_taken
	for k in 6:
		water.step(InputFrame.new())
	ShrineLab.press(water)
	assert_gt(water.actors.hp[0], after)
	assert_eq(water.damage_taken, paid)


func _enemy_hp(w: World) -> int:
	var total := 0
	for i in range(1, w.actors.size()):
		total += w.actors.hp[i]
	return total


func test_a_spell_and_second_hand_charge_only_the_hp_they_actually_remove() -> void:
	var w := FusionLab.world(&"gun", [], [[Vector2(3, 0), 90000], [Vector2(4, 0), 90000]])
	w.reward_table = ContentCompiler.compile_rewards(W.repo().get_def(&"rewards", &"floor"))
	w.loop = 2
	for spell: int in [Spells.FAULT_LINE, Spells.SECOND_HAND]:
		Offers.apply(w, Offers.spell_code(spell))
	var before := _enemy_hp(w)
	W.run(w, 1)
	assert_gt(_hit(w, 1, 200, w.actors.ids[0]), 0)
	W.run(w, 200)
	for tag: StringName in [&"spell_fault_line", &"spell_second_hand"]:
		assert_gt(W.damage(w, tag).size(), 0, String(tag))
	assert_gt(w.damage_dealt, 200)
	assert_eq(w.damage_dealt, before - _enemy_hp(w))


func test_a_fused_storm_roost_banks_then_deals_its_chain_once() -> void:
	var w := (
		FusionLab
		. world(
			&"gun",
			[&"gun_seekers", &"storm_core"],
			[
				[Vector2(2.6, -1.42), 5000],
				[Vector2(2.85, 0), 5000],
				[Vector2(2.6, 1.42), 5000],
			]
		)
	)
	FusionLab.fuse(w, FusionRecipes.Recipe.STORM_ROOST)
	var before := _enemy_hp(w)
	for j in 2:
		W.run(w, 1, 0, W.S)
		W.run(w, 38 if j == 0 else 43)
		assert_eq(w.damage_dealt, before - _enemy_hp(w))
		assert_eq(W.damage(w, &"fusion_storm_roost").is_empty(), j == 0)


func test_engineer_summons_deal_credited_damage_without_firing_the_weapon() -> void:
	var plan := FloorPlan.new_run(RunSaver.RUN_ID, 4404, Roster.RIG, true)
	plan.repo = SharedContent.repo()
	plan.build()
	var w := plan.world as Roster.Hero
	w.spawner = null
	W.run(w, 200)
	for code: int in [17, 19]:  # Gun drone and bomber, from the Engineer's appended cards.
		assert_true(BuildSlots.take(w, w.card_base + code))
	w.refresh_forms()
	w.add_dummy(w.player_pos() + Vector2.RIGHT * 2.7, 0.28, 90000)
	var before := _enemy_hp(w)
	W.run(w, 55)
	for kind: int in [WorkshopParts.Part.GUN_DRONE, WorkshopParts.Part.BOMBER]:
		assert_gt(w.machine.upgrades.triggers[kind], 0)
	assert_gt(w.damage_dealt, 0)
	assert_eq(w.damage_dealt, before - _enemy_hp(w))


func _plan(run: RunState) -> FloorPlan:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var plan := FloorPlan.next_floor(run, def.biomes.duplicate(), {}, true)
	plan.repo = repo
	plan.build()
	assert_eq(plan.err, "")
	return plan


func _continue(plan: FloorPlan, legacy := false) -> FloorPlan:
	var rooms := PackedByteArray()
	rooms.resize(plan.world.floor_layout.room_count())
	var save := RunSaver.payload_of(plan.world, plan.run, SEED, rooms)
	if legacy:
		for field: StringName in [&"damage_taken", &"damage_dealt", &"partial_tally"]:
			save.world.world.erase(field)
			save.run.carry.erase(field)
	var decoded := RunSaveStore.decode(RunSaveStore.encode(save))
	assert_eq(decoded[1], "")
	var payload: Dictionary = decoded[0].payload
	assert_true(RunSaver.is_usable(payload))
	var next := FloorPlan.continued(RunSaver.RUN_ID, payload, true)
	next.repo = plan.repo
	next.build()
	assert_eq(next.err, "")
	assert_not_null(next.world)
	return next


func test_wide_counters_survive_the_real_floor_loop_save_and_final_fight_paths() -> void:
	var plan := _plan(SaveLab.run_state(SEED, 4, &"gun"))
	plan.world.damage_dealt = WIDE
	plan.world.damage_taken = WIDE + 12
	var dealt := WIDE
	var taken := WIDE + 12
	for i in 7:  # Floors 4 and 5, then one complete loop through its portal.
		var w := plan.world
		w.add_dummy(w.player_pos() + Vector2.RIGHT * 2.7, 0.28, 900)
		var k := w.actors.size() - 1
		w.actors.invuln[0] = 0
		var outgoing := _hit(w, k, 21, w.actors.ids[0])
		var incoming := _hit(w, 0, 6, w.actors.ids[k])
		assert_gt(outgoing, 0)
		assert_gt(incoming, 0)
		dealt += outgoing
		taken += incoming
		assert_eq([w.damage_dealt, w.damage_taken], [dealt, taken])
		if i in [1, 2, 6]:
			plan = _continue(plan)
			w = plan.world
			assert_eq([w.damage_dealt, w.damage_taken], [dealt, taken])
		if plan.run.is_last_floor():
			w.boss_flow.ascend_choice = (
				Ascension.Choice.LOOP if i == 1 else Ascension.Choice.ASCENSION
			)
		plan.run.finish_floor(w)
		plan = _plan(plan.run)
	assert_true(plan.run.final_fight)
	assert_eq(plan.run.loop, 2)
	var final := plan.world
	final.boss_flow.set_transit(true, false)
	final.approach.press(final, 0)
	final.approach.press(final, 1)
	W.run(final, final.approach.buildup_ticks + 2)
	FinalLab.past_rise(final)
	var body := FinalLab.body(final)
	assert_gte(body, 0)
	if body < 0:
		return
	var before := final.actors.hp[body]
	_hit(final, body, 99999999, final.actors.ids[0])
	var hp := before - final.actors.hp[body]
	assert_gt(hp, 0)
	dealt += hp
	plan = _continue(plan)
	var driver := SimDriver.new()
	driver.setup(plan.world)
	var tally := RunRecap.of(plan.run, driver, plan.run_biomes)
	driver.free()
	assert_eq(tally.damage_dealt, dealt)
	assert_eq(tally.damage_taken, taken)
	assert_false(tally.partial_tally)
	assert_eq(tally.journey.size(), 10)


func test_a_migrated_run_stays_partial_after_another_floor_and_save() -> void:
	var plan := _plan(SaveLab.run_state(SEED, 1, &"gun"))
	plan = _continue(plan, true)
	assert_true(plan.world.partial_tally)
	var w := plan.world
	w.add_dummy(w.player_pos() + Vector2.RIGHT * 2.7, 0.28, 900)
	var dealt := _hit(w, w.actors.size() - 1, 37, w.actors.ids[0])
	assert_gt(dealt, 0)
	plan.run.finish_floor(w)
	var back := _continue(_plan(plan.run))
	assert_eq(back.world.damage_dealt, dealt)
	assert_eq(back.world.damage_taken, 0)
	assert_true(back.world.partial_tally)
