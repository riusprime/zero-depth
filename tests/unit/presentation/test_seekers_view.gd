extends GutTest
## v0.9.0 AF2 (owner Q7; ATTACK_FORMS.md F8): the Seekers' view. Each dart in flight is a needle (SeekersView, not the
## pulses or the bolt layer) trailing motes where it was; the element sets the look; nothing when no dart flies; the
## volley is heard.

const W := preload("res://tests/support/mx4_world.gd")

var _view: SeekersView


func before_each() -> void:
	_view = add_child_autofree(SeekersView.new())


func _world(items: Array = []) -> World:
	var ids: Array = [&"gun_seekers"]
	ids.append_array(items)
	return W.world(&"gun", ids)


func test_a_volley_shows_three_needles_whose_trails_grow_then_go() -> void:
	var w := _world()
	w.slot_table = WandCompiler.slots(W.repo(), w.item_tables)
	assert_eq(SeekersView.DARTS_MAX, SeekerMods.param(w, "live_max"), "every live dart has a slot")
	var r := WorldReader.new(w)
	_view.sync(r)
	assert_eq([_view.darts, _view.motes], [0, 0])
	assert_false(_view.is_processing())
	W.run(w, 1, 0, W.S)
	_view.sync(r)
	assert_true(_view.is_processing())
	assert_eq([_view.darts, _view.motes], [3, 0], "three darts, no trail yet")
	for k in 6:
		W.run(w, 1, 0, 0)
		_view.sync(r)
	assert_eq([_view.darts, _view.motes], [3, 3 * SeekersView.TRAIL], "each trails its motes")
	W.run(w, Modifiers.bolt(w).life_ticks, 0, 0)
	_view.sync(r)
	assert_eq([_view.darts, _view.motes], [0, 0], "gone")
	assert_false(_view.is_processing())


func test_darts_are_not_drawn_as_pulses_or_bolt_layers() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	W.run(w, 1, 0, W.S)
	for i in r.projectile_count():
		assert_true(r.projectile_is_dart(i), "every shot is a dart")
	var forms: AttackFormView = add_child_autofree(AttackFormView.new())
	forms._sync_bolts(r)
	assert_eq(forms._live.size(), 0, "no bolt layer for a dart")
	var orbs := W.world(&"gun")
	W.run(orbs, 1, 0, W.S)
	assert_false(WorldReader.new(orbs).projectile_is_dart(0), "an orb is no dart")


func test_the_element_sets_the_look() -> void:
	var w := _world([&"venom_core"])
	var r := WorldReader.new(w)
	W.run(w, 1, 0, W.S)
	_view.sync(r)
	assert_eq(_view.look, &"venom")


func test_the_volley_is_heard() -> void:
	var audio: AudioDirector = add_child_autofree(AudioDirector.new())
	var w := _world()
	var r := WorldReader.new(w)
	audio.attach(r, &"")
	for k in 6:
		W.run(w, 1, 0, W.S if k == 0 else 0)
		audio.sync(r)
	assert_true(audio.played_log.has(&"seekers_fire"), "the Seekers' volley")
	assert_false(audio.played_log.has(&"bolt_fire"), "not the orb's shot")
	assert_not_null(audio.stream_for(&"seekers_fire"), "the placeholder file")


func test_the_ring_card_draws_a_lightning_ring_where_a_dart_hit() -> void:
	var w := _world([&"gun_ring"])
	w.add_dummy(Vector2(3.0, 0.0), 0.35, 1000000)
	var r := WorldReader.new(w)
	_view.sync(r)
	assert_eq(_view.arcs, 0, "no hit, no ring")
	var drawn := 0
	W.run(w, 1, 0, W.S)
	for k in 40:
		W.run(w, 1, 0, 0)
		_view.sync(r)
		drawn = maxi(drawn, _view.arcs)
	assert_gt(drawn, 0, "a ring where the dart hit")
	var plain := _world()
	plain.add_dummy(Vector2(3.0, 0.0), 0.35, 1000000)
	W.run(plain, 40, 0, W.S)
	_view.sync(WorldReader.new(plain))
	assert_eq(_view.arcs, 0, "a plain dart makes none")


func test_native_pack_rows_match_the_game_plane_and_zero_speed_fallback() -> void:
	var positions := PackedVector2Array([Vector2(1, 2), Vector2(3, -4), Vector2(-1, 5)])
	var speeds := PackedVector2Array([Vector2.ZERO, Vector2(-2, 3), Vector2(5, -2)])
	var writer: Object = ClassDB.instantiate(&"ZdCrowd")
	var rows: Array = writer.call(
		&"dart_transforms", positions, speeds, SeekersView.HEIGHT, SeekersView.JAVELIN_SCALE
	)
	assert_eq(rows.size(), positions.size())
	for k in positions.size():
		var dir := speeds[k].normalized() if k != 0 else Vector2.RIGHT
		var x := SimPlane.to_3d(dir, 0.0).normalized()
		var expected := Transform3D(
			PackLooks.facing(x, SeekersView.JAVELIN_SCALE),
			SimPlane.to_3d(positions[k], SeekersView.HEIGHT)
		)
		assert_true(expected.is_equal_approx(rows[k]))
	assert_true(
		writer.call(&"dart_transforms", positions, PackedVector2Array(), 1.0, 1.0).is_empty()
	)


func test_a_reclaimed_effect_invalidates_the_placement_skip() -> void:
	var held := Node3D.new()
	_view.add_child(held)
	_view.hold._nodes[7] = held
	assert_true(_view.hold.intact())
	held.visible = false
	assert_false(_view.hold.intact())
