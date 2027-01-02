extends GutTest
## Real compiled attacks with native decisions, existing boss clocks, health gates and collision.

const IDS := [&"graftheart", &"tollmaster", &"silk_leviathan"]
const COUNTERS := [&"seed_snare", &"resonance", &"mooring"]
const S := EnemyAi.State


func _world(guardian: int, phase := 1, start := true) -> World:
	var w := BossLab.world()
	w.bosses.arena = Rect2(-11, -11, 22, 22)
	w.actors.set_pos(0, Vector2(6, 0))
	w.actors.invuln[0] = 0
	var i := BossLab.ready_boss(w, IDS[guardian])
	w.bosses.phase[0] = phase
	if start:
		BossLab.start(w, i, COUNTERS[guardian])
	return w


func _read(w: World) -> Dictionary:
	return WorldReader.new(w).regional_boss()


func test_native_brains_and_three_attack_sets_are_wired() -> void:
	var w := _world(0, 0, false)
	for method in [&"regional_choice", &"regional_step", &"regional_counter"]:
		assert_true(w.native.has_method(method))
	for guardian in IDS.size():
		assert_eq(BossLab.table_index(w, IDS[guardian]), 10 + guardian)
		var t := w.boss_tables[10 + guardian]
		assert_eq(t.phase_threshold, PackedInt32Array([1000, 660, 330]))
		for phase in 3:
			var count := phase + (3 if guardian == 1 or phase > 0 else 2)
			assert_eq(t.phase_attacks[phase].size(), count)
			if guardian == 1:
				assert_true(t.phase_attacks[phase].has(t.attack_index(&"bell_peal")))
			var mechanic := t.attack_index(COUNTERS[guardian])
			assert_eq(t.phase_attacks[phase].has(mechanic), phase > 0)
			if phase > 0:
				assert_eq(t.phase_entry[phase], mechanic)
			var fight := _world(guardian, phase, false)
			fight.bosses.entry[0] = t.phase_entry[phase]
			CombatLab.idle(fight, 1)
			assert_eq(fight.bosses.attack[0], t.phase_entry[phase])
			assert_eq(_read(fight).get("id"), IDS[guardian])


func test_counter_warnings_cover_the_larger_travel_windows() -> void:
	var total := [249, 210, 387]
	var final_window := [45, 69, 387]
	for guardian in IDS.size():
		var w := _world(guardian)
		var d := _read(w)
		assert_eq(d.duration, total[guardian], IDS[guardian])
		assert_eq(d.window_ticks, final_window[guardian], IDS[guardian])
		if guardian == 2:
			assert_true(d.window)
			continue
		CombatLab.idle(w, d.duration - d.window_ticks - 1)
		assert_eq(_read(w).window, guardian == 0)
		CombatLab.idle(w, 1)
		assert_eq(_read(w).window, guardian == 1)


func test_all_guardians_open_a_shielded_tell_after_the_gate() -> void:
	for guardian in IDS.size():
		var w := _world(guardian, 0, false)
		CombatLab.idle(w, 1)
		w.actors.hp[1] = w.actors.max_hp[1] * 66 / 100
		CombatLab.idle(w, 1)
		assert_eq(w.actors.state[1], BossAi.GATE)
		BossLab.through_gate(w, w.actors.ids[1])
		var view := _read(w)
		assert_eq(view.get("phase"), 1)
		assert_eq(view.get("attack"), COUNTERS[guardian])
		assert_eq(view.get("spots", []).size(), 2)
		assert_true(BossDodge.shielded(w, 1))
		assert_eq(Damage.hit(w, 1, 200, 1, 1, 1, 0, Vector2(6, 0), Vector2.ZERO), 0)


