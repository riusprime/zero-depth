extends "res://tests/support/keeper_wand_lab.gd"

const VOLLEY := [&"gun_shotgun", &"gun_burst", &"gun_rewind"]
const K := RunPowers.Kind


func _stationary(cards: Array) -> World:
	var w := _world(cards)
	w.player.bolt_push_m = 0.0
	w.add_dummy(Vector2(1.7, 0), 1.45, 100000)
	w.pair_table = WandCompiler.pairs(W.repo())
	ElementPairs.refresh(w)
	var spec := Modifiers.bolt(w)
	spec.damage = 100
	spec.damage_permille = 1000
	return w


func _tap(w: World) -> void:
	W.run(w, 1, 0, W.S)
	W.run(w, 14)


func test_ignition_arc_has_one_chain_per_paid_attack_and_no_return_chain() -> void:
	var pair := [&"ember_core", &"storm_core"]
	var control := _stationary(pair)
	var w := _stationary(pair + VOLLEY)
	for game: World in [control, w]:
		# Lightning seeks the second dummy. Ignition Arc applies on its next jump.
		game.add_dummy(Vector2(1.7, 2.5), 0.35, 100000)
		game.add_dummy(Vector2(1.7, 5), 0.35, 100000)
		assert_true(ElementPairs.on(game, ElementPairs.X3))
		for shot in 3:
			_tap(game)
			var arcs := W.events(game, SimEvent.Kind.STATUS_APPLY, &"ignition_arc")
			assert_eq(arcs.size(), shot + 1)
			assert_eq(W.damage(game, &"storm_core").size(), 2 * (shot + 1))
			for arc in arcs:
				assert_eq(arc.target_id, game.actors.ids[3])
			assert_gt(game.actors.burn_stacks[1], 0)
			assert_gt(game.actors.burn_stacks[3], 0)
	assert_eq(w.actors.burn_stacks, control.actors.burn_stacks)
	assert_eq(w.wand_cycles.size(), 3)
	assert_eq(W.damage(w, &"").size(), 72)


func test_poison_and_bleed_share_native_stack_credit_on_repeated_hits() -> void:
	var pair := [&"venom_core", &"shared_bleed"]
	var control := _stationary(pair)
	var w := _stationary(pair + VOLLEY)
	assert_true(ElementPairs.on(w, ElementPairs.X10))
	for shot in 3:
		_tap(control)
		_tap(w)
		assert_eq(w.engine_bolt_hits, control.engine_bolt_hits)
		assert_eq(w.actors.poison_stacks[1], control.actors.poison_stacks[1])
		assert_eq(w.actors.bleed_stacks[1], control.actors.bleed_stacks[1])
	assert_gt(w.actors.poison_stacks[1], 0)
	assert_gt(w.actors.bleed_stacks[1], 0)
	assert_eq(W.damage(w, &"").size(), 72)


func test_sepsis_scales_each_pass_once_on_the_same_target() -> void:
	var w := _stationary([&"venom_core", &"shared_bleed"] + VOLLEY)
	Venom.add(w, 1, 3, w.take_root())
	Engines.add_bleed(w, 1, 3, w.take_root())
	assert_eq(ElementPairs.attacker_mult(w, 1, w.actors.ids[0]), 1200)
	_tap(w)
	var total := 0
	for hit in W.damage(w, &""):
		total += hit.amount
	assert_eq(total, 330, "(195 out + 80 back) at 120%")


func test_paid_trigger_spends_stored_rewards_once_across_all_contacts() -> void:
	var w := _stationary(VOLLEY)
	for kind in [K.BELL, K.FLEET, K.MIRROR, K.FLYWHEEL]:
		assert_true(RunPowers.take(w, kind))
	PrizeCombat.hurt(w, 15)
	RunPowers.deposit(w, RunPowers.ROCKET_BANK, 3)
	W.run(w, RunPowers.BELL_WAIT)
	_tap(w)
	W.run(w, 60)
	assert_eq(W.damage(w, &"").size(), 24)
	assert_eq(w.powers.spokes, 1)
	assert_eq(w.powers.mirror, 0)
	assert_false(w.powers.bell_ready)
	assert_eq(RunPowers.bank(w, RunPowers.ROCKET_BANK), 0)
	assert_eq(W.damage(w, &"bellringer").size(), 1)
	assert_eq(W.damage(w, &"blood_mirror").size(), 1)
	assert_eq(W.damage(w, &"treasure_fleet").size(), 3)


func test_pressure_valve_keeps_second_charge_until_next_paid_trigger() -> void:
	var w := _stationary(VOLLEY)
	Heat.enable(w, ContentCompiler.compile_heat(W.repo().get_def(&"heat", &"overclock")))
	assert_true(RunPowers.take(w, K.VALVE))
	assert_true(RunPowers.take(w, K.VALVE))
	w.powers.valve = 2
	_tap(w)
	assert_eq(w.powers.valve, 1)
	assert_eq(W.damage(w, &"pressure_valve").size(), 1)
	_tap(w)
	assert_eq(w.powers.valve, 0)
	assert_eq(W.damage(w, &"pressure_valve").size(), 2)


func test_simultaneous_pellets_pay_one_kill_and_one_drop() -> void:
	var w := _world(VOLLEY)
	w.reward_table = ContentCompiler.compile_rewards(W.repo().get_def(&"rewards", &"floor"))
	var enemy := ContentCompiler.compile_enemy(W.repo().get_def(&"enemies", &"charger"))
	enemy.speed = 0.0
	enemy.radius_m = 1.45
	enemy.hp = 25
	w.set_enemy_tables([enemy])
	var victim := w.add_enemy(enemy.kind, Vector2(2.0, 0))
	w.actors.invuln[1] = 0
	w.actors.frozen_t[1] = 120
	w.player.bolt_push_m = 0.0
	var spec := Modifiers.bolt(w)
	spec.damage = 100
	spec.damage_permille = 1000
	var amount := Rewards.shards_for_kill(w, enemy.kind)
	var points := HealOrbs.points(w, enemy.kind)
	var loot := w.rng_loot.state
	_tap(w)
	W.run(w, 40)
	assert_gt(amount, 0)
	assert_eq(w.kills, 1)
	var deaths := W.events(w, SimEvent.Kind.KILL)
	assert_eq(deaths.size(), 1)
	if deaths.size() == 1:
		assert_eq(deaths[0].target_id, victim)
	assert_eq(w.shard_drops.amounts, PackedInt32Array([amount]))
	assert_eq(w.orbs.meter, points)
	assert_eq(w.rng_loot.state, loot, "ordinary shards and orb credit are deterministic")
