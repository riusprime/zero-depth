extends GutTest
## An accelerated volley should grow the visual pools to the simulation count
## and release the old slots without touching combat state.

const W := preload("res://tests/support/mx4_world.gd")


func _volley(id: StringName, casts: int) -> World:
	var w := W.world(&"gun", [id, &"gun_twin"])
	var spec := Modifiers.bolt(w)
	for k in casts:
		var ctx := AttackContext.make(
			w.player_pos(), k * 4096 / casts, 30, w.take_root(), SimEvent.TAG_PROJECTILE, &""
		)
		Attacks.launch(w, spec, ctx)
	W.run(w, 5)
	return w


func test_only_a_direct_void_kill_names_a_sink() -> void:
	for id in [&"gun_void", &"gun_wave"]:
		var w := W.world(&"gun", [id], [[Vector2(2.4, 0), 1]])
		W.run(w, 45, 0, W.S)
		var kills := W.events(w, SimEvent.Kind.KILL)
		assert_eq(kills.size(), 1)
		assert_eq(kills[0].sink_id >= 0, id == &"gun_void")


func test_a_void_or_wave_volley_survives_the_old_visual_and_simulation_caps() -> void:
	var void_view: VoidView = add_child_autofree(VoidView.new())
	var wave_view: WaveView = add_child_autofree(WaveView.new())
	for id in [&"gun_void", &"gun_wave"]:
		var w := _volley(id, 28)
		var reader := WorldReader.new(w)
		var before := w.state_hash()
		if id == &"gun_void":
			void_view.sync(reader)
			assert_gt(void_view.voids, 24)
			assert_eq(void_view.voids, reader.void_shots().size())
		else:
			wave_view.sync(reader)
			assert_gt(wave_view.waves, 24)
			assert_eq(wave_view.waves, reader.wave_shots().size())
		assert_eq(w.state_hash(), before)
		W.run(w, 160)
		void_view.sync(reader)
		wave_view.sync(reader)
		assert_eq([void_view.voids, wave_view.waves], [0, 0])


func test_all_live_rune_bursts_can_draw_in_both_normal_and_reduced_motion() -> void:
	var view: RuneExplosionView = add_child_autofree(RuneExplosionView.new())
	var w := _volley(&"gun_rune_explosion", 16)
	var reader := WorldReader.new(w)
	var expected := reader.rune_bursts().size()
	assert_gt(expected, 6)
	var before := ViewPrefs.reduced_motion
	for calm in [false, true]:
		ViewPrefs.reduced_motion = calm
		view.look = RuneExplosionView.Look.ECLIPSE
		view.sync(reader)
		assert_eq(view.bursts, expected)
		assert_true(view._nova.seals[expected - 1].visible)
		view.look = RuneExplosionView.Look.ORIGINAL
		view.sync(reader)
		assert_eq(view.bursts, expected)
		assert_gte(view._rings.size(), expected)
	ViewPrefs.reduced_motion = before
	W.run(w, 90)
	view.sync(reader)
	assert_eq(view.bursts, 0)
