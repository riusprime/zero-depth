extends GutTest

const Book := preload("res://src/app/challenge_book.gd")
const Flow := preload("res://src/app/challenge_flow.gd")
const Rewards := preload("res://src/app/challenge_rewards.gd")
const Hero := preload("res://src/app/character_trial/hero_world.gd")
const SEED := 2239


func _world(challenge: StringName) -> World:
	var repo := SharedContent.repo()
	var player := ContentCompiler.compile_player(repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(player, repo.get_def(&"build", &"gun"))
	player.crit_chance_permille = 0
	var w := World.new(SEED, player)
	w.challenge_id = challenge
	w.ability_tables = ContentCompiler.compile_abilities(repo)
	w.stat_tables = ContentCompiler.compile_stat_cards(repo)
	w.add_dummy(Vector2(2, 0), 0.35, 1000000)
	return w


func test_unlock_checks_final_body_and_grandfathers_records() -> void:
	var profile := ProfileStore.new("")
	var store := AchievementStore.new(profile)
	store.add_stat(&"final:no_hit_phase")
	profile.section("unlocks")[LoopAccess.KEY] = true
	var before := var_to_bytes(profile.data)
	assert_false(Book.earned(profile))
	assert_eq(before, var_to_bytes(profile.data), "Opening a locked station is read-only")
	store.add_stat(&"final:won")
	assert_true(Book.earned(profile))
	var old := ProfileStore.new("")
	RunRecords.note_win(old, &"summoner", 108000, SEED)
	assert_true(Book.earned(old))
	var fresh := ProfileStore.new("")
	var run := FinalLab.run_state(SEED)
	var w := FinalLab.arena(run)
	assert_false(Book.record_win(fresh, run, w))
	assert_false(Book.earned(fresh))
	w.final_fight.won = true
	assert_false(Book.record_win(fresh, run, w), "Earlier body")
	w.final_fight.phase = w.final_fight.tables.size() - 1
	assert_true(Book.record_win(fresh, run, w))
	assert_true(Book.earned(fresh))
	assert_false(Book.record_win(fresh, run, w))


func test_challenge_rewards_are_once_and_never_appear_in_challenges() -> void:
	var profile := ProfileStore.new("")
	var run := FinalLab.run_state(SEED)
	var w := FinalLab.arena(run)
	w.final_fight.phase = w.final_fight.tables.size() - 1
	w.final_fight.won = true
	for id in Book.IDS:
		var bit := 0
		if Rewards.PRIZES.has(id):
			bit = 1 << RunPowers.IDS.find(Rewards.PRIZES[id][0])
		var before := Rewards.available(Rewards.locked(profile))
		assert_eq(Rewards.available(Rewards.locked(profile)) & bit, 0)
		run.challenge_id = id
		assert_false(Book.record_win(profile, run, w), "Mismatched worlds")
		w.challenge_id = id
		assert_true(Book.record_win(profile, run, w))
		assert_true(Book.completed(profile, id))
		assert_eq(Rewards.available(Rewards.locked(profile)), before | bit)
		if id == &"three_of_a_kind":
			assert_true(profile.section("unlocks").get("robes", []).has("trinity"))
		assert_eq(Rewards.available(Rewards.locked(profile)) & bit, bit)
		assert_eq(Rewards.available(Rewards.locked(null)), 0)
		var saved := var_to_bytes(profile.data)
		assert_false(Book.record_win(profile, run, w))
		assert_eq(saved, var_to_bytes(profile.data))


func test_overdrive_moves_positive_damage_into_uncapped_cadence() -> void:
	var w := _world(&"overdrive")
	assert_eq(AttackRate.auto_rate(w), 1000)
	Stats.add_amount(w, Stats.Stat.DAMAGE, 250)
	assert_eq(AttackRate.auto_rate(w), 1250)
	assert_eq(Stats.damage_permille(w), 1000)
	assert_eq(Stats.dot(w, 10), 10)
	Stats.add_amount(w, Stats.Stat.ATTACK_SPEED, 4200)
	assert_eq(AttackRate.auto_rate(w), 5450)
	assert_false(Stats.at_cap(w, Stats.Stat.ATTACK_SPEED))
	assert_eq(Stats.haste_damage_at(w, 5200), 0)
	Stats.add_card(w, Stats.Stat.GLASS_CANNON, Stats.Rarity.COMMON)
	assert_eq(AttackRate.auto_rate(w), 5638)
	assert_eq(Stats.outgoing(w, 100, 0)[0], 100)
	var spec := AttackSpec.new()
	spec.rate_scale_permille = 500
	assert_eq(AttackRate.shot_rate(w, spec, 200), 5838, "No hidden form penalty")
	spec.beam_hold = 1
	spec.modifier_ids.append("gun_big_shot")
	assert_eq(LaserMods.damage_permille(w, LaserMods.BIG), 1000)
	assert_eq(AttackRate.shot_rate(w, spec, 0), 6238, "Big Shot becomes +60% speed")
	var ordinary := _world(&"")
	Stats.add_amount(ordinary, Stats.Stat.DAMAGE, 250)
	assert_eq(Stats.damage_permille(ordinary), 1250)
	assert_eq(AttackRate.auto_rate(ordinary), 1000)


func test_double_edge_doubles_player_hits_not_enemy_crossfire() -> void:
	var w := _world(&"double_edge")
	var at := w.actors.pos(1)
	var owner := w.actors.ids[0]
	assert_eq(Damage.hit(w, 1, 10, owner, owner, w.take_root(), 0, Vector2.ZERO, at), 20)
	assert_eq(Damage.hit(w, 1, 10, 9, 9, w.take_root(), 0, Vector2.ZERO, at), 10)
	assert_eq(Damage.hit(w, 0, 10, 9, 9, w.take_root(), 0, at, Vector2.ZERO), 20)
	assert_eq(Stats.dot(w, 10), 20)


func _weapon_interval(id: StringName, boosted: bool) -> int:
	var plan := FloorPlan.new_run(RunSaver.RUN_ID, 4404, id, true)
	plan.challenge_id = &"overdrive"
	plan.repo = SharedContent.repo()
	plan.build()
	var w := plan.world
	CombatLab.idle(w, 200)
	if boosted:
		for i in 4:
			Stats.add_card(w, Stats.Stat.DAMAGE, Stats.Rarity.EPIC)
	assert_eq(Stats.damage_permille(w), 1000)
	if id == &"blade":
		var step := BladeForms.step(w, 0)
		assert_eq(step.damage, w.player.combo[0].damage)
		return step.ticks
	if id == &"gun":
		return ItemEffects.shot_period_ticks(w)
	var hero := w as Hero
	var spirit := id == &"summoner"
	var kind := int(SummonerPack.Form.STAMPEDE) if spirit else int(WorkshopParts.Form.PRESS)
	assert_false(BuildSlots.take(hero, hero.card_base + kind), "Only the base form in Overdrive")
	hero.refresh_forms()
	hero.player.crit_chance_permille = 0
	if not spirit:
		hero.add_dummy(hero.player_pos() + Vector2(2, 0), 0.35, 1000000)
	var start := hero.tick
	hero.step(InputFrame.make(Vector2i.ZERO, 0, 180, InputFrame.PRIMARY, InputFrame.PRIMARY))
	if spirit:
		return hero.hunt.next_cycle - start
	assert_eq(hero.machine.devices.size(), 1)
	return hero.machine.devices[0].next - start


func test_permanent_damage_upgrades_accelerate_all_four_weapons() -> void:
	for id: StringName in [&"blade", &"gun", &"summoner", &"engineer"]:
		var initial := _weapon_interval(id, false)
		var improved := _weapon_interval(id, true)
		assert_gt(improved, 0, String(id))
		assert_lt(improved, initial, String(id))


func test_all_heroes_resume_last_breath_without_touching_campaign() -> void:
	var regular := RunSaver.new(RunSaveStore.new())
	var plan := FloorPlan.new_run(RunSaver.RUN_ID, SEED, &"gun", false)
	plan.repo = SharedContent.repo()
	plan.build()
	regular.begin_floor(plan.world, plan.run, SEED)
	regular.close()
	var old := regular.usable()
	assert_true(old.has("run"))
	old["run"].erase("challenge_id")
	assert_true(RunSaver.is_usable(old))
	assert_eq(RunSaver.run_from(old, plan.run.table).challenge_id, &"")
	var flow := Flow.new()
	var saver := flow.slot(regular)
	assert_ne(saver.store, regular.store)
	for hero: StringName in [&"gun", &"blade", &"engineer", &"summoner"]:
		var challenge := FloorPlan.of_profile(
			RunSaver.RUN_ID, SEED + 1, ProfileStore.new(""), true, &"last_breath"
		)
		challenge.build_id = hero
		challenge.repo = SharedContent.repo()
		challenge.build()
		var w := challenge.world
		assert_eq(w.challenge_id, &"last_breath", String(hero))
		assert_eq(w.actors.hp[0], 1)
		assert_eq(w.actors.max_hp[0], 1)
		assert_true(Stats.at_cap(w, Stats.Stat.MAX_HP))
		Stats.add_card(w, Stats.Stat.MAX_HP, Stats.Rarity.EPIC)
		assert_eq(w.actors.max_hp[0], 1)
		saver.begin_floor(w, challenge.run, SEED + 1)
		saver.close()
		var payload := saver.usable()
		assert_true(payload.has("run"))
		var resumed := FloorPlan.continued(RunSaver.RUN_ID, payload, true)
		resumed.repo = SharedContent.repo()
		resumed.build()
		assert_eq(resumed.err, "")
		assert_eq(resumed.run.build_id, hero)
		assert_eq(resumed.run.challenge_id, &"last_breath")
		assert_eq(resumed.world.state_hash(), w.state_hash())
		saver.discard()
		assert_eq(regular.usable()["run"]["run_seed"], SEED)
		payload["run"]["loop"] = 2
		assert_false(RunSaver.is_usable(payload))


func test_challenge_removes_loop_device_even_for_veterans() -> void:
	var profile := ProfileStore.new("")
	profile.section("unlocks")[LoopAccess.KEY] = true
	var w := SaveLab.floor_world(SEED, SaveLab.floors(), &"gun")
	w.challenge_id = &"overdrive"
	LoopAccess.prepare(profile, w, true)
	assert_false(Ascension.can_loop(w))
	assert_false(w.boss_flow.loop_unlocked)
	assert_true(w.boss_flow.ascension)
	assert_true(w.boss_flow.final_next)


func test_older_saves_keep_their_own_void_and_power_pool() -> void:
	var profile := ProfileStore.new("")
	var plan := FloorPlan.of_profile(RunSaver.RUN_ID, SEED, profile, true)
	plan.repo = SharedContent.repo()
	plan.build()
	var payload := RunSaver.payload_of(plan.world, plan.run, SEED, PackedByteArray())
	payload["run"].erase("challenge_id")
	payload["run"]["locked"] = PackedStringArray(["gun_void"])
	MetaProgress.clear_heart(profile)
	Rewards.grant(profile, &"overdrive")
	var before := var_to_bytes(profile.data)
	var old := FloorPlan.continued(RunSaver.RUN_ID, payload, true)
	old.repo = plan.repo
	old.build()
	assert_eq(old.err, "")
	assert_eq(old.run.challenge_id, &"")
	assert_eq(old.run.locked_cards, [&"gun_void"] as Array[StringName])
	assert_eq(old.world.locked_items.size(), 1)
	assert_eq(old.world.reward_powers, 0)
	assert_eq(before, var_to_bytes(profile.data))
	var fresh := FloorPlan.of_profile(RunSaver.RUN_ID, SEED, profile, true)
	fresh.repo = plan.repo
	fresh.build()
	assert_false(fresh.run.locked_cards.has(&"gun_void"))
	assert_eq(fresh.world.locked_items.size(), 0)
	assert_gt(fresh.world.reward_powers, 0)
	var trial := FloorPlan.of_profile(RunSaver.RUN_ID, SEED, profile, true, &"last_breath")
	trial.repo = plan.repo
	trial.build()
	assert_false(trial.run.locked_cards.has(&"gun_void"))
	assert_eq(trial.world.reward_powers, 0)


func test_trinity_requires_the_worn_reward_and_keeps_its_threshold_on_resume() -> void:
	var profile := ProfileStore.new("")
	var repo := SharedContent.repo()
	Wardrobe.set_robe(profile, &"trinity")
	var unearned := FloorPlan.of_profile(RunSaver.RUN_ID, SEED, profile, true)
	assert_false(
		unearned.locked_challenge_cards.has(&"robe_trinity"),
		"an unearthed loadout is not an unlock"
	)
	Rewards.grant(profile, &"three_of_a_kind")
	Wardrobe.set_affinity(profile, &"guardian")
	var plan := FloorPlan.of_profile(RunSaver.RUN_ID, SEED, profile, true)
	plan.repo = repo
	plan.build()
	var w := plan.world
	assert_true(w.trinity_robe)
	assert_eq(w.affinity.table.id, &"guardian", "the robe leaves the seal alone")
	var payload := RunSaver.payload_of(w, plan.run, SEED, PackedByteArray())
	var high := Stats.damage_bucket(w, false)
	w.actors.hp[0] = w.actors.max_hp[0] / 3 + 1
	assert_eq(Stats.damage_bucket(w, false), high)
	w.actors.hp[0] -= 1
	assert_eq(Stats.damage_bucket(w, false), high + 330)
	var trial := FloorPlan.of_profile(RunSaver.RUN_ID, SEED, profile, true, &"last_breath")
	assert_false(trial.locked_challenge_cards.has(&"robe_trinity"))
	Wardrobe.set_robe(profile, &"cream")
	var fresh := FloorPlan.of_profile(RunSaver.RUN_ID, SEED, profile, true)
	assert_false(fresh.locked_challenge_cards.has(&"robe_trinity"))
	var resumed := FloorPlan.continued(RunSaver.RUN_ID, payload, true)
	resumed.repo = repo
	resumed.build()
	assert_eq(resumed.err, "")
	assert_true(resumed.world.trinity_robe, "the current run retains its chosen robe")
	resumed.world.actors.hp[0] = 1
	assert_eq(Stats.damage_bucket(resumed.world, false), high + 330)
