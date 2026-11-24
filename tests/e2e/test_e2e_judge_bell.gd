extends GutTest
## The Clockwork Judge's Bell is fair and readable in the real game. Through main.tscn with real input only
## (Input.parse_input_event): backtick opens the dev panel, clicks turn on God, pick the Judge and summon it, backtick
## closes it. In its second phase (its HP set by a labelled test helper) the Bell is cast on its rhythm: a ring round
## the hero closes as the toll nears and a marker lies on the floor where the toll will throw the hero, the same spot
## for the whole wait (JudgeRewindViews, from WorldReader.boss_time); the toll throws the hero onto that marker.


func _summon(e: E2e, main: Main, id: StringName) -> int:
	await e.tap(KEY_QUOTELEFT)
	assert_true(main.is_dev_panel_open())
	await e.click_dev("God")
	var choice := main.get_node("UI/DevPanel").find_child("BossChoice", true, false) as Label
	var w := e.world()
	var name := tr(w.boss_tables[BossLab.table_index(w, id)].name_key)
	for k in 8:
		if choice.text == name:
			break
		await e.click_dev("NextBoss")
		await e.frames(1)
	assert_eq(choice.text, name)
	await e.click_dev("SpawnBoss")
	await e.frames(2)
	await e.tap(KEY_QUOTELEFT)
	assert_false(main.is_dev_panel_open())
	var reader := main.driver.reader
	return reader.actor_id(reader.boss_index())


func test_the_bell_shows_a_closing_ring_and_where_you_land() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var bid := await _summon(e, main, &"clockwork_judge")
	var w := e.world()
	var reader := main.driver.reader
	var j := w.actors.index_of(bid)
	assert_gte(j, 0, "the Judge stands")
	if j < 0:
		return
	# TEST HELPER: its HP is set just under the second phase's threshold (a real fight to it is minutes long);
	# everything after is the game: the phase gate, the rhythm, the Bell's cast, its toll.
	var t := BossAi.table_of(w, j)
	w.actors.hp[j] = t.phase_threshold[1] * w.actors.max_hp[j] / 1000 - 1
	var view: JudgeRewindViews = main.view.judge_rewind
	var land := Vector2.INF
	var radii: Array[float] = []
	var steady := true
	var on_hero := true
	var marked := 0
	var cast_frames := 0
	var rim := false
	var thrown := false
	var landed := Vector2.INF
	for k in 60 * 60:
		var a := TAU * float(k) / 240.0
		e.stick_toward(Vector2(cos(a), sin(a)))
		await e.frames(1)
		if w.actors.index_of(bid) < 0:
			break
		var st := reader.boss_time()
		if int(st.get("bell", -1)) >= 0 and st.has("land"):
			if land == Vector2.INF:
				land = st["land"]
			steady = steady and (st["land"] as Vector2) == land
			if view.bell_shown():
				radii.append(view.bell_radius())
				on_hero = on_hero and view.bell_position().distance_to(w.player_pos()) < 0.6
			cast_frames += 1
			if view.land_shown() and view.land_position().distance_to(land) < 0.01:
				marked += 1
			rim = rim or view.land_pack_held()
		elif land != Vector2.INF:
			var snaps := JudgeLab.effects(w, BossRewind.SNAP)
			if not snaps.is_empty():
				thrown = true
				landed = snaps[-1].pos
				break
	e.stick_toward(Vector2.ZERO)
	assert_ne(land, Vector2.INF, "the Bell was cast")
	assert_gt(radii.size(), 30, "its ring showed through the cast")
	if radii.size() > 1:
		assert_lt(radii[-1], radii[0] - 1.0, "closing as the toll nears")
	assert_true(on_hero, "the ring is on the hero")
	assert_gte(
		marked, cast_frames - 2, "the marker lies where the hero will land, every frame of the cast"
	)
	assert_true(rim, "the pack's rim held on it")
	assert_true(steady, "the same spot for the whole wait")
	assert_true(thrown, "the toll threw the hero")
	assert_eq(landed, land, "onto the marker")
