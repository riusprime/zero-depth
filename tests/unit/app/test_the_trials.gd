extends GutTest

const TrialWorld := preload("res://src/app/the_trials/trial_world.gd")
const Ledger := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const Seal := preload("res://src/app/the_trials/turning_seal.gd")
const Crowd := preload("res://src/app/the_trials/acclaim.gd")
const Director := preload("res://src/app/the_trials/phase_director.gd")
const Bot := preload("res://scripts/balance/trials_playtest.gd")
const K := ActorStore.Kind
var repo: ContentRepository


func _world(number := 114) -> TrialWorld:
	if repo == null:
		repo = ContentRepository.load_all()
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"starfall")
	var w: TrialWorld = PlaygroundScenario.build(
		repo, &"gun", biome, Vector2i(3, 3), false, TrialWorld, number
	)
	w.prepare(repo)
	return w


func _advance(w: TrialWorld, ticks: int) -> void:
	for i in ticks:
		w.step(InputFrame.new())


func _claim(w: TrialWorld, n: int) -> void:
	assert_true(w.at_altars())
	for i in 100:
		var to := w.altars[n] - w.player_pos()
		w.step(InputFrame.make(Vector2i(to.normalized() * 127.0), Kin.angle_of(to), 0, 0, 0))
		if w.nearby == n:
			break
	assert_eq(w.nearby, n)
	w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
	assert_false(w.at_altars())
	assert_eq(w.combat_ticks, 0)


func _clear_pack(w: TrialWorld) -> void:
	for i in range(1, w.actors.size()):
		w.actors.invuln[i] = 0
		var point := w.actors.pos(i)
		Damage.hit(w, i, 10000000, 0, 0, w.take_root(), SimEvent.TAG_AREA, point, point)


func test_walk_up_to_an_altar_to_commit_and_leave_the_campaign_untouched() -> void:
	var w := _world()
	_advance(w, 60)
	assert_eq(w.combat_ticks, 0)
	assert_eq(w.phase_number, 0)
	assert_eq(w.actors.size(), 1)
	assert_eq(w.altar_ids, Ledger.STARTERS)
	assert_false(w.choose(-1))
	assert_false(w.choose(1))
	w.step(InputFrame.make(Vector2i.ZERO, 0, 0, InputFrame.SHOOT, InputFrame.INTERACT))
	assert_eq(w.shot_count, 0)
	assert_null(w.heat)
	assert_true(w.spell_slots.is_empty())
	_claim(w, 1)
	assert_eq(w.phase_number, 1)
	assert_eq(w.spell_slots, PackedInt32Array([Spells.FIREBALL]))
	assert_true(w.ledger.mutations.has(&"fork"))
	assert_false(w.choose(1))
	assert_eq(w.player.dash_cooldown_ticks, 84)
	assert_eq(w.spell_rules.slots, 5)
	var normal := PlaygroundScenario.build(repo, &"gun", repo.get_def(&"biomes", &"ruins"))
	assert_not_null(normal.heat)
	assert_null(normal.trial_spells)
	assert_ne(normal.player.dash_cooldown_ticks, w.player.dash_cooldown_ticks)
	assert_eq(normal.reward_table.shard_permille, 1000)
	assert_eq(normal.boss_table_of_kind(K.GATEKEEPER).attacks[0].damage, 22)
	assert_lt(w.boss_table_of_kind(K.GATEKEEPER).attacks[0].damage, 22)
	assert_eq(normal.stat_tables[Stats.Stat.CRIT_CHANCE].cap, 750)


func test_one_actual_played_phase_per_starter_ends_in_one_frozen_free_pick() -> void:
	for starter in 3:
		var w := _world(113)
		_claim(w, starter)
		assert_eq(w.ledger.mutations[0], Ledger.STARTER_MUTATIONS[Ledger.STARTERS[starter]])
		var peak := 0
		var longest_gap := 0
		var quiet := 0
		var saw_tell := false
		for i in 3000:
			if w.ledger.pending() or w.player_dead():
				break
			w.step(Bot.play(w))
			peak = maxi(peak, w.actors.size() - 1)
			quiet = quiet + 1 if w.actors.size() == 1 else 0
			longest_gap = maxi(quiet, longest_gap)
			saw_tell = saw_tell or not w.director.marks.is_empty()
		assert_false(w.player_dead())
		assert_eq(w.combat_ticks, 1800)
		assert_lte(peak, w.director.limit)
		assert_true(saw_tell)
		assert_gte(w.director.group_count, 4)
		assert_lt(longest_gap, 200)
		assert_eq(w.ledger.phase, &"draft")
		assert_eq(w.ledger.crowns, 3)
		assert_gt(w.phase_kills, 0)
		assert_gt(w.phase_dps(), 0)
		assert_eq(w.actors.size(), 1)
		assert_true(w.trial_spells.paused)
		assert_true(w.spell_zone_kind.is_empty())
		assert_eq(w.projectiles.size(), 0)
		var before := w.tick
		_advance(w, 80)
		assert_eq(w.tick, before)
		assert_true(w.choose(0))
		assert_eq(w.phase_number, 2)
		assert_false(w.ledger.pending())
		assert_eq(w.phase_damage, 0)


