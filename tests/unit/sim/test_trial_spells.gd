# gdlint: disable=max-public-methods
extends GutTest
## Real Keeper spell tables. Stationary targets keep timing and off-axis damage observable.

const W := preload("res://tests/support/mx4_world.gd")


func _world(spells: Array, cards: Array, points: Array) -> World:
	var enemies := []
	for p: Vector2 in points:
		enemies.append([p, 10000])
	var w := W.world(&"gun", [], enemies)
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	for spell: int in spells:
		Spells.take(w, spell)
	w.trial_spells = TrialSpells.new(15.0)
	w.trial_spells.begin_wave(w, cards)
	return w


func _fx(w: World, kind: int) -> int:
	return w.spell_fx_kind.count(kind)


func test_fork_uses_the_dash_once_and_aftermath_scores_one_feat_per_cast() -> void:
	var w := _world(
		[Spells.FIREBALL],
		[&"fork", &"afterburn"],
		[Vector2(7, 0), Vector2(7, -1), Vector2(7, 1), Vector2(2, 0)]
	)
	W.run(w, 27)
	assert_eq(w.spell_ball_pos.size(), 1)
	assert_false(w.trial_spells.last_trigger.has(&"fork"))
	var centre := w.spell_ball_to[0]
	assert_eq(SpellZones.read(w)["trial"]["touch"].size(), 1)
	W.run(w, 9, W.D)
	assert_eq(w.spell_ball_pos.size(), 3, "the two outer balls cannot fork again")
	assert_gte(w.trial_spells.last_trigger[&"fork"], 27)
	assert_true(w.trial_spells.last_trigger.has(&"afterburn"))
	assert_eq(w.spell_ball_to[0], centre)
	assert_eq(SpellZones.read(w)["trial"]["touch"].size(), 0)
	assert_eq(SpellZones.read(w)["trial"]["trails"].size(), 3)
	W.run(w, 100)
	assert_eq(_fx(w, Spells.FX_BURST), 3)
	assert_lt(w.actors.hp[4], 10000, "a target on the trail outside the burst burns")
	assert_eq(w.trial_spells.take_feats(), 1)
	assert_eq(w.trial_spells.take_feats(), 0, "consumed once")
	W.run(w, 60)
	assert_eq(SpellZones.read(w)["trial"]["trails"].size(), 0)
	assert_eq(w.trial_spells.take_feats(), 0)


func test_pilgrim_thread_forks_a_later_cast_without_a_second_dash() -> void:
	var cards := [&"pilgrims_thread", &"fork"]
	var w := _world([Spells.FIREBALL], cards, [Vector2(9, 0)])
	W.run(w, 17, W.D)
	var left := w.dash_cooldown_left
	W.run(w, 3)
	assert_eq(w.dash_cooldown_left, maxi(0, left - 3 - w.player.dash_cooldown_ticks / 2))
	assert_false(w.is_dashing())
	assert_eq(w.spell_ball_pos.size(), 3)
	assert_gt(float(SpellZones.read(w)["trial"]["thread"]), 0.0)
	assert_eq(w.trial_spells.damage(Spells.FIREBALL, 20, w.tick), 35)
	assert_eq(w.trial_spells.damage(Spells.BLIZZARD, 20, w.tick), 35)
	W.run(w, 120)
	assert_eq(float(SpellZones.read(w)["trial"]["thread"]), 0.0)
	assert_eq(w.trial_spells.damage(Spells.FIREBALL, 20, w.tick), 20)
	w.spell_cd[0] = 0
	W.run(w, 4)
	assert_eq(w.spell_ball_pos.size(), 1, "an expired thread no longer forks balls")


func test_a_second_fireball_crossing_the_same_thread_does_not_refund_twice() -> void:
	var cards := [&"pilgrims_thread", &"fork", &"first_light"]
	var w := _world([Spells.FIREBALL], cards, [Vector2(9, 0)])
	w.player.dash_cooldown_ticks = 180
	W.run(w, 20, W.D)
	assert_eq(w.spell_ball_pos.size(), 3)
	var left := w.dash_cooldown_left
	W.run(w, 22)
	assert_eq(w.spell_ball_pos.size(), 6)
	assert_gt(w.dash_cooldown_left, 0)
	assert_eq(w.dash_cooldown_left, left - 22)


