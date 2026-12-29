extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const R := FusionRecipes.Recipe
const MILL := [&"blade_storm", &"frost_core"]
const ROOST := [&"gun_seekers", &"storm_core"]
const CHOIR := [&"gun_wisps", &"gun_big_shot"]
const MILL_DMG := &"fusion_ice_mill"
const ROOST_DMG := &"fusion_storm_roost"


func _boss(w: World, spot: Vector2) -> int:
	w.set_boss_tables(ContentCompiler.compile_bosses(W.repo()))
	var k := 0
	for j in w.boss_tables.size():
		if w.boss_tables[j].kind == ActorStore.Kind.WARDEN:
			k = j
			break
	var i := w.actors.index_of(w.spawn_boss(k, spot))
	w.actors.state[i] = EnemyAi.State.MOVE
	w.actors.invuln[i] = 0
	w.actors.cd[i] = 2000
	w.actors.hp[i] = 100000
	w.actors.max_hp[i] = 100000
	return i


func test_mill_stays_on_frozen_targets_then_sweeps_back_through_the_pack() -> void:
	var w := F.world(&"blade", MILL, [[Vector2(2.0, 1.4), 5000]])
	F.fuse(w, R.ICE_MILL)
	assert_true(BuildSlots.take(w, W.item(w, &"blade_storm")))
	assert_true(BuildSlots.take(w, W.item(w, &"storm_core")))
	w.actors.frozen_t[1] = 105
	PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
	W.run(w, 33)
	var held := F.marks(w, &"mill")
	assert_eq(held.size(), 1)
	assert_gt(W.damage(w, MILL_DMG).size(), 0)
	if held.is_empty():
		return
	assert_almost_eq(held[0].radius, 0.49, 0.001)
	assert_eq(held[0].target, w.actors.ids[1])
	var here := Vector2(-1, 3.5)
	var enemy := w.add_dummy(w.actors.pos(1).lerp(here, 0.5), 0.32, 5000)
	w.actors.set_pos(0, here)
	PlayerKit.swing_arc(w, 2048, 15, w.take_root(), &"", 1)
	assert_eq(F.marks(w, &"mill_lift").size(), 1)
	W.run(w, 30)
	assert_true(W.targets(W.damage(w, MILL_DMG)).has(enemy))
	assert_true(F.marks(w, &"mill_return").is_empty())


func test_chilled_boss_holds_a_mill_without_freezing() -> void:
	var w := F.world(&"blade", MILL)
	F.fuse(w, R.ICE_MILL)
	var boss := _boss(w, Vector2(2.0, 1.4))
	Engines.add_frost(w, boss, 1, w.take_root(), &"frost_core")
	assert_true(Engines.freeze_immune(w, boss))
	PlayerKit.swing_arc(w, 0, 15, w.take_root(), &"", 0)
	W.run(w, 30)
	assert_eq(w.actors.frozen_t[boss], 0)
	assert_eq(F.marks(w, &"mill").size(), 1)
	assert_gt(W.damage(w, MILL_DMG).size(), 0)


func test_roost_separates_volleys_and_discharges_the_marked_pack() -> void:
	var w := (
		F
		. world(
			&"gun",
			ROOST,
			[
				[Vector2(2.6, -1.42), 5000],
				[Vector2(2.85, 0), 5000],
				[Vector2(2.6, 1.42), 5000],
			]
		)
	)
	F.fuse(w, R.STORM_ROOST)
	W.run(w, 1, 0, W.S)
	W.run(w, 38)
	assert_eq(F.marks(w, &"feather").size(), 3)
	assert_true(W.damage(w, ROOST_DMG).is_empty())
	W.run(w, 1, 0, W.S)
	W.run(w, 43)
	var hits := W.damage(w, ROOST_DMG)
	assert_eq(W.targets(hits).size(), 3)
	if hits.size() == 3:
		assert_gt(hits[1].tick, hits[0].tick)
		assert_gt(hits[2].tick, hits[1].tick)
	W.run(w, 270)
	assert_true(w.forge.marks.is_empty())


func test_roost_allows_a_boss_to_carry_and_chain_multiple_feathers() -> void:
	var w := F.world(&"gun", ROOST)
	F.fuse(w, R.STORM_ROOST)
	var idx := _boss(w, Vector2(3.2, 0))
	var id := w.actors.ids[idx]
	W.run(w, 1, 0, W.S)
	W.run(w, 37)
	assert_eq(F.marks(w, &"feather").size(), 3)
	assert_true(W.damage(w, ROOST_DMG).is_empty())
	W.run(w, 1, 0, W.S)
	W.run(w, 42)
	var hits := W.damage(w, ROOST_DMG)
	assert_eq(hits.size(), 3)
	assert_eq(W.targets(hits), [id])
	if hits.size() == 3:
		assert_gt(hits[2].tick - hits[0].tick, 5)


