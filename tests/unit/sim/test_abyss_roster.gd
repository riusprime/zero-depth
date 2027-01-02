extends GutTest
## All four campaign characters traverse the same arena using actual movement,
## ability input, recharge and collision. Fixtures move to the boss room or
## apply threshold damage only to establish a test's own starting state.

const S := AbyssState.Mode
const H := FloorPlan.Roster
const HEROES := [&"gun", &"blade", H.SPIRIT, H.RIG]


func _fight(hero: StringName, near := 6.0, cycle := 1) -> World:
	var repo := SharedContent.repo()
	var run := SaveLab.run_state(42, 3, hero)
	for n in range(2, cycle + 1):
		run.loop_floors += run.table.floors
		run.loop = n
		run._draw_loop_biomes()
		LoopRules.draw(run)
	if cycle > 1:
		run.affinity = &"storm"
	run.routes.resize(run.run_floor())
	run.routes[run.run_floor() - 1] = Routes.Route.DEEP
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.repo = repo
	plan.build()
	assert_eq(plan.err, "")
	var w := plan.world
	w.boss_flow.arrive_left = 0
	w.actors.set_pos(0, w.floor_layout.boss_spawn + Vector2(near, 0.0))
	if hero == H.SPIRIT:
		(w as H.Hero).hunt.reset(w.player_pos())
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 2)
	assert_true(w.boss_flow.door_sealed())
	return w


func _gate(w: World) -> void:
	var z := w.boss_fight.abyss
	var i := w.actors.index_of(z.actor_id)
	# Stage only the traversal. Ordered defense and damage routing have their own integration tests.
	AbyssAnchors.begin(w, i, z)
	assert_eq(z.state, S.CONSUME)


func _walk(w: World, first: int, waste_one := false) -> int:
	var z := w.boss_fight.abyss
	var start := z.clock
	var had := 0
	var left := z.duration
	var move := Vector2i.ZERO
	var facing := 0
	var tick := 0
	var no_dash := Curses.no_dash(w)
	var wasted := -1
	var missed := false
	while z.state == S.CONSUME and tick < z.duration + 75:
		var frame := InputFrame.new()
		var done := AbyssAnchors.count(z.broken)
		if done != had:
			left = z.remaining
			had = done
		if tick % 6 == 0:
			var goal := z.anchor(w, (first + done) % 4)
			var to := goal - w.player_pos()
			var dist := Kin.length(to)
			if dist < 0.01:
				to = goal - z.center
			facing = Kin.angle_of(to)
			move = InputLatch.quantize_move(to.normalized()) if dist > 1.2 else Vector2i.ZERO
			if waste_one and w.dash_cooldown_left > 0:
				move = Vector2i.ZERO
			if done >= z.need:
				move = Vector2i.ZERO
			elif not w.is_dashing() and w.dash_cooldown_left == 0:
				if waste_one:
					# A complete missed dash. Its cooldown gets no credit.
					waste_one = false
					wasted = tick
					facing = 1024
					move = Vector2i(0, SimTick.MOVE_MAX)
					frame.pressed = InputFrame.DASH
				elif dist < (1.95 if no_dash else 3.2):
					move = InputLatch.quantize_move(to.normalized())
					frame.pressed = InputFrame.DASH
		frame.move = move
		frame.aim_angle = facing
		w.step(frame)
		if wasted >= 0 and not missed and tick - wasted > w.player.dash_ticks:
			assert_eq(z.broken, 0)
			assert_gt(w.dash_cooldown_left, AbyssAnchors.RECHARGE_CAP)
			missed = true
		tick += 1
		if z.failures > 0:
			break
	assert_eq(z.state, S.RUPTURE)
	assert_eq(z.failures, 0)
	assert_eq(AbyssAnchors.count(z.consumed), z.need)
	assert_gt(left, 0)
	if wasted >= 0 or waste_one:
		assert_true(missed)
	gut.p(
		(
			"ABYSS_WALK | %d anchors | %d ticks to rupture | %d left at contact"
			% [z.need, z.clock - start, left]
		)
	)
	return left


