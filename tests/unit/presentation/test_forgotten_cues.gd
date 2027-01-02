extends GutTest

const Lab := preload("res://tests/support/forgotten_lab.gd")


func _play(d: AudioDirector, w: World, steps: int) -> void:
	for k in steps:
		w.step(InputFrame.new())
		d.sync()
		d.advance(1.0 / 60.0)


func test_spatial_cues_restore_music_and_follow_the_reveal_without_looping() -> void:
	var w := Lab.plan(27).world
	var r := WorldReader.new(w)
	var d := AudioDirector.new()
	add_child_autofree(d)
	d.captions_forced = 1
	d.attach(r, &"void")
	d.finish_warm()
	Lab.enter(w)
	d.sync()
	assert_has(d.played_log, &"forgotten_seal")
	assert_eq(d.caption_text, tr("FORGOTTEN_SEAL"))
	_play(d, w, 82)
	assert_has(d.played_log, &"forgotten_breath")
	assert_has(d.played_log, &"forgotten_rise")
	assert_lt(d.music._trim, -7.0)
	_play(d, w, ForgottenState.INTRO_TICKS - 82 + ForgottenDuel.READY)
	assert_eq(d.caption_text, tr("CAPTION_FORGOTTEN_TELL"))
	assert_has(d.played_log, &"forgotten_tell")
	_play(d, w, ForgottenDuel.TELL)
	assert_has(d.played_log, &"forgotten_strike")
	assert_almost_eq(d.music._trim, 0.0, 0.01)
	Lab.finish(w)
	d.sync()
	assert_has(d.played_log, &"forgotten_fall")
	_play(d, w, 106)
	assert_lt(d.music._trim, -7.0)
	assert_has(d.played_log, &"forgotten_awake")
	_play(d, w, 95)
	assert_almost_eq(d.music._trim, 0.0, 0.01)
	assert_eq(d.played_log.count(&"forgotten_bind"), 1)
	assert_false(d.holding(&"forgotten_bind"))
	d.detach()
	d.attach(r, &"void")
	_play(d, w, 3)
	assert_eq(d.played_log.count(&"forgotten_bind"), 1, "Reattaching never replays the pledge")


func test_directional_warning_has_a_real_origin_and_survives_voice_pressure() -> void:
	var w := Lab.plan(1).world
	var r := WorldReader.new(w)
	var events := AudioEvents.new()
	events.prime(r)
	Lab.duel(w)
	var requests := events.collect(r)
	var found := false
	for k in requests.size():
		if requests[k][0] == &"forgotten_tell":
			found = true
			assert_eq(requests[k][1], w.forgotten.start)
			assert_eq(events.sources[k], SfxMixer.BOSS)
	assert_true(found)
	var d := AudioDirector.new()
	add_child_autofree(d)
	d.attach(r, &"void")
	for key in [
		&"dash",
		&"bolt_fire",
		&"enemy_hit",
		&"rock_hit",
		&"armor_hit",
		&"ice_hit",
		&"ui_move",
		&"ui_confirm",
		&"scatter_fire",
		&"combo_unlock"
	]:
		d.play(key, w.player_pos())
	assert_true(d.play(&"forgotten_tell", w.forgotten.start, 1.0, 0.0, &"", SfxMixer.BOSS))


func test_all_signature_shapes_feed_real_warning_meshes_before_and_during_the_strike() -> void:
	var signs := TelegraphViews.new()
	add_child_autofree(signs)
	for id: StringName in [&"gun", &"gun_laser", &"gun_void", &"blade", &"summoner", &"engineer"]:
		var hero := &"gun" if id in [&"gun_laser", &"gun_void"] else id
		var w := Lab.plan(27, 3, hero).world
		if hero != id:
			w.add_item(FusionRecipes.code(w, id))
		Lab.duel(w)
		var reader := WorldReader.new(w)
		var tell: Array = reader.forgotten().warnings
		assert_false(tell.is_empty(), str(id))
		signs.draw_extra(tell, &"")
		assert_eq(signs.extra_nodes().size(), tell.size())
		if id == &"gun_laser":
			assert_eq(tell[0].shape, &"sweep")
		CombatLab.idle(w, ForgottenDuel.TELL)
		var strike: Array = reader.forgotten().warnings
		signs.draw_extra(strike, &"")
		assert_eq(signs.extra_nodes().size(), strike.size())
		signs.draw_extra([], &"")
		assert_true(signs.extra_nodes().is_empty())