func test_first_light_stacks_with_frenzy_and_never_chains() -> void:
	var w := _world([Spells.FIREBALL], [&"first_light"], [Vector2(8, 0)])
	w.trial_spells.cooldown_multiplier = 0.75
	w.trial_spells.damage_multiplier = 1.5
	w.trial_spells.frenzy(w)
	W.run(w, 1)
	assert_eq(w.spell_cd[0], 297)
	assert_eq(Spells.read(w)["slots"][0]["cooldown_total"], 297, "HUD and sim agree")
	W.run(w, 50)
	assert_eq(w.spell_ball_pos.size(), 3, "the cast, First Light and Frenzy")
	W.run(w, 90)
	assert_eq(_fx(w, Spells.FX_BURST), 3)
	assert_eq(10000 - w.actors.hp[1], 90)
	w.spell_cd[0] = 0
	W.run(w, 26)
	assert_eq(w.spell_ball_pos.size(), 2, "only Frenzy is left")
	w.trial_spells.begin_wave(w, [&"first_light"])
	assert_eq(w.spell_ball_pos.size(), 0)
	assert_eq(w.spell_fx_tick.size(), 0)
	W.run(w, 45)
	assert_eq(w.spell_ball_pos.size(), 3, "Frenzy survives a wave clear")
	W.run(w, 200)
	w.spell_cd[0] = 0
	W.run(w, 26)
	assert_eq(w.spell_ball_pos.size(), 1, "Frenzy lasted six seconds of combat")


func test_still_image_and_ice_bridge_converge_and_expire() -> void:
	var w := _world(
		[Spells.FROST_NOVA],
		[&"still_image", &"ice_bridge"],
		[Vector2(-1, 0), Vector2(4, 2), Vector2(7, 0)]
	)
	w.trial_spells.ranks[Spells.FROST_NOVA] = 1
	W.run(w, 18, W.D)
	assert_eq(_fx(w, Spells.FX_NOVA), 2)
	assert_eq(_fx(w, Spells.FX_LANCE), 2)
	assert_eq(_fx(w, Spells.FX_SHATTER), 1)
	assert_gt(w.actors.frozen_t[1], 0, "the enemy left behind was frozen")
	assert_gt(w.actors.frozen_t[2], 0)
	assert_eq(w.actors.frozen_t[3], 0, "the converging beams shatter the freeze")
	assert_eq(10000 - w.actors.hp[3], 75, "rank boosts the ring and the bridge shatter")
	assert_eq(w.trial_spells.take_feats(), 1)
	assert_eq(float(SpellZones.read(w)["trial"]["image"]), 0.0, "the Nova spends the image")


func test_a_still_image_lasts_for_its_echoes_but_not_another_cast() -> void:
	var w := _world([Spells.FROST_NOVA], [&"still_image", &"first_light"], [Vector2(4, 2)])
	W.run(w, 39, W.D)
	assert_eq(_fx(w, Spells.FX_NOVA), 4, "both rings echo")
	w.actors.set_pos(1, Vector2(4, 1))
	w.spell_cd[0] = 0
	W.run(w, 16)
	assert_eq(_fx(w, Spells.FX_NOVA), 5, "a new cast has just one ring")


