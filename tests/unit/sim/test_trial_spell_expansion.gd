# gdlint: disable=max-public-methods
extends GutTest
## Exercise the same tables, pulses, weapon events and cleanup as the arena.
## High-health stationary targets make the consequences of each mutation visible.

const W := preload("res://tests/support/mx4_world.gd")
const S := preload("res://src/sim/abilities/trial_spells.gd")


func _world(spell: int, cards: Array, points: Array, extra := PackedInt32Array()) -> World:
	var dummies := []
	for p: Vector2 in points:
		dummies.append([p, 10000])
	var w := W.world(&"blade", [], dummies)
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	w.trial_spells = S.new(15.0)
	w.trial_spells.install_tables(w)
	w.trial_spells.extra_shots = extra
	Spells.take(w, spell)
	w.trial_spells.begin_wave(w, cards)
	w.spell_cd[0] = 0
	return w


func _effects(w: World, kind: StringName) -> int:
	var found := 0
	for effect: Array in w.trial_spells.read(w)["effects"]:
		if effect[0] == kind:
			found += 1
	return found


func _triggered(w: World, expected: Array) -> void:
	for key: StringName in expected:
		assert_true(w.trial_spells.last_trigger.has(key), "mutation activated: " + String(key))


func _weapon(w: World, target: int, tags: int) -> void:
	var e := SimEvent.new()
	e.root_id = w.take_root()
	e.target_id = w.actors.ids[target]
	e.pos = w.actors.pos(target)
	e.tags = tags
	if tags & SimEvent.TAG_MELEE:
		w.swing_root = e.root_id
		w.combo_step = w.player.combo.size() - 1
	w.trial_spells.weapon_hit(w, e.target_id, e)


func test_table_extension_is_local_to_a_trials_world_and_repeatable() -> void:
	var w := _world(S.CINDER_WHEEL, [], [Vector2(2, 0)])
	var campaign := SpellCompiler.compile(W.repo(), w.item_tables)
	assert_eq(campaign.size(), 18)
	assert_eq(campaign[15].spell, Spells.RUNE_BEETLE)
	w.trial_spells.install_tables(w)
	assert_eq(w.spell_tables.size(), 25)
	assert_null(Spells.table(w, Spells.RUNE_BEETLE))
	var before := w.spell_slots.duplicate()
	for k in [Spells.RUNE_BEETLE, Spells.FAULT_LINE, Spells.SECOND_HAND]:
		assert_false(Spells.can_offer(w, k))
		Spells.take(w, k)
	assert_eq(w.spell_slots, before, "campaign-only spells cannot alter a Trials loadout")
	assert_eq(campaign.size(), 18)
	for k in range(15, 25):
		var table := Spells.table(w, k)
		assert_not_null(table)
		assert_true(String(table.id).begins_with("spell_"))
		assert_true(String(table.name_key).begins_with("SPELL_"))
		assert_eq(w.trial_spells.cooldown(table), S.cooldown_at(table, 1.0))
		assert_lt(S.cooldown_at(table, 0.75), S.cooldown_at(table, 1.0))
	assert_eq(S.CARDS.size(), 52, "50 mutations and two relic hooks")


func _five_ready() -> World:
	var w := _world(Spells.FIREBALL, [], [Vector2(4, 0), Vector2(6, 0)])
	w.spell_rules.slots = 5
	for spell in [Spells.METEOR, Spells.ICE_LANCES, Spells.SKY_STRIKE, S.HAIL_VOLLEY]:
		Spells.take(w, spell)
	w.trial_spells.begin_wave(w, [])
	return w


