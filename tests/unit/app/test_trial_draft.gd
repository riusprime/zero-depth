extends GutTest
## Draft rules and the next phase’s active build. Presentation and real clicks
## live in test_trial_rewards.gd.

const TrialWorld := preload("res://src/app/the_trials/trial_world.gd")
const TrialRewards := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const RewardText := preload("res://src/app/the_trials/rewards/trial_reward_text.gd")


func test_seeded_runs_keep_compatible_unique_offers_across_champions() -> void:
	var seen := {}
	var tiers := {}
	for seed_value in 20:
		var a := TrialRewards.new(seed_value)
		var b := TrialRewards.new(seed_value)
		a.choose(seed_value % 3)
		b.choose(seed_value % 3)
		var rare := false
		var last_epic := 0
		var schools := {}
		for wave in range(1, 38):
			var cursed := wave in [7, 23]
			assert_true(a.clear_wave(wave, cursed))
			assert_true(b.clear_wave(wave, cursed))
			assert_eq(a.roll_won, b.roll_won)
			assert_eq(a.phase, &"draft")
			assert_eq(a.offers.size(), 4 if a.roll_won else 3)
			assert_has(TrialRewards.ATTRIBUTES, a.offers[1].id)
			if a.spells.size() == TrialRewards.SPELL_CAP:
				assert_true(a.school_offers.is_empty())
				assert_eq(a.default_school, -1)
				assert_has(a.spells, a.offers[2].id)
			else:
				assert_false(a.offers[2].id in a.spells)
				assert_eq(a.offers[2], a.school_offers[a.default_school])
				if wave <= 2:
					assert_has([1, 3], a.default_school)
				if wave % 5 == 1:
					schools.clear()
				assert_false(schools.has(a.default_school))
				schools[a.default_school] = true
				for i in TrialRewards.SCHOOLS.size():
					var spell := a.school_offers[i].id
					assert_eq(spell, b.school_offers[i].id)
					assert_has(TrialRewards.SCHOOL_SPELLS[i], spell)
					assert_false(spell in a.spells)
					seen[spell] = true
			for card in a.offers:
				if card.id in TrialRewards.ATTRIBUTES:
					tiers[card.tier] = true
					rare = rare or card.tier > 0
					if card.tier in [2, 4]:
						last_epic = wave
			if wave == 3:
				assert_true(rare)
			if wave >= 9:
				assert_lt(wave - last_epic, 6)
			if cursed:
				assert_eq(last_epic, wave)
			while a.pending():
				assert_eq(a.phase, b.phase)
				assert_eq(a.offers.size(), b.offers.size())
				var ids: Array[StringName] = []
				for i in a.offers.size():
					var offer := a.offers[i]
					var id := offer.id
					seen[id] = true
					assert_eq(id, b.offers[i].id)
					assert_eq(offer.amount, b.offers[i].amount)
					assert_eq(offer.tier, b.offers[i].tier)
					assert_false(id in ids or id in a.mutations or id in a.relics)
					if id in TrialRewards.MUTATIONS:
						assert_has(a.spells, TrialRewards.MUTATIONS[id])
					if id in TrialRewards.SPELLS and (a.phase == &"shop" or a.spells.size() == 5):
						assert_has(a.spells, id)
					if id in TrialRewards.ATTRIBUTES:
						assert_true(a._fits(id, offer.amount))
					ids.append(id)
				var pick := (seed_value + wave) % ids.size()
				if a.phase == &"shop" and not a.can_choose(pick):
					pick = -1
				var school := wave % 5 if not a.school_offers.is_empty() and pick == 2 else -1
				assert_true(a.choose(pick, school))
				assert_true(b.choose(pick, school))
				assert_eq(a.spells, b.spells)
				assert_eq(a.crowns, b.crowns)
		assert_eq(a.relics.size(), 6)
		assert_lte(a.spells.size(), 5)
		assert_lte(a.mutations.size(), 10)
		assert_gte(a.crowns, 0)
	for id in TrialRewards.SPELLS + TrialRewards.BONUS_RELICS + TrialRewards.ATTRIBUTES:
		assert_has(seen, id)
	for tier in [0, 1, 2, 4]:
		assert_has(tiers, tier)