func test_empty_floor_does_not_clear_and_slow_build_gets_capped_reinforcements() -> void:
	var w := _world()
	_claim(w, 1)
	_clear_pack(w)
	_advance(w, 3)
	assert_false(w.ledger.pending())
	assert_false(w.choosing_card())
	_advance(w, 80)
	assert_gt(w.director.group_count, 1)
	assert_gt(w.actors.size(), 1)
	w.actors.invuln[0] = 2000
	w.spell_cd[0] = 3000
	w.next_seal = 3000
	var peak := 0
	for i in 800:
		w.step(InputFrame.new())
		peak = maxi(peak, w.actors.size() - 1)
	assert_eq(peak, w.director.limit)
	assert_eq(w.ledger.wave, 0)
	assert_eq(w.ledger.crowns, 0)
	var kills := w.kills
	w.combat_ticks = w.director.duration - 1
	_advance(w, 1)
	assert_true(w.choosing_card())
	assert_eq(w.kills, kills, "surviving enemies leave without kill credit")
	assert_eq(w.actors.size(), 1)


func test_healing_a_hit_does_not_count_as_an_untouched_phase() -> void:
	for damaged in [true, false]:
		var w := _world()
		_claim(w, 1)
		if damaged:
			var cursor := w.last_event_seq()
			var p := w.player_pos()
			Damage.hit(w, 0, 9, 0, w.actors.ids[1], w.take_root(), SimEvent.TAG_AREA, p, p)
			assert_lt(w.actors.hp[0], w.actors.max_hp[0])
			w.actors.hp[0] = w.actors.max_hp[0]
			w._tally(cursor)
		w.combat_ticks = w.director.duration - 1
		_advance(w, 1)
		assert_eq(w.court.points, 0 if damaged else 2)


func test_dusk_mirror_rewards_a_dodge_during_frenzy_without_chaining_crowd_points() -> void:
	var w := _world()
	_claim(w, 1)
	w.ledger.relics.append(&"dusk_mirror")
	w.court.cheer(w, 7)
	w.court.advance(w, w.last_event_seq(), false, true)
	assert_eq(w.court.dodge_tick, w.tick)
	w.equipment.respond(w, w.ledger, w.court.dodge_tick == w.tick, false)
	assert_eq(w.court.points, 0)
	assert_true(w.trial_spells._echo_ready)


func test_reference_hp_is_fixed_across_loadouts_and_scales_by_phase() -> void:
	assert_eq(Director.benchmark(1), 40)
	assert_eq(Director.benchmark(6), 67)
	assert_eq(Director.benchmark(12), 122)
	assert_eq(Director.benchmark(18), 240)
	assert_eq(Director.benchmark(24), 414)
	var low := _world()
	var high := _world()
	high.ledger.upgrades = {&"damage": 20, &"crit_chance": 6, &"spell_damage": 10}
	_claim(low, 1)
	_claim(high, 1)
	assert_eq(low.actors.max_hp, high.actors.max_hp)
	var hp := 0
	var times := {1: 18, 6: 18, 12: 21, 24: 27, 30: 30, 500: 32, 10000000: 32}
	for phase in times:
		var expected := Director.benchmark(phase)
		assert_eq(Director.health(phase, K.GATEKEEPER), expected * times[phase])
		assert_gt(Director.health(phase, K.NEEDLE), hp)
		hp = Director.health(phase, K.NEEDLE)
		assert_gt(Director.health(phase, K.WARDEN), hp)
		assert_lte(Director.health(phase, K.WARLORD), 1000000000)