func test_a_sixth_spell_cannot_evict_any_of_the_five_trials_spells() -> void:
	var w := _five_ready()
	var spells := w.spell_slots.duplicate()
	assert_eq(spells.size(), 5)
	assert_eq(w.spell_cd, PackedInt32Array([18, 108, 198, 288, 378]))
	assert_eq(Spells.read(w)["slots"].size(), 5)
	assert_eq(Spells.replaces(w, Spells.BLIZZARD), -1)
	Spells.take(w, Spells.BLIZZARD)
	assert_eq(w.spell_slots, spells)
	assert_eq(w.spell_cd, PackedInt32Array([18, 108, 198, 288, 378]))
	var campaign := W.world(&"gun", [], [])
	campaign.spell_tables = SpellCompiler.compile(W.repo(), campaign.item_tables)
	campaign.spell_rules = SpellCompiler.compile_rules(W.repo())
	assert_eq(Spells.slots(campaign), 4)
	for id in spells.slice(0, 4):
		Spells.take(campaign, id)
	assert_eq(Spells.replaces(campaign, Spells.BLIZZARD), 0)
	Spells.take(campaign, Spells.BLIZZARD)
	assert_eq(campaign.spell_slots[0], Spells.BLIZZARD)


func test_five_ready_slots_take_turns_through_continual_resets_and_echoes() -> void:
	var a := _five_ready()
	var b := _five_ready()
	for w: World in [a, b]:
		w.trial_spells.frenzy(w)
		for turn in 10:
			# Stress the most aggressive possible shared cooldown reduction.
			for tick in S.CAST_GAP:
				w.spell_cd.fill(0)
				Spells.advance(w)
				w.tick += 1
			assert_eq(w.spell_cast_tick[turn % 5], turn * S.CAST_GAP)
			assert_eq(w.trial_spells.first_slot(w), (turn + 1) % 5)
		assert_eq(w.spell_cast_tick, PackedInt32Array([180, 216, 252, 288, 324]))
	assert_eq(a.state_hash(), b.state_hash())


func test_four_out_of_range_spells_leave_the_echo_for_the_fifth_then_retry() -> void:
	var w := _world(S.ARC_LASH, [], [Vector2(10, 0)])
	w.spell_rules.slots = 5
	for spell in [S.CINDER_WHEEL, S.GLACIER_GATE, S.RED_THREAD, S.HAIL_VOLLEY]:
		Spells.take(w, spell)
	w.trial_spells.begin_wave(w, [&"first_light"])
	w.spell_cd.fill(0)
	W.run(w, 1)
	assert_eq(w.spell_cast_tick, PackedInt32Array([-1, -1, -1, -1, 0]))
	assert_eq(w.trial_spells._echoes[0].y, 4)
	w.actors.set_pos(1, Vector2(2, 0))
	W.run(w, S.CAST_GAP)
	assert_eq(w.spell_cast_tick, PackedInt32Array([36, -1, -1, -1, 0]))
	assert_true(w.trial_spells._echoes.is_empty())


func test_close_spells_keep_their_turn_until_a_target_reaches_the_keeper() -> void:
	for spell in [Spells.BLOOD_THORNS, Spells.BURNING_GROUND, Spells.STATIC_FIELD]:
		var w := _world(Spells.FIREBALL, [], [Vector2(12, 0)])
		w.spell_rules.slots = 5
		for other in [S.ARC_LASH, S.HAIL_VOLLEY, S.RED_THREAD, spell]:
			Spells.take(w, other)
		w.trial_spells.begin_wave(w, [&"heartbloom", &"thorn_fence", &"firewalk", &"solar_flare"])
		w.spell_cd.fill(300)
		w.spell_cd[4] = 0
		W.run(w, 120)
		assert_eq(w.spell_cast_tick[4], -1)
		assert_eq(w.spell_cd[4], 0)
		w.actors.set_pos(1, Vector2(1.5, 0))
		W.run(w, 1)
		assert_eq(w.spell_cast_tick[4], 120)
		assert_gt(w.spell_cd[4], 0)
		assert_lt(w.actors.hp[1], 10000)


func test_wheel_holds_three_embers_swings_accelerate_and_dash_sends_one_out() -> void:
	var w := _world(S.CINDER_WHEEL, [&"bellows", &"shooting_star"], [Vector2(2.0, 0)])
	W.run(w, 2)
	assert_eq(_effects(w, &"ember"), 3)
	assert_lt(w.actors.hp[1], 10000)
	_weapon(w, 1, SimEvent.TAG_MELEE)
	W.run(w, 2, W.D)
	assert_eq(_effects(w, &"ember"), 3, "the released ember is still in flight")
	W.run(w, 35)
	assert_eq(_effects(w, &"ember"), 2, "one ember detached for the entire dash")
	_triggered(w, [&"bellows", &"shooting_star"])


