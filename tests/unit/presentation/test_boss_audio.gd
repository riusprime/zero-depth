extends GutTest


func _ids(reqs: Array) -> Array:
	return reqs.map(func(q: Array) -> StringName: return q[0])


func test_shards_play_one_note_per_cluster_and_reset_after_a_rest() -> void:
	var w := BossLab.world()
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	var pitches: Array[float] = []
	for gap in [0, 0, 4, 4, 30]:
		w.tick += gap
		w.emit_event(SimEvent.Kind.SHARDS, 1, 1, 1, w.player_pos())
		for req: Array in ev.collect(r):
			if req[0] == &"shard_collect":
				pitches.append(req[2])
	assert_eq(pitches, [1.0, 1.12246, 1.25992, 1.0])


func test_prism_hum_stops_for_the_bolt_window() -> void:
	var w := FinalLab.arena(FinalLab.run_state(729, &"gun"))
	w.actors.invuln[0] = 9999
	FinalLab.past_rise(w)
	FinalBoss.jump(w, 1)
	FinalLab.past_rise(w)
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	var atk := NemesisLab.start(w, &"cross_ring")
	CombatLab.idle(w, atk.windup_ticks - 1)
	ev.collect(r)
	assert_false(ev.impacts.prism_live)
	w.step(InputFrame.new())
	assert_has(_ids(ev.collect(r)), &"prism_lance")
	assert_true(ev.impacts.prism_live)
	CombatLab.idle(w, atk.spin_ticks)
	ev.collect(r)
	assert_false(ev.impacts.prism_live)


func test_colossus_fists_finish_with_one_slam_and_spikes_have_individual_impacts() -> void:
	for id: StringName in [&"fist_combo", &"spike_chase", &"leap_slam"]:
		var w := FinalLab.arena(FinalLab.run_state(737))
		FinalLab.past_rise(w)
		w.actors.invuln[0] = 9999
		var r := WorldReader.new(w)
		var ev := AudioEvents.new()
		ev.prime(r)
		var atk := NemesisLab.start(w, id)
		var heard := []
		for tick in atk.windup_ticks + atk.active_ticks:
			w.step(InputFrame.new())
			heard.append_array(_ids(ev.collect(r)))
		if id == &"spike_chase":
			assert_eq(heard.count(&"stone_spikes"), atk.steps)
		else:
			assert_eq(heard.count(&"colossus_slam"), 1)
			assert_eq(heard.count(&"colossus_fist"), atk.count if id == &"fist_combo" else 0)


func test_the_cart_and_lantern_get_their_own_releases() -> void:
	for row in [
		[&"siege_engine", &"turret_cross", &"siege_cannon"],
		[&"siege_engine", &"mortar_grid", &"siege_explosion"],
		[&"lantern_shade", &"wisp_bloom", &"shade_wisps"],
		[&"lantern_shade", &"snuff", &"shade_reap"],
	]:
		var w := BossLab.world()
		var i := BossLab.ready_boss(w, row[0], Vector2(6, 0))
		var r := WorldReader.new(w)
		var ev := AudioEvents.new()
		ev.prime(r)
		BossLab.start(w, i, row[1])
		var heard := []
		var atk := BossAi.attack_of(w, i)
		for k in atk.windup_ticks + atk.active_ticks:
			w.step(InputFrame.new())
			heard.append_array(_ids(ev.collect(r)))
		assert_has(heard, row[2])


func test_siege_salvo_does_not_double_up_with_generic_fire() -> void:
	var w := BossLab.world()
	var i := BossLab.ready_boss(w, &"siege_engine", Vector2(6, 0))
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	var simultaneous := AudioEvents.new()
	simultaneous.prime(r)
	BossLab.start(w, i, &"turret_cross")
	var atk := BossAi.attack_of(w, i)
	var checked := false
	for k in atk.windup_ticks + atk.active_ticks:
		w.step(InputFrame.new())
		var heard := _ids(ev.collect(r))
		if heard.has(&"siege_cannon") and r.projectile_count() > 0:
			assert_does_not_have(heard, &"enemy_fire")
			checked = true
			break
		simultaneous.collect(r)
	assert_true(checked, "a live cannon volley was heard")
	# Let a second observer hear this very same volley with another shooter firing.
	w.projectiles.add(
		999001, 999002, ActorStore.TEAM_ENEMY, w.player_pos(), Vector2.RIGHT, 0.1, 120
	)
	var overlap := _ids(simultaneous.collect(r))
	assert_has(overlap, &"siege_cannon")
	assert_has(overlap, &"enemy_fire")
