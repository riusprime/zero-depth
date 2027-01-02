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


func test_creatures_only_hit_on_landing_and_never_repeat_during_hit_stop() -> void:
	for row in [
		[&"brood_mother", &"leap", &"brood_impact"],
		[&"brood_mother", &"burrow", &"brood_impact"],
		[&"hive_lens", &"dive", &"prism_break"],
	]:
		var w := BossLab.world()
		w.actors.invuln[0] = 9999
		var i := BossLab.ready_boss(w, row[0], Vector2(6, 0))
		var r := WorldReader.new(w)
		var ev := AudioEvents.new()
		ev.prime(r)
		BossLab.start(w, i, row[1])
		var atk := BossAi.attack_of(w, i)
		var hits := 0
		for k in 300:
			w.step(InputFrame.new())
			var heard := _ids(ev.collect(r))
			if heard.has(row[2]):
				hits += 1
				assert_false(r.boss_hidden(i))
				assert_eq(r.boss_strike_index(i), 0)
				if row[1] != &"burrow":
					assert_eq(r.actor_state_ticks(i), atk.active_ticks - 1)
				assert_does_not_have(_ids(ev.collect(r)), row[2])
			if r.actor_state(i) == WorldReader.STATE_RECOVER:
				break
		assert_eq(hits, 1, row[1])


func test_marker_attacks_and_later_salvos_keep_their_own_sound() -> void:
	for row in [
		[&"brood_mother", &"egg_storm", &"brood_egg"],
		[&"silk_leviathan", &"broadside", &"silk_sweep"],
		[&"hive_lens", &"petal_bloom", &"hive_volley"],
		[&"graftheart", &"petal_fan", &"thorns"],
		[&"tollmaster", &"resonance", &"judge_gavel"],
	]:
		var w := BossLab.world()
		w.actors.invuln[0] = 9999
		var i := BossLab.ready_boss(w, row[0], Vector2(6, 0))
		var r := WorldReader.new(w)
		var ev := AudioEvents.new()
		ev.prime(r)
		BossLab.start(w, i, row[1])
		var atk := BossAi.attack_of(w, i)
		var heard := []
		for tick in atk.windup_ticks + atk.active_ticks:
			w.step(InputFrame.new())
			heard.append_array(_ids(ev.collect(r)))
		assert_eq(heard.count(&"boss_telegraph"), 1)
		assert_eq(heard.count(StringName("boss_telegraph_%s" % row[0])), 1)
		assert_has(heard, row[2])
		assert_does_not_have(heard, &"enemy_fire")
		if row[1] == &"egg_storm":
			assert_eq(heard.count(row[2]), atk.count)
		if row[1] == &"broadside":
			assert_eq(heard.count(row[2]), atk.volleys)


func test_sword_combo_accents_match_every_visible_strike() -> void:
	for amber in [true, false]:
		var w: World
		var i: int
		if amber:
			var fight := TwinsLab.fight(Vector2(2, 0))
			w = fight[0]
			TwinsLab.hush(w, fight[1])
			i = w.actors.index_of(fight[1])
		else:
			w = NemesisLab.world(191)
			i = FinalLab.body(w)
		var r := WorldReader.new(w)
		var ev := AudioEvents.new()
		ev.prime(r)
		BossLab.start(w, i, &"sword_combo" if amber else &"nemesis_combo")
		var atk := BossAi.attack_of(w, i)
		var cue := &"twin_cut" if amber else &"fallen_cut"
		var sounded := {}
		for k in atk.windup_ticks + atk.active_ticks + 45:
			w.step(InputFrame.new())
			var hit := _ids(ev.collect(r)).has(cue)
			var st := r.actor_state_ticks(i)
			var striking := bool(r.telegraph(i).get("striking", false))
			assert_eq(hit, striking and not sounded.has(st), "%s tick %d" % [cue, st])
			if hit:
				sounded[st] = true
				assert_does_not_have(_ids(ev.collect(r)), cue)
			if r.actor_state(i) == WorldReader.STATE_RECOVER:
				break
		assert_eq(sounded.size(), atk.count)