func test_burning_ground_extends_along_a_dash_and_flares_on_finisher() -> void:
	var w := _world(
		Spells.BURNING_GROUND, [&"firewalk", &"solar_flare"], [Vector2(2, 0), Vector2(4, 0)]
	)
	W.run(w, 1)
	assert_eq(w.actors.hp[2], 10000)
	_weapon(w, 1, SimEvent.TAG_MELEE)
	assert_lt(w.actors.hp[2], 10000, "flare reaches beyond the base patch")
	W.run(w, 10, W.D)
	assert_eq(_effects(w, &"firewalk"), 1)
	_triggered(w, [&"firewalk", &"solar_flare"])


func test_bowed_wall_has_three_segments_and_crossing_launches_two_jets() -> void:
	var w := _world(S.FURNACE_WALL, [&"fire_cage", &"backdraft"], [Vector2(3.0, 0)])
	W.run(w, 2)
	assert_eq(_effects(w, &"furnace_wall"), 3)
	assert_lt(w.actors.hp[1], 10000)
	w.actors.set_pos(0, Vector2(3.4, 0.9))
	W.run(w, 1)
	assert_eq(_effects(w, &"ember"), 2)
	_triggered(w, [&"fire_cage", &"backdraft"])


func test_hail_can_shatter_an_existing_chill_while_strafing() -> void:
	var w := _world(S.HAIL_VOLLEY, [&"broadside", &"shatter"], [Vector2(1.5, 0)])
	W.run(w, 1, 0, 0, 0, Vector2i(0, 1))
	W.run(w, 30)
	assert_gt(w.spell_fx_kind.count(Spells.FX_SHATTER), 0)
	_triggered(w, [&"broadside", &"shatter"])


func test_glacier_gate_stops_an_active_charge_and_collapse_keeps_the_keeper_mobile() -> void:
	var w := _world(S.GLACIER_GATE, [&"avalanche", &"icefall"], [Vector2(5, 0), Vector2(5.5, 0)])
	W.run(w, 1)
	assert_eq(_effects(w, &"glacier_gate"), 1)
	w.actors.set_pos(1, Vector2(2.2, 0))
	w.actors.kinds[1] = ActorStore.Kind.CHARGER
	w.actors.state[1] = EnemyAi.State.ACTIVE
	w.actors.lock_a[1] = 2048
	w.trial_spells.forms.advance(w)
	assert_eq(w.actors.state[1], EnemyAi.State.RECOVER)
	assert_gt(w.actors.frozen_t[1], 0)
	assert_lt(w.actors.hp[2], 10000, "the backwards shard travels down the charge lane")
	w.actors.kinds[1] = ActorStore.Kind.DUMMY
	W.run(w, 16, W.D)
	assert_eq(_effects(w, &"glacier_gate"), 0)
	assert_gt(w.player_pos().x, 2.2)
	_triggered(w, [&"avalanche", &"icefall"])


func test_two_weapon_hits_extend_the_whip_and_the_last_jump_returns() -> void:
	var w := _world(S.ARC_LASH, [&"long_arc", &"feedback"], [Vector2(5.2, 0), Vector2(7.5, 0)])
	W.run(w, 1)
	assert_eq(w.spell_cd[0], 0, "the pack begins beyond the unmodified lash")
	_weapon(w, 1, SimEvent.TAG_PROJECTILE)
	_weapon(w, 1, SimEvent.TAG_PROJECTILE)
	W.run(w, 1)
	assert_eq(w.spell_fx_kind.count(Spells.FX_ZAP), 2)
	assert_eq(w.spell_fx_kind.count(Spells.FX_JUMP), 1)
	assert_lt(w.actors.hp[1], w.actors.hp[2])
	_triggered(w, [&"long_arc", &"feedback"])