func _summon(w: TrialWorld) -> void:
	w.combat_ticks = Director.STAR_AT - Director.TELL - 1
	_advance(w, 1)
	assert_eq(w.director.due, Director.STAR_AT)
	assert_eq(w.star_id, -1)
	assert_eq(w.director.marks.size(), 1)
	w.combat_ticks = Director.STAR_AT - 1
	_advance(w, 1)
	assert_gt(w.star_id, 0)
	assert_gt(w.actors.index_of(w.star_id), 0)


func test_an_elite_remaining_at_the_bell_must_be_defeated_before_loot() -> void:
	var w := _world()
	w.ledger.wave = 2
	_claim(w, 1)
	_summon(w)
	w.combat_ticks = w.director.duration - 1
	_advance(w, 120)
	assert_false(w.ledger.pending())
	assert_true(w.combat_ticks > w.director.duration)
	assert_true(w.director.marks.is_empty())
	_clear_pack(w)
	_advance(w, 8)
	assert_true(w.choosing_card())
	assert_eq(w.ledger.phase, &"draft")
	assert_eq(w.ledger.crowns, Ledger.PAYOUT)
	assert_true(w.choose(0))
	assert_eq(w.ledger.phase, &"shop")
	assert_true(w.choose(-1))
	assert_eq(w.phase_number, 4)


func test_five_champions_and_bonus_altars_carry_the_build_forward() -> void:
	var w := _world()
	_claim(w, 1)
	var shops := 0
	var spent := 0
	for phase in range(1, 31):
		assert_eq(w.phase_number, phase)
		assert_false(w.ledger.pending())
		assert_eq(w.actors.hp[0], w.actors.max_hp[0])
		assert_eq(w.projectiles.size(), 0)
		if w.director.marked():
			_summon(w)
			var kind := w.actors.kinds[w.actors.index_of(w.star_id)]
			if phase % 6 == 0:
				assert_eq(kind, Director.CHAMPIONS[(w.cycle() - 1) % 4])
			else:
				assert_eq(kind, Director.ELITES[(w.cycle() - 1) % 3])
			for attempt in 8:
				if w.actors.index_of(w.star_id) < 0:
					break
				_clear_pack(w)
				_advance(w, 8)
			assert_lt(w.actors.index_of(w.star_id), 0)
			assert_false(w.choosing_card(), "a fast kill still requires survival")
		w.combat_ticks = w.director.duration - 1
		_advance(w, 1)
		assert_true(w.choosing_card())
		assert_eq(w.ledger.wave, phase)
		assert_eq(w.ledger.phase, &"draft")
		var current := w.ledger.spells.duplicate()
		var incoming := w.ledger.offers[2].id
		var rank := w.ledger.spell_rank(incoming)
		if current.size() == 5:
			assert_true(w.ledger.school_offers.is_empty())
			assert_true(incoming in current)
			assert_false(w.choose(2, 0), "the school selector closes on the fifth spell")
		assert_true(w.choose(2))
		if current.size() == 5:
			assert_eq(w.ledger.spells, current)
			assert_gt(w.ledger.spell_rank(incoming), rank)
		else:
			assert_eq(w.ledger.spells, current + [incoming])
		if phase % 3 == 0:
			shops += 1
			assert_eq(w.ledger.phase, &"shop")
			if w.ledger.can_choose(2):
				spent += w.ledger.offers[2].price
				assert_true(w.choose(2))
			else:
				assert_true(w.choose(-1))
		if phase % 4 == 0 and phase <= 20:
			assert_eq(w.ledger.phase, &"bonus_relic")
			assert_eq(w.actors.size(), 1)
			assert_eq(w.altar_ids.size(), 3)
			_claim(w, 0)
		assert_eq(w.spell_slots.size(), mini(5, phase + 1))
		for index in w.ledger.spells.size():
			assert_eq(w.spell_slots[index], w.SPELL_IDS[w.ledger.spells[index]])
		assert_true(w.ledger.relics.has(&"pilgrims_thread"))
		assert_true(w.ledger.mutations.has(&"fork"))
		assert_eq(w.ledger.crowns, phase * 3 - spent)
	assert_eq(shops, 10)
	assert_eq(w.phase_number, 31)
	assert_eq(w.cycle(), 6)
	assert_eq(w.ledger.relics.size(), 6)
	assert_eq(w.spell_slots.size(), 5)
	assert_false(w.boss_alive())
	assert_false(w.trial_spells.paused)
	for id in w.ledger.spells:
		var k: int = w.SPELL_IDS[id]
		assert_eq(w.trial_spells.ranks.get(k, 0), w.ledger.spell_rank(id))


