extends "res://tests/support/keeper_wand_lab.gd"
## Real contacts. Force the pre-pattern packet to 100 for the design examples.

const FAN := [&"gun_shotgun", &"gun_burst"]
const CRITS := [3, 354, 854, 526]


func _build(cards: Array, chance := 0, amount := 100) -> World:
	var w := _world(cards)
	w.rng_crit = RngStream.derive(3, "crit")
	w.player.bolt_push_m = 0.0
	w.player.bolt_crit_push_m = 0.0
	w.player.crit_chance_permille = chance
	var spec := Modifiers.bolt(w)
	spec.damage = amount
	spec.damage_permille = 1000
	return w


func _total(w: World) -> int:
	W.run(w, 1, 0, W.S)
	W.run(w, 31)
	var total := 0
	for hit in W.damage(w, &""):
		total += hit.amount
	return total


func test_full_twin_budget_survives_a_fan_merged_to_three_and_two_lanes() -> void:
	for case in [
		[[], 429],
		[[&"gun_rewind"], 605],
	]:
		var w := _build(FAN + [&"gun_twin"] + case[0], 500)
		w.add_dummy(Vector2(1.7, 0), 1.45, 100000)
		var expected := RngStream.derive(3, "crit")
		for n: int in CRITS:
			assert_eq(expected.range_int(0, 999), n)
		# Two 1.5x and two ordinary native lanes. Every beat contributes
		# that same mix at full overlap, including on the way back.
		assert_eq(_total(w), roundi(float(case[1]) * 1.25))
		assert_eq(w.rng_crit.state, expected.state)
		assert_eq(w.dmg_carry, 0, "a cycle cannot pass its remainder to an unrelated hit")


func test_warden_armour_and_weak_side_round_once_per_channel() -> void:
	for facing in [2048, 0]:
		var w := _build(FAN + [&"gun_rewind"])
		var tab := ContentCompiler.compile_enemy(W.repo().get_def(&"enemies", &"warden"))
		tab.speed = 0
		w.set_enemy_tables([tab])
		w.add_enemy(tab.kind, Vector2(2, 0))
		w.actors.radius[1] = 1.4
		w.actors.hp[1] = 100000
		w.actors.invuln[1] = 0
		w.actors.facing[1] = facing
		w.actors.frozen_t[1] = 500
		assert_eq(_total(w), 220 if facing == 2048 else 303)
		var seen := {}
		var outbound := 0
		var back := 0
		for hit in W.damage(w, &""):
			if seen.has(hit.source_id):
				back += hit.amount
			else:
				seen[hit.source_id] = true
				outbound += hit.amount
		assert_eq(seen.size(), 12)
		assert_eq(outbound, 156 if facing == 2048 else 215)
		assert_eq(back, 64 if facing == 2048 else 88)


func test_original_critical_counter_even_when_four_paths_fit_as_one() -> void:
	var w := _build(FAN + [&"gun_twin", &"gun_rewind"], 1000)
	w.loop = 2
	w.starbound_tables = ContentCompiler.compile_starbound(W.repo())
	Starbound.take(w, Starbound.RISING_EDGE)
	w.add_dummy(Vector2(1.7, 0), 1.45, 100000)
	# With no discretionary capacity only the paid first lane is guaranteed.
	ShotCap.spend(w, ShotCap.room(w, 40, false))
	_total(w)
	assert_eq(w.starbound_crits, 4)
	var expected := RngStream.derive(3, "crit")
	for i in 4:
		expected.range_int(0, 999)
	assert_eq(w.rng_crit.state, expected.state)