func test_thunderstep_waits_for_a_dash_then_rewards_holding_and_recrossing() -> void:
	var w := _world(
		S.THUNDERSTEP, [&"aftershock", &"forked_path"], [Vector2(1.8, 0), Vector2(4, 2)]
	)
	W.run(w, 2)
	assert_eq(_effects(w, &"charged_step"), 1)
	assert_eq(w.actors.hp[1], 10000)
	W.run(w, 40, W.D)
	assert_eq(_effects(w, &"thunderstep"), 1)
	assert_lt(w.actors.hp[1], 10000)
	w.actors.set_pos(0, Vector2(2, 2))
	W.run(w, 1)
	w.actors.set_pos(0, Vector2(2, 0))
	W.run(w, 1)
	assert_lt(w.actors.hp[2], 10000)
	_triggered(w, [&"aftershock", &"forked_path"])


func test_acid_fan_leaves_one_close_pool_and_a_bolt_consumes_the_coat_once() -> void:
	var w := _world(S.ACID_FAN, [&"runoff", &"splashback"], [Vector2(1.6, 0), Vector2(4.5, 0)])
	W.run(w, 9)
	assert_eq(w.spell_zone_kind.count(SpellZones.POOL), 1)
	assert_eq(w.actors.hp[2], 10000)
	_weapon(w, 1, SimEvent.TAG_PROJECTILE)
	assert_lt(w.actors.hp[2], 10000)
	var hp := w.actors.hp[2]
	_weapon(w, 1, SimEvent.TAG_PROJECTILE)
	assert_eq(w.actors.hp[2], hp)
	_triggered(w, [&"runoff", &"splashback"])


func test_finisher_detonates_blight_early_and_leaves_a_small_pool() -> void:
	var w := _world(S.BLIGHT_BLOOM, [&"seedbed", &"early_bloom"], [Vector2(2, 0)])
	W.run(w, 2)
	assert_eq(_effects(w, &"blight_bloom"), 1)
	_weapon(w, 1, SimEvent.TAG_MELEE)
	W.run(w, 1)
	assert_eq(_effects(w, &"blight_bloom"), 0)
	assert_eq(w.spell_zone_kind.count(SpellZones.POOL), 1)
	assert_lt(w.actors.hp[1], 10000)
	_triggered(w, [&"seedbed", &"early_bloom"])


func test_blight_waits_until_its_carrier_leaves_the_pool() -> void:
	var w := _world(S.BLIGHT_BLOOM, [], [Vector2(2, 0)])
	var t := Spells.table(w, Spells.VENOM_ORB)
	SpellRoster.pool(w, t, 1, Vector2(2, 0))
	W.run(w, 2)
	assert_eq(_effects(w, &"blight_bloom"), 1)
	w.actors.set_pos(1, Vector2(6.5, 0))
	W.run(w, 1)
	assert_eq(_effects(w, &"blight_bloom"), 0)
	assert_eq(w.spell_fx_kind.count(Spells.FX_DISCHARGE), 1)


func test_tight_turn_drops_a_long_puff_and_crossing_drags_the_cloud() -> void:
	var w := _world(Spells.TOXIC_CLOUD, [&"miasma", &"slipstream"], [Vector2(3, 0)])
	W.run(w, 6, 0, 0, 0, Vector2i(1, 0))
	W.run(w, 1, 0, 0, 0, Vector2i(-1, 0))
	assert_eq(w.spell_zone_kind.count(SpellZones.PUFF), 2)
	var puff := w.spell_zone_kind.find(SpellZones.PUFF)
	var start := w.spell_zone_pos[puff]
	w.actors.set_pos(0, start + Vector2(4, 0))
	W.run(w, 1)
	w.actors.set_pos(0, start + Vector2(1, 0))
	W.run(w, 1)
	assert_gt(w.spell_zone_pos[puff].x, start.x)
	_triggered(w, [&"miasma", &"slipstream"])