func test_first_three_hands_and_new_spell_mutations_are_discoverable() -> void:
	for starter in 3:
		for seed_value in 10:
			var run := TrialRewards.new(seed_value)
			run.choose(starter)
			var stats := {}
			for phase in range(1, 4):
				run.clear_wave(phase)
				stats[run.offers[1].id] = true
				run.choose(0)
			assert_has(stats, &"move_speed")
			assert_has(stats, &"spell_cooldown")
			assert_has(stats, &"attack_speed" if starter == 0 else &"extra_projectile")
			run.choose(-1)
			run.clear_wave(4)
			var chosen := run.school_offers[1].id
			assert_true(run.choose(2, 1))
			run.choose(0)
			run.clear_wave(5)
			assert_eq(TrialRewards.MUTATIONS[run.offers[0].id], chosen)


func test_a_single_spell_build_can_pass_mutations_and_focus_on_its_weapon() -> void:
	var run := TrialRewards.new(85)
	run.choose(0)
	var weapons := {}
	var ranks := 0
	for wave in range(1, 25):
		assert_true(run.clear_wave(wave))
		var pick := 1
		var first := run.offers[0].id
		if wave == 1 or wave % 3 == 0:
			assert_eq(first, &"thorn_fence")
		elif wave % 2 == 0:
			if first in TrialRewards.WEAPON_STATS:
				weapons[first] = true
				pick = 0
		if first == &"blood_thorns":
			ranks += 1
		assert_true(run.choose(pick))
		while run.pending():
			assert_true(run.choose(-1 if run.phase == &"shop" else 0))
	assert_eq(run.spells, [&"blood_thorns"])
	assert_eq(run.mutations, [&"heartbloom"])
	assert_gt(weapons.size(), 2)
	assert_gt(ranks, 0)


func test_attribute_slot_finishes_its_first_rotation_before_repeating_the_openers() -> void:
	for starter in 3:
		for seed_value in 10:
			var run := TrialRewards.new(seed_value)
			run.choose(starter)
			var remaining := TrialRewards.ATTRIBUTES.duplicate()
			if starter == 0:
				remaining.erase(&"extra_projectile")
			for phase in range(1, remaining.size() + 1):
				assert_true(run.clear_wave(phase))
				var id := run.offers[1].id
				assert_has(remaining, id)
				remaining.erase(id)
				assert_true(run.choose(1))
				while run.pending():
					if run.phase == &"bonus_relic" and run.stat(&"crit_chance") == 0:
						assert_false(run._offered(&"storm_dial"))
					assert_true(run.choose(-1 if run.phase == &"shop" else 0))
			assert_true(remaining.is_empty())


func test_critical_rewards_need_a_source_and_show_affected_attacks() -> void:
	var run := TrialRewards.new(8)
	run.choose(0)
	run._grant(TrialRewards.Offer.new(&"hemorrhage"))
	assert_eq(run._available_mutations(&"hemorrhage"), [&"contagion"])
	run._grant(TrialRewards.Offer.new(&"crit_chance"))
	assert_has(run._available_mutations(&"hemorrhage"), &"rupture")
	var crit := RewardText.detail(run, TrialRewards.Offer.new(&"crit_damage"))
	var arcana := RewardText.detail(run, TrialRewards.Offer.new(&"spell_damage"))
	var strength := RewardText.detail(run, TrialRewards.Offer.new(&"damage"))
	for spell in run.spells:
		assert_string_contains(crit, RewardText.title(spell))
		assert_string_contains(arcana, RewardText.title(spell))
		assert_false(strength.contains(RewardText.title(spell)))
	assert_string_contains(crit, tr("SKILL_SCATTER_BLAST"))
	assert_string_contains(crit, RewardText.title(&"blade"))
	assert_string_contains(strength, RewardText.title(&"blade"))
	assert_false(arcana.contains(RewardText.title(&"blade")))


