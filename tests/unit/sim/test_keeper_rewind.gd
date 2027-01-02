extends "res://tests/support/keeper_wand_lab.gd"


func test_expansion_starts_small_and_rewind_freezes_the_turn_size() -> void:
	var w := _world([&"gun_expansion", &"gun_accelerator", &"gun_rewind"])
	var s := Modifiers.bolt(w)
	W.run(w, 1, 0, W.S)
	assert_almost_eq(w.projectiles.radius[0], s.radius_m * 0.5, 0.0001)
	assert_almost_eq(w.projectiles.vel_x[0], s.speed * 0.75, 0.0001)
	var start := w.projectiles.pos_x[0]
	var id := w.projectiles.ids[0]
	var turn := 0.0
	var end := start
	for tick in 160:
		W.run(w, 1, 0, 0, 0, Vector2i(0, 127))
		if w.projectiles.size() == 0:
			break
		assert_eq(w.projectiles.ids[0], id)
		if KeeperVolley.lane(w, 0).returning:
			if turn == 0.0:
				turn = w.projectiles.radius[0]
			assert_almost_eq(w.projectiles.radius[0], turn, 0.0001)
			end = w.projectiles.pos_x[0]
			assert_almost_eq(w.projectiles.pos_y[0], 0.0, 0.0001)
	assert_almost_eq(turn, s.radius_m * 2.5, 0.001)
	assert_lt(end, start + s.speed * 5.26)
	assert_eq(w.projectiles.size(), 0)


func test_contacts_on_both_passes_and_mid_flight_restore() -> void:
	var cards := [&"gun_rewind", &"gun_burst"]
	var w := _world(cards)
	w.add_dummy(w.player_pos() + Vector2(3.0, 0), 0.6, 2000)
	W.run(w, 1, 0, W.S)
	W.run(w, 2)
	var resumed := _world(cards)
	var errors := PackedStringArray()
	var save := WorldSnapshot.take(w, errors)
	assert_eq(errors.size(), 0)
	assert_eq(WorldSnapshot.apply(resumed, save), "")
	W.run(w, 50)
	W.run(resumed, 50)
	assert_eq(w.state_hash(), resumed.state_hash())
	assert_gt(W.damage(w, &"*").size(), 1)
	assert_eq(w.wand_lanes.size(), 0)


func test_return_does_not_repeat_the_charge_or_retarget_after_continue() -> void:
	var cards := [&"gun_rewind", &"gun_accelerator", &"gun_homing"]
	var w := _world(cards)
	W.run(w, 1, 0, W.S)
	for tick in 90:
		if KeeperVolley.lane(w, 0).get("returning", false):
			break
		W.run(w, 1)
	assert_true(KeeperVolley.lane(w, 0).get("returning", false))
	var resumed := _world(cards)
	assert_eq(WorldSnapshot.apply(resumed, WorldSnapshot.take(w)), "")
	for world: World in [w, resumed]:
		world.add_dummy(Vector2(4, 3), 0.35, 10000)
		W.run(world, 50)
		assert_eq(world.projectiles.size(), 0)
		assert_true(W.damage(world, &"*").is_empty())
	assert_eq(w.state_hash(), resumed.state_hash())


func test_rewind_recontacts_the_pushed_target_at_range() -> void:
	for form: StringName in [&"", &"gun_seekers"]:
		var w := _world([form, &"gun_rewind"])
		w.player.bolt_damage = 100
		Modifiers.invalidate(w)
		w.add_dummy(Vector2(4, 0), 0.4, 10000)
		W.run(w, 1, 0, W.S)
		W.run(w, 80)
		var hits := W.damage(w, &"")
		var amount := 0
		for hit in hits:
			amount += hit.amount
		assert_eq(hits.size(), 2 if form == &"" else 6)
		assert_eq(amount, 180 if form == &"" else 486)


func test_rewind_turn_contact_respects_evasion_and_a_new_gate() -> void:
	for gate: bool in [true, false]:
		var w := _world([&"gun_rewind"])
		w.add_dummy(Vector2(4, 0), 0.4, 10000)
		W.run(w, 1, 0, W.S)
		for tick in 30:
			if KeeperVolley.lane(w, 0).get("returning", false):
				break
			W.run(w, 1)
		assert_true(KeeperVolley.lane(w, 0).get("returning", false))
		assert_gt(w.actors.pos(1).x, 4.0)
		if gate:
			w.add_wall_now(Obb.make(Vector2(3.55, 0), Vector2(0.02, 1), 0))
		else:
			w.actors.set_pos(1, Vector2(4.1, 0))
		W.run(w, 20)
		assert_eq(W.damage(w, &"").size(), 1)


func test_closed_gate_truncates_a_return_and_ricochet_reuses_vertices() -> void:
	var w := _world([&"gun_rewind", &"gun_ricochet"])
	w.add_wall_now(Obb.make(Vector2(5.5, 0), Vector2(0.1, 4), 0))
	W.run(w, 1, 0, W.S)
	var reversed := false
	var crossed := false
	var id := w.projectiles.ids[0]
	for tick in 80:
		W.run(w, 1)
		if w.projectiles.size() == 0:
			break
		assert_eq(w.projectiles.ids[0], id)
		if not KeeperVolley.lane(w, 0).returning:
			continue
		if not reversed:
			reversed = true
			w.add_wall_now(Obb.make(Vector2(2.5, 0), Vector2(0.1, 4), 0))
		if w.projectiles.pos_x[0] > 2.5:
			crossed = true
	assert_true(reversed)
	assert_false(crossed)
	assert_eq(w.projectiles.size(), 0)


func test_mines_expire_and_rewind_once() -> void:
	for form: StringName in [&"", &"gun_wave", &"gun_void", &"gun_glaive", &"gun_seekers"]:
		var w := _world([form, &"gun_mine", &"gun_rewind", &"gun_expansion", &"gun_accelerator"])
		W.run(w, 1, 0, W.S)
		var returned := false
		for tick in 520:
			W.run(w, 1)
			if not w.projectiles.size():
				break
			if KeeperVolley.lane(w, 0).get("returning", false):
				returned = true
		assert_true(returned, "returned from %s" % form)
		assert_eq(w.projectiles.size(), 0, "expired for %s" % form)