func test_vine_selects_the_toughest_target_strips_armour_and_redirects_a_spit() -> void:
	var w := _world(
		Spells.SPITTER_VINE, [&"acid_bite", &"bloom_shot"], [Vector2(2, 0), Vector2(4, 0)]
	)
	w.actors.hp[1] = 1000
	W.run(w, 1)
	assert_eq(w.actors.hp[1], 1000)
	assert_lt(w.actors.hp[2], 10000)
	assert_true(w.trial_spells.ports.stripped(w.actors.ids[2], w.tick))
	assert_false(w.trial_spells.ports.stripped(w.actors.ids[2], w.tick + 121))
	W.run(w, 40, W.D)
	assert_lt(w.actors.hp[1], 1000)
	_triggered(w, [&"acid_bite", &"bloom_shot"])


func test_hemorrhage_seeds_a_wound_spreads_it_and_repeats_once_for_a_late_critical() -> void:
	var w := _world(Spells.HEMORRHAGE, [&"contagion", &"rupture"], [Vector2(2, 0), Vector2(3.5, 0)])
	W.run(w, 1)
	assert_gt(w.actors.bleed_stacks[1], 0)
	_weapon(w, 1, SimEvent.TAG_PROJECTILE | SimEvent.TAG_CRIT)
	assert_false(
		w.trial_spells.last_trigger.has(&"rupture"), "an early critical does not repeat the burst"
	)
	W.run(w, 130)
	_weapon(w, 1, SimEvent.TAG_PROJECTILE | SimEvent.TAG_CRIT)
	W.run(w, 80)
	assert_gt(w.actors.bleed_stacks[2], 0)
	assert_eq(w.spell_fx_kind.count(Spells.FX_HEMO), 2)
	assert_false(w.spell_zone_kind.has(SpellZones.HEMO))
	_triggered(w, [&"contagion", &"rupture"])


func test_leech_seeds_its_own_wounds_follows_them_and_converts_overheal_to_a_capped_ward() -> void:
	var targets := [Vector2(1.5, 0), Vector2(2.5, 1.5), Vector2(4, 0)]
	var w := _world(Spells.LEECH, [&"blood_trail", &"crimson_ward"], targets)
	w.trial_spells.damage_multiplier = 10.0
	W.run(w, 1)
	assert_gt(w.actors.bleed_stacks[1], 0)
	assert_eq(_effects(w, &"ward"), 1)
	var before := w.actors.hp[1]
	w.actors.set_pos(1, Vector2(9, 0))
	W.run(w, 33)
	assert_lt(w.actors.hp[1], before, "the drain lingers outside its normal reach")
	W.run(w, 77)
	var hp := w.actors.hp[0]
	var enemy := w.actors.ids[2]
	var from := w.actors.pos(2)
	Damage.hit(w, 0, 4, enemy, enemy, w.take_root(), 0, from, w.player_pos())
	assert_eq(w.actors.hp[0], hp, "the ward actually absorbed the hit")
	assert_lte(w.trial_spells.ports.absorb(w.tick, 200), 7)
	assert_eq(w.trial_spells.ports.absorb(w.tick, 200), 0)
	_triggered(w, [&"blood_trail", &"crimson_ward"])


func test_crescents_home_on_return_and_deepen_a_wound_when_both_cross() -> void:
	var w := _world(
		S.CRESCENT_BLADES, [&"homing_moon", &"eclipse"], [Vector2(7.5, 0), Vector2(4, 2)]
	)
	W.run(w, 26)
	assert_eq(_effects(w, &"crescent"), 2)
	w.actors.set_pos(0, Vector2(0, 4))
	W.run(w, 18)
	assert_gte(w.actors.bleed_stacks[2], 4, "both blades meet the closest target")
	_triggered(w, [&"homing_moon", &"eclipse"])
	W.run(w, 18)
	assert_eq(_effects(w, &"crescent"), 0)


func test_thread_marks_a_heavy_and_snaps_on_a_dash_through_it() -> void:
	var w := _world(S.RED_THREAD, [&"close_knit", &"sever"], [Vector2(2.1, 0), Vector2(1, 0)])
	w.actors.hp[2] = 5000
	W.run(w, 4)
	assert_eq(_effects(w, &"red_thread"), 1)
	assert_lt(w.actors.hp[2], 5000, "the link cuts enemies between the endpoints")
	W.run(w, 17, W.D)
	assert_eq(_effects(w, &"red_thread"), 0)
	_triggered(w, [&"close_knit", &"sever"])


