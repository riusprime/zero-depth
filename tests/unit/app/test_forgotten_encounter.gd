extends GutTest
## Real Void layouts and native actors. Save tests use the same compressed
## payload, room checkpoints and closing milestone as Continue.

const Lab := preload("res://tests/support/forgotten_lab.gd")
const P := ForgottenState.Phase
const M := ForgottenState.Move


func test_entry_is_optional_and_each_entrance_contains_walk_dash_and_blink() -> void:
	for entry in [[1, 3], [2, 3], [5, 4], [6, 4], [73, 2]]:
		var plan := Lab.plan(entry[0], entry[1])
		assert_eq(plan.err, "")
		assert_eq(Lab.layout_error(plan.world), "")
		var initial := RunSaver.payload_of(plan.world, plan.run, plan.stage_seed, PackedByteArray())
		for door in WorldReader.new(plan.world).forgotten().doors:
			for action in [0, InputFrame.DASH, InputFrame.UTILITY]:
				var w := Lab.restore(initial).world
				var z := w.forgotten
				var reader := WorldReader.new(w)
				var axis: Vector2 = door["in"]
				var outside: Vector2 = door.pos - axis * (door.depth / 2 + 0.9)
				w.actors.set_pos(0, outside)
				w.boss_flow.arrive_left = 0
				w.player.utility = PlayerTable.Utility.BLINK
				w.player.blink_range_m = 4.0
				w.step(InputFrame.new())
				assert_eq(z.phase, P.WAIT)
				assert_true(w.sees(outside, door.pos + axis * 1.4))
				var frame := InputFrame.make(
					Vector2i(axis * 127), Kin.angle_of(axis), 0, action, action
				)
				var limit := ceili((door.depth + 2.0) / w.player.move_speed) + 10
				for k in limit:
					w.step(frame)
					frame.pressed = 0
					if z.sealed():
						break
				assert_eq(z.phase, P.INTRO, "seed %d move %d" % [entry[0], action])
				assert_true(ForgottenEncounter.inside(w, w.player_pos(), w.player.radius_m))
				assert_eq(z.barriers.size(), ArenaRooms.doors_of(w.floor_layout, z.room).size())
				assert_true(reader.room_sealed(z.room))
				assert_false(w.sees(outside, w.player_pos()))
				assert_false(w.blink_may_land(w.player_pos(), outside))
				assert_eq(w.dash_ticks_left, 0)
				if action == InputFrame.UTILITY:
					assert_gte(w.blink_tick, 0)


func test_intro_derails_stored_attacks_and_locks_damage_until_a_full_tell() -> void:
	var w := Lab.plan(27).world
	var z := w.forgotten
	var context := AttackContext.make(w.player_pos(), 0, 20, w.take_root(), 0, &"")
	ModifierRuntime.queue_again(w, Modifiers.bolt(w), context, 2, 45)
	assert_eq(w.mx.q_key.size(), 2)
	w.mx.hold_t = 18
	var hostile := w.add_dummy(z.spawn, 0.42, 30)
	w.queue_projectile(hostile, ActorStore.TEAM_ENEMY, z.spawn, Vector2.LEFT, 999, 0.3, 100, 2)
	Lab.enter(w)
	assert_false(ForgottenEncounter.inside(w, w.actors.pos(w.actors.index_of(hostile)), 0))
	assert_eq(w.projectiles.size(), 0)
	var hp := w.actors.hp[0]
	var frame := InputFrame.make(Vector2i(0, 127), 0, 100, InputFrame.SHOOT, InputFrame.SKILL)
	for n in ForgottenState.INTRO_TICKS:
		assert_eq(Damage.tick_dot(w, 0, 999, hostile, hostile, &"burn"), 0)
		w.step(frame)
	assert_eq(w.player_projectiles(), 0)
	assert_eq(z.phase, P.DUEL)
	assert_eq(w.actors.hp[0], hp)
	assert_eq(w.input_buffer.count(0), w.input_buffer.size())
	assert_eq(w.kit.skill_buffer, 0)
	assert_eq(w.mx.hold_t, 0)
	assert_true(w.mx.q_key.is_empty())
	assert_gt(w.actors.invuln[w.actors.index_of(z.actor_id)], 0)
	CombatLab.idle(w, ForgottenDuel.READY + ForgottenDuel.TELL - 1)
	assert_eq(w.projectiles.owner.count(z.actor_id), 0)
	assert_eq(w.actors.hp[0], hp)
	assert_eq(Damage.share(w, 0, 999, hostile, w.player_pos(), &"outside"), 0)
	w.step(InputFrame.new())
	assert_eq(w.projectiles.owner.count(z.actor_id), 5)


