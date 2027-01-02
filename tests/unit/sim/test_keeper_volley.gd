extends "res://tests/support/keeper_wand_lab.gd"

const FORMS := [
	&"",
	&"gun_lance",
	&"gun_laser",
	&"gun_void",
	&"gun_wave",
	&"gun_ring",
	&"gun_rune_explosion",
	&"gun_glaive",
	&"gun_seekers",
	&"gun_wisps"
]


func test_fan_and_burst_share_one_budget_even_after_release() -> void:
	var w := _world([&"gun_shotgun", &"gun_burst", &"gun_rewind"])
	W.run(w, 1, 0, W.S)
	assert_eq(w.projectiles.size(), 3)
	assert_eq(w.wand_queue.size(), 4)
	assert_eq(w.wand_cycles.size(), 1)
	W.run(w, 8, 0, 0, 1024)
	assert_eq(w.projectiles.size(), 12)
	assert_eq(ShotCap.last_second(w), 11)
	assert_gt(w.projectiles.vel_y[4], 0.0)
	var total := 0
	var back := 0
	for meta: Dictionary in w.wand_lanes.values():
		meta.progress = 0.0
		total += KeeperVolley.damage(w, meta, 41, 100)
		meta.returning = true
		back += KeeperVolley.damage(w, meta, 41, 100)
	assert_eq(total, 195)
	assert_eq(back, 80)


func test_count_allocations_and_grouped_rapid_fire() -> void:
	var rows := KeeperVolley.schedule(48, 5, 5)
	KeeperVolley.allocate(rows, 10, 12, 4)
	assert_eq(rows.map(func(r): return r.count), [2, 1, 1, 1, 1])
	assert_eq(rows.map(func(r): return r.delay), [0, 5, 10, 15, 20])
	assert_eq(rows[0].children, [1, 1])
	rows = KeeperVolley.schedule(3, 5, 5)
	assert_eq(rows.map(func(r): return r.weight), [2, 2, 1])


func test_shotgun_falloff_uses_shortened_travel() -> void:
	var w := _world([&"gun_shotgun"])
	W.run(w, 1, 0, W.S)
	assert_eq(w.wand_lanes.size(), 7)
	for progress: float in [0.0, 0.25, 0.625, 1.0]:
		var sum := 0
		for meta: Dictionary in w.wand_lanes.values():
			KeeperVolley.ramp(meta, progress)
			sum += KeeperVolley.damage(w, meta, roundi(progress * 100), 100)
		assert_eq(sum, 180 if progress <= 0.25 else (140 if progress < 1.0 else 100))


func test_all_forms_through_player_kit() -> void:
	for form: StringName in FORMS:
		var w := _world(
			[
				form,
				&"gun_shotgun",
				&"gun_burst",
				&"gun_expansion",
				&"gun_accelerator",
				&"gun_rewind"
			]
		)
		w.add_dummy(w.player_pos() + Vector2(2.0, 0), 0.6, 10000)
		W.run(w, 1, 0, W.S)
		W.run(w, 1)
		assert_false(w.wand_cycles.is_empty(), "paid cycle for %s" % form)
		W.run(w, 110)
		assert_true(w.wand_queue.is_empty() or form == &"gun_wisps", "all beats for %s" % form)
		assert_gt(W.damage(w, &"*").size(), 0, "contact for %s" % form)


func test_split_budget_is_bound_to_each_parent() -> void:
	for rank in range(1, 4):
		var w := _world([&"gun_shotgun", &"split_shot"], rank)
		w.add_dummy(w.player_pos() + Vector2(2.0, 0), 1.4, 100000)
		W.run(w, 1, 0, W.S)
		var parents := mini(rank * 2 + 1, 6)
		assert_eq(w.projectiles.size(), parents)
		W.run(w, 8)
		assert_eq(ShotCap.last_second(w) + 1, 9 if rank == 1 else 12, "one split per pellet")


func test_partial_capacity_merges_then_loses_unfunded_beats() -> void:
	var w := _world([&"gun_shotgun", &"gun_burst"])
	var spare := ShotCap.room(w, 40, false)
	ShotCap.spend(w, spare - 1)
	W.run(w, 1, 0, W.S)
	assert_eq(w.projectiles.size(), 2)
	W.run(w, 10)
	assert_eq(w.projectiles.size(), 2)
	assert_true(w.wand_queue.is_empty())


func test_close_shotgun_measures_actual_damage() -> void:
	var w := _world([&"gun_shotgun", &"gun_burst", &"gun_rewind"])
	var base := Attacks.bolt_base_damage(Modifiers.bolt(w))
	w.add_dummy(w.player_pos() + Vector2(2.0, 0.0), 1.3, 10000)
	W.run(w, 1, 0, W.S)
	W.run(w, 50)
	var delivered := 0
	for hit in W.damage(w, &"*"):
		delivered += hit.amount
	assert_almost_eq(float(delivered), base * 2.75, 1.0)