func test_extra_fireballs_do_not_fork_or_echo_and_cannot_double_proc() -> void:
	var cards := [&"first_light", &"fork", &"afterburn"]
	var w := _world(Spells.FIREBALL, cards, [Vector2(9, 0)], PackedInt32Array([40, 85]))
	W.run(w, 2)
	assert_eq(w.spell_ball_root.size(), 3)
	assert_eq(w.trial_spells.read(w)["touch"].size(), 1)
	W.run(w, 22)
	assert_eq(w.spell_ball_root.size(), 4, "First Light repeats only the original shot")
	assert_eq(w.trial_spells.read(w)["trails"].size(), 2)


func test_extra_fireballs_cover_both_sides_but_a_lone_target_takes_one_bonus_hit() -> void:
	var w := _world(Spells.FIREBALL, [], [Vector2(4, 0)], PackedInt32Array([55, 55]))
	W.run(w, 64)
	var hits := W.damage(w, &"spell_fireball")
	assert_eq(hits.size(), 2)
	assert_eq(w.actors.burn_stacks[1], 1, "only the centre shot applies a stack")


func test_extra_orbs_spawn_weaker_pools_and_keep_the_primary_mutation_distinct() -> void:
	var w := _world(Spells.VENOM_ORB, [&"toxic_burst"], [Vector2(5, 0)], PackedInt32Array([40, 55]))
	W.run(w, 90)
	assert_eq(w.spell_zone_kind.count(SpellZones.POOL), 3)
	assert_eq(w.spell_zone_aux.count(2), 2)
	assert_eq(w.spell_zone_dmg.count(1), 2)


func test_all_extra_volley_types_receive_two_shots_and_suppress_duplicates() -> void:
	var targets := [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 3), Vector2(3, 4), Vector2(0, -4)]
	var extras := PackedInt32Array([40, 85])
	var w := _world(Spells.ICE_LANCES, [], targets, extras)
	W.run(w, 1)
	assert_eq(w.spell_fx_kind.count(Spells.FX_LANCE), 5)
	w = _world(Spells.SPITTER_VINE, [], targets, extras)
	W.run(w, 1)
	assert_eq(w.spell_fx_kind.count(Spells.FX_SPIT), 3)
	w = _world(S.ACID_FAN, [], targets, extras)
	W.run(w, 1)
	assert_eq(_effects(w, &"acid"), 7)
	w = _world(S.CRESCENT_BLADES, [], targets, extras)
	W.run(w, 1)
	assert_eq(_effects(w, &"crescent"), 4)
	w = _world(S.HAIL_VOLLEY, [], [Vector2(7, 0)], extras)
	W.run(w, 22)
	assert_eq(_effects(w, &"hail"), 5)


func test_divide_stops_projectiles_even_when_it_appears_after_the_cast() -> void:
	var w := _world(S.ACID_FAN, [], [Vector2(6, 0)])
	W.run(w, 1)
	assert_eq(_effects(w, &"acid"), 5)
	var walls: Array[Obb] = [Obb.make(Vector2(2, 0), Vector2(0.25, 4.0), 0)]
	w.set_walls(walls)
	W.run(w, 27)
	assert_eq(_effects(w, &"acid"), 0)
	assert_eq(w.actors.hp[1], 10000)


func test_all_new_forms_are_deterministic_and_do_not_leak_into_the_next_phase() -> void:
	var targets := [Vector2(2, 0), Vector2(4, 0), Vector2(6, 0)]
	for k in range(15, 25):
		var a := _world(k, S.CARDS, targets, PackedInt32Array([55]))
		var b := _world(k, S.CARDS, targets, PackedInt32Array([55]))
		for w: World in [a, b]:
			w.trial_spells.frenzy(w)
			W.run(w, 3)
			W.run(w, 29, W.D)
		assert_eq(a.state_hash(), b.state_hash(), "same movement and cast inputs for %d" % k)
		var before := a.state_hash()
		a.trial_spells.read(a)
		assert_eq(before, a.state_hash(), "reading the effect list is observational")
		a.trial_spells.clear_phase(a)
		assert_true(a.trial_spells.read(a)["effects"].is_empty())
		assert_true(a.spell_zone_kind.is_empty())
		assert_true(a.trial_spells._group.is_empty())
		assert_true(a.trial_spells.last_trigger.is_empty())