func test_each_attack_has_a_warning_and_no_hits_before_its_lock() -> void:
	for guardian in IDS.size():
		var w := _world(guardian, 1, false)
		var t := BossAi.table_of(w, 1)
		for atk in t.attacks:
			var fight := _world(guardian, 1, false)
			BossLab.start(fight, 1, atk.id)
			var view := WorldReader.new(fight)
			assert_eq(view.boss_attack_id(1), atk.id)
			var warning := BossAi.telegraph(fight, 1)
			assert_false(warning.is_empty(), atk.id)
			assert_true(warning.has("shape"), atk.id)
			assert_gte(atk.windup_ticks, SimTick.MIN_TELEGRAPH_TICKS)
			CombatLab.idle(fight, atk.windup_ticks - 1)
			assert_true(CombatLab.player_damage(fight).is_empty(), atk.id)


func test_every_counter_resumes_mid_cast_and_expires_without_stale_targets() -> void:
	for guardian in IDS.size():
		var w := _world(guardian, 2)
		w.actors.invuln[0] = 900
		CombatLab.idle(w, 44)
		var restored := BossLab.world()
		assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
		assert_eq(_read(w), _read(restored))
		for fight: World in [w, restored]:
			CombatLab.idle(fight, _read(fight).duration)
			assert_true(fight.boss_fight.regional.is_empty())
			assert_eq(RegionalBoss.wind(fight), Vector2.ZERO)
		assert_eq(w.state_hash(), restored.state_hash())


func test_seed_lure_freezes_the_lane_before_rooting_and_exposes_the_flower() -> void:
	var w := _world(0)
	var view := _read(w)
	var pod: Vector2 = view.spots[0]
	w.actors.set_pos(0, pod * 1.15)
	CombatLab.idle(w, view.duration - view.window_ticks)
	var locked := _read(w)
	assert_false(locked.window)
	assert_eq(locked.active, 0)
	w.actors.set_pos(0, Vector2(0, 6))
	CombatLab.idle(w, view.window_ticks)
	assert_true(WorldReader.new(w).boss_stunned(1))
	assert_eq(_read(w).solved, 1)
	assert_true(CombatLab.player_damage(w).is_empty())
	assert_false(BossDodge.shielded(w, 1))
	var hero := w.actors.ids[0]
	w.actors.set_pos(0, Vector2(10, 0))
	var ranged := Damage.hit(w, 1, 100, hero, hero, 1, 0, w.player_pos(), Vector2.ZERO)
	assert_eq(ranged, 165, "a snared Graftheart loses ranged armour and takes +65%")
	assert_eq(Damage.tick_dot(w, 1, 100, hero, hero, &"burn"), 165)
	w.actors.set_pos(0, Vector2(3, 0))
	var close := Damage.hit(w, 1, 100, hero, hero, 2, 0, w.player_pos(), Vector2.ZERO)
	assert_eq(close, 200, "closing on the exposed heart still earns the full weak-point hit")
	CombatLab.idle(w, w.bosses.stagger_t[0] + w.freeze_ticks)
	assert_false(WorldReader.new(w).boss_stunned(1))
	assert_true(w.boss_fight.regional.is_empty())


func test_a_thorn_lunge_without_a_seed_hits_the_lane_once() -> void:
	var w := _world(0)
	CombatLab.idle(w, _read(w).duration + 38)
	assert_eq(CombatLab.player_damage(w).size(), 1)
	assert_false(WorldReader.new(w).boss_stunned(1))


func test_the_last_chime_requires_two_timed_steps_and_round_trips_between_beats() -> void:
	var w := _world(1, 2)
	var view := _read(w)
	var open: int = view.duration - view.window_ticks
	w.actors.set_pos(0, view.spots[0])
	CombatLab.idle(w, open - 1)
	assert_eq(_read(w).solved, 0, "the plate cannot ring early")
	CombatLab.idle(w, 1)
	assert_eq(_read(w).active, 1)
	assert_eq(_read(w).solved, 1)
	assert_eq(_read(w).age, 0)
	assert_gt(_read(w).pulse_tick, 0)
	assert_false(WorldReader.new(w).boss_stunned(1))
	var restored := BossLab.world()
	assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
	for fight: World in [w, restored]:
		fight.actors.set_pos(0, view.spots[1])
		CombatLab.idle(fight, open)
		assert_true(WorldReader.new(fight).boss_stunned(1))
		assert_eq(_read(fight).solved, 3)
		assert_true(CombatLab.player_damage(fight).is_empty())
	assert_eq(w.state_hash(), restored.state_hash())