func test_native_split_paths_do_not_launch_a_second_generation() -> void:
	for form: StringName in [&"gun_lance", &"gun_void", &"gun_wave", &"gun_glaive", &"gun_seekers"]:
		var w := _world([form, &"gun_shotgun", &"gun_burst", &"split_shot"])
		w.add_dummy(w.player_pos() + Vector2(2, 0), 1.2, 100000)
		var ids := {}
		for tick in 180:
			W.run(w, 1, 0, W.S if tick == 0 else 0)
			for id in w.projectiles.ids:
				ids[id] = true
		assert_lte(ids.size(), 12, "combined children for %s" % form)
		assert_gt(ids.size(), 6 if form != &"gun_lance" else 5, "children appeared for %s" % form)


func test_heat_and_recovery_follow_the_paid_trigger() -> void:
	var base := _world([])
	var volley := _world([&"gun_burst", &"gun_shotgun", &"gun_rewind"])
	for w: World in [base, volley]:
		Heat.enable(w, ContentCompiler.compile_heat(W.repo().get_def(&"heat", &"overclock")))
		for tick in 120:
			W.run(w, 1, 0, W.S if tick % 3 != 1 else 0)
	assert_eq(volley.heat.milli, base.heat.milli)
	assert_eq(volley.shot_cd, base.shot_cd)
	var blocked := _world([&"gun_shotgun"])
	Heat.enable(blocked, ContentCompiler.compile_heat(W.repo().get_def(&"heat", &"overclock")))
	blocked.tuning.player_shots_max = 0
	W.run(blocked, 1, 0, W.S)
	assert_eq(blocked.heat.milli, 0)
	assert_true(blocked.wand_cycles.is_empty())


func test_changed_form_and_floor_cancel_remaining_beats() -> void:
	for change_floor: bool in [true, false]:
		var w := _world([&"gun_burst", &"gun_shotgun"])
		W.run(w, 1, 0, W.S)
		assert_eq(w.wand_queue.size(), 4)
		if change_floor:
			w.floor_index += 1
		else:
			assert_true(BuildSlots.take(w, W.item(w, &"gun_wave")))
		W.run(w, 9)
		assert_true(w.wand_queue.is_empty())
		assert_eq(ShotCap.last_second(w), 2)


func test_native_motion_and_legacy_hooks_under_fire() -> void:
	for card: StringName in [
		&"gun_mine",
		&"orbit_rounds",
		&"gun_swirl",
		&"gun_threadline",
		&"chain_blast",
		&"gun_echo",
		&"gun_pierce",
		&"halo_shot",
		&"gun_backfire",
		&"gun_big_shot",
		&"gun_rapid_fire",
		&"gun_twin"
	]:
		var w := _world([card, &"gun_burst", &"gun_shotgun", &"gun_accelerator", &"gun_expansion"])
		w.add_dummy(Vector2(2.5, 0), 0.6, 100000)
		W.run(w, 1, 0, W.S)
		W.run(w, 130)
		assert_true(w.wand_queue.is_empty(), "finished cycle for %s" % card)
		assert_false(w.wand_cycles.is_empty(), "cycle for %s" % card)


func test_void_clock_and_fan_child_allowance() -> void:
	var w := _world([&"gun_void", &"gun_burst", &"gun_shotgun", &"gun_twin", &"split_shot"])
	W.run(w, 1, 0, W.S)
	assert_eq(w.projectiles.size(), 2)
	assert_eq(w.shot_cd, 48)
	W.run(w, 20)
	assert_eq(w.projectiles.size(), 6)
	var ages := []
	for m: Dictionary in w.wand_lanes.values():
		ages.append(m.born)
	assert_eq(ages, [0, 0, 5, 10, 15, 20])
	W.run(w, 120)
	assert_eq(w.projectiles.size(), 6)
	for m: Dictionary in w.wand_lanes.values():
		assert_true(m.child)
	W.run(w, 61)
	assert_eq(w.projectiles.size(), 0)


func test_twin_heavy_request_and_no_benefit_from_missed_shares() -> void:
	var w := _world([&"gun_big_shot", &"gun_twin", &"gun_shotgun", &"gun_expansion"])
	W.run(w, 1, 0, W.S)
	assert_eq(w.projectiles.size(), 9)
	var hit := 0
	for i in w.projectiles.size():
		var m := KeeperVolley.lane(w, i)
		hit += KeeperVolley.damage(w, m, 23, 100)
		assert_lt(w.projectiles.radius[i], w.player.bolt_radius_m)
	assert_eq(hit, 396)
	assert_eq(KeeperVolley.damage(w, KeeperVolley.lane(w, 0), 24, 100), 44)