func test_both_events_by_movement_only_for_every_hero_with_one_full_missed_dash() -> void:
	for hero: StringName in HEROES:
		var w := _fight(hero)
		var hp := w.actors.hp[0]
		var z := w.boss_fight.abyss
		w.dash_cooldown_left = ItemProcs.dash_cooldown_ticks(w)
		_gate(w)
		assert_eq(w.dash_cooldown_left, 150)
		assert_lt(Kin.length(AbyssBattle.pull(w)), w.player.move_speed)
		var left := _walk(w, 0, true)
		assert_gte(left, 30, String(hero))
		assert_eq(z.phase, 1)
		_gate(w)
		assert_eq(AbyssReader.read(w).retry_remaining, 0)
		_walk(w, 1)
		assert_eq(z.phase, 2)
		assert_eq(hp, w.actors.hp[0], String(hero))
		assert_eq(w.actors.pos(w.actors.index_of(z.actor_id)), z.center)


func test_longest_recharge_and_every_live_curse_still_allow_both_late_loop_events() -> void:
	for hero: StringName in HEROES:
		var w := _fight(hero, 6.0, 5)
		assert_eq(w.loop, 5)
		assert_eq(w.loop_rules.size(), 4)
		var rooted := -1
		for i in w.ev.curses.size():
			var c := w.ev.curses[i]
			if c.retired:
				continue
			if c.effect == Curses.Effect.NO_DASH:
				rooted = i
			else:
				assert_true(Curses.add(w, i), String(c.id))
		# The Spiral pact also applies to the all-curses route, even with zero chest weight.
		assert_eq(w.curses_owned.size(), 7)
		assert_true(Curses.owned(w, EventLab.curse_index(w, &"wound_spiral")))
		assert_eq(ItemProcs.dash_cooldown_ticks(w), 618)
		var hp := w.actors.hp[0]
		for second in [false, true]:
			if second:
				assert_true(Curses.add(w, rooted))
				assert_true(Curses.no_dash(w))
			w.dash_cooldown_left = ItemProcs.dash_cooldown_ticks(w)
			Curses.on_player_hit(w)
			Heat.add(w, w.heat.table.max_milli())
			assert_eq(w.cs.stun_t, 12)
			assert_eq(w.heat.stall, 72)
			_gate(w)
			var z := w.boss_fight.abyss
			assert_eq(w.dash_cooldown_left, 150)
			assert_between(z.duration, 900, 1650)
			Curses.on_ability_use(w)
			var left := _walk(w, 1 if second else 0, not second)
			assert_gte(left, 30, String(hero))
			assert_eq(w.actors.hp[0], hp)
			assert_eq(w.damage_taken, 0)
			assert_eq(w.dash_ticks_left, 0)
			assert_eq(z.exposed, 540)


func test_rooted_can_deliver_all_five_without_motion_credit_or_invulnerability() -> void:
	var w := _fight(&"blade")
	for j in w.ev.curses.size():
		var c := w.ev.curses[j]
		if c.effect == Curses.Effect.NO_DASH or c.effect_2 == Curses.Effect.NO_DASH:
			Curses.add(w, j)
			break
	assert_true(Curses.no_dash(w))
	_gate(w)
	var press := InputFrame.new()
	press.pressed = InputFrame.DASH
	w.step(press)
	assert_eq(w.boss_fight.abyss.broken, 0)
	assert_eq(w.boss_fight.abyss.pull_break, 0)
	_walk(w, 0)
	_gate(w)
	_walk(w, 1)
	assert_eq(w.dash_ticks_left, 0)
	assert_eq(w.dash_cooldown_left, 0)
	assert_eq(w.actors.invuln[0], 0)