func test_roost_retires_exactly_when_the_last_feather_can_join_the_chain() -> void:
	var w := F.world(&"gun", ROOST)
	w.loot_pacing = RunContentCompiler.compile_loot_pacing(
		W.repo().get_def(&"loot_pacing", &"pacing")
	)
	w.loop = 60
	var code := W.item(w, &"gun_seekers")
	F.fuse(w, R.STORM_ROOST)
	for n in 28:
		assert_true(BuildSlots.take(w, code))
	assert_true(CardLevels.can_take(w, code))
	assert_eq(Offers.info(w, code).level, 30)
	assert_eq(Offers.info(w, code).max_level, 30)
	assert_true(BuildSlots.take(w, code))
	assert_false(CardLevels.can_take(w, code))
	assert_false(ItemPool.available(w, true).has(code))
	assert_false(Shop.can_apply(w, code))
	assert_false(BuildSlots.take(w, code))
	assert_eq(Offers.info(w, code).fusion.upgrades, 29)
	_boss(w, Vector2(3.2, 0))
	W.run(w, 1, 0, W.S)
	var flocks := F.marks(w, &"flock")
	assert_false(flocks.is_empty())
	for flock in flocks:
		assert_eq(flock.target, FusionArsenal.FEATHER_LIMIT)


func test_choir_hold_redirects_the_wisps_then_launches_one_round_along_release_aim() -> void:
	var w := F.world(&"gun", CHOIR, [[Vector2(0, 4), 5000]])
	F.fuse(w, R.FURNACE_CHOIR)
	var gap := FurnaceChoir.gap(w, Modifiers.bolt(w))
	W.run(w, gap * 2, 0, W.S)
	var held := FurnaceChoir.held(w)
	assert_false(held.is_empty())
	if held.is_empty():
		return
	assert_eq(held.n, 2)
	assert_eq(w.projectiles.size(), 0)
	W.run(w, 1, 0, 0, 1024)
	assert_true(FurnaceChoir.held(w).is_empty())
	assert_eq(F.marks(w, &"ember_ball").size(), 1)
	var p := w.projectiles
	assert_eq(p.size(), 1)
	if p.size() > 0:
		assert_almost_eq(p.vel_x[0], 0.0, 0.001)
		assert_gt(p.vel_y[0], 0.0)
		assert_lt(p.vel_y[0], Modifiers.bolt(w).speed)
	W.run(w, 40)
	assert_eq(W.damage(w, &"fusion_furnace_choir").size(), 1)


func test_choir_upgrade_charges_one_extra_stage_and_auto_fires_after_restore() -> void:
	var w := F.world(&"gun", CHOIR)
	F.fuse(w, R.FURNACE_CHOIR)
	assert_true(BuildSlots.take(w, W.item(w, &"gun_wisps")))
	var beat := FurnaceChoir.gap(w, Modifiers.bolt(w))
	W.run(w, beat * 3, 0, W.S)
	assert_eq(F.marks(w, &"choir").size(), 1)
	assert_eq(w.projectiles.size(), 0)
	var other := F.world(&"gun", CHOIR)
	assert_eq(WorldSnapshot.apply(other, WorldSnapshot.take(w)), "")
	for k in beat:
		W.run(w, 1, 0, W.S)
		W.run(other, 1, 0, W.S)
		assert_eq(w.state_hash(), other.state_hash())
	assert_true(FurnaceChoir.held(w).is_empty())
	assert_eq(w.projectiles.size(), 1)
	var balls := F.marks(w, &"ember_ball")
	assert_eq(balls.size(), 1)
	if not balls.is_empty():
		assert_eq(balls[0].n, 4)
	W.run(w, 180)
	assert_true(w.forge.marks.is_empty())


func test_choir_merges_both_pulse_gun_copies_on_a_wisps_own_firing_beat() -> void:
	var w := F.world(&"gun", CHOIR, [[Vector2(0, 5), 5000]])
	F.fuse(w, R.FURNACE_CHOIR)
	var slot := Abilities.index_of_kind(w, AbilityTable.Kind.PULSE_GUN)
	for k in 4:
		Abilities.grant(w, slot)
	assert_eq(Abilities.shot_offsets(w, PackedInt32Array([0])).size(), 2)
	var spec := Modifiers.bolt(w)
	var gap := FurnaceChoir.gap(w, spec)
	w.tick = 2 * spec.wisp_ticks - gap
	W.run(w, gap, 0, W.S)
	assert_eq(Wisps.wait(w, 0, WispMods.count(w, spec), spec.wisp_ticks), 0)
	assert_eq(w.projectiles.size(), 0)
	W.run(w, 1, 0, 0, 1024)
	assert_eq(F.marks(w, &"ember_ball").size(), 1)
	assert_eq(w.projectiles.size(), 1)
	if w.projectiles.size() > 0:
		var base := PlayerBuild.bolt_damage(w, Attacks.bolt_base_damage(spec))
		assert_almost_eq(w.projectiles.vel_x[0], 0.0, 0.001)
		assert_gt(w.projectiles.vel_y[0], 0.0)
		assert_eq(w.projectiles.damage[0], 2 * (base * 2820 / 1000))