func test_expansion_caps_real_heavy_bodies_and_bands() -> void:
	# Native radius, heavy radius, expected maximum after Expansion III.
	for row in [
		[&"", 0.20, 0.44, 0.60],
		[&"gun_wisps", 0.20, 0.44, 0.60],
		[&"gun_glaive", 0.30, 0.45, 0.90],
		[&"gun_seekers", 0.10, 0.15, 0.30],
		[&"gun_lance", 0.20, 0.4044, 0.60],
		[&"gun_wave", 1.50, 2.50, 4.50],
		[&"gun_void", 1.00, 1.30, 2.925],
	]:
		var form: StringName = row[0]
		var w := _world([form, &"gun_big_shot", &"gun_expansion", &"gun_rewind"])
		W.run(w, 1, 0, W.S)
		if form == &"gun_lance":
			W.run(w, 1)
		var first := minf(0.9 * row[1], 0.5 * row[2])
		var peak := 0.0
		for tick in 200:
			if not w.projectiles.size():
				break
			var radius := w.projectiles.radius[0]
			if form == &"gun_wave":
				radius = WaveShots.half_of(w, 0)
			if form == &"gun_void":
				radius = VoidShots.aura_of(w, Modifiers.bolt(w), w.projectiles.ids[0])
			if tick == 0:
				assert_almost_eq(radius, first, 0.0001, "%s launch" % form)
			peak = maxf(peak, radius)
			if KeeperVolley.lane(w, 0).returning:
				break
			W.run(w, 1)
		assert_almost_eq(peak, float(row[3]), 0.001, "%s peak" % form)


func test_expansion_caps_heavy_laser_ring_and_merged_orbs() -> void:
	var w := _world([&"gun_laser", &"gun_big_shot", &"gun_expansion"])
	W.run(w, 1, 0, W.S)
	assert_eq(w.mx.lz_shot_row[2], 900)
	assert_eq(w.mx.lz_shot_row[-2], 3000)
	w = _world([&"gun_ring", &"gun_big_shot", &"gun_expansion", &"gun_rewind"])
	W.run(w, 1, 0, W.S)
	var peak := 0.0
	while w.ab.ring_pos.size() and w.tick < 120:
		peak = maxf(peak, ModifierAbilities.ring_radius(w, 0, w.tick))
		W.run(w, 1)
	assert_almost_eq(peak, 6.0, 0.001)
	w = _world([&"gun_twin", &"gun_big_shot", &"gun_expansion", &"gun_rewind"])
	ShotCap.spend(w, ShotCap.room(w, 40, false))
	W.run(w, 1, 0, W.S)
	assert_eq(w.projectiles.size(), 1)
	assert_almost_eq(w.projectiles.radius[0], 0.18, 0.0001)
	var life := w.projectiles.life[0]
	W.run(w, 1 + life / 2)
	assert_almost_eq(w.projectiles.radius[0], 0.39, 0.006)
	W.run(w, life / 2)
	assert_almost_eq(w.projectiles.radius[0], 0.60, 0.001)


func test_expansion_caps_use_effective_width_before_growth() -> void:
	# Big Shot changes Rune reach, never its band's unmodified thickness.
	var w := _world([&"gun_rune_explosion", &"gun_big_shot", &"gun_expansion"])
	w.add_dummy(Vector2(0.58, 0), 0.001, 10000)
	W.run(w, 1, 0, W.S)
	W.run(w, 1)
	assert_eq(W.damage(w, &"").size(), 1)
	# Rapid Fire narrows the heavy orb before Expansion, so half fits.
	w = _world([&"gun_big_shot", &"gun_rapid_fire", &"gun_expansion"])
	W.run(w, 1, 0, W.S)
	assert_almost_eq(w.projectiles.radius[0], 0.154, 0.0001)


func test_expansion_caps_furnace_choir_during_feed_and_release() -> void:
	var w := FusionLab.world(&"gun", [&"gun_wisps", &"gun_big_shot", &"gun_expansion"])
	FusionLab.fuse(w, FusionRecipes.Recipe.FURNACE_CHOIR)
	var gap := FurnaceChoir.gap(w, Modifiers.bolt(w))
	W.run(w, gap * 2, 0, W.S)
	var held := FurnaceChoir.held(w)
	assert_eq(held.n, 2)
	assert_almost_eq(float(held.radius), 0.18, 0.0001)
	W.run(w, 1)
	assert_almost_eq(w.projectiles.radius[0], 0.18, 0.0001)


func test_shot_window_slides_across_a_second_of_repeated_bursts() -> void:
	var w := _world([&"gun_shotgun", &"gun_burst", &"gun_rapid_fire", &"gun_twin"])
	var launches := []
	var previous := -1
	var rolling := 0
	for t in 185:
		W.run(w, 1, 0, W.S)
		var count := 0
		for id in w.projectiles.ids:
			if id > previous:
				previous = id
				count += 1
		launches.append(count)
		rolling += count
		if t >= 60:
			rolling -= launches[t - 60]
		assert_lte(rolling, 40, "rolling limit at tick %d" % t)