func test_build_uses_each_baseline_once_and_caps_automatic_spells() -> void:
	var w := _world()
	var before := w.player.move_speed
	w.ledger.upgrades = {
		&"max_hp": 2,
		&"damage": 2,
		&"move_speed": 1,
		&"spell_cooldown": 2,
		&"dash_cooldown": 2,
		&"crit_chance": 8,
		&"crit_damage": 8,
		&"area": 2,
		&"armour": 2,
		&"attack_speed": 2,
		&"regen": 2,
	}
	w.actors.hp[0] = 55
	_claim(w, 2)
	w.ledger.spells.append_array([&"blizzard", &"blood_thorns", &"venom_orb", &"leech", &"meteor"])
	w._apply_build()
	w._apply_build()
	assert_eq(w.actors.hp[0], 95)
	assert_eq(w.actors.max_hp[0], 140)
	assert_eq(w.player.bolt_damage_permille, 1400)
	assert_almost_eq(w.player.move_speed, before * 1.10, 0.00001)
	assert_eq(w.player.dash_cooldown_ticks, 67)
	assert_almost_eq(w.trial_spells.cooldown_multiplier, 0.8, 0.00001)
	assert_eq(w.spell_slots.size(), 5)
	assert_eq(w.spell_levels, PackedInt32Array([1, 1, 1, 1, 1]))
	assert_false(Spells.held(w, Spells.METEOR))
	assert_eq(Stats.crit_chance(w), 850)
	assert_eq(Stats.crit_mult(w), 4300)
	assert_eq(Stats.armour_permille(w), 860)
	assert_almost_eq(Stats.area(w, 1.0), 1.24, 0.001)
	assert_eq(Stats.value(w, Stats.Stat.ATTACK_SPEED), 2000)
	assert_gt(AttackRate.weapon_rate(w), 1000)
	w.actors.invuln[0] = 90
	_advance(w, 60)
	assert_eq(w.actors.hp[0], 97)


func test_mastery_belongs_to_the_spell_with_both_mutations() -> void:
	var w := _world()
	_claim(w, 1)
	var book := w.ledger
	assert_false(book.mastered(&"fireball"))
	assert_true(book.mastered(&"fireball", &"afterburn"))
	book.mutations.append(&"afterburn")
	book.spells.append(&"meteor")
	book.upgrades[&"spell_damage"] = 1
	w._apply_build()
	assert_eq(w.trial_spells.mastered, PackedInt32Array([Spells.FIREBALL]))
	var i := 1
	w.player.crit_chance_permille = 0
	w.actors.hp[i] = 1000
	w.actors.max_hp[i] = 1000
	w.actors.invuln[i] = 0
	var fire := Spells.table(w, Spells.FIREBALL)
	var meteor := Spells.table(w, Spells.METEOR)
	assert_eq(Spells.hit(w, i, 40, w.take_root(), w.centre, fire), 70)
	assert_eq(Spells.hit(w, i, 40, w.take_root(), w.centre, meteor), 50)


func test_frenzy_waits_during_an_altar_visit() -> void:
	var w := _world()
	w.ledger.wave = 3
	_claim(w, 1)
	w.court.cheer(w, 7)
	w.combat_ticks = w.director.duration - 1
	_advance(w, 1)
	assert_true(w.choose(0))
	assert_true(w.at_altars())
	var remaining := w.trial_spells.frenzied_until - w.tick
	var hp := w.actors.hp[0]
	_advance(w, 120)
	assert_eq(w.actors.hp[0], hp)
	assert_eq(w.trial_spells.frenzied_until - w.tick, remaining)
	_claim(w, 0)
	assert_eq(w.trial_spells.frenzied_until - w.tick, remaining)
	assert_lte(w.spell_cd[0], 1)


