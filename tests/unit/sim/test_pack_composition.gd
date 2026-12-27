extends GutTest
## Open-floor packs keep their budget, roster and random streams while responding to the local fight.

const K := ActorStore.Kind
const R := PackComposition.Role
const S := PackFormation.Shape
const P := PairingTable.Place
const LATE := 60 * 300


func _world(seed_value := 77, floor_index := 1) -> World:
	var w := World.new(seed_value, PlayerTable.starting_values())
	w.set_enemy_tables(CombatLab.tables())
	w.spawner = ContentCompiler.compile_floor_spawning(SharedContent.repo(), floor_index)
	w.floor_index = floor_index
	for k in 8:
		w.spawn_points.append(Kin.dir(k * 512) * 13.0)
	return w


func _local(w: World) -> PackComposition:
	var area := PackComposition.new()
	area.read_area(w)
	return area


func test_roster_roles_inherit_variants_and_keep_specialists_distinct() -> void:
	for kind in [K.CHARGER, K.EMBER_CHARGER, K.FROST_CHARGER, K.BRIAR_CHARGER, K.SWARMER]:
		assert_eq(PackComposition.role_of(kind), R.PURSUIT)
	for kind in [K.NEEDLE, K.DIM_NEEDLE, K.SLING_NEEDLE, K.SPLIT_SNIPER]:
		assert_eq(PackComposition.role_of(kind), R.PROJECTILE)
	assert_eq(PackComposition.role_of(K.RUBBLE_WARDEN), R.COMMITMENT)
	assert_eq(PackComposition.role_of(K.MINE_LAYER), R.DENIAL)
	assert_eq(PackComposition.role_of(K.MENDER), R.SUPPORT)
	assert_eq(PackComposition.role_of(K.GRAVITY_NODE), R.DISPLACEMENT)


func test_complementary_roles_get_an_edge_and_saturation_never_vetoes_a_row() -> void:
	var w := _world()
	w.add_enemy(K.STONE_THROWER, Vector2(6, 2))
	w.add_enemy(K.KILN_BEETLE, Vector2(3, -2))
	w.add_enemy(K.MENDER, Vector2(7, 1))
	var area := _local(w)
	assert_gt(area.bias(K.NEEDLE), 100)
	assert_gt(area.bias(K.SWARMER), 100)
	assert_lt(area.bias(K.MINE_LAYER), 100)
	assert_lt(area.bias(K.MENDER), 100)
	w.add_enemy(K.ROOTBINDER, Vector2(5, 1))
	area = _local(w)
	assert_lt(area.bias(K.CHAIN_WRAITH), 100, "shared movement control")
	for kind in w.spawner.kinds:
		assert_between(area.bias(kind), PackComposition.MIN_WEIGHT, PackComposition.MAX_WEIGHT)


func test_distant_dead_and_adjacent_room_bodies_cannot_steer_the_mix() -> void:
	var w := _world()
	var f := FloorLayout.new()
	f.rooms = [Rect2(-10, -10, 15, 20), Rect2(6, -10, 15, 20)]
	w.floor_layout = f
	w.add_enemy(K.SNIPER, Vector2(7, 0))
	w.add_enemy(K.MENDER, Vector2(-4, 0))
	w.actors.dead[2] = 1
	w.add_enemy(K.CHARGER, Vector2(30, 0))
	var area := _local(w)
	assert_eq(area.total, 0)
	var open := SpawnDirector.unlocked(w, w.spawner, 0)
	var weights := PackedInt32Array()
	for row in open:
		weights.append(w.spawner.weights[row])
	var original := weights.duplicate()
	area.adjust_weights(w.spawner, open, weights)
	assert_eq(weights, original, "the initial draw can stay identical")
	w.actors.set_pos(0, Vector2(5.5, 0))
	assert_eq(_local(w).total, 1, "a doorway sees both sides")


func test_approaches_reinforce_flank_and_intercept_only_on_movement() -> void:
	var w := _world()
	w.add_enemy(K.CHARGER, Vector2(4, 0))
	var area := _local(w)
	var pts := PackedVector2Array([Vector2(-12, 0), Vector2(12, 0), Vector2(0, 12)])
	assert_eq(PackFormation.anchor_index(w, area, pts, 0, K.CHARGER, 20), 1)
	assert_eq(PackFormation.anchor_index(w, area, pts, 0, K.CHARGER, 62), 2)
	assert_eq(PackFormation.anchor_index(w, area, pts, 0, K.CHARGER, 99), 0)
	assert_eq(PackFormation.anchor_index(w, area, pts, 0, K.CHARGER, 5), 1)
	w.vel = Vector2(-0.15, 0)
	assert_eq(PackFormation.anchor_index(w, area, pts, 1, K.CHARGER, 5), 0)
	w.intensity.mode = IntensityState.Mode.PEAK
	assert_eq(PackFormation.anchor_index(w, area, pts, 0, K.CHARGER, 5), 1)


