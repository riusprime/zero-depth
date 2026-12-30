extends GutTest

const CUES := preload("res://src/presentation/audio/power_cues.gd")
const W := preload("res://tests/support/mx4_world.gd")


func _world() -> World:
	var w := W.world(&"gun", [], [[Vector2(3, 0), 90000]], [], false, 72)
	w.reward_table = ContentCompiler.compile_rewards(W.repo().get_def(&"rewards", &"floor"))
	w.gamble_table = ContentCompiler.compile_gamble(W.repo().get_def(&"gamble", &"shrine"))
	return w


func _heard(events: AudioEvents, reader: WorldReader) -> Array:
	var played := []
	for req: Array in events.collect(reader):
		played.append(req[0])
	return played


func test_all_selected_powers_have_different_recordings_outside_the_warning_budget() -> void:
	var director: AudioDirector = add_child_autofree(AudioDirector.new())
	var ids := {}
	assert_eq(CUES.ACCENTS.size(), 12)
	for card: StringName in CUES.ACCENTS:
		for phase: StringName in CUES.ACCENTS[card]:
			var id: StringName = CUES.ACCENTS[card][phase][0]
			assert_true(director.cues.has(id), String(id))
			assert_false(ids.has(id), String(id))
			ids[id] = true
			if director.cues.has(id):
				var cue: AudioCueDefinition = director.cues[id]
				assert_eq(cue.bus, &"sfx")
				assert_eq(cue.voice_group, &"power_hit")
				assert_eq(cue.caption_key, &"")
				assert_false(cue.duck)
				assert_false(cue.loop)
	assert_eq(ids.size(), 16)


func test_challenge_power_accents_play_once_with_a_distinct_pitch() -> void:
	var director: AudioDirector = add_child_autofree(AudioDirector.new())
	var w := _world()
	for k in [RunPowers.Kind.FLYWHEEL, RunPowers.Kind.MIRROR, RunPowers.Kind.LIGHT]:
		RunPowers.take(w, k)
	var reader := WorldReader.new(w)
	var cues := CUES.new()
	cues.prime(reader)
	assert_eq(CUES.PRIZES.size(), 3)
	for card: StringName in CUES.PRIZES:
		for phase: StringName in CUES.PRIZES[card]:
			var sample: Array = CUES.PRIZES[card][phase]
			assert_true(director.cues.has(sample[0]))
			var audible := []
			for i in 2:
				w.powers.emit(card, phase, Vector2.ZERO, Vector2.ONE, 24, 1.0)
				cues.collect(reader, audible)
			assert_eq(audible.size(), 1)
			if not audible.is_empty():
				assert_eq(audible[0][0], sample[0])
				assert_ne(audible[0][2], 1.0)


func test_twin_laser_rings_once_per_delayed_wave_and_never_while_paused() -> void:
	var w := W.world(&"gun", [&"gun_laser", &"gun_twin"], [[Vector2(3, 0), 90000]], [], false, 72)
	for i in 3:
		RunPowers.take(w, RunPowers.Kind.BELL)
	var ears := AudioEvents.new()
	var reader := WorldReader.new(w)
	ears.prime(reader)
	W.run(w, 89)
	assert_false(_heard(ears, reader).has(&"bell_wave"))
	W.run(w, 1, W.S, W.S)
	assert_eq(_heard(ears, reader).count(&"bell_wave"), 1)
	assert_false(_heard(ears, reader).has(&"bell_wave"))
	ears.prime(reader)
	assert_false(_heard(ears, reader).has(&"bell_wave"))
	var heard := []
	for j in 35:
		W.run(w, 1)
		heard.append_array(_heard(ears, reader))
	assert_eq(heard.count(&"bell_wave"), 2)