func test_lure_may_take_aim_but_the_hero_must_enter_before_the_seal() -> void:
	var w := _fight(H.SPIRIT, 18.5) as H.Hero
	var z := w.boss_fight.abyss
	assert_eq(z.state, S.APPROACH)
	w.skill.at = z.center + Vector2(0, 3)
	w.skill.until = w.tick + 180
	var real := w.player_pos()
	CombatLab.idle(w, 5)
	assert_eq(z.state, S.APPROACH)
	assert_eq(w.player_pos(), real)
	assert_false(w.step_cache.has(&"abyss_walker"))
	w.actors.set_pos(0, z.center + Vector2(7, 0))
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 25)
	assert_eq(z.state, S.CHARGE)
	assert_eq(z.heading, 1024)
	assert_false(w.step_cache.has(&"abyss_walker"))


func test_live_gun_blade_spirits_and_machine_hits_are_absorbed_without_farming() -> void:
	for hero: StringName in HEROES:
		var w := _fight(hero, 3.1)
		var z := w.boss_fight.abyss
		var i := w.actors.index_of(z.actor_id)
		Offers.apply(w, Offers.power_code(RunPowers.Kind.SENTENCE))
		Offers.apply(w, Offers.power_code(RunPowers.Kind.BELL))
		_gate(w)
		var before := w.last_event_seq()
		var hp := w.actors.hp[i]
		var tally := w.damage_dealt
		var primary := InputFrame.SHOOT if hero == &"gun" else InputFrame.PRIMARY
		for t in 180:
			var frame := InputFrame.make(
				Vector2i.ZERO, 2048, 310, primary, primary if t % 18 == 0 else 0
			)
			w.step(frame)
		var count := 0
		for event in w.events_since(before):
			if event.effect_id == &"abyss_absorb":
				count += 1
			if event.target_id == z.actor_id:
				assert_false(event.kind in [SimEvent.Kind.HIT, SimEvent.Kind.DAMAGE])
		assert_gt(count, 0, String(hero))
		assert_eq(w.damage_dealt, tally)
		assert_eq(w.actors.hp[i], hp)
		assert_true(w.powers.links.is_empty(), String(hero))
		assert_true(w.powers.tasks.is_empty(), String(hero))


func test_spell_range_starts_at_the_new_surface_and_real_casts_connect() -> void:
	for k: int in [Spells.RUNE_BEETLE, Spells.FAULT_LINE, Spells.SECOND_HAND]:
		var w := _fight(&"gun")
		var t := Spells.table(w, k)
		var z := w.boss_fight.abyss
		var i := w.actors.index_of(z.actor_id)
		z.shift(S.RUPTURE, 540)
		var reach := t.reach_m + w.actors.radius[i]
		var inside := z.center + Vector2(reach - 0.03, 0)
		var outside := z.center + Vector2(reach + 0.03, 0)
		assert_true(Spells.enemies_within(w, inside, t.reach_m).has(i))
		assert_false(Spells.enemies_within(w, outside, t.reach_m).has(i))
		w.actors.set_pos(0, outside)
		Offers.apply(w, Offers.spell_code(k))
		assert_false(PowerMagic.cast(w, t, 1))
		# Second Hand's outermost legal position is inside its full reach.
		w.actors.set_pos(0, z.center + Vector2(minf(17.55, reach - 0.03), 0))
		var hp := w.actors.hp[i]
		w.step(InputFrame.new())
		assert_gt(w.spell_cd[0], 0, String(t.id))
		if k == Spells.SECOND_HAND:
			PowerMagic.record(w, z.center, 30)
		CombatLab.idle(w, 200)
		assert_lt(w.actors.hp[i], hp, String(t.id))


func test_original_heart_and_other_targets_keep_center_range() -> void:
	var w := _fight(&"gun")
	var z := w.boss_fight.abyss
	var i := w.actors.index_of(z.actor_id)
	var at := z.center + Vector2(12.03, 0)
	z.arena_radius = 13.0
	assert_false(Spells.enemies_within(w, at, 12.0).has(i))
	assert_true(Spells.enemies_within(w, at, 12.06).has(i))
	w.boss_fight.abyss = null
	assert_false(Spells.enemies_within(w, at, 12.0).has(i))
	assert_true(Spells.enemies_within(w, at, 12.06).has(i))