func test_slingshot_refreshes_only_once_and_live_wire_hits_between_endpoints() -> void:
	var w := _world(
		[Spells.BALL_LIGHTNING],
		[&"slingshot", &"live_wire"],
		[Vector2(3.2, 0), Vector2(4.5, 0), Vector2(5.5, 0)]
	)
	w.trial_spells.ranks[Spells.BALL_LIGHTNING] = 2
	W.run(w, 45)
	var before := w.spell_zone_end[0]
	W.run(w, 1, W.D)
	var extended := w.spell_zone_end[0]
	assert_gt(extended, before)
	assert_gt(w.spell_zone_vel[0].x, 0.07)
	W.run(w, 8)
	assert_eq(w.spell_zone_end[0], extended)
	assert_eq(_fx(w, Spells.FX_DISCHARGE), 1)
	w.actors.set_pos(0, Vector2(-4, 0))
	W.run(w, 120)
	assert_eq(w.trial_spells.take_feats(), 1)
	var hp := w.actors.hp[1]
	assert_gt(w.spell_zone_pos[0].x, 8.0)
	W.run(w, 18)
	assert_eq(hp - w.actors.hp[1], 8, "one ranked wire tick outside the orb's range")
	assert_lte(w.spell_zone_pos[0].length(), 14.51)
	w.spell_zone_pos[0] = Vector2(14.49, 0)
	w.spell_zone_vel[0] = Vector2(0.18, 0)
	W.run(w, 1)
	assert_almost_eq(w.spell_zone_pos[0].x, 14.5, 0.01)
	assert_lt(w.spell_zone_vel[0].x, 0.0, "the empowered orb rebounds at the enlarged rim")
	w.trial_spells.begin_wave(w, [])
	assert_eq(w.spell_zone_kind.size(), 0)


func test_bait_pulls_a_target_outside_the_mark_and_second_sky_repeats_once() -> void:
	var w := _world([Spells.METEOR], [&"bait", &"second_sky"], [Vector2(7, 0)])
	W.run(w, 18)
	assert_eq(w.spell_zone_aux[0], 0)
	w.actors.set_pos(1, Vector2(7, 6))
	w.actors.set_pos(0, Vector2(3, 0))
	W.run(w, 1)
	assert_eq(w.spell_zone_aux[0], 1)
	w.actors.set_pos(0, Vector2(-1, 0))
	W.run(w, 1)
	assert_eq(w.spell_zone_aux[0], 2)
	W.run(w, 70)
	assert_eq(_fx(w, Spells.FX_STRIKE), 1)
	assert_lt(w.actors.hp[1], 10000, "the first mark pulled in the escaping target")
	assert_eq(w.spell_zone_pos[0], w.player_pos())
	assert_eq(w.spell_zone_aux2[0], 1)
	W.run(w, 80)
	assert_eq(_fx(w, Spells.FX_STRIKE), 2)
	assert_true(w.spell_zone_kind.is_empty())


func test_a_bait_mark_overdue_after_hit_stop_still_pulls_once_inward() -> void:
	for late in [1, 2, 5]:
		var w := _world([Spells.METEOR], [&"bait"], [Vector2(7, 0)])
		W.run(w, 18)
		var mark := w.spell_zone_pos[0]
		w.spell_zone_aux[0] = 2
		w.actors.set_pos(1, mark + Vector2(0, 4))
		w.tick = w.spell_zone_end[0] + late
		SpellZones.advance(w)
		var p := w.actors.pos(1)
		assert_true(p.is_finite())
		assert_almost_eq(p.distance_to(mark), 0.56, 0.001)
		assert_eq(_fx(w, Spells.FX_STRIKE), 1)
		assert_true(w.spell_zone_kind.is_empty())


func test_all_meteor_copies_repeat_once_and_score_as_one_cast() -> void:
	var w := _world(
		[Spells.METEOR],
		[&"bait", &"second_sky", &"first_light"],
		[Vector2(7, 0), Vector2(7, 1), Vector2(7, -1)]
	)
	w.trial_spells.damage_multiplier = 2.0
	w.trial_spells.mastered.append(Spells.METEOR)
	w.trial_spells.ranks[Spells.METEOR] = 1
	w.trial_spells.frenzy(w)
	W.run(w, 43)
	assert_eq(w.spell_zone_kind.size(), 3)
	w.actors.set_pos(0, Vector2(4, 0))
	W.run(w, 1)
	w.actors.set_pos(0, Vector2(1.5, 0))
	W.run(w, 74)
	assert_eq(_fx(w, Spells.FX_STRIKE), 3)
	assert_eq(w.spell_zone_kind.size(), 3, "one repeat for each mark")
	w.actors.set_pos(0, Vector2(-4, 0))
	W.run(w, 90)
	assert_eq(_fx(w, Spells.FX_STRIKE), 6)
	assert_eq(w.actors.max_hp[1] - w.actors.hp[1], 6 * 56)
	assert_true(w.spell_zone_kind.is_empty(), "repeats never create new marks")
	assert_eq(w.trial_spells.take_feats(), 1, "all six meteors share one feat")