func test_school_previews_use_each_unheld_spell_before_repeating() -> void:
	var run := TrialRewards.new(97)
	run.choose(1)
	var bags := [{}, {}, {}, {}, {}]
	var last := {}
	for wave in range(1, 41):
		assert_true(run.clear_wave(wave))
		for school in TrialRewards.SCHOOLS.size():
			var candidate := run.school_offers[school].id
			var bag: Dictionary = bags[school]
			assert_false(bag.has(candidate))
			assert_ne(last.get(school, &""), candidate)
			assert_ne(candidate, &"fireball")
			bag[candidate] = 1
			last[school] = candidate
			if bag.size() == (4 if school == 0 else 5):
				bag.clear()
		_finish_hand(run, 1)


func _finish_hand(run: TrialRewards, pick: int) -> void:
	assert_true(run.choose(pick))
	if run.phase == &"shop":
		assert_true(run.choose(-1))
	if run.phase == &"bonus_relic":
		assert_true(run.choose(0))
	assert_false(run.pending())


func test_fifth_spell_is_permanent_and_ranks_rotate_in_the_third_slot() -> void:
	var run := TrialRewards.new(569)
	run.choose(1)
	for phase in range(1, 4):
		run.clear_wave(phase)
		_finish_hand(run, 1 if phase == 2 else 0)
	assert_eq(run.spell_rank(&"fireball"), 1)
	assert_true(run.mastered(&"fireball"))
	for phase in range(4, 9):
		run.clear_wave(phase)
		assert_eq(run.school_offers.size(), 5)
		var crown_balance := run.crowns
		assert_false(run.choose(2, 5))
		assert_false(run.choose(2, -2))
		assert_false(run.choose(0, 0))
		assert_eq(run.crowns, crown_balance)
		# Save the final pick for a shop phase.
		if phase >= 7:
			_finish_hand(run, 1)
			continue
		assert_true(run.choose(2, phase - 3))
		while run.pending():
			assert_true(run.choose(-1 if run.phase == &"shop" else 0))
	run.clear_wave(9)
	assert_eq(run.spells.size(), 4)
	var fifth := run.school_offers[4].id
	assert_true(run.choose(2, 4))
	assert_eq(run.spells.size(), 5)
	assert_eq(run.spells[4], fifth)
	var equipped := run.spells.duplicate()
	assert_true(run.school_offers.is_empty())
	assert_eq(run.default_school, -1)
	assert_eq(run.phase, &"shop")
	assert_false(run.choose(2, 0))
	assert_true(run.choose(-1))
	var rotation := {}
	var last := &""
	for phase in range(10, 40):
		assert_true(run.clear_wave(phase))
		assert_true(run.school_offers.is_empty())
		assert_eq(run.default_school, -1)
		assert_eq(run.spells, equipped)
		if phase == 10:
			assert_eq(TrialRewards.MUTATIONS[run.offers[0].id], fifth)
		var id := run.offers[2].id
		assert_has(equipped, id)
		assert_eq(run.offers[2].amount, 1)
		assert_ne(id, last)
		assert_false(rotation.has(id))
		rotation[id] = true
		last = id
		if rotation.size() == 5:
			rotation.clear()
		var rank := run.spell_rank(id)
		assert_false(run.choose(2, 1))
		assert_eq(run.spell_rank(id), rank)
		_finish_hand(run, 2)
		assert_eq(run.spell_rank(id), rank + 1)
	assert_eq(run.spells, equipped)
	assert_eq(run.spell_rank(&"fireball"), 7)
	assert_true(run.mastered(&"fireball"))
	assert_has(run.mutations, &"fork")
	assert_has(run.mutations, &"afterburn")