func test_weapon_swap_rebuilds_status_limits_before_the_first_spell() -> void:
	var w := _world(Spells.LEECH, [], [Vector2(2, 0)])
	w.set_item_tables(ContentCompiler.compile_items(W.repo()))
	assert_eq(w.item_mods.bleed_max_stacks, 0, "a fresh weapon starts without elemental items")
	w.trial_spells.begin_wave(w, [])
	W.run(w, 22)
	assert_gt(w.actors.bleed_stacks[1], 0)
	assert_lt(w.actors.hp[1], 10000)
	assert_gt(w.item_mods.frost_threshold, 0)
	assert_gt(w.item_mods.poison_max_stacks, 0)
	assert_gt(w.item_mods.burn_max_stacks, 0)


func test_acid_bite_strips_armour_for_player_attacks_and_preserves_a_hard_block() -> void:
	var w := _world(Spells.SPITTER_VINE, [&"acid_bite"], [Vector2(2, 0)])
	W.run(w, 2)
	var kind := ActorStore.Kind.WARDEN
	var def := EnemyTable.new()
	def.front_half_arc = 683
	def.front_mult_permille = 500
	w.enemy_tables[kind] = def
	w.actors.kinds[1] = kind
	w.actors.facing[1] = 2048
	var id := w.actors.ids[0]
	var at := w.actors.pos(1)
	var raw := 20
	var pos := w.player_pos()
	var hit := Damage.hit(w, 1, raw, id, id, w.take_root(), 0, pos, at)
	assert_eq(hit, raw)
	def.front_mult_permille = 0
	assert_eq(Damage.hit(w, 1, raw, id, id, w.take_root(), 0, pos, at), 0)
	def.front_mult_permille = 500
	w.tick += 121
	assert_eq(Damage.hit(w, 1, raw, id, id, w.take_root(), 0, pos, at), raw / 2)


func test_a_second_fireball_flies_to_another_pack_and_scales_once() -> void:
	var points := [Vector2(4, 0), Vector2(-4, 0)]
	var w := _world(Spells.FIREBALL, [], points, PackedInt32Array([40]))
	w.trial_spells.ranks[Spells.FIREBALL] = 2
	w.trial_spells.mastered.append(Spells.FIREBALL)
	W.run(w, 64)
	var hits := W.damage(w, &"spell_fireball")
	assert_eq(hits.size(), 2)
	var values := PackedInt32Array()
	for e in hits:
		values.append(e.amount_applied)
	values.sort()
	assert_eq(values, PackedInt32Array([17, 42]))
	assert_eq(w.actors.burn_stacks[1], 1)
	assert_eq(w.actors.burn_stacks[2], 0, "an extra shot cannot give its own status chain")


func test_leech_healing_and_shield_conversion_share_one_cap_per_cast() -> void:
	var targets := [Vector2(2, 0), Vector2(3, 0), Vector2(4, 0)]
	var w := _world(Spells.LEECH, [&"crimson_ward"], targets)
	w.actors.hp[0] = w.actors.max_hp[0] - 3
	w.trial_spells.damage_multiplier = 12.0
	W.run(w, 96)
	assert_eq(w.actors.hp[0], w.actors.max_hp[0])
	assert_eq(
		w.trial_spells.ports.absorb(w.tick, 200),
		7,
		"3 HP and 7 ward accounted for the entire 10 HP cap"
	)
	W.run(w, 90)
	assert_eq(
		w.trial_spells.ports.absorb(w.tick, 200), 0, "further pulses cannot reuse spent healing"
	)