func test_thorn_guard_changes_the_weapon_and_can_chain_swings_while_held() -> void:
	var w := _world()
	_claim(w, 0)
	assert_true(PlayerBuild.has_blade(w))
	assert_false(PlayerBuild.has_gun(w))
	assert_eq(w.player.damage_taken_permille, 800)
	assert_eq(w.ledger.spells[0], &"blood_thorns")
	assert_eq(w.ledger.mutations[0], &"heartbloom")
	assert_eq(w.player.skill.kind, SkillTable.Kind.SCATTER_BLAST)
	w.actors.hp[0] = 50
	w.actors.invuln[0] = 400
	w.spell_cd[0] = 400
	for i in range(1, w.actors.size()):
		w.actors.set_pos(i, w.player_pos() + Vector2(1.0, 0))
		w.actors.hp[i] = 10000
		w.actors.frozen_t[i] = 400
	w.build_state.facing_angle = 0
	var swings := 0
	var last_root := w.swing_root
	for step in 160:
		w.step(InputFrame.make(Vector2i.ZERO, 0, 50, InputFrame.PRIMARY, 0))
		if w.swing_root != last_root:
			swings += 1
			last_root = w.swing_root
	assert_gt(swings, 4)
	assert_gt(w.phase_damage, 0)
	assert_gt(w.actors.hp[0], 50, "a spin healed the Keeper")
	assert_gt(w.shot_count, 0, "the finisher launches a blade wave")


func test_a_moving_breaker_cannot_take_the_same_finisher_wave_every_tick() -> void:
	var w := _world(192)
	w.ledger.wave = 2
	w.actors.set_pos(0, w.altars[0])
	w.step(InputFrame.new())
	w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
	var sources := {}
	var first_hit := -1
	for step in 2300:
		if w.choosing_card() or w.player_dead():
			break
		var before := w.last_event_seq()
		w.step(Bot.play(w))
		for e in w.events_since(before):
			if e.kind != SimEvent.Kind.DAMAGE or e.target_id != w.star_id:
				continue
			if first_hit < 0:
				first_hit = w.combat_ticks
			if e.effect_id == BladeWave.ID:
				assert_false(sources.has(e.root_id), "one hit per wave on the same actor")
				sources[e.root_id] = true
	assert_false(sources.is_empty())
	assert_gt(w.combat_ticks - first_hit, 5 * w.SECOND)


func test_bonus_relic_effects_respect_their_trigger_and_health_cap() -> void:
	var w := _world()
	_claim(w, 1)
	var book := w.ledger
	book.relics.append_array(
		[&"choir_bell", &"glass_star", &"iron_vow", &"storm_dial", &"void_boots"]
	)
	w._apply_build()
	w.equipment.respond(w, book, false, true)
	assert_eq(w.actors.hp[0], 100)
	assert_eq(Stats.damage_permille(w), 1350)
	assert_eq(w.player.damage_taken_permille, 1200)
	w.actors.hp[0] = 30
	w.equipment.defend(w, book)
	assert_eq(w.player.damage_taken_permille, 900)
	w.equipment.respond(w, book, false, true)
	assert_eq(w.actors.hp[0], 40)
	var cursor := w.last_event_seq()
	w.kit.skill_cd = 100
	w.dash_cooldown_left = 40
	w.emit_event(SimEvent.Kind.SKILL_USED, 0, 0, 0, w.centre)
	var e := w.emit_event(SimEvent.Kind.DAMAGE, 0, w.actors.ids[0], w.actors.ids[1], w.centre)
	e.tags = SimEvent.TAG_CRIT
	w.equipment.advance(w, book, cursor, 10)
	assert_eq(w.kit.skill_cd, 85)
	assert_eq(w.dash_cooldown_left, 0)


func test_spark_engine_and_ruby_heart_only_charge_from_player_actions() -> void:
	var w := _world()
	_claim(w, 1)
	w.ledger.relics.append_array([&"spark_engine", &"ruby_heart"])
	w._apply_build()
	w.spell_cd[0] = 300
	w.actors.hp[0] = 60
	for n in 8:
		w.tick += 1
		w.shot_tick = w.tick - 1
		w.shot_cd = 9
		var cursor := w.last_event_seq()
		var owner := w.actors.ids[0] if n >= 4 else 123
		w.emit_event(SimEvent.Kind.KILL, owner, owner, 10 + n, w.centre)
		w.equipment.advance(w, w.ledger, cursor, n)
		if n == 6:
			assert_eq(w.actors.hp[0], 60)
			assert_eq(w.spell_cd[0], 300)
	assert_eq(w.actors.hp[0], 63)
	assert_eq(w.spell_cd[0], 240)