func test_all_five_spells_can_come_from_one_school() -> void:
	var run := TrialRewards.new(91)
	run.choose(1)
	for wave in range(1, 5):
		assert_true(run.clear_wave(wave))
		assert_true(run.choose(2, 0))
		if run.pending():
			assert_true(run.choose(-1 if run.phase == &"shop" else 0))
	for spell in TrialRewards.FIRE:
		assert_has(run.spells, spell)
	assert_true(run.clear_wave(5))
	assert_true(run.school_offers.is_empty())
	assert_has(run.spells, run.offers[2].id)
	assert_true(run.choose(2))


func test_card_points_and_affected_projectiles_match_the_previews() -> void:
	for tier in [0, 1, 2, 4]:
		var run := TrialRewards.new(tier)
		run.choose(1)
		var gain: int = {0: 5, 1: 8, 2: 12, 4: 15}[tier]
		var power: int = {0: 40, 1: 55, 2: 70, 4: 85}[tier]
		var shot := TrialRewards.Offer.new(&"extra_projectile", tier)
		assert_eq(shot.amount, power)
		assert_eq(run.projectile_targets(), [&"gun", &"fireball"])
		assert_string_contains(RewardText.detail(run, shot), RewardText.title(&"fireball"))
		assert_string_contains(RewardText.description(run, shot), str(power))
		run._grant(shot)
		run._grant(shot)
		assert_eq(run.extra_shots, PackedInt32Array([power, power]))
		assert_false(run._fits(shot.id, power))
		for id in [&"move_speed", &"spell_cooldown", &"dash_cooldown"]:
			var offer := TrialRewards.Offer.new(id, tier)
			assert_eq(offer.amount, gain)
			run._grant(offer)
			assert_eq(run.stat(id), gain)
		assert_almost_eq(run.speed_multiplier(), 1.0 + gain / 100.0, 0.00001)
		assert_almost_eq(run.dash_cooldown_multiplier(), 1.0 - gain / 100.0, 0.00001)
		assert_almost_eq(run.spell_cooldown_multiplier(), 1.0 - gain / 100.0, 0.00001)
	var blade := TrialRewards.new(19)
	blade.choose(0)
	assert_eq(blade.projectile_targets().size(), 0)
	assert_false(blade._fits(&"extra_projectile", 40))
	blade._grant(TrialRewards.Offer.new(&"hail_volley"))
	assert_eq(blade.projectile_targets(), [&"hail_volley"])
	assert_true(blade._fits(&"extra_projectile", 40))


func test_after_180_phases_the_build_still_grows_and_each_shop_works() -> void:
	var run := TrialRewards.new(246)
	run.choose(0)
	var shops := 0
	var gifts := 0
	var power := 0
	for wave in range(1, 181):
		var before := run.crowns
		assert_true(run.clear_wave(wave))
		assert_eq(run.wave, wave)
		assert_eq(run.crowns, before + 3)
		assert_eq(run.phase, &"draft")
		assert_eq(run.offers.size(), 4 if run.roll_won else 3)
		var ids: Array[StringName] = []
		var pick := 0
		for offer in run.offers:
			var id := offer.id
			assert_false(id in ids)
			assert_true(run.can_choose(ids.size()))
			if id in TrialRewards.MAX_RANK or id == &"extra_projectile":
				pick = ids.size()
			ids.append(id)
		if run.spells.size() < TrialRewards.SPELL_CAP:
			pick = 2
		elif ids[0] in TrialRewards.MUTATIONS:
			pick = 0
		elif &"luck" in ids:
			pick = ids.find(&"luck")
		var spell := ids[pick] if ids[pick] in run.spells else &""
		var rank := run.spell_rank(spell)
		assert_true(run.choose(pick))
		if spell != &"":
			assert_eq(run.spell_rank(spell), rank + 1)
			power += 1
		if wave % 3 == 0:
			shops += 1
			assert_eq(run.phase, &"shop")
			assert_eq(run.offers.size(), 3)
			assert_ne(run.offers[0].id, run.offers[1].id)
			assert_has(TrialRewards.LEGENDARY, run.offers[2].id)
			assert_true(run.choose(2 if run.crowns >= 16 else -1))
		if wave % 4 == 0 and wave <= 20:
			gifts += 1
			assert_eq(run.phase, &"bonus_relic")
			assert_eq(run.offers.size(), 3)
			assert_false(run.choose(-1))
			for offer in run.offers:
				assert_has(TrialRewards.BONUS_RELICS, offer.id)
				assert_false(offer.id in run.relics)
			assert_true(run.choose(0))
		assert_false(run.pending())
		for id in TrialRewards.MAX_RANK:
			assert_lte(run.upgrades.get(id, 0), TrialRewards.MAX_RANK[id])
	assert_eq(shops, 60)
	assert_eq(gifts, 5)
	assert_eq(run.crowns, 12)
	assert_false(run._luck_can_help())
	assert_between(run.luck, 75, 89)
	assert_eq(run.spells.size(), 5)
	assert_eq(run.mutations.size(), 10)
	assert_eq(run.relics.size(), 6)
	assert_gt(power, 20)
	assert_true(run.clear_wave(181))