func test_each_class_locks_its_own_pattern_then_a_pressure_move() -> void:
	for hero in Lab.HEROES:
		var w := Lab.plan(27, 3, hero).world
		var z := w.forgotten
		Lab.duel(w)
		var pattern := [M.VOLLEY, M.CUT, M.RECALL, M.MINE][Lab.HEROES.find(hero)] as int
		assert_eq(z.move, pattern)
		if pattern == M.MINE or pattern == M.RECALL:
			assert_eq(z.echoes.size(), 1 if pattern == M.MINE else 2)
			for id in z.echoes:
				Lab.lethal(w, w.actors.index_of(id), w.actors.ids[0])
		var max_shots := 0
		var hp := w.actors.hp[0]
		var first := z.end
		for n in 180:
			w.step(InputFrame.new())
			max_shots = maxi(max_shots, w.projectiles.owner.count(z.actor_id))
			if z.cycle > 0 and z.move == M.VOLLEY:
				break
			if z.cycle == 0:
				assert_eq(z.end, first)
		assert_eq(z.cycle, 1)
		assert_eq(z.move, M.VOLLEY)
		assert_lte(max_shots, 6)
		assert_eq(w.kills, 0)
		assert_true(z.echoes.is_empty())
		if hero == &"summoner":
			assert_eq(w.actors.hp[0], hp, "destroyed echoes cannot hit")
		if hero == &"engineer":
			assert_eq(max_shots, 0, "destroyed turret cannot fire")
		var boss := w.actors.index_of(z.actor_id)
		w.actors.hp[boss] = w.actors.max_hp[boss] / 3
		CombatLab.until(w, func(_world: World) -> bool: return z.move == M.STEP, 135)
		assert_eq(z.move, M.STEP)
		CombatLab.idle(w, ForgottenDuel.STEP)
		assert_eq(z.move, pattern)
		assert_eq(z.age, 0, "new signature still has its entire warning")


func test_keeper_beam_orb_and_unknown_form_stay_bounded() -> void:
	for spec in [[&"gun_laser", M.BEAM, 0], [&"gun_void", M.ORB, 1], [&"", M.VOLLEY, 5]]:
		var w := Lab.plan(10).world
		if spec[0] != &"":
			w.add_item(FusionRecipes.code(w, spec[0]))
		Lab.enter(w)
		if spec[0] == &"":
			w.forgotten.form = &"unsupported"
		CombatLab.idle(w, ForgottenState.INTRO_TICKS + ForgottenDuel.READY)
		assert_eq(w.forgotten.move, spec[1])
		CombatLab.idle(w, ForgottenDuel.TELL)
		assert_eq(w.projectiles.owner.count(w.forgotten.actor_id), spec[2])
		var hp := w.actors.hp[0]
		CombatLab.idle(w, ForgottenDuel.BEAM_TICKS + 4)
		assert_lte(hp - w.actors.hp[0], w.forgotten.damage)