func test_missing_the_counter_chime_releases_one_arena_pulse() -> void:
	var w := _world(1)
	assert_eq(BossAi.telegraph(w, 1).get("shape"), &"signature")
	w.actors.set_pos(0, Vector2(-9, -9))
	CombatLab.idle(w, _read(w).duration - 1)
	assert_true(CombatLab.player_damage(w).is_empty())
	CombatLab.idle(w, 6)
	assert_eq(CombatLab.player_damage(w).size(), 1)
	assert_false(BossDodge.shielded(w, 1))


func test_moorings_must_be_reached_in_order_and_stop_the_wind() -> void:
	var w := _world(2)
	var view := _read(w)
	var before := w.player_pos()
	CombatLab.idle(w, 4)
	assert_gt((w.player_pos() - before).dot(view.wind), 0.0)
	w.actors.set_pos(0, view.spots[1])
	CombatLab.idle(w, 1)
	assert_eq(_read(w).solved, 0)
	w.actors.set_pos(0, view.spots[0])
	CombatLab.idle(w, 1)
	assert_eq(_read(w).active, 1)
	assert_eq(_read(w).solved, 1)
	w.actors.set_pos(0, view.spots[1])
	CombatLab.idle(w, 1)
	assert_eq(_read(w).solved, 3)
	assert_true(WorldReader.new(w).boss_stunned(1))
	assert_eq(_read(w).wind, Vector2.ZERO)
	assert_true(CombatLab.player_damage(w).is_empty())


func test_third_phase_fans_overlap_the_wind_and_seed_counters_only_in_phase_three() -> void:
	for guardian in [0, 2]:
		for phase in [1, 2]:
			var w := _world(guardian, phase)
			var release: int = _read(w).duration / 3 if guardian == 0 else 60
			CombatLab.idle(w, release - 1)
			assert_eq(w.projectiles.size(), 0)
			CombatLab.idle(w, 2)
			assert_eq(w.projectiles.size() > 0, phase == 2)


func test_supplementary_shots_have_a_warning_on_the_same_lock_before_release() -> void:
	for guardian in [0, 2]:
		var w := _world(guardian, 2)
		var t := BossAi.table_of(w, 1)
		var fan := t.attacks[t.attack_index(&"petal_fan" if guardian == 0 else &"broadside")]
		var observed := 0
		for j in 290:
			var d := _read(w)
			var marker: Dictionary = d.volley
			if not marker.is_empty() and marker.ticks == 1:
				observed += 1
				assert_eq(marker.dirs.size(), fan.count)
				CombatLab.idle(w, 1)
				assert_eq(int(w.boss_fight.regional[RegionalBoss.C.VOLLEY]), 1)
				for k in fan.count:
					var direction := Kin.dir(BossAi.lane_angle(fan, w.actors.facing[1], k))
					assert_eq(marker.dirs[k], direction)
				continue
			if d.state != &"windup":
				break
			CombatLab.idle(w, 1)
		assert_eq(observed, 1 if guardian == 0 else 3)


func test_targets_remain_reachable_next_to_an_arena_corner() -> void:
	for guardian in IDS.size():
		var w := _world(guardian, 2, false)
		w.actors.set_pos(1, Vector2(8, 8))
		w.actors.set_pos(0, Vector2(10, 10))
		BossLab.start(w, 1, COUNTERS[guardian])
		var spots: PackedVector2Array = _read(w).spots
		assert_gt(spots[0].distance_to(spots[1]), 2.4)
		for p in spots:
			assert_true(w.bosses.arena.grow(-1.5).has_point(p))
			assert_gt(p.distance_to(w.actors.pos(1)), 2.3)