func test_capped_build_still_gets_useful_distinct_options_and_spell_ranks() -> void:
	var run := TrialRewards.new(3)
	run.choose(1)
	run.spells.assign([&"fireball", &"meteor", &"blizzard", &"ice_lances", &"venom_orb"])
	run.mutations.clear()
	for id in run.spells:
		run.mutations.append_array(RewardText.mutations_of(id))
	run.mutations.erase(&"second_sky")
	run.luck = 75
	run.upgrades = TrialRewards.MAX_RANK.duplicate()
	run.wave = 11
	assert_true(run.clear_wave(12))
	assert_eq(run.offers[0].id, &"second_sky")
	for offer in run.offers:
		assert_false(offer.id in TrialRewards.MAX_RANK)
		assert_ne(offer.id, &"luck")
	assert_true(run.choose(0))
	assert_true(run.mastered(&"meteor"))
	assert_eq(run.phase, &"shop")
	var rank := run.offers[1].id
	assert_has(run.spells, rank)
	assert_eq(run.offers[1].amount, 2)
	run.crowns = 7
	assert_true(run.choose(1))
	assert_eq(run.spell_rank(rank), 2)
	assert_eq(run.phase, &"bonus_relic")
	assert_true(run.choose(0))
	assert_false(run.pending())


func test_attribute_bundles_and_capped_timers_match_their_percentages() -> void:
	var run := TrialRewards.new(42)
	run.choose(2)
	for id in TrialRewards.LEGENDARY:
		assert_true(run._bundle_fits(TrialRewards.LEGENDARY[id]))
	run._grant(TrialRewards.Offer.new(&"starfire"))
	run._grant(TrialRewards.Offer.new(&"starfire"))
	assert_eq(run.spell_multiplier(), 3.0)
	run._grant(TrialRewards.Offer.new(&"royal_edge"))
	assert_almost_eq(run.weapon_multiplier(), 1.8, 0.0001)
	run._grant(TrialRewards.Offer.new(&"ironheart"))
	assert_eq(run.extra_hp(), 40)
	assert_eq(run.upgrades[&"armour"], 2)
	assert_eq(run.upgrades[&"regen"], 1)
	run.upgrades = TrialRewards.MAX_RANK.duplicate()
	assert_almost_eq(run.dash_cooldown_multiplier(), 0.6, 0.0001)
	assert_almost_eq(run.spell_cooldown_multiplier(), 0.6, 0.0001)
	assert_almost_eq(run.speed_multiplier(), 1.4, 0.0001)
	assert_false(run._bundle_fits(TrialRewards.LEGENDARY[&"hunters_eye"]))