func test_one_shot_per_family_and_two_accents_per_tick_even_for_huge_salvos() -> void:
	var w := _world()
	var s := PowerState.ensure(w)
	var r := WorldReader.new(w)
	var ears := CUES.new()
	ears.prime(r)
	for j in 50:
		s.emit(&"crossfire", &"shot", Vector2.RIGHT, Vector2.LEFT, 10, 0.1)
		s.emit(&"treasure_fleet", &"impact", Vector2.LEFT, Vector2.DOWN, 10, 0.4)
		s.emit(&"bad_luck_charm", &"strike", Vector2.DOWN, Vector2.UP, 10, 0.1, 4)
	var onsets := r.power_onsets(0)
	assert_eq(onsets.size(), 150)
	onsets[0].phase = &"tampered"
	assert_eq(s.fx[-1].phase, &"strike")
	var heard := []
	ears.collect(r, heard)
	ears.collect(r, heard)
	w.tick += 33
	ears.collect(r, heard)
	assert_eq(heard.size(), 2)
	if heard.size() == 2:
		assert_eq(heard[0][0], &"charm_strike")
		assert_eq(heard[0][1], Vector2.UP)
		assert_eq(heard[1][0], &"fleet_impact")
		assert_eq(heard[1][1], Vector2.DOWN)
	heard.clear()
	s.emit(&"crossfire", &"shot", Vector2.RIGHT, Vector2.LEFT, 10, 0.1)
	s.clock += 4
	ears.collect(r, heard)
	assert_true(heard.is_empty(), "Attaching after a hitch cannot replay an old attack")


func test_tick_while_recording_and_shell_while_rolling_are_edges_not_loops() -> void:
	var w := _world()
	var s := PowerState.ensure(w)
	var r := WorldReader.new(w)
	var ears := CUES.new()
	ears.prime(r)
	s.beetle = {"uid": s.uid(), "born": s.clock, "start": Vector2.RIGHT}
	for j in 7:
		s.hands.append({"uid": s.uid(), "born": s.clock, "at": Vector2.LEFT})
	var heard := []
	ears.collect(r, heard)
	assert_eq(heard.size(), 2)
	if heard.size() == 2:
		assert_eq(heard[0][0], &"scarab_roll")
		assert_eq(heard[1][0], &"time_mark")
	heard.clear()
	for i in 5:
		w.tick += 1
		s.clock += 1
		s.uid()
		ears.collect(r, heard)
	assert_true(heard.is_empty())


func test_charm_bank_plays_on_a_paid_loss_only_if_it_earned_dice() -> void:
	for copies in [0, 3]:
		var w := _world()
		w.gamble_id = w.take_root()
		w.gamble_pos = Vector2(0.5, 0)
		w.shards = 5000
		w.gamble_table.fail_permille = 1000
		for i in copies:
			RunPowers.take(w, RunPowers.Kind.CHARM)
		var reader := WorldReader.new(w)
		var ears := AudioEvents.new()
		ears.prime(reader)
		w.step(W.frame(InputFrame.INTERACT))
		var heard := _heard(ears, reader)
		assert_eq(reader.banked_dice(), copies)
		assert_eq(heard.count(&"gamble_fail"), 1)
		assert_eq(heard.count(&"charm_bank"), int(copies > 0))
		assert_false(_heard(ears, reader).has(&"charm_bank"))
		w.gamble_table.fail_permille = 0
		w.step(W.frame(InputFrame.INTERACT))
		assert_false(_heard(ears, reader).has(&"charm_bank"))


func test_ascension_and_loop_device_have_independent_captioned_reveals() -> void:
	var director: AudioDirector = add_child_autofree(AudioDirector.new())
	var w := SaveLab.floor_world(2239, SaveLab.floors(), &"gun")
	var reader := WorldReader.new(w)
	var ears := AudioEvents.new()
	ears.prime(reader)
	for second in [false, true]:
		Ascension._announce(w, second)
		var expected := &"loop_device_open" if second else &"ascension_open"
		var played := _heard(ears, reader)
		assert_eq(played.count(expected), 1)
		assert_false(played.has(&"portal_open") or played.has(&"deep_portal_open"))
		assert_false(_heard(ears, reader).has(expected))
		assert_true(director.cues.has(expected))
		if director.cues.has(expected):
			assert_ne((director.cues[expected] as AudioCueDefinition).caption_key, &"")
