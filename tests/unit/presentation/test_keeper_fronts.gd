extends GutTest

const W := preload("res://tests/support/mx4_world.gd")
const FX := preload("res://src/presentation/world_view/attack_forms/ranged_fusion_fx.gd")


class Pieces:
	var pieces: Array[Transform3D] = []
	var _accent := false
	var _still := false

	func _piece(_id, at, basis, _color):
		pieces.append(Transform3D(basis, at))


func _cast(form: StringName, extras: Array = []) -> World:
	var w := W.world(&"gun")
	w.wand_table = WandCompiler.from_repo(W.repo())
	w.slot_table = WandCompiler.slots(W.repo(), w.item_tables)
	w.floor_index = 5
	w.run_floor = 5
	for id: StringName in [form, &"gun_expansion", &"gun_accelerator", &"gun_rewind"] + extras:
		assert_true(BuildSlots.take(w, W.item(w, id)))
	Modifiers.invalidate(w)
	W.run(w, 1, 0, W.S)
	return w


func test_laser_stays_one_surface_and_reaches_the_live_tip_on_both_passes() -> void:
	var w := _cast(&"gun_laser")
	var reader := WorldReader.new(w)
	var view: LaserView = add_child_autofree(LaserView.new())
	var grew := false
	var reversed := false
	for tick in 16:
		var legs := reader.beams()
		if legs.is_empty():
			break
		view.sync(reader)
		assert_eq(view.shown, 1)
		var tube := view.tubes[0]
		assert_eq(tube.mesh.get_surface_count(), 1)
		var tip: Vector4 = tube.material.get_shader_parameter(&"tip")
		assert_almost_eq(tip.x, float(legs[-1].to.x), 0.001)
		if legs[0].returning:
			reversed = true
			assert_lt(tip.x, float(legs[0].from.x))
			assert_eq(tube.material.get_shader_parameter(&"flares").x, 0.0)
			break
		if legs[-1].r > legs[0].r:
			grew = true
			var profile: PackedVector2Array = tube.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
			assert_almost_eq(profile[0].x, float(legs[0].r), 0.001)
			assert_almost_eq(profile[-9].x, float(legs[-1].r), 0.001)
		W.run(w, 1)
	assert_true(grew and reversed)


func test_ring_tracks_the_live_center_and_radius_even_on_return() -> void:
	var w := _cast(&"gun_ring", [&"gun_shotgun"])
	var reader := WorldReader.new(w)
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	var returned := false
	for tick in 90:
		var rings := reader.rings_live()
		if rings.is_empty():
			break
		if tick == 0 or rings[0].returning:
			view.sync(reader)
			var f: Dictionary = view._live_forms[0]
			assert_eq(f.seed, w.ab.ring_root[0])
			var place := WorldReader.ring_place(f, w.tick + 0.5)
			assert_eq(place[0], ModifierAbilities.ring_centre(w, 0, w.tick))
			assert_eq(place[1], ModifierAbilities.ring_radius(w, 0, w.tick))
			if f.returning:
				returned = true
				break
		W.run(w, 1)
	assert_true(returned)


func test_burst_rings_use_independent_positions_radii_and_held_effects() -> void:
	var w := _cast(&"gun_ring", [&"gun_burst"])
	var reader := WorldReader.new(w)
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	# Burst compresses the gap when the weapon period is short.
	for tick in 8:
		W.run(w, 1, 0, 0, 1024)
		if reader.rings_live().size() == 2:
			break
	W.run(w, 1)
	view.sync(reader)
	var rings := view._live_forms
	assert_eq(rings.size(), 2)
	assert_ne(rings[0].seed, rings[1].seed)
	assert_gt(rings[0].pos.x, rings[1].pos.x)
	assert_lt(rings[0].pos.y, rings[1].pos.y)
	assert_gt(rings[0].look.width, rings[1].look.width)
	view.draw_at(w.tick)
	for k in 2:
		var rim := view.pool(&"ring_front").instance_transform(k)
		assert_almost_eq(rim.basis.x.length(), float(rings[k].current_radius), 0.001)


func test_rune_fan_has_distinct_sectors_and_a_return_at_peak_width() -> void:
	var w := _cast(&"gun_rune_explosion", [&"gun_shotgun"])
	var reader := WorldReader.new(w)
	var view: RuneExplosionView = add_child_autofree(RuneExplosionView.new())
	var returned := false
	for tick in 70:
		var rows := reader.rune_bursts()
		if not rows.is_empty():
			view.sync(reader)
			assert_eq(view.bursts, 3)
			var seal := view._nova.seals[0]
			assert_false(view._nova.flights[0].visible)
			assert_ne(seal.basis.x, view._nova.seals[1].basis.x)
			var mat := seal.material_override as ShaderMaterial
			var band: Vector3 = mat.get_shader_parameter(&"front_band")
			assert_almost_eq(band.x * seal.scale.x, 0.16 * float(rows[0].size), 0.001)
			assert_gt(band.y, 0.0)
			if rows[0].returning:
				assert_eq(band.z, -1.0)
				returned = true
				break
		W.run(w, 1)
	assert_true(returned)


func test_afterimage_waits_then_retraces_the_actual_bends_and_widths() -> void:
	var fx := Pieces.new()
	var m := ForgeState.new().add(0, &"afterimage", Vector2.ONE, Vector2.ZERO, 37, 1, 0.42)
	m.n = 7
	m.wand = {"widths": PackedFloat32Array([0.2, 0.6])}
	m.points = PackedVector2Array([m.b, Vector2.RIGHT, m.a])
	m.left = 31
	FX.draw(fx, m)
	assert_true(fx.pieces.is_empty())
	m.left = 30
	FX.draw(fx, m)
	assert_eq(fx.pieces.size(), 1)
	assert_almost_eq(fx.pieces[0].basis.x.length(), 0.14, 0.001)
	fx.pieces.clear()
	m.left = 13
	FX.draw(fx, m)
	assert_eq(fx.pieces.size(), 2)
	assert_gt(fx.pieces[0].basis.z.length(), fx.pieces[1].basis.z.length())
	assert_eq(fx.pieces[0].origin, Vector3(1, 0.55, -0.5))


func test_crownfall_uses_simulated_descent_and_contracts_after_the_last_pulse() -> void:
	var fx := Pieces.new()
	var m := ForgeState.new().add(0, &"crownfall", Vector2.ZERO, Vector2.ZERO, 43, 1, 2.45)
	m.wand = {"pulses": [Vector2i(17, 1), Vector2i(24, 1)], "rewind": 400}
	m.left = 31
	m.descent = 4.0
	FX.draw(fx, m)
	assert_gt(fx.pieces[0].origin.y, 2.0)
	fx.pieces.clear()
	m.left = 15
	m.descent = 28.0
	FX.draw(fx, m)
	assert_almost_eq(fx.pieces[-1].basis.x.length(), 4.9 * 4.5 / 8.0, 0.001)