func test_long_fights_discard_spent_casts_without_a_wave_reset() -> void:
	var w := _world(
		[Spells.FIREBALL],
		[&"fork", &"afterburn", &"first_light", &"pilgrims_thread"],
		[Vector2(7, 0)]
	)
	# Force double casts at the minimum cooldown, including forks on a persistent thread.
	w.trial_spells.cooldown_multiplier = 0.1
	w.actors.hp[1] = 1000000
	for tick in 7200:
		if tick % 360 == 0:
			w.trial_spells.frenzy(w)
		w.dash_ticks_left = 1 if tick % 60 == 1 else 0
		# Mimic hit-stop landing on every exact second, including cleanup deadlines.
		if tick % 60 != 0:
			Spells.advance(w)
		w.tick += 1
	assert_lt(w.trial_spells._group.size(), 36, "two minutes leave only recent roots")
	assert_lt(w.trial_spells._hits.size(), 6)
	w.spell_cd[0] = 1000
	W.run(w, 300)
	assert_true(w.trial_spells._group.is_empty())
	assert_true(w.trial_spells._forked.is_empty())
	assert_true(w.trial_spells._hits.is_empty())


func test_ranks_are_local_to_a_spell_and_stack_with_mastery_and_starfire() -> void:
	var w := _world([Spells.FIREBALL, Spells.FROST_NOVA], [], [Vector2(2, 0)])
	var trial := w.trial_spells
	trial.ranks[Spells.FIREBALL] = 3
	trial.ranks[Spells.BALL_LIGHTNING] = 1
	trial.mastered.append(Spells.FIREBALL)
	trial.damage_multiplier = 2.0
	var hash_before := w.state_hash()
	trial.ranks.clear()
	trial.ranks[Spells.BALL_LIGHTNING] = 1
	trial.ranks[Spells.FIREBALL] = 3
	assert_eq(w.state_hash(), hash_before, "insertion order is irrelevant")
	assert_eq(trial.damage(Spells.FROST_NOVA, 20), 40, "only Starfire applies")
	assert_eq(trial.damage(Spells.BALL_LIGHTNING, 5), 13)
	assert_eq(trial.damage(Spells.FIREBALL, 20), 98)
	trial.ranks[Spells.FIREBALL] = 101
	assert_ne(w.state_hash(), hash_before)
	assert_eq(trial.damage(Spells.FIREBALL, 20), 1470, "no campaign rank cap")
	assert_eq(Spells.level(w, Spells.FIREBALL), 1)


func test_ranked_afterburn_is_scaled_once_on_each_trail_tick() -> void:
	var w := _world(
		[Spells.FIREBALL], [&"afterburn"], [Vector2(2, 0), Vector2(8, 0), Vector2(8, 1)]
	)
	w.trial_spells.ranks[Spells.FIREBALL] = 1
	w.trial_spells.mastered.append(Spells.FIREBALL)
	w.trial_spells.damage_multiplier = 2.0
	W.run(w, 51)
	assert_eq(10000 - w.actors.hp[1], 14, "4 base times mastery, Starfire and a single rank")
	assert_eq(_fx(w, Spells.FX_BURST), 0, "only the trail has hit")


func test_opening_relic_waits_for_a_target_when_the_seal_runs_first() -> void:
	var w := _world([Spells.FIREBALL], [&"first_light"], [])
	W.run(w, 210)
	assert_eq(w.spell_cast_tick[0], -1)
	assert_eq(w.spell_cd[0], 0)
	w.add_dummy(Vector2(7, 0), 0.35, 10000)
	W.run(w, 22)
	assert_eq(w.spell_ball_pos.size(), 2, "the empty arena did not consume First Light")


