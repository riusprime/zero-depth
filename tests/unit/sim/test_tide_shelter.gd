extends GutTest
## The Tidecaller's shelter can always be reached on foot, including both warnings.


func _reachable(w: World, i: int, b: int, ticks: int) -> int:
	var walk := BossTide.run_speed(w) * ticks * 0.55
	for k in w.bosses.step[b]:
		var safe := w.bosses.pt(b, TideShelter.COUNT + k)
		if TideShelter._can_reach(w, i, safe, walk):
			return k
	return -1


func test_both_warnings_leave_a_direct_walk_on_the_edges_and_in_the_corners() -> void:
	var s := TideLab.fight(Vector2(8, 0))
	var w: World = s[0]
	var i := w.actors.index_of(s[1])
	var b := BossAi.entry_of(w, i)
	TideLab.hush(w, s[1])
	BossLab.start(w, i, &"the_pull")
	var atk := BossAi.attack_of(w, i)
	var samples := 0
	var failures := 0
	var first := ""
	for boss: Vector2 in [Vector2.ZERO, Vector2(-9.8, -9.8), Vector2(9.7, 0), Vector2(-3, 10)]:
		w.actors.set_pos(i, boss)
		for x in [-11.5, -10.0, -8.0, -5.0, -2.0, 0.0, 2.0, 5.0, 8.0, 10.0, 11.5]:
			for y in [-11.5, -9.5, -6.0, -3.0, 0.0, 3.0, 6.0, 9.5, 11.5]:
				var hero := Vector2(x, y)
				if hero.distance_to(boss) < w.actors.radius[i] + w.player.radius_m:
					continue
				w.actors.set_pos(0, hero)
				for speed in [6.0, 2.0]:
					w.player.move_speed = speed / 60.0
					TideShelter.begin(w, i, b, atk)
					var a := _reachable(w, i, b, atk.windup_ticks)
					TideShelter.reverse(w, i, b)
					var z := _reachable(w, i, b, TideShelter.WARN)
					samples += 1
					if a < 0 or z < 0:
						failures += 1
						if first.is_empty():
							first = "%s vs %s, speed %s, slots %d/%d" % [hero, boss, speed, a, z]
	assert_gt(samples, 700)
	assert_eq(failures, 0, first)


func _walk(w: World, target: Vector2, ticks: int) -> void:
	for k in ticks:
		var dir := target - w.player_pos()
		if dir.length() < 0.7:
			w.step(InputFrame.new())
		else:
			var stick := Vector2i((dir.normalized() * 127.0).round())
			w.step(InputFrame.make(stick, 0, 300, 0, 0))


func test_a_slow_hero_can_walk_to_both_pockets_after_a_reaction_delay() -> void:
	for hero: Vector2 in [Vector2(-11.5, 11.5), Vector2(10.0, -1.0), Vector2(2.2, 0)]:
		var s := TideLab.fight(hero)
		var w: World = s[0]
		var i := w.actors.index_of(s[1])
		var b := BossAi.entry_of(w, i)
		w.player.move_speed = 2.0 / 60.0
		TideLab.hush(w, s[1])
		BossLab.start(w, i, &"the_pull")
		var r := WorldReader.new(w)
		for side in [false, true]:
			var tide := r.boss_tide(i)
			assert_eq(tide["outward"], side)
			var ticks: int = tide["warning"]
			var k := _reachable(w, i, b, ticks)
			assert_gte(k, 0)
			var safe: Vector2 = tide["shelters"][k]["centre"]
			CombatLab.idle(w, 15)
			_walk(w, safe, ticks - 15)
			assert_true(TideShelter.sheltered(w, b), "walked to %s from %s" % [safe, hero])
			assert_eq(BossTide.drift_of(w, i), Vector2.ZERO)
			if not side:
				CombatLab.idle(w, BossAi.attack_of(w, i).tide_pull_ticks - TideShelter.WARN)
		CombatLab.idle(w, 30)
		assert_eq(TideLab.take_lost(w), 0)
		assert_eq(BossTide.phase_of(w, i), BossTide.NONE)


func test_a_dash_avoids_the_single_strike_and_mid_warning_saves_restore_exactly() -> void:
	var s := TideLab.fight(Vector2(9, 0))
	var w: World = s[0]
	var i := w.actors.index_of(s[1])
	BossLab.start(w, i, &"the_pull")
	CombatLab.idle(w, 205)
	var snap: Dictionary = bytes_to_var(var_to_bytes(WorldSnapshot.take(w)))
	var restored := World.from_snapshot(snap, JudgeLab.world(11))
	assert_not_null(restored)
	assert_eq(WorldReader.new(w).boss_tide(i), WorldReader.new(restored).boss_tide(i))
	for live: World in [w, restored]:
		CombatLab.idle(live, 34)
		live.dash_ticks_left = 6
		CombatLab.idle(live, 40)
		assert_eq(TideLab.take_lost(live), 0)
	assert_eq(w.state_hash(), restored.state_hash())