func test_veil_restores_at_entry_mid_attack_pending_and_clear_without_repaying() -> void:
	var p := Lab.plan(27, 3, &"summoner")
	var store := RunSaveStore.new()
	var saver := RunSaver.new(store)
	var w := p.world
	saver.begin_floor(w, p.run, p.stage_seed)
	assert_eq(Lab.restore(store.read()).world.state_hash(), w.state_hash())
	Lab.enter(w)
	assert_true(saver.after_tick(w, p.run, p.stage_seed))
	var intro := Lab.restore(store.read())
	assert_eq(intro.world.state_hash(), w.state_hash())
	for count in [65, 110, 30]:
		CombatLab.idle(w, count)
		saver.close()
		var restored := Lab.restore(store.read())
		assert_eq(restored.err, "")
		assert_eq(restored.world.state_hash(), w.state_hash())
		restored.world.step(InputFrame.new())
		w.step(InputFrame.new())
		assert_eq(restored.world.state_hash(), w.state_hash(), "same next tick")
		saver.begin_floor(w, p.run, p.stage_seed)
	Lab.finish(w)
	assert_true(saver.after_tick(w, p.run, p.stage_seed))
	assert_null(w.soul)
	var z := w.forgotten
	assert_eq(z.phase, P.REVEAL)
	assert_eq(w.actors.index_of(z.actor_id), -1)
	assert_eq(w.projectiles.owner.count(z.actor_id), 0)
	var replay := Lab.restore(store.read()).world
	assert_eq(replay.state_hash(), w.state_hash())
	var fixed := z.pending
	assert_eq(fixed, &"devourer")
	assert_true(z.winner in [0, 1, 2])
	CombatLab.idle(w, 110)
	saver.close()
	assert_eq(Lab.restore(store.read()).world.state_hash(), w.state_hash())
	saver.begin_floor(w, p.run, p.stage_seed)
	CombatLab.idle(w, 40)
	assert_true(saver.after_tick(w, p.run, p.stage_seed))
	CombatLab.idle(replay, 150)
	assert_eq(w.state_hash(), replay.state_hash())
	assert_eq(Lab.restore(store.read()).world.state_hash(), w.state_hash())
	assert_eq(z.phase, P.CLEAR)
	assert_eq(w.soul.id, fixed)
	assert_true(z.barriers.is_empty())
	assert_eq(w.kills, 0)
	assert_eq(w.boss_flow.pillar_ticks.count(0), 3)
	assert_false(w.boss_alive())
	w.actors.set_pos(0, w.floor_layout.rooms[w.floor_layout.start_room].get_center())
	w.step(InputFrame.new())
	Lab.enter(w)
	BoundSoul.bind(w, &"fallen")
	assert_eq(w.soul.id, fixed)
	assert_eq(z.phase, P.CLEAR)
	saver.close()


func test_missing_double_can_be_retried_and_simultaneous_death_never_pays() -> void:
	var w := Lab.plan(5, 4).world
	var z := w.forgotten
	Lab.duel(w)
	w.actors.remove_sorted(PackedInt32Array([w.actors.index_of(z.actor_id)]))
	w.step(InputFrame.new())
	assert_true(z.barriers.is_empty())
	assert_eq(z.phase, P.WAIT)
	assert_null(w.soul)
	w.step(InputFrame.new())
	assert_false(z.sealed())
	w.actors.set_pos(0, w.floor_layout.rooms[w.floor_layout.start_room].get_center())
	w.step(InputFrame.new())
	Lab.duel(w)
	assert_eq(z.phase, P.DUEL)
	Lab.lethal(w, w.actors.index_of(z.actor_id), w.actors.ids[0])
	Lab.lethal(w, 0, z.actor_id)
	CombatLab.idle(w, 15)
	assert_true(w.player_dead())
	assert_false(z.sealed())
	assert_eq(z.pending, &"")
	assert_null(w.soul)