func test_endless_wave_resets_keep_ranks_and_discard_all_cast_history() -> void:
	var spells := [Spells.FIREBALL, Spells.BALL_LIGHTNING, Spells.METEOR]
	var w := _world(spells, TrialSpells.CARDS, [Vector2(7, 0)])
	var trial := w.trial_spells
	for wave in range(1, 151):
		trial.ranks[Spells.FIREBALL] = wave
		trial.begin_wave(w, TrialSpells.CARDS)
		assert_eq(trial.damage(Spells.FIREBALL, 20), 20 + 5 * wave)
		assert_true(trial._echoes.is_empty() and trial._forked.is_empty())
		assert_true(trial._group.is_empty() and trial._hits.is_empty() and trial._trails.is_empty())
		assert_true(w.spell_ball_root.is_empty() and w.spell_zone_root.is_empty())
		assert_true(w.spell_push_id.is_empty() and w.spell_fx_kind.is_empty())
		assert_eq(trial.take_feats(), 0)
		# Clear each wave in mid-cast with live projectiles, zones and echoes.
		w.actors.hp[1] = 1000000
		w.actors.set_pos(1, Vector2(7, 0))
		trial.frenzy(w)
		w.spell_cd.fill(0)
		for i in 96:
			w.dash_ticks_left = 1 if i == 0 else 0
			Spells.advance(w)
			w.tick += 1
		assert_gt(w.spell_ball_root.size(), 0)
		assert_eq(w.spell_zone_kind.size(), 3)
		assert_eq(trial._echoes.size(), 1)
	assert_eq(w.spell_slots.size(), 3)


func test_mutations_are_opt_in_and_their_state_is_deterministic() -> void:
	var a := _world([Spells.FIREBALL], [&"first_light", &"fork"], [Vector2(7, 0)])
	var b := _world([Spells.FIREBALL], [&"first_light", &"fork"], [Vector2(7, 0)])
	for w: World in [a, b]:
		W.run(w, 26)
		W.run(w, 9, W.D)
	assert_eq(a.state_hash(), b.state_hash())
	a.trial_spells.frenzy(a)
	assert_ne(a.state_hash(), b.state_hash())
	b.trial_spells = null
	assert_false(SpellZones.read(b).has("trial"))
	assert_eq(Spells.read(b)["slots"][0]["cooldown_total"], 720, "campaign table unchanged")


func test_rapid_conduit_spends_six_weapon_hits_and_never_chains_into_itself() -> void:
	var w := _world(
		[Spells.SKY_STRIKE], [&"rapid_conduit", &"first_light"], [Vector2(3, 0), Vector2(6, 0)]
	)
	for i in 5:
		w.trial_spells.weapon_hit(w, w.actors.ids[1])
	assert_eq(_fx(w, Spells.FX_BOLT), 0)
	assert_eq(w.trial_spells.conduit_charge, 5)
	assert_false(w.trial_spells.last_trigger.has(&"rapid_conduit"))
	w.trial_spells.weapon_hit(w, w.actors.ids[2])
	assert_eq(w.trial_spells.last_trigger[&"rapid_conduit"], w.tick)
	assert_eq(_fx(w, Spells.FX_BOLT), 1)
	assert_eq(10000 - w.actors.hp[2], 10)
	assert_eq(10000 - w.actors.hp[1], 0)
	assert_eq(w.trial_spells.conduit_charge, 0)
	assert_true(w.trial_spells._echoes.is_empty())
	assert_eq(w.spell_cd[0], 18, "a weapon proc leaves the natural cooldown alone")
	W.run(w, 18)
	assert_eq(w.trial_spells._echoes.size(), 1, "First Light still repeats the natural cast")
	w.trial_spells.clear_phase(w)
	assert_true(w.trial_spells.last_trigger.is_empty())