func test_anchor_gun_and_close_blade_can_actually_hit_the_open_heart() -> void:
	for hero: StringName in [&"gun", &"blade"]:
		var near := 12.5 if hero == &"gun" else 3.1
		var w := _fight(hero, near)
		var z := w.boss_fight.abyss
		var i := w.actors.index_of(z.actor_id)
		z.shift(S.RUPTURE, 540)
		var hp := w.actors.hp[i]
		var primary := InputFrame.SHOOT if hero == &"gun" else InputFrame.PRIMARY
		for t in 100:
			w.step(
				InputFrame.make(
					Vector2i.ZERO, 2048, roundi(near * 100), primary, primary if t % 18 == 0 else 0
				)
			)
		assert_lt(w.actors.hp[i], hp, String(hero))


func test_automatic_spell_impacts_and_pending_second_hand_get_absorption_only() -> void:
	var w := _fight(&"gun", 4.0)
	var z := w.boss_fight.abyss
	var i := w.actors.index_of(z.actor_id)
	for k in [Spells.RUNE_BEETLE, Spells.FAULT_LINE, Spells.SECOND_HAND]:
		Offers.apply(w, Offers.spell_code(k))
		assert_true(PowerMagic.cast(w, Spells.table(w, k), 1))
	PowerMagic.record(w, z.center, 300)
	assert_eq(w.powers.hands.size(), 1)
	_gate(w)
	var before := w.last_event_seq()
	var hp := w.actors.hp[i]
	var tally := w.damage_dealt
	CombatLab.idle(w, 210)
	assert_true(w.powers.hands.is_empty())
	var count := 0
	for e in w.events_since(before):
		if e.effect_id == &"abyss_absorb":
			count += 1
	assert_gt(count, 1)
	assert_eq(w.actors.hp[i], hp)
	assert_eq(w.damage_dealt, tally)
	assert_eq(z.state, S.CONSUME)


func test_all_four_can_intercept_a_pair_of_raiders_with_their_starter_attack() -> void:
	for hero: StringName in HEROES:
		var w := _fight(hero, 12.5)
		var z := w.boss_fight.abyss
		z.cycle = 2  # Starts at the +X obelisk where the hero stands.
		z.phase = 1
		w.bosses.phase[0] = 1
		AbyssSiege.begin(w, z)
		CombatLab.idle(w, AbyssSiege.TELL)
		var uid := z.invaders[0]
		assert_gt(uid, 0)
		var health := w.actors.hp[w.actors.index_of(z.actor_id)]
		var primary := InputFrame.SHOOT if hero == &"gun" else InputFrame.PRIMARY
		for t in AbyssSiege.WAVE - AbyssSiege.TELL - 1:
			if z.cursor > 0:
				break
			var i := w.actors.index_of(uid)
			if i <= 0:
				i = w.actors.index_of(z.invaders[4])
			if i <= 0:
				w.step(InputFrame.new())
				continue
			var to := w.actors.pos(i) - w.player_pos()
			var frame := InputFrame.make(
				Vector2i.ZERO,
				Kin.angle_of(to),
				roundi(Kin.length(to) * 100),
				primary,
				primary if t % 18 == 0 else 0
			)
			w.step(frame)
		assert_eq(w.actors.index_of(uid), -1, String(hero))
		assert_gt(z.invaders[4], 0, String(hero))
		assert_eq(w.actors.index_of(z.invaders[4]), -1, String(hero))
		assert_eq(z.cursor, 1, String(hero))
		assert_eq(z.shattered, 0, String(hero))
		assert_gt(w.damage_dealt, 0, String(hero))
		assert_eq(w.actors.hp[w.actors.index_of(z.actor_id)], health)