func test_a_surrounded_hero_keeps_the_last_clear_direction_when_another_is_available() -> void:
	var w := _world()
	for side in range(1, 8):
		w.add_enemy(K.CHARGER, Kin.dir(side * 512) * 5.0)
	w.vel = Vector2.RIGHT
	var area := _local(w)
	assert_eq(area.retreat, 0)
	var pts := PackedVector2Array([Vector2(12, 0), Vector2(-12, 0)])
	for roll in [0, 30, 60, 99]:
		assert_eq(PackFormation.anchor_index(w, area, pts, 0, K.NEEDLE, roll), 1)
	assert_false(area.partner_fits(w, Vector2(12, 0)))
	assert_true(area.partner_fits(w, Vector2(-12, 0)))
	assert_eq(PackComposition._widest_gap(0b01111100), 0, "gap wraps around zero")


func test_shapes_rotate_with_the_hero_keep_their_spacing_and_do_not_create_more_enemies() -> void:
	var w := _world()
	var anchor := Vector2(0, 16)
	for shape in [S.LINE, S.FILE, S.WEDGE, S.LOOSE]:
		var count := 8 if shape == S.LOOSE else 4
		var pts := PackFormation.spots(w, anchor, count, shape, false)
		assert_eq(pts.size(), count)
		assert_eq(pts[0], anchor)
		for k in pts.size():
			assert_true(SpawnDirector.spot_ok(w, pts[k], -1, w.spawner.min_distance_m))
			for j in k:
				assert_gte(Kin.length(pts[k] - pts[j]), 1.1)
		if shape == S.LINE:
			assert_eq(pts[1].y, anchor.y)
			assert_ne(pts[1].x, anchor.x)
		if shape == S.FILE:
			assert_eq(pts[1].x, anchor.x)
			assert_lt(pts[1].y, anchor.y)
		if shape == S.WEDGE:
			assert_eq(pts[1].x, -pts[2].x)
			assert_eq(pts[1].y, pts[2].y)
	assert_eq(PackFormation.shape_for(K.MENDER, 1, 99), S.SCATTER)
	assert_eq(PackFormation.shape_for(K.SWARMER, 8, 99), S.LOOSE)


func test_a_blocked_shape_falls_back_to_the_whole_valid_ring() -> void:
	var w := _world()
	var anchor := Vector2(12, 0)
	w.set_walls([Obb.make(Vector2(12, 1.25), Vector2(0.1, 0.1), 0)])
	var expected := SpawnDirector.pack_spots(w, anchor, 4)
	assert_eq(expected.size(), 4)
	assert_eq(PackFormation.spots(w, anchor, 4, S.LINE, false), expected)
	var f := FloorLayout.new()
	f.rooms = [Rect2(8, -3, 5, 4)]
	w.floor_layout = f
	w.set_walls([])
	var limited := PackFormation.spots(w, anchor, 4, S.LINE, false)
	assert_eq(limited, SpawnDirector.pack_spots(w, anchor, 4))
	for q in limited:
		assert_eq(f.room_of(q), 0)
		assert_gte(Kin.length(q - w.player_pos()), 8.0)


func test_campaign_anchors_exclude_boss_arena_overrun_and_lockdown_rooms() -> void:
	var w := _world()
	var f := FloorLayout.new()
	f.rooms = [Rect2(-3, -3, 6, 6)]
	w.spawn_points.clear()
	for k in range(1, 6):
		f.rooms.append(Rect2(k * 10 - 2, -2, 4, 4))
		f.door_rooms.append(Vector2i(0, k))
		w.spawn_points.append(Vector2(k * 10, 0))
	f.boss_room = 1
	f.arena_rooms.append(2)
	f.overrun_room = 3
	f.lockdown_rooms.append(4)
	w.floor_layout = f
	assert_eq(SpawnDirector.anchor_points(w, true), PackedVector2Array([Vector2(50, 0)]))
	f.lockdown_rooms.append(5)
	var before := [w.rng_map.state, w.rng_ai.state]
	SpawnDirector._spawn_pack(w, w.spawner, LATE, 10)
	assert_eq(w.actors.size(), 1)
	assert_eq([w.rng_map.state, w.rng_ai.state], before, "no legal point, no draws")


