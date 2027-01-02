extends GutTest

const W := preload("res://tests/support/mx4_world.gd")


func _fire(cards: Array) -> World:
	var w := W.world(&"gun")
	w.wand_table = WandCompiler.from_repo(W.repo())
	w.slot_table = WandCompiler.slots(W.repo(), w.item_tables)
	w.floor_index = 5
	w.run_floor = 5
	for card: StringName in cards:
		var code := W.item(w, card)
		assert_true(BuildSlots.take(w, code), "equip %s" % card)
		CardLevels.set_level(w, code, 3)
	Modifiers.invalidate(w)
	W.run(w, 1, 0, W.S)
	return w


func test_burst_pellets_have_independent_sizes_and_tails() -> void:
	var w := _fire([&"gun_shotgun", &"gun_expansion", &"gun_accelerator", &"gun_burst"])
	var r := WorldReader.new(w)
	var view: HeroPulseViews = add_child_autofree(HeroPulseViews.new())
	view.sync(r)
	assert_eq(view.count(), 3)
	var first := r.projectile_id(0)
	var radius := view.drawn_radius(first)
	assert_almost_eq(radius, r.projectile_radius(0) * view.CORE_SCALE, 0.0001)
	assert_lt(radius, Modifiers.bolt(w).radius_m * view.CORE_SCALE)
	var length := float(view._trail_scales[first])
	W.run(w, 8, 0, 0)
	view.sync(r)
	assert_eq(view.count(), 12)
	assert_gt(view.drawn_radius(first), radius)
	assert_gt(view._trail_scales[first], length)
	assert_lt(view.drawn_radius(r.projectile_id(11)), view.drawn_radius(first))
	assert_eq(view.get_child_count(), 3, "one batched look for every beat")


func test_thinned_native_trails_keep_their_ends_attached() -> void:
	var view: HeroPulseViews = add_child_autofree(HeroPulseViews.new())
	view._trail_scales = {5: 0.5, 6: 1.25, 7: 2.0}
	var rows := PackedFloat32Array()
	rows.resize(24)
	view._put(rows, 0, Vector2.RIGHT, 1.0, 0.1, 1.5, 0.0)
	view._put(rows, 1, Vector2.DOWN, 1.0, 0.1, 0.0, -1.5)
	view._scale_trails(rows, PackedInt32Array([5, 6, 7]), true)
	assert_eq([rows[0], rows[3]], [0.5, 1.75])
	assert_eq([rows[20], rows[23]], [-2.0, -1.0])


func test_elemental_rim_follows_even_the_smallest_pellets() -> void:
	var w := _fire([&"ember_core", &"gun_shotgun", &"gun_expansion"])
	var forms: AttackFormView = add_child_autofree(AttackFormView.new())
	forms._sync_bolts(WorldReader.new(w))
	assert_eq(forms._live.size(), 7)
	for b in forms._live:
		assert_almost_eq(float(b.scale), 0.375, 0.0001)


func test_seeker_motes_keep_the_local_size_and_javelins_match_needles() -> void:
	var w := _fire([&"gun_seekers", &"gun_expansion"])
	var r := WorldReader.new(w)
	var view: SeekersView = add_child_autofree(SeekersView.new())
	var packed: SeekersView = add_child_autofree(SeekersView.new())
	packed.pack_fx = add_child_autofree(PackFx.new())
	view.sync(r)
	packed.sync(r)
	var id := r.projectile_id(0)
	assert_almost_eq(view._needles[0].basis.y.length(), view.NEEDLE.y * 0.5, 0.0001)
	assert_true(packed.hold.has(id))
	W.run(w, 5, 0, 0)
	view.sync(r)
	packed.sync(r)
	var size := float(r.keeper_lane(0).size)
	assert_gt(size, 0.5)
	assert_almost_eq(view._needles[0].basis.y.length(), view.NEEDLE.y * size, 0.0001)
	assert_almost_eq(view._motes[0].basis.y.length(), view.MOTE * 0.5, 0.0001)
	assert_almost_eq(packed.hold.node(id).basis.x.length(), view.JAVELIN_SCALE * size, 0.0001)


func test_wave_uses_actual_width_from_launch_through_the_return() -> void:
	var w := _fire([&"gun_wave", &"gun_expansion", &"gun_rewind"])
	var r := WorldReader.new(w)
	var view: WaveView = add_child_autofree(WaveView.new())
	view.sync(r)
	var start := view._crests[0].basis.z.length()
	assert_almost_eq(start, float(r.wave_shots()[0].half), 0.0001)
	for tick in Modifiers.bolt(w).life_ticks + 2:
		W.run(w, 1, 0, 0)
		if r.projectile_count() == 0:
			break
		if r.keeper_lane(0).returning:
			view.sync(r)
			assert_almost_eq(view._crests[0].basis.z.length(), start * 5.0, 0.001)
			assert_lt(view._crests[0].basis.x.x, 0.0)
			return
	fail_test("the wave never returned")


func test_return_clears_outgoing_elemental_trail_and_keeps_turn_radius() -> void:
	var w := _fire([&"ember_core", &"gun_expansion", &"gun_accelerator", &"gun_rewind"])
	var r := WorldReader.new(w)
	var forms: AttackFormView = add_child_autofree(AttackFormView.new())
	for tick in Modifiers.bolt(w).life_ticks:
		forms._sync_bolts(r)
		if r.keeper_lane(0).returning:
			var b := forms._live[0]
			assert_eq(b.trail.size(), 1)
			assert_almost_eq(float(b.scale), 2.5, 0.001)
			assert_lt(b.vel.x, 0.0)
			W.run(w, 2, 0, 0)
			forms._sync_bolts(r)
			assert_almost_eq(float(forms._live[0].scale), 2.5, 0.001)
			assert_lt(forms._live[0].pos.x, b.pos.x)
			return
		W.run(w, 1, 0, 0)
	fail_test("the bolt never returned")