func test_next_pillar_is_reachable_on_foot_before_either_attacker_can_strike() -> void:
	for hero: StringName in HEROES:
		var w := _fight(hero, 12.5)
		var z := w.boss_fight.abyss
		AbyssSiege.begin(w, z)
		var side := AbyssSiege.point(z, 0)
		var target := z.anchor(w, side)
		# Walk from the adjacent obelisk, with a half second to read the cue.
		CombatLab.idle(w, 30)
		for t in AbyssSiege.TELL + w.tuning.spawn_in_ticks:
			var to := target - w.player_pos()
			if Kin.length(to) < 1.2:
				break
			var frame := InputFrame.new()
			frame.move = InputLatch.quantize_move(to.normalized())
			frame.aim_angle = Kin.angle_of(to)
			w.step(frame)
		assert_lt(Kin.length(target - w.player_pos()), 1.2, String(hero))
		assert_eq(z.cracked | z.shattered, 0)
		assert_eq(z.cursor, 0)


func test_live_traversal_with_the_heart_and_two_hunters_active() -> void:
	for hero: StringName in HEROES:
		var w := _fight(hero)
		# Isolate locomotion and recharge from combat skill. The route still
		# uses real movement, including collision, gravity and blocked dashes.
		w.actors.invuln[0] = 100000
		var z := w.boss_fight.abyss
		for n in 2:
			if n > 0:
				CombatLab.idle(w, z.exposed)
			assert_true(z.defending())
			z.defense_ticks = AbyssWaves.DURATION - 1
			w.step(InputFrame.new())
			assert_true(z.traversing())
			assert_eq(z.need, 2 + n)
			CombatLab.idle(w, AbyssWaves.TELL)
			assert_gt(w.actors.index_of(z.invaders[4]), 0, String(hero))
			assert_gt(w.actors.index_of(z.invaders[5]), 0, String(hero))
			assert_gt(_walk(w, n), 0)
			assert_false(AbyssAttacks.hostiles(w, z))
			assert_eq(w.actors.index_of(z.invaders[4]), -1)
			assert_eq(w.actors.index_of(z.invaders[5]), -1)


func test_live_lane_can_be_reached_on_foot_before_the_first_strike() -> void:
	for hero: StringName in HEROES:
		var w := _fight(hero, 12.5)
		var z := w.boss_fight.abyss
		assert_true(z.defending())
		var target := z.anchor(w, z.lane)
		CombatLab.idle(w, 30)
		for t in 265:
			var to := target - w.player_pos()
			if Kin.length(to) < 1.35:
				break
			var frame := InputFrame.new()
			frame.move = InputLatch.quantize_move(to.normalized())
			frame.aim_angle = Kin.angle_of(to)
			w.step(frame)
		assert_lt(Kin.length(target - w.player_pos()), 1.35, String(hero))
		assert_eq(z.cracked | z.shattered, 0)
		assert_gt(w.actors.index_of(z.invaders[z.lane]), 0)


func test_floor_three_twin_guns_finish_in_three_and_two_openings() -> void:
	for strong in [false, true]:
		var w := _fight(&"gun", 6.0)
		var z := w.boss_fight.abyss
		var i := w.actors.index_of(z.actor_id)
		var cards := [[&"gun_twin", 3 if strong else 1], [&"gun_big_shot", 1]]
		if strong:
			cards.append([&"gun_echo", 1])
		NemesisLab.grant(w, cards)
		var goal := 2 if strong else 3
		for n in goal:
			# Stage successful defense and delivery. Fire real, unmodified
			# control inputs from six metres for the whole opening.
			assert_true(z.defending())
			z.defense_ticks = AbyssWaves.DURATION - 1
			w.step(InputFrame.new())
			assert_true(z.traversing())
			z.broken = (1 << z.need) - 1
			z.consumed = z.broken
			AbyssAnchors.advance(w, i, z)
			assert_eq(z.exposed, 540)
			for t in 565:
				if z.state != S.RUPTURE:
					break
				var press := InputFrame.SHOOT if t % 18 == 0 else 0
				w.step(InputFrame.make(Vector2i.ZERO, 2048, 600, InputFrame.SHOOT, press))
			assert_eq(z.state, S.VICTORY if n + 1 == goal else S.IDLE)
		assert_eq(w.actors.hp[i], 0)
