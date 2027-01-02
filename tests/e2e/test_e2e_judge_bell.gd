extends GutTest
## Summon the real Judge from the developer HUD and observe phase two's opening
## hand. Verify a single pivot, visible pause and reversal with no player snap.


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


func test_the_bell_reverses_the_hand_without_teleporting_the_player() -> void:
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
	var pivot := Vector2.INF
	var frames := 0
	var steady := true
	var paused := false
	var returned := false
	var opened := false
	for k in 60 * 45:
		var a := TAU * float(k) / 240.0
		e.stick_toward(Vector2(cos(a), sin(a)))
		await e.frames(1)
		if w.actors.index_of(bid) < 0:
			break
		var st := reader.boss_time()
		if st.get("pattern", &"") == &"second_verdict":
			if pivot == Vector2.INF:
				pivot = st["pivot"]
			steady = steady and st["pivot"] == pivot
			if view.bell_shown():
				frames += 1
			paused = paused or bool(st["frozen"])
			opened = opened or view.hand_open()
			if paused and not st["frozen"] and st["reverse"]:
				returned = true
		elif returned:
			break
	e.stick_toward(Vector2.ZERO)
	assert_gt(frames, 30)
	assert_true(steady)
	assert_true(paused)
	assert_true(opened)
	assert_true(returned)
	assert_true(JudgeLab.effects(w, BossRewind.SNAP).is_empty())