func test_shared_brass_follows_the_body_and_recedes_in_a_chain() -> void:
	var pitch := AudioEvents.BRASS_PITCH
	assert_lt(pitch[WorldReader.KIND_COLOSSUS], pitch[WorldReader.KIND_GATEKEEPER])
	assert_lt(pitch[WorldReader.KIND_GATEKEEPER], pitch[WorldReader.KIND_BROOD_MOTHER])
	for kind: int in AudioEvents.BOSS_FLAVOUR:
		assert_has(pitch, kind)
	var w := BossLab.world()
	var i := BossLab.ready_boss(w, &"gatekeeper", Vector2(6, 0))
	var reader := WorldReader.new(w)
	var audio := AudioEvents.new()
	audio.prime(reader)
	var gains := []
	for gap in [0, 40, 120]:
		w.tick += gap
		w.actors.state[i] = EnemyAi.State.MOVE
		audio.collect(reader)
		BossLab.start(w, i, &"fist_slam")
		for req: Array in audio.collect(reader):
			if req[0] == &"boss_telegraph":
				gains.append(req[3])
			if req[0] == &"boss_telegraph_gatekeeper":
				assert_eq(req[2], 1.0)
	assert_eq(gains.size(), 3)
	assert_lt(gains[1], gains[0] - 5.0)
	assert_eq(gains[2], gains[0])


func test_mimicked_card_blast_and_repeated_arc_have_one_release_per_strike() -> void:
	for id: StringName in [&"double_slash", &"ember_core"]:
		var w := NemesisLab.world(191, &"blade", [[id, 3]])
		var i := FinalLab.body(w)
		var r := WorldReader.new(w)
		var ev := AudioEvents.new()
		ev.prime(r)
		var atk := NemesisLab.start(w, &"nemesis_card_1")
		var heard := 0
		for k in atk.windup_ticks + atk.active_ticks:
			w.step(InputFrame.new())
			var tg := r.telegraph(i)
			var reqs := ev.collect(r)
			if not tg.get("striking", false):
				continue
			var ids := _ids(reqs)
			assert_eq(ids.count(&"fallen_cut") + ids.count(&"fallen_return"), 1)
			assert_does_not_have(ids, &"enemy_fire")
			heard += 1
		assert_gt(heard, 1 if id == &"double_slash" else 0)


func test_broken_crown_voices_both_flights_and_the_turn_once_at_full_boss_range() -> void:
	var w := NemesisLab.world(725, &"gun", [], true, false)
	var i := FinalLab.body(w)
	w.actors.set_pos(i, Vector2.ZERO)
	w.actors.set_pos(0, Vector2(6, 0))
	var r := WorldReader.new(w)
	var ev := AudioEvents.new()
	ev.prime(r)
	var atk := NemesisLab.start(w, &"fallen_recall")
	var beats := [&"fallen_scatter", &"fallen_turn", &"fallen_recall"]
	var heard := []
	var ticks := []
	var warns := 0
	for k in atk.windup_ticks + atk.active_ticks + 2:
		w.step(InputFrame.new())
		for scan in 2:
			var notes := ev.collect(r)
			for j in notes.size():
				var cue: StringName = notes[j][0]
				if cue == &"boss_telegraph_nemesis":
					fail_test("the ordinary mimic warning is ambiguous here")
				if cue == &"boss_telegraph_crown":
					warns += 1
					assert_eq(ev.sources.get(j), SfxMixer.BOSS)
				if cue not in beats:
					continue
				assert_eq(scan, 0, "no repeat when the view revisits a held frame")
				assert_eq(ev.sources.get(j), SfxMixer.BOSS)
				assert_eq(notes[j][1], r.actor_pos(i))
				var mark := r.telegraph(i)
				assert_eq(mark.pause, cue == &"fallen_turn")
				assert_eq(r.crown_turns_now(i), mark.pause)
				assert_eq(r.boss_strike_index(i), [0, -1, 1][beats.find(cue)])
				assert_eq(mark.striking, cue != &"fallen_turn")
				assert_eq(mark.returning, cue != &"fallen_scatter")
				heard.append(cue)
				ticks.append(r.actor_state_ticks(i))
	assert_eq(warns, 1)
	assert_eq(heard, beats)
	assert_eq(ticks, [0, 60, 108])