func test_each_seed_grants_one_and_only_one_across_loops_including_spent_fallen() -> void:
	var seen := {}
	for spec in [[1, 3], [2, 3], [10, 3], [15, 2], [26, 4]]:
		var w := Lab.plan(spec[0], spec[1]).world
		Lab.duel(w)
		Lab.finish(w)
		CombatLab.idle(w, ForgottenState.REVEAL_TICKS)
		assert_not_null(w.soul)
		seen[w.soul.id] = true
		if w.soul.id == BoundSoul.FALLEN:
			w.soul.spent = true
		var next := Lab.plan(2, 3, &"gun", 2, RunCarry.take(w, 600, 500)).world
		Lab.enter(next)
		assert_eq(next.forgotten.phase, P.CLEAR)
		assert_eq(next.forgotten.winner, -1)
		assert_eq(next.soul.carry(), w.soul.carry())
		assert_false(Shop.present(next))
	assert_eq(seen.size(), 5)
	var skipped := Lab.plan(2, 3, &"blade", 2).world
	Lab.enter(skipped)
	assert_eq(skipped.forgotten.phase, P.INTRO)


func test_allies_follow_across_the_seal_and_do_not_cast_back_through_it() -> void:
	var spirit = Lab.plan(27, 3, &"summoner").world
	var hunter = spirit.hunt
	hunter.returning = 8
	hunter.outbound = [Vector2.ZERO, Vector2.ZERO] as Array[Vector2]
	hunter.pair[0].target = 998
	hunter.pair[0].homeward = spirit.player_pos()
	Lab.enter(spirit)
	assert_eq(hunter.returning, 0)
	assert_true(hunter.outbound.is_empty())
	for partner in hunter.pair:
		assert_eq(partner.target, -1)
		assert_eq(partner.pos, spirit.player_pos())
		assert_eq(partner.homeward, spirit.player_pos())
	var w = Lab.plan(27, 3, &"engineer").world
	var outside: Vector2 = w.player_pos()
	var device := WorkshopDevice.new(outside)
	device.landing = 14
	device.echo_at = 9
	device.plates = 2
	w.machine.devices.append(device)
	Lab.enter(w)
	assert_eq(device.landing, -1)
	assert_eq(device.echo_at, -1)
	assert_eq(device.plates, 2)
	for point in [device.start, device.finish, device.end, device.pos]:
		assert_true(ForgottenEncounter.inside(w, point, 0.12))
	CombatLab.idle(w, ForgottenState.INTRO_TICKS + 135)
	var i: int = w.actors.index_of(w.forgotten.actor_id)
	assert_lt(w.actors.hp[i], w.actors.max_hp[i], "A deployed sentry still finds the double")


func test_72_live_void_shots_and_a_corrupted_orb_use_separate_budgets() -> void:
	var p := Lab.plan(15, 2, &"gun", 2)
	var w := p.world
	const Driver := preload("res://tests/support/forgotten_driver.gd")
	Driver.equip(w, &"extreme")
	Lab.duel(w)
	var z := w.forgotten
	assert_eq(z.move, M.ORB)
	var key := Modifiers.bolt(w).key
	assert_false(key.is_empty())
	var origin := z.start
	for j in 72:
		var dir := Kin.dir(j * 4096 / 72)
		w.queue_projectile(
			w.actors.ids[0],
			ActorStore.TEAM_PLAYER,
			origin + dir * 0.49,
			dir * 0.004,
			1,
			0.11,
			100,
			SimEvent.TAG_PROJECTILE,
			0,
			key
		)
	w.step(InputFrame.new())
	assert_eq(VoidShots._shots(w).size(), 72)
	var replay := Lab.resume(p).world
	assert_eq(VoidShots._shots(replay).size(), 72)
	for n in ForgottenDuel.TELL:
		w.step(InputFrame.new())
		replay.step(InputFrame.new())
	assert_eq(w.state_hash(), replay.state_hash(), "same pending damage after Continue")
	assert_eq(w.projectiles.owner.count(z.actor_id), 1)
	assert_eq(w.actors.pos(w.actors.index_of(z.actor_id)), origin)
	assert_gt(w.damage_dealt, 0)
	assert_true(w.actors.hp[0] > 0)
	Lab.finish(w)
	assert_eq(z.phase, P.REVEAL)
	assert_eq(w.projectiles.owner.count(z.actor_id), 0)
	assert_eq(VoidShots._shots(w).size(), 0)
	assert_eq(w.kills, 0)