func test_solved_rope_pulls_the_hull_toward_the_last_anchor_for_a_sword_counter() -> void:
	var w := _world(2)
	var anchors: PackedVector2Array = _read(w).spots
	var previous := w.actors.pos(1)
	for point in anchors:
		w.actors.set_pos(0, point)
		CombatLab.idle(w, 1)
	assert_true(WorldReader.new(w).boss_stunned(1))
	assert_lt(previous.distance_to(w.actors.pos(1)), 0.3)
	previous = w.actors.pos(1)
	for k in 45:
		CombatLab.idle(w, 1)
		var hull := w.actors.pos(1)
		assert_lt(hull.distance_to(previous), 0.3)
		assert_lt(hull.distance_to(anchors[1]), previous.distance_to(anchors[1]) + 0.001)
		previous = hull
	assert_lt(BossChallenge.edge_distance(w, 1), 2.5)
	assert_gt(BossChallenge.edge_distance(w, 1), w.player.radius_m)
	assert_gt(w.bosses.stagger_t[0], 95)
	assert_true(CombatLab.player_damage(w).is_empty())
	w.actors.set_pos(0, Vector2(-4, 2))
	CombatLab.idle(w, 6)
	assert_eq(w.actors.pos(1), previous, "anchor stays put when the player leaves")


func test_bloom_and_chord_hit_only_on_the_indicated_beat() -> void:
	for guardian in [0, 2]:
		var id := &"root_bloom" if guardian == 0 else &"silk_chord"
		for k in 5:
			var w := _world(guardian, 1, false)
			BossLab.start(w, 1, id)
			var d := _read(w)
			assert_eq(d.sequence.size(), 5)
			var beat: int = d.sequence[k].left
			w.actors.invuln[0] = 500
			CombatLab.idle(w, beat - 1)
			var next: Dictionary = _read(w).sequence[0]
			assert_eq(next.index, k)
			assert_eq(next.left, 1)
			var lane: Obb = next.lane
			w.actors.set_pos(0, lane.center - lane.axis_u * (lane.half.x - 4.))
			w.actors.invuln[0] = 0
			w.bosses.hit[0] = 0
			var health := w.actors.hp[0]
			CombatLab.idle(w, 1)
			assert_lt(w.actors.hp[0], health, "%s beat %d" % [id, k])


func test_bloom_leaves_a_walkable_corridor_between_rows() -> void:
	var w := _world(0, 2, false)
	BossLab.start(w, 1, &"root_bloom")
	CombatLab.idle(w, 35)
	var lane: Obb = _read(w).sequence[2].lane
	w.actors.set_pos(0, w.player_pos() + lane.axis_v * 1.9)
	var hp := w.actors.hp[0]
	CombatLab.idle(w, 170)
	assert_eq(w.actors.hp[0], hp)
	assert_true(_read(w).sequence.is_empty())


func test_either_mooring_removes_only_the_middle_thread_across_resume() -> void:
	for anchor in 2:
		var w := _world(2, 2, false)
		BossLab.start(w, 1, &"silk_chord")
		CombatLab.idle(w, 30)
		var start := w.player_pos()
		w.actors.set_pos(0, _read(w).spots[anchor])
		CombatLab.idle(w, 1)
		var d := _read(w)
		assert_eq(d.solved, 1 << anchor)
		assert_false(d.window)
		assert_eq(d.wind, Vector2.ZERO)
		assert_eq(d.sequence.map(func(row: Dictionary): return row.index), [0, 1, 3, 4])
		w.actors.set_pos(0, start)
		var restored := BossLab.world()
		assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
		for fight: World in [w, restored]:
			var hp := fight.actors.hp[0]
			CombatLab.idle(fight, 215)
			assert_eq(fight.actors.hp[0], hp)
			assert_eq(_read(fight).state, &"recover")
			assert_false(WorldReader.new(fight).boss_stunned(1))
		assert_eq(w.state_hash(), restored.state_hash())


func test_defeat_clears_the_wind_and_reader() -> void:
	var w := _world(2)
	assert_ne(RegionalBoss.wind(w), Vector2.ZERO)
	w.actors.dead[1] = 1
	CombatLab.idle(w, 1)
	assert_eq(RegionalBoss.wind(w), Vector2.ZERO)
	assert_true(_read(w).is_empty())
