extends "res://tests/support/keeper_wand_lab.gd"


func _point(w: World) -> Vector2:
	return Vector2(w.projectiles.pos_x[0], w.projectiles.pos_y[0])


func _turn(w: World) -> bool:
	for tick in 100:
		if w.projectiles.size() == 0:
			return false
		if KeeperVolley.lane(w, 0).returning:
			return true
		W.run(w, 1)
	return false


func test_accelerated_orb_sweeps_a_crossing_target_between_endpoints() -> void:
	var w := _world([&"gun_accelerator"])
	var reference := _world([&"gun_accelerator"])
	w.add_dummy(Vector2(8, 2), 0.04, 1000)
	for world in [w, reference]:
		W.run(world, 1, 0, W.S)
	while _point(reference).x < 7.0:
		W.run(reference, 1)
		W.run(w, 1)
	var a := _point(w)
	W.run(reference, 1)
	var b := _point(reference)
	var mid := a.lerp(b, 0.5)
	var contact := w.projectiles.radius[0] + w.actors.radius[1]
	assert_gt(a.distance_to(mid), contact)
	assert_gt(b.distance_to(mid), contact)
	w.actors.set_pos(1, mid)
	W.run(w, 1)
	assert_eq(W.damage(w, &"").size(), 1)
	assert_eq(w.projectiles.size(), 0)


func test_grown_return_cannot_fit_back_through_a_narrow_door() -> void:
	var w := _world([&"gun_accelerator", &"gun_expansion", &"gun_rewind"])
	for side in [-1, 1]:
		w.add_wall_now(Obb.make(Vector2(2, 1.25 * side), Vector2(0.06, 1), 0))
	W.run(w, 1, 0, W.S)
	assert_true(_turn(w))
	assert_gt(_point(w).x, 10.0)
	assert_gt(w.projectiles.radius[0], 0.25)
	w.add_dummy(Vector2(1, 0), 0.10, 1000)
	W.run(w, 40)
	assert_eq(w.projectiles.size(), 0)
	assert_true(W.damage(w, &"").is_empty())


func test_expanding_orb_catches_a_corner_its_centre_misses() -> void:
	var w := _world([&"gun_accelerator", &"gun_expansion", &"gun_rewind"])
	w.add_wall_now(Obb.make(Vector2(7, 1.28), Vector2(0.04, 1), 0))
	w.add_dummy(Vector2(8, 0), 0.15, 1000)
	W.run(w, 1, 0, W.S)
	assert_true(_turn(w))
	assert_gt(_point(w).x, 6.4)
	assert_lt(_point(w).x, 7.0)
	assert_gt(w.projectiles.radius[0], 0.28)
	W.run(w, 40)
	assert_true(W.damage(w, &"").is_empty())


func test_homing_retraces_the_actual_curve_after_dash_and_blink() -> void:
	for action in [InputFrame.DASH, InputFrame.UTILITY]:
		var w := _world([&"gun_homing", &"gun_rewind"])
		w.player.utility = PlayerTable.Utility.BLINK
		w.add_dummy(Vector2(6, 3), 0.25, 1000)
		W.run(w, 1, 0, W.S)
		var muzzle := _point(w)
		var outbound := PackedVector2Array([muzzle])
		for tick in 50:
			W.run(w, 1)
			outbound.append(_point(w))
			if KeeperVolley.lane(w, 0).returning:
				break
		assert_true(KeeperVolley.lane(w, 0).returning)
		assert_gt(_point(w).y, 2.0)
		assert_eq(W.damage(w, &"").size(), 1)
		w.actors.set_pos(1, Vector2(6, -2))
		var last := _point(w)
		for tick in 50:
			W.run(w, 1, action if tick == 0 else 0, 0, 3072, Vector2i(0, -127))
			if not w.projectiles.size():
				break
			last = _point(w)
			var distance := INF
			for j in range(1, outbound.size()):
				var closest := Geometry2D.get_closest_point_to_segment(
					last, outbound[j - 1], outbound[j]
				)
				distance = minf(distance, closest.distance_to(last))
			assert_lt(distance, 0.0001)
		assert_lt(w.player_pos().y, -1.0)
		if action == InputFrame.UTILITY:
			assert_gte(w.blink_tick, 0)
		assert_lt(last.distance_to(muzzle), Modifiers.bolt(w).speed * 1.76)
		assert_eq(W.damage(w, &"").size(), 1)
		assert_eq(w.projectiles.size(), 0)


func test_continue_on_first_return_while_beats_are_pending() -> void:
	var cards := [&"gun_burst", &"gun_rewind"]
	var w := _world(cards)
	var restored := _world(cards)
	for world in [w, restored]:
		world.player.crit_chance_permille = 500
		world.player.bolt_damage = 100
		Modifiers.invalidate(world)
		Heat.enable(world, ContentCompiler.compile_heat(W.repo().get_def(&"heat", &"overclock")))
	w.add_dummy(Vector2(1.05, 0), 0.35, 10000)
	W.run(w, 1, 0, W.S)
	assert_true(_turn(w))
	assert_false(w.wand_queue.is_empty())
	assert_gt(w.heat.milli, 0)
	var crit := w.rng_crit.state
	assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
	assert_eq(restored.projectiles.owner[0], w.actors.ids[0])
	for tick in 35:
		W.run(w, 1)
		W.run(restored, 1)
		assert_eq(restored.heat.milli, w.heat.milli)
		assert_eq(restored.rng_crit.state, crit)
		assert_eq(restored.actors.hp[1], w.actors.hp[1])
		assert_eq(restored.state_hash(), w.state_hash())
	assert_eq(W.damage(w, &"").size(), 10)


func test_long_rewind_bounds_recorded_vertices_without_losing_the_muzzle() -> void:
	var w := _world([&"gun_rewind"])
	w.player.bolt_life_ticks = KeeperFlight.MAX_POINTS + 40
	Modifiers.invalidate(w)
	W.run(w, 1, 0, W.S)
	var start := _point(w)
	var peak := 0
	for tick in KeeperFlight.MAX_POINTS + 15:
		W.run(w, 1)
		var path: Array = KeeperVolley.lane(w, 0).path
		peak = maxi(peak, path.size())
	assert_eq(peak, KeeperFlight.MAX_POINTS)
	assert_lt(KeeperVolley.lane(w, 0).path.size(), peak)
	assert_eq(KeeperVolley.lane(w, 0).path[0], start)