func test_storm_chain_also_extends_conduit_without_spending_an_echo_or_charging_itself() -> void:
	var w := _world(
		[Spells.SKY_STRIKE],
		[&"rapid_conduit", &"storm_chain", &"first_light"],
		[Vector2(3, 0), Vector2(3, 1), Vector2(3, -1), Vector2(4, 3)]
	)
	w.trial_spells.ranks[Spells.SKY_STRIKE] = 4
	w.trial_spells.mastered.append(Spells.SKY_STRIKE)
	for i in TrialSpells.CONDUIT_HITS:
		w.trial_spells.weapon_hit(w, w.actors.ids[1])
	assert_eq(_fx(w, Spells.FX_BOLT), 1)
	assert_eq(_fx(w, Spells.FX_JUMP), 2)
	assert_eq(w.trial_spells.last_trigger[&"storm_chain"], w.tick)
	for i in range(1, 4):
		assert_eq(10000 - w.actors.hp[i], 28)
	assert_eq(w.actors.hp[4], 10000)
	assert_eq(w.trial_spells.conduit_charge, 0)
	assert_eq(w.trial_spells.take_feats(), 0)
	assert_true(w.trial_spells._echoes.is_empty())
	assert_eq(w.spell_cd[0], 18)
	W.run(w, 18)
	assert_eq(w.trial_spells._echoes.size(), 1)


func test_storm_chain_visits_three_different_enemies_per_bolt_and_scales_every_jump() -> void:
	var w := _world(
		[Spells.SKY_STRIKE], [&"storm_chain"], [Vector2(3, 0), Vector2(3, 1), Vector2(3, -1)]
	)
	w.trial_spells.ranks[Spells.SKY_STRIKE] = 4
	W.run(w, 18)
	assert_true(w.trial_spells.last_trigger.has(&"storm_chain"))
	assert_eq(_fx(w, Spells.FX_BOLT), 3)
	assert_eq(_fx(w, Spells.FX_JUMP), 6)
	for i in range(1, 4):
		assert_eq(10000 - w.actors.hp[i], 60, "one hit per bolt, including ranked jumps")
	assert_eq(w.trial_spells.take_feats(), 1)


func test_heartbloom_closes_the_centre_and_thorn_fence_stays_behind() -> void:
	var w := _world(
		[Spells.BLOOD_THORNS],
		[&"heartbloom", &"thorn_fence"],
		[Vector2(1, 0), Vector2(-1, 0), Vector2(3, 0), Vector2(-3, 0)]
	)
	w.actors.hp[0] -= 10
	W.run(w, 18)
	assert_eq(w.actors.max_hp[0] - w.actors.hp[0], 7, "the heal is capped at three")
	assert_eq(W.events(w, SimEvent.Kind.HEAL, &"spell_blood_thorns").size(), 1)
	assert_eq(10000 - w.actors.hp[1], 20, "melee range is covered")
	assert_eq(w.trial_spells.take_feats(), 1)
	assert_eq(w.spell_zone_kind[0], SpellZones.THORN_WALL)
	w.actors.set_pos(0, Vector2(8, 0))
	W.run(w, 30)
	assert_eq(w.spell_zone_pos[0], Vector2.ZERO)
	assert_eq(10000 - w.actors.hp[1], 20, "the lasting fence is a hollow ring")
	assert_eq(10000 - w.actors.hp[3], 24)
	W.run(w, 150)
	assert_true(w.spell_zone_kind.is_empty())


func test_crosscut_hits_sideways_and_return_uses_the_new_player_position() -> void:
	var w := _world(
		[Spells.ICE_LANCES],
		[&"crosscut", &"ice_return"],
		[Vector2(4, 0), Vector2(0, 2), Vector2(-2, 0), Vector2(4, 2.5)]
	)
	W.run(w, 18)
	assert_eq(_fx(w, Spells.FX_LANCE), 9, "three main lances and two branches each")
	assert_eq(10000 - w.actors.hp[4], 8, "only the perpendicular shard reaches this target")
	assert_eq(SpellZones.read(w)["trial"]["needles"].size(), 3)
	w.actors.set_pos(0, Vector2(0, 4))
	w.add_dummy(Vector2(2, 2), 0.35, 10000)
	W.run(w, 35)
	assert_eq(10000 - w.actors.hp[5], 0)
	W.run(w, 1)
	assert_eq(10000 - w.actors.hp[5], 8)
	assert_eq(_fx(w, Spells.FX_LANCE), 12, "one return per original lance")
	assert_true(w.trial_spells._returning.is_empty())
	assert_eq(w.trial_spells.take_feats(), 1)


