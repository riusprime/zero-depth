extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const R := FusionRecipes.Recipe
const ELEMENTS := [&"ember_core", &"storm_core", &"frost_core", &"venom_core", &"shared_bleed"]


func _forged(recipe: int, cards: Array) -> World:
	var gun := FusionRecipes.gun(recipe)
	var items := [FusionRecipes.primary(recipe), FusionRecipes.secondary(recipe)]
	if gun:
		items.append_array(cards)
	var w := F.world(
		&"gun" if gun else &"blade", items, [[Vector2(2, 0), 50000], [Vector2(4, 0), 50000]]
	)
	F.fuse(w, recipe)
	assert_gte(Fusions.active(w, recipe), 0, String(FusionRecipes.id(recipe)))
	return w


func test_every_fusion_and_modifier_uses_only_its_own_weapon() -> void:
	var guns := 0
	var blades := 0
	for recipe in FusionRecipes.ROWS.size():
		for id in KeeperWandCards.IDS:
			var w := _forged(recipe, [id])
			var label := "%s %s" % [FusionRecipes.id(recipe), id]
			if not FusionRecipes.gun(recipe):
				var code := W.item(w, id)
				w.mod_slots.append(code)
				w.items_owned.append(code)
				assert_eq(KeeperWandCards.rank(w, id), 0, label)
				W.run(w, 2, W.P, W.P)
				assert_true(w.wand_cycles.is_empty(), label)
				blades += 1
				continue
			assert_eq(KeeperWandCards.rank(w, id), 1, label)
			var hold := 80 if recipe in [R.FAULT_STAR, R.RETURN_STROKE, R.FURNACE_CHOIR] else 1
			W.run(w, hold, 0, W.S)
			W.run(w, 26)
			assert_false(w.wand_cycles.is_empty(), label)
			assert_gte(Fusions.active(w, recipe), 0, label)
			for cycle: Dictionary in w.wand_cycles.values():
				assert_gte(int(cycle.spare), 0, label)
			guns += 1
	assert_eq(guns, 110)
	assert_eq(blades, 80)


func test_first_laser_hit_owns_the_only_bloom_and_rail_is_not_self_triggered() -> void:
	for recipe in [R.LIVE_RAIL, R.PRISM_BLOOM]:
		var w := _forged(recipe, [&"gun_shotgun", &"gun_burst"])
		W.run(w, 1, 0, W.S)
		W.run(w, 8)
		if recipe == R.LIVE_RAIL:
			assert_eq(F.marks(w, &"rail").size(), 1)
			assert_eq(F.marks(w, &"rail_pulse").size(), 0)
		else:
			var blooms := F.marks(w, &"prism_bloom")
			assert_eq(blooms.size(), 1)
			if not blooms.is_empty():
				assert_eq(blooms[0].points.size(), 3)


func test_a_paid_burst_retains_one_signature_even_with_a_fan() -> void:
	var counts := {
		R.TWIN_REAP: [&"twin_reap", 2],
		R.MURMURATION: [&"murmuration", 2],
		R.ORRERY: [&"orrery", 1],
		R.CROWNFALL: [&"crownfall", 1],
		R.RELAY_SIGIL: [&"relay_sigil", 2],
		R.COMET_NEST: [&"comet_nest", 1],
		R.SEAL_OF_RUIN: [&"seal", 5],
		R.STORM_ROOST: [&"flock", 1],
		R.SUNWHEEL: [&"sunwheel", 1],
		R.FAULT_STAR: [&"fault_star", 1],
		R.RETURN_STROKE: [&"spike", 1],
		R.HARVEST_MOON: [&"moon", 2],
	}
	for recipe: int in counts:
		var w := _forged(recipe, [&"gun_shotgun", &"gun_burst"])
		var held := 80 if recipe in [R.FAULT_STAR, R.RETURN_STROKE] else 1
		var seen: Array[Dictionary] = []
		for tick in held + 105:
			W.run(w, 1, 0, W.S if tick < held else 0)
			var marks := F.marks(w, counts[recipe][0])
			for mark in marks:
				if not seen.any(func(old: Dictionary) -> bool: return is_same(old, mark)):
					seen.append(mark)
		assert_eq(seen.size(), counts[recipe][1], String(FusionRecipes.id(recipe)))