func test_campaign_partners_respect_safe_distance_occupied_slots_and_slack() -> void:
	var w := _world(31, 3)
	var area := _local(w)
	var anchor := Vector2(8.5, 0)
	area.taken.append(anchor)
	for placement in [P.BEHIND, P.FLANKING, P.IN_FRONT, P.ABOVE_BEHIND]:
		for q in Pairings.spots_for(w, placement, 2, anchor, area):
			assert_gte(Kin.length(q), 8.0)
			assert_true(area.partner_fits(w, q))
	w.spawn_points = PackedVector2Array([anchor, Vector2(7, 0), Vector2(-11, 0)])
	area.taken.append(Vector2(-11, 0))
	assert_eq(Pairings.spots_for(w, P.FAR_SIDE, 1, anchor, area).size(), 0)
	w.spawn_points.append(Vector2(0, 10))
	assert_eq(
		Pairings.spots_for(w, P.FAR_SIDE, 1, anchor, area), PackedVector2Array([Vector2(0, 10)])
	)
	w.spawn_points.append(Vector2(0, -14))
	w.set_walls([Obb.make(Vector2(0, -14), Vector2(0.5, 0.5), 0)])
	assert_eq(
		Pairings.spots_for(w, P.FAR_SIDE, 1, anchor, area), PackedVector2Array([Vector2(0, 10)])
	)
	w.spawner.pairings.chance.fill(1000)
	var open := PackedInt32Array([K.WARDEN, K.NEEDLE])
	var added := Pairings.add_partners(w, w.spawner, K.WARDEN, anchor, 1, LATE, open, area)
	assert_eq(added, 1)
	assert_eq(w.actors.kinds[1], K.NEEDLE)
	assert_eq(area.counts[R.PROJECTILE], 1)


func test_pack_planning_spends_no_extra_shared_draws_or_cap_slots() -> void:
	var w := _world(88, 4)
	var t := w.spawner
	t.pairings = null
	t.packs.fill(5)
	var open := SpawnDirector.unlocked(w, t, LATE)
	var weights := PackedInt32Array()
	for k in open:
		weights.append(t.weights[k])
	var ai := RngStream.new(w.rng_ai.state)
	var map := RngStream.new(w.rng_map.state)
	var entry := open[ai.pick_weighted(weights)]
	map.range_int(0, w.spawn_points.size() - 1)
	SpawnDirector._spawn_pack(w, t, LATE, 3)
	assert_eq(w.actors.size(), 4)
	assert_eq(w.rng_ai.state, ai.state)
	assert_eq(w.rng_map.state, map.state)
	for i in range(1, w.actors.size()):
		assert_eq(w.actors.kinds[i], t.kinds[entry])
		assert_eq(w.actors.power[i], t.power_now(LATE))
		assert_gte(Kin.length(w.actors.pos(i)), 8.0)


func test_tactical_arrivals_favor_a_timely_approach_but_preserve_free_draws() -> void:
	var w := _world()
	w.add_enemy(K.CHARGER, Vector2(4, 0))
	var area := _local(w)
	var pts := PackedVector2Array([Vector2(23, 0), Vector2(10, 0)])
	assert_eq(PackFormation.anchor_index(w, area, pts, 0, K.CHARGER, 20), 1)
	assert_eq(PackFormation.anchor_index(w, area, pts, 0, K.CHARGER, 99), 0)


func test_edge_anchors_can_extend_lines_and_loose_groups_inward_without_crossing_rooms() -> void:
	var w := _world()
	var f := FloorLayout.new()
	f.rooms = [Rect2(8, -8, 10, 9)]
	w.floor_layout = f
	var anchor := Vector2(15, 0)
	for shape in [S.LINE, S.LOOSE]:
		var count := 4 if shape == S.LINE else 8
		for mirror in [false, true]:
			var group := PackFormation.spots(w, anchor, count, shape, mirror)
			assert_ne(group, SpawnDirector.pack_spots(w, anchor, count))
			assert_eq(group.size(), count)
			assert_eq(group[0], anchor)
			for q in group:
				assert_true(SpawnDirector.spot_ok(w, q, 0, w.spawner.min_distance_m))
				assert_lte(q.y, 0.0, "use the side that faces into the room")
