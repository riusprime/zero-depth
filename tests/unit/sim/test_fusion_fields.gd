extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const R := FusionRecipes.Recipe
const HORIZON := [&"gun_void", &"split_shot"]
const TIDE := [&"gun_wave", &"frost_core"]
const SEAL := [&"gun_rune_explosion", &"gun_mine"]
const FIELDS := preload("res://src/sim/combat/fusion_fields.gd")


func _bullet(w: World, owner: int, pos: Vector2, v: Vector2) -> int:
	var id := w.take_id()
	w.projectiles.add(id, owner, ActorStore.TEAM_ENEMY, pos, v, 0.075, 200, 3)
	return id


func _wait(w: World, kind: StringName, frames: int) -> Array[Dictionary]:
	for k in frames:
		var list := F.marks(w, kind)
		if not list.is_empty():
			return list
		W.run(w, 1)
	return F.marks(w, kind)


func test_horizon_protects_the_boss_pattern_and_returns_an_enemy_shot() -> void:
	var w := F.world(&"gun", HORIZON, [[Vector2(12, 4), 5000]])
	F.fuse(w, R.EVENT_HORIZON)
	w.add_wall_now(Obb.make(Vector2(6.7, 0), Vector2(0.12, 3), 0))
	W.run(w, 1, 0, W.S)
	W.run(w, 8)
	var p := w.projectiles
	var in_well := Vector2(p.pos_x[0], p.pos_y[0] + 0.48)
	var owner := w.actors.ids[1]
	var ordinary := _bullet(w, owner, in_well, Vector2.UP * 0.08)
	var signature := _bullet(w, owner, in_well, Vector2.DOWN * 0.04)
	p.set_cause(p.ids.find(signature), 0)
	var unknown := _bullet(w, 19004, in_well, Vector2.DOWN * 0.04)
	var kind := w.actors.kinds[1]
	w.actors.kinds[1] = ActorStore.Kind.COLOSSUS
	assert_false(FIELDS.ordinary(w, p.ids.find(ordinary)))
	w.actors.kinds[1] = kind
	assert_true(FIELDS.ordinary(w, p.ids.find(ordinary)))
	assert_false(FIELDS.ordinary(w, p.ids.find(signature)))
	assert_false(FIELDS.ordinary(w, p.ids.find(unknown)))
	W.run(w, 1)
	assert_false(p.ids.has(ordinary))
	assert_true(p.ids.has(signature))
	assert_true(p.ids.has(unknown))
	var swallowed := F.marks(w, &"swallow")
	assert_eq(swallowed.size(), 1)
	var clone := F.world(&"gun", HORIZON)
	clone.add_wall_now(Obb.make(Vector2(6.7, 0), Vector2(0.12, 3), 0))
	assert_eq(WorldSnapshot.apply(clone, WorldSnapshot.take(w)), "")
	var shards := _wait(w, &"shard", 80)
	assert_eq(shards.size(), 4)
	_wait(clone, &"shard", 80)
	assert_eq(w.state_hash(), clone.state_hash())
	if shards.size() == 4:
		assert_eq(shards[3].n, 1)
		assert_gt(shards[3].b.y, shards[3].a.y)
	W.run(w, 45)
	assert_true(w.forge.marks.is_empty())


func test_split_supplies_shards_without_a_single_ranged_enemy() -> void:
	var w := F.world(&"gun", HORIZON)
	F.fuse(w, R.EVENT_HORIZON)
	assert_true(BuildSlots.take(w, W.item(w, &"gun_void")))
	W.run(w, 1, 0, W.S)
	var shards := _wait(w, &"shard", Modifiers.bolt(w).life_ticks + 4)
	assert_eq(shards.size(), 5)
	if shards.is_empty():
		return
	var target: Vector2 = shards[0].a.lerp(shards[0].b, 0.7)
	w.add_dummy(target, 0.3, 5000)
	W.run(w, 32)
	assert_eq(W.damage(w, &"fusion_event_horizon").size(), 1)


func test_calving_tide_never_lifts_its_own_fins_or_blocks_movement() -> void:
	var w := F.world(&"gun", TIDE)
	F.fuse(w, R.CALVING_TIDE)
	assert_true(BuildSlots.take(w, W.item(w, &"gun_wave")))
	var wall_count := w.walls.size()
	W.run(w, 1, 0, W.S)
	W.run(w, 112)
	assert_true(F.marks(w, &"surge").is_empty())
	var fins := F.marks(w, &"fin")
	assert_gt(fins.size(), 3)
	if fins.size() < 3:
		return
	assert_lt(fins[0].a.y * fins[1].a.y, 0.0)
	assert_eq(w.walls.size(), wall_count)
	w.add_dummy(Vector2(6, 0), 0.35, 5000)
	W.run(w, 1, 0, W.S)
	W.run(w, 42)
	assert_eq(F.marks(w, &"surge").size(), 3)
	W.run(w, 72)
	assert_gt(W.damage(w, &"fusion_calving_tide").size(), 0)
	W.run(w, 220)
	assert_eq(w.walls.size(), wall_count)
	assert_true(w.forge.marks.is_empty())