func test_existing_afterimage_and_echo_do_not_start_another_repeat() -> void:
	var w := _forged(R.AFTERIMAGE, [&"gun_expansion", &"gun_rewind"])
	W.run(w, 1, 0, W.S)
	assert_eq(F.marks(w, &"afterimage").size(), 1)
	W.run(w, 36)
	assert_eq(W.damage(w, &"fusion_afterimage").size(), 2)
	assert_eq(W.damage(w, &"").size(), 2)
	for form in [&"gun_laser", &"gun_rune_explosion"]:
		var echo := F.world(&"gun", [form, &"gun_echo", &"gun_burst"], [[Vector2(1.0, 0), 50000]])
		W.run(echo, 1, 0, W.S)
		assert_eq(echo.wand_queue.size(), 3)
		W.run(echo, 72)
		assert_eq(W.damage(echo, &"").size(), 4, String(form))
		assert_true(echo.wand_queue.is_empty())


func test_all_element_pairs_receive_one_original_hit_allowance() -> void:
	var pairs := 0
	for a in ELEMENTS.size():
		for b in range(a + 1, ELEMENTS.size()):
			var cards := [ELEMENTS[a], ELEMENTS[b]]
			var enemies := [[Vector2(0.9, 0), 50000]]
			var control := F.world(&"gun", cards, enemies)
			var w := F.world(&"gun", cards + [&"gun_shotgun", &"gun_burst"], enemies)
			for game in [control, w]:
				ElementPairs.refresh(game)
				W.run(game, 1, 0, W.S)
				W.run(game, 18)
			assert_ne(w.pair_mask, 0, str(cards))
			assert_eq(w.pair_mask, control.pair_mask)
			assert_eq(w.engine_bolt_hits, control.engine_bolt_hits, str(cards))
			for stat in [
				"burn_stacks", "poison_stacks", "bleed_stacks", "frost_stacks", "shock_stacks"
			]:
				assert_eq(
					w.actors.get(stat)[1], control.actors.get(stat)[1], "%s %s" % [cards, stat]
				)
			pairs += 1
	assert_eq(pairs, 10)


func test_competing_wells_capture_only_one_enemy_shot() -> void:
	var w := _forged(R.EVENT_HORIZON, [&"gun_burst", &"gun_rewind"])
	W.run(w, 1, 0, W.S)
	W.run(w, 9)
	var wells := F.marks(w, &"well")
	assert_eq(wells.size(), 2)
	if wells.size() != 2:
		return
	var here: Vector2 = wells[0].a.lerp(wells[1].a, 0.5)
	var id := w.take_id()
	w.projectiles.add(
		id, w.actors.ids[1], ActorStore.TEAM_ENEMY, here, Vector2.UP * 0.04, 0.06, 200, 3
	)
	W.run(w, 1)
	assert_false(w.projectiles.ids.has(id))
	assert_eq(F.marks(w, &"swallow").size(), 1)
	assert_eq(int(wells[0].n + wells[1].n), 1)
	var releases := 0
	for tick in Modifiers.bolt(w).life_ticks + 36:
		W.run(w, 1)
		for shard in F.marks(w, &"shard"):
			if shard.n > 0 and shard.span == shard.left:
				releases += 1
	assert_eq(releases, 1)
	assert_true(F.marks(w, &"well").is_empty())


func test_beam_returns_only_as_far_as_the_new_barrier() -> void:
	var cards := [&"gun_laser", &"gun_rewind", &"gun_accelerator"]
	var w := F.world(&"gun", cards, [[Vector2(1.7, 0), 50000], [Vector2(6.7, 0), 50000]])
	W.run(w, 1, 0, W.S)
	assert_eq(W.damage(w, &"").size(), 2)
	w.add_wall_now(Obb.make(Vector2(4, 0), Vector2(0.1, 8), 0))
	W.run(w, 19)
	var damage := W.damage(w, &"")
	assert_eq(damage.size(), 3)
	if damage.size() == 3:
		assert_eq(damage[2].target_id, w.actors.ids[2])