func test_cooldown_and_haste_forecasts_match_the_next_phase_loadout() -> void:
	var repo := ContentRepository.load_all()
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"starfall")
	for starter in 3:
		var w: TrialWorld = PlaygroundScenario.build(
			repo, &"gun", biome, Vector2i(3, 3), false, TrialWorld, 822
		)
		w.prepare(repo)
		w.actors.set_pos(0, w.altars[starter])
		w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
		assert_false(w.at_altars())
		var run := w.ledger
		run._grant(TrialRewards.Offer.new(&"hail_volley"))
		run._grant(TrialRewards.Offer.new(&"spitter_vine"))
		run._grant(TrialRewards.Offer.new(&"crescent_blades"))
		run._grant(TrialRewards.Offer.new(&"burning_ground"))
		w.equipment.apply(w, run)
		assert_eq(w.spell_slots.size(), 5)
		for id in [&"attack_speed", &"spell_cooldown", &"dash_cooldown", &"move_speed"]:
			var card := TrialRewards.Offer.new(id, 2)
			var line := RewardText.detail(run, card, w)
			if id == &"spell_cooldown":
				assert_eq(line.count("\n"), 1)
				for spell in run.spells:
					assert_string_contains(line, RewardText.title(spell))
			var before := _clock_values(w, id)
			run._grant(card)
			w.equipment.apply(w, run)
			var after := _clock_values(w, id)
			for i in before.size():
				var values := "%.2f → %.2f" % [before[i], after[i]]
				assert_string_contains(line, values)
		assert_eq(run.extra_shots.size(), 0)
		run._grant(TrialRewards.Offer.new(&"extra_projectile", 1))
		w.equipment.apply(w, run)
		assert_eq(w.trial_spells.extra_shots, PackedInt32Array([55]))


func test_shop_timings_count_the_free_pick_while_combat_is_frozen() -> void:
	var repo := ContentRepository.load_all()
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"starfall")
	for starter in 3:
		for id in [&"attack_speed", &"move_speed"]:
			var w: TrialWorld = PlaygroundScenario.build(
				repo, &"gun", biome, Vector2i(3, 3), false, TrialWorld, 822
			)
			w.prepare(repo)
			w.actors.set_pos(0, w.altars[starter])
			w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
			var run := w.ledger
			var free := TrialRewards.Offer.new(id, 1)
			var stock := TrialRewards.Offer.new(id, 0, TrialRewards.PRICES[0])
			run.wave = 2
			assert_true(run.clear_wave(3))
			run.offers[1] = free
			assert_true(w.choose(1))
			assert_eq(run.phase, &"shop")
			run.offers[0] = stock
			var line := RewardText.detail(run, stock, w)
			assert_eq(run.pending_points(id), free.amount)
			# Apply just the free pick to measure what the first number should
			# have shown. Then buy the same stat and measure the next phase.
			w.equipment.apply(w, run)
			var before: float = _clock_values(w, id)[0]
			assert_true(w.choose(0))
			assert_eq(run.pending_points(id), 0)
			var after: float = _clock_values(w, id)[0]
			assert_string_contains(line, "%.2f → %.2f" % [before, after])


func _clock_values(w: TrialWorld, id: StringName) -> Array:
	var hz := float(SimTick.TICKS_PER_SECOND)
	if id == &"dash_cooldown":
		return [w.player.dash_cooldown_ticks / hz]
	if id == &"move_speed":
		return [w.player.move_speed * hz]
	if id == &"attack_speed":
		if w.equipment.melee:
			return [BladeForms.step(w, 0).ticks / hz]
		return [ItemEffects.shot_period_milli_of(w, Modifiers.bolt(w)) / (1000.0 * hz)]
	var times := []
	for spell in w.spell_slots:
		times.append(w.trial_spells.cooldown(w.spell_tables[spell]) / hz)
	return times