func test_crossing_a_seal_erupting_inward_cannot_hit_the_enemy_outside_the_ring() -> void:
	var w := F.world(&"gun", SEAL)
	F.fuse(w, R.SEAL_OF_RUIN)
	assert_true(BuildSlots.take(w, W.item(w, &"gun_rune_explosion")))
	W.run(w, 1, 0, W.S)
	var seals := _wait(w, &"seal", 40)
	assert_eq(seals.size(), 6)
	if seals.is_empty():
		return
	var spot: Vector2 = seals[0].a
	var first := w.add_dummy(spot, 0.35, 5000)
	var inner := w.add_dummy(spot * 0.43, 0.35, 5000)
	w.add_dummy(spot * 1.53, 0.35, 5000)
	W.run(w, 32)
	assert_eq(W.targets(W.damage(w, &"fusion_seal_of_ruin")), [first, inner])
	assert_eq(F.marks(w, &"seal").size(), 5)


func test_recast_collects_nearby_unused_seals_into_a_stronger_front() -> void:
	var w := F.world(&"gun", SEAL)
	F.fuse(w, R.SEAL_OF_RUIN)
	W.run(w, 1, 0, W.S)
	var first_damage := w.mx.rune_damage[0]
	W.run(w, 76)
	assert_eq(F.marks(w, &"seal").size(), 5)
	W.run(w, 1, 0, W.S)
	assert_eq(F.marks(w, &"rune_gather").size(), 5)
	assert_true(F.marks(w, &"seal").is_empty())
	assert_gt(w.mx.rune_damage[0], first_damage)
	W.run(w, 32)
	assert_eq(F.marks(w, &"seal").size(), 5)
	W.run(w, FIELDS.SEAL_LIFE)
	assert_true(w.forge.marks.is_empty())


func test_a_new_barrier_stops_moving_fusion_damage_and_shock_crossing() -> void:
	var w := F.world(&"gun", HORIZON, [[Vector2(3.0, 0.15), 5000]])
	F.fuse(w, R.EVENT_HORIZON)
	var next := w.forge.add(R.EVENT_HORIZON, &"shard", Vector2.ZERO, Vector2(5, 0), 22, 10, 0.21)
	W.run(w, 2)
	assert_lt(next.left, 22)
	w.add_wall_now(Obb.make(Vector2(1.7, 0.0), Vector2(0.16, 3.9), 0))
	W.run(w, 22)
	assert_eq(w.actors.hp[1], 5000)
	assert_true(w.forge.marks.is_empty())
	var beam := (
		F
		. world(
			&"gun",
			[&"gun_laser", &"storm_core"],
			[
				[Vector2(2, 0.48), 5000],
				[Vector2(2, 1.53), 5000],
			]
		)
	)
	F.fuse(beam, R.LIVE_RAIL)
	beam.add_wall_now(Obb.make(Vector2(2, 1.0), Vector2(4, 0.12), 0))
	var path: Array[Dictionary] = [
		{"kind": LaserMods.K_MAIN, "lane": 0, "from": Vector2.ZERO, "to": Vector2(4, 0)},
	]
	beam.item_mods.shock_chain = 99
	LiveRail.cast(beam, Modifiers.bolt(beam), path, 40)
	LiveRail.cast(beam, Modifiers.bolt(beam), path, 40)
	assert_lt(beam.actors.hp[1], 5000)
	assert_eq(beam.actors.hp[2], 5000)
	assert_eq(beam.actors.shock_stacks[1], 0, "the retained Lightning is fed by primary hits only")


func test_area_grid_and_full_scan_keep_the_same_flight_on_a_crowded_floor() -> void:
	var targets := []
	for i in 38:
		targets.append([Vector2(1.3 + i * 0.29, (i % 5 - 2) * 0.72), 50000])
	var fast := F.world(&"gun", TIDE, targets)
	var full := F.world(&"gun", TIDE, targets)
	full.debug_aoe_full = true
	F.fuse(fast, R.CALVING_TIDE)
	F.fuse(full, R.CALVING_TIDE)
	W.run(fast, 164, 0, W.S)
	W.run(full, 164, 0, W.S)
	assert_gt(W.damage(fast, &"fusion_calving_tide").size(), 0)
	assert_eq(fast.state_hash(), full.state_hash())