func test_lingering_spells_stay_bounded_in_a_long_crowded_phase() -> void:
	var pack := []
	for i in 18:
		pack.append(Kin.dir(i * 227) * (2.1 if i % 2 == 0 else 4.0))
	var w := _world(S.CINDER_WHEEL, S.CARDS, pack, PackedInt32Array([70, 85]))
	w.spell_rules.slots = 5
	Spells.take(w, S.CRESCENT_BLADES)
	Spells.take(w, Spells.TOXIC_CLOUD)
	Spells.take(w, S.FURNACE_WALL)
	Spells.take(w, Spells.VENOM_ORB)
	w.trial_spells.begin_wave(w, S.CARDS)
	w.trial_spells.cooldown_multiplier = 0.6
	var peak := 0
	var duplicate := false
	for second in 45:
		if second % 6 == 0:
			w.trial_spells.frenzy(w)
		var heading := 0 if second % 2 == 0 else 2048
		W.run(w, 60, W.D, 0, heading)
		var effects: Array = w.trial_spells.read(w)["effects"]
		peak = maxi(peak, effects.size())
		var ids := {}
		for effect: Array in effects:
			duplicate = duplicate or ids.has(effect[5])
			ids[effect[5]] = true
		assert_lt(w.trial_spells._group.size(), 64)
		assert_lt(w.spell_zone_kind.size(), SpellZones.MAX)
	assert_false(duplicate, "every active shape has a distinct view key")
	assert_false(w.spell_cast_tick.has(-1), "all five spells cast")
	assert_gt(peak, 0)
	assert_lt(peak, 50)
	w.trial_spells.clear_phase(w)
	assert_true(w.trial_spells.read(w)["effects"].is_empty())
	assert_true(w.trial_spells._group.is_empty())


func test_scatter_can_trigger_a_finisher_once_without_counting_pellets_as_weapon_hits() -> void:
	var cards := [&"early_bloom", &"seedbed", &"solar_flare", &"rapid_conduit"]
	var w := _world(Spells.BURNING_GROUND, cards, [Vector2(2, 0)])
	Spells.take(w, S.BLIGHT_BLOOM)
	Spells.take(w, Spells.SKY_STRIKE)
	w.trial_spells.begin_wave(w, cards)
	w.spell_cd.fill(0)
	W.run(w, 45)
	assert_eq(_effects(w, &"blight_bloom"), 1)
	var pellet := SimEvent.new()
	pellet.target_id = w.actors.ids[1]
	pellet.root_id = w.take_root()
	pellet.tags = SimEvent.TAG_SKILL | SimEvent.TAG_PROJECTILE
	for n in 8:
		w.trial_spells.skill_hit(w, pellet)
	W.run(w, 1)
	assert_eq(w.spell_fx_kind.count(Spells.FX_BURST), 1)
	assert_eq(w.trial_spells.conduit_charge, 0)
	assert_eq(_effects(w, &"blight_bloom"), 0)
	_triggered(w, [&"solar_flare", &"early_bloom", &"seedbed"])


func test_bellows_rewards_a_close_shot_and_splashback_works_on_a_blade_finisher() -> void:
	var w := _world(S.CINDER_WHEEL, [&"bellows"], [Vector2(2, 0), Vector2(6, 0)])
	W.run(w, 1)
	_weapon(w, 2, SimEvent.TAG_PROJECTILE)
	assert_false(w.trial_spells.last_trigger.has(&"bellows"))
	_weapon(w, 1, SimEvent.TAG_PROJECTILE)
	_triggered(w, [&"bellows"])
	w = _world(S.ACID_FAN, [&"splashback"], [Vector2(2, 0), Vector2(4, 0)])
	W.run(w, 9)
	assert_eq(w.actors.hp[2], 10000)
	_weapon(w, 1, SimEvent.TAG_MELEE)
	assert_lt(w.actors.hp[2], 10000)
	_triggered(w, [&"splashback"])


func test_firewalk_connects_only_after_the_dash_enters_the_patch() -> void:
	var w := _world(Spells.BURNING_GROUND, [&"firewalk"], [Vector2(2, 0)])
	W.run(w, 1)
	w.actors.set_pos(0, Vector2(-4.4, 0))
	W.run(w, 2)
	W.run(w, 1, W.D)
	assert_eq(_effects(w, &"firewalk"), 0)
	W.run(w, 9)
	assert_eq(_effects(w, &"firewalk"), 1)
	_triggered(w, [&"firewalk"])