func test_corrosive_pull_moves_a_nearby_enemy_and_dashing_detonates_the_pool_once() -> void:
	var w := _world(
		[Spells.VENOM_ORB], [&"corrosive_pull", &"toxic_burst"], [Vector2(5, 0), Vector2(5, 4.2)]
	)
	W.run(w, 60)
	assert_eq(w.spell_zone_kind[0], SpellZones.POOL)
	assert_lt(w.actors.pos(2).y, 4.2)
	assert_eq(w.actors.hp[2], 10000, "outside the normal pool")
	W.run(w, 9, W.D)
	assert_true(w.spell_zone_kind.is_empty())
	assert_eq(_fx(w, Spells.FX_DISCHARGE), 1)
	assert_eq(10000 - w.actors.hp[2], 12, "the larger burst reaches the second target")


func test_static_tide_changes_the_live_radius_and_chain_field_reaches_outside() -> void:
	var w := _world(
		[Spells.STATIC_FIELD],
		[&"static_tide", &"chain_field"],
		[Vector2(1, 0), Vector2(3.7, 0), Vector2(5.2, 0)]
	)
	W.run(w, 18)
	assert_eq(w.spell_zone_r[0], 2.5)
	assert_eq(10000 - w.actors.hp[1], 4)
	assert_eq(10000 - w.actors.hp[2], 4)
	assert_eq(w.actors.hp[3], 10000, "one jump per pulse")
	W.run(w, 120)
	assert_eq(w.spell_zone_r[0], 5.0)
	assert_lt(w.actors.hp[3], 10000, "the next enemy receives the arc after expansion")
	assert_eq(w.trial_spells.take_feats(), 1)
	W.run(w, 90)
	assert_almost_eq(w.spell_zone_r[0], 3.125, 0.01)


func test_storm_eye_follows_aim_and_deep_freeze_reaches_the_third_pulse() -> void:
	var w := _world([Spells.BLIZZARD], [&"storm_eye", &"deep_freeze"], [Vector2(6, 0)])
	W.run(w, 18)
	assert_lt(w.spell_zone_pos[0].x, 6.0)
	W.run(w, 59)
	assert_eq(w.actors.frozen_t[1], 0)
	assert_eq(w.spell_zone_pos[0], Vector2(3, 0), "the storm reached the cursor")
	W.run(w, 1)
	assert_eq(w.actors.frozen_t[1], 47, "0.8 seconds less one resolved tick")
	assert_eq(_fx(w, Spells.FX_NOVA), 1)


func test_mirror_shares_one_echo_with_first_light_and_altars_cancel_all_pending_casts() -> void:
	var w := _world([Spells.ICE_LANCES], [&"first_light", &"ice_return"], [Vector2(4, 0)])
	w.trial_spells.queue_echo()
	w.trial_spells.queue_echo()
	W.run(w, 18)
	assert_eq(w.trial_spells._echoes.size(), 1)
	assert_eq(w.trial_spells._returning.size(), 1)
	w.trial_spells.clear_phase(w)
	var hp := w.actors.hp[1]
	assert_true(w.trial_spells.paused)
	assert_true(w.trial_spells._echoes.is_empty())
	assert_true(w.trial_spells._returning.is_empty())
	assert_true(w.spell_fx_kind.is_empty())
	w.trial_spells.queue_echo()
	W.run(w, 480)
	assert_eq(w.actors.hp[1], hp)
	assert_true(w.spell_fx_kind.is_empty())
	w.trial_spells.begin_wave(w, [])
	w.trial_spells.queue_echo()
	w.trial_spells.queue_echo()
	W.run(w, 40)
	assert_eq(_fx(w, Spells.FX_LANCE), 2, "one queued copy, never two")


func test_three_spells_stay_staggered_even_if_every_slot_is_ready() -> void:
	var w := _world([Spells.FIREBALL, Spells.SKY_STRIKE, Spells.METEOR], [], [Vector2(4, 0)])
	assert_eq(w.spell_cd, PackedInt32Array([18, 108, 198]))
	w.spell_cd.fill(0)
	W.run(w, 1)
	assert_eq(w.spell_cast_tick, PackedInt32Array([0, -1, -1]))
	W.run(w, TrialSpells.CAST_GAP * 2)
	assert_eq(w.spell_cast_tick, PackedInt32Array([0, 36, 72]))