func test_laser_expansion_draws_its_small_muzzle_and_full_tip() -> void:
	var w := F.world(&"gun", [&"gun_laser", &"gun_expansion"])
	W.run(w, 1, 0, W.S)
	var row := w.mx.lz_shot_row
	assert_gt(row.size(), 4)
	if row.size() > 4:
		assert_eq(row[2], 600)
		assert_eq(row[-2], 1500)


func test_crownfall_returns_from_the_outer_edge_after_one_landing() -> void:
	var w := _forged(R.CROWNFALL, [&"gun_rewind"])
	W.run(w, 1, 0, W.S)
	W.run(w, 35)
	var hits := W.damage(w, &"fusion_crownfall")
	assert_eq(hits.size(), 4)
	if hits.size() == 4:
		assert_eq(hits[0].tick, hits[1].tick)
		assert_eq(hits[2].target_id, w.actors.ids[2])
		assert_eq(hits[3].target_id, w.actors.ids[1])
		assert_lt(hits[2].tick, hits[3].tick)


func test_one_crit_roll_and_one_death_for_a_full_fan() -> void:
	var cards := [&"gun_shotgun", &"gun_burst", &"gun_rewind"]
	var w := F.world(&"gun", cards, [[Vector2(0.9, 0), 50000]])
	var control := F.world(&"gun", [], [[Vector2(0.9, 0), 50000]])
	for game in [w, control]:
		game.player.crit_chance_permille = 500
		W.run(game, 1, 0, W.S)
		W.run(game, 27)
	assert_eq(w.rng_crit.range_int(0, 100000), control.rng_crit.range_int(0, 100000))
	var weak := F.world(&"gun", cards, [[Vector2(0.9, 0), 1]])
	W.run(weak, 1, 0, W.S)
	W.run(weak, 35)
	assert_eq(W.events(weak, SimEvent.Kind.KILL).size(), 1)


func test_a_fan_copies_combined_damage_once_and_counts_one_critical_event() -> void:
	var enemies := [[Vector2(0.9, 0), 50000], [Vector2(0.9, 2.8), 50000]]
	var w := F.world(&"gun", [&"gun_shotgun", &"gun_rewind"], enemies)
	w.loop = 2
	w.starbound_tables = ContentCompiler.compile_starbound(W.repo())
	Starbound.take(w, Starbound.ARC_JUMP)
	Starbound.take(w, Starbound.RISING_EDGE)
	w.player.crit_chance_permille = 1000
	W.run(w, 1, 0, W.S)
	W.run(w, 7)
	var outgoing := 0
	for hit in W.damage(w, &""):
		if hit.tick == 1:
			outgoing += hit.amount
	var copies := W.damage(w, Starbound.EFFECT_ARC_JUMP)
	assert_eq(copies.size(), 1)
	if copies.size() == 1:
		assert_eq(copies[0].amount, outgoing * 700 / 1000)
	assert_eq(w.starbound_crits, 1)


func test_resume_mid_rune_or_laser_does_not_repeat_the_first_pass() -> void:
	for form in [&"gun_laser", &"gun_rune_explosion"]:
		var cards := [form, &"gun_rewind", &"gun_burst", &"gun_expansion"]
		var w := F.world(&"gun", cards, [[Vector2(1.7, 0), 50000]])
		W.run(w, 1, 0, W.S)
		W.run(w, 2)
		var clone := F.world(&"gun", cards)
		assert_eq(WorldSnapshot.apply(clone, WorldSnapshot.take(w)), "")
		W.run(w, 65)
		W.run(clone, 65)
		assert_eq(w.state_hash(), clone.state_hash(), String(form))
		assert_eq(W.damage(w, &"").size(), 6, String(form))