func test_ground_event_rotation_exhausts_its_bag_before_repeating() -> void:
	var w := _world()
	_claim(w, 1)
	var last := -1
	for lap in 6:
		var seen := {}
		for n in Seal.COUNT:
			w._start_seal()
			assert_ne(w.seal.pattern, last)
			last = w.seal.pattern
			seen[last] = true
		assert_eq(seen.size(), Seal.COUNT)


func test_a_seal_has_a_real_gap_hits_once_and_can_strike_an_elite() -> void:
	var w := _world()
	var s := w.seal
	var id := Elites.spawn(w, K.BREAKER, w.centre + Vector2(0, 4), Elites.Source.DEV)
	var i := w.actors.index_of(id)
	w.actors.invuln[i] = 0
	s.start(w, w.RADIUS, 0, 0)
	var elite_hits := 0
	for tick in Seal.WARNING + Seal.TRAVEL + Seal.RECOVERY:
		s.advance(w)
		if s.elite_hit:
			elite_hits += 1
	assert_eq(_lost_hp(w, i), 155)
	assert_eq(elite_hits, 1)
	assert_eq(w.actors.hp[0], w.player.hp)
	assert_false(s.active)
	s.start(w, w.RADIUS, 0, 4.0)
	for tick in Seal.WARNING + Seal.TRAVEL:
		w.actors.invuln[0] = 0
		s.advance(w)
	assert_eq(_lost_hp(w, 0), Seal.PLAYER_DAMAGE)


func test_a_nearby_seal_defers_the_next_windup_and_leaves_existing_tells_alone() -> void:
	var w := _world()
	_claim(w, 1)
	# Inside five metres the Needle flees, so it cannot start a windup there.
	w.add_enemy(K.NEEDLE, w.centre + Vector2(7.0, 0.0))
	var a := w.actors
	var waiting := a.size() - 1
	a.state[1] = EnemyAi.State.WINDUP
	a.state_t[1] = 9
	a.state[waiting] = EnemyAi.State.MOVE
	a.cd[waiting] = 0
	w._space_attacks()
	assert_eq(a.cd[waiting], 0, "room for the Needle before the band arrives")
	w.actors.set_pos(0, w.centre)
	w.seal.start(w, w.RADIUS, 0, 4)
	w.seal.age = Seal.WARNING + Seal.TRAVEL / 2
	w._space_attacks()
	assert_eq(a.cd[waiting], w.DELAY_TICKS)
	assert_eq(a.state[1], EnemyAi.State.WINDUP)
	assert_eq(a.state_t[1], 9)


func _lost_hp(w: TrialWorld, i: int) -> int:
	return w.actors.max_hp[i] - w.actors.hp[i]


func test_crowd_decays_and_a_chain_can_trigger_only_one_six_second_frenzy() -> void:
	var w := _world()
	_claim(w, 1)
	var c := w.court
	c.cheer(w, 4)
	assert_eq(c.stir_tick, w.tick)
	w.tick += Crowd.QUIET + Crowd.DECAY
	c.advance(w, w.last_event_seq(), false, false)
	assert_eq(c.points, 3)
	c.cheer(w, 4)
	assert_eq(c.frenzies, 1)
	assert_eq(c.points, 0)
	assert_eq(w.trial_spells.frenzied_until, w.tick + 360)
	assert_lte(w.spell_cd[0], 1)
	c.cheer(w, 14)
	assert_eq(c.frenzies, 1)
	assert_eq(c.points, 0)


func test_circle_blocks_a_dash_at_the_rim_and_a_dead_keeper_stays_down() -> void:
	var w := _world()
	_claim(w, 1)
	assert_eq(w.RADIUS * 2.0, 30.0)
	assert_eq(w.trial_spells.orb_rim_m, 14.5)
	for wall in w.walls:
		assert_almost_eq((wall.center - w.centre).length() - wall.half.x, 15.0, 0.001)
	w.actors.set_pos(0, w.centre + Vector2(w.RADIUS - 1, 0))
	w.step(InputFrame.make(Vector2i(127, 0), 0, 100, 0, InputFrame.DASH))
	_advance(w, 12)
	assert_lte(w.player_pos().distance_to(w.centre), w.RADIUS)
	Damage.hit(w, 0, 500, 2, 2, w.take_root(), 0, w.centre, w.player_pos())
	assert_true(w.player_dead())
	var tick := w.tick
	_advance(w, 60)
	assert_eq(w.tick, tick)
	assert_eq(w.ledger.crowns, 0)
