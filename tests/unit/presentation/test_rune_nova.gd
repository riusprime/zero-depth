extends GutTest
## Verify the four renderer alternatives use the same live simulation.
const W := preload("res://tests/support/mx4_world.gd")


func after_each() -> void:
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "medium"


func test_normal_cast_uses_eclipse_and_other_weapons_skip_the_pool() -> void:
	var view: RuneExplosionView = add_child_autofree(RuneExplosionView.new())
	view.sync(WorldReader.new(W.world(&"gun", [])))
	assert_null(view._nova)
	var w := W.world(&"gun", [&"gun_rune_explosion"])
	var reader := WorldReader.new(w)
	view.sync(reader)
	assert_not_null(view._nova)
	W.run(w, 8, 0, W.S)
	view.sync(reader)
	assert_eq(view.look, RuneExplosionView.Look.ECLIPSE)
	assert_true(view._nova.seals[0].visible and view._nova.flights[0].visible)
	for layer in [view._nova.seals[0], view._nova.flights[0]]:
		var mat := layer.material_override as ShaderMaterial
		assert_eq(mat.get_shader_parameter(&"look"), 3)
	assert_false(view._domes[0].visible or view._rings[0].visible or view.domes_shown)


func test_switching_mid_burst_preserves_gameplay_and_follows_both_twin_edges() -> void:
	var w := W.world(&"gun", [&"gun_rune_explosion", &"gun_twin"])
	w.add_dummy(Vector2(1.0, 0), 0.35, 1000000)
	var reader := WorldReader.new(w)
	var view: RuneExplosionView = add_child_autofree(RuneExplosionView.new())
	view.look = RuneExplosionView.Look.ORIGINAL
	W.run(w, 1, 0, W.S)
	W.run(w, 16, 0, 0)
	view.sync(reader)
	assert_null(view._nova, "the original uses no nova resources")
	var live := reader.rune_bursts()
	assert_eq(live.size(), 2)
	for style in range(1, 5):
		view.look = style
		view.sync(reader)
		assert_eq(reader.rune_bursts(), live)
		for k in live.size():
			var seal := view._nova.seals[k]
			assert_true(seal.visible and view._nova.flights[k].visible)
			assert_false(view._domes[k].visible or view._rings[k].visible)
			var mat := seal.material_override as ShaderMaterial
			var state: Vector4 = mat.get_shader_parameter(&"phase")
			assert_eq(mat.get_shader_parameter(&"look"), style)
			assert_almost_eq(state.y * seal.scale.x, float(live[k].edge), 0.001)
			assert_eq(seal.position, SimPlane.to_3d(live[k].pos, RuneExplosionView.LIFT))
	var first := view._nova.seals[0]
	view.look = 0
	view.sync(reader)
	assert_true(view._domes[0].visible and view._rings[0].visible)
	assert_false(first.visible or view._nova.flights[1].visible or view._nova.pulse.visible)
	view.look = 2
	view.sync(reader)
	assert_same(first, view._nova.seals[0])
	W.run(w, 60, 0, 0)
	view.sync(reader)
	assert_false(first.visible or view._nova.flights[1].visible)


func test_reduced_motion_and_low_density_hide_airborne_layer() -> void:
	var w := W.world(&"gun", [&"gun_rune_explosion"])
	W.run(w, 6, 0, W.S)
	var reader := WorldReader.new(w)
	var view: RuneExplosionView = add_child_autofree(RuneExplosionView.new())
	view.look = 4
	for reduced in [true, false]:
		ViewPrefs.reduced_motion = reduced
		ViewPrefs.effects_density = "medium" if reduced else "low"
		view.sync(reader)
		assert_true(view._nova.seals[0].visible)
		assert_false(view._nova.flights[0].visible or view._nova.pulse.visible)
		var mat := view._nova.seals[0].material_override as ShaderMaterial
		assert_eq(mat.get_shader_parameter(&"calm"), reduced)


func test_preview_releases_the_legacy_pack_when_changing_looks() -> void:
	ViewPrefs.effects_density = "high"
	var fx: PackFx = add_child_autofree(PackFx.new())
	var view: RuneExplosionView = add_child_autofree(RuneExplosionView.new())
	view.look = RuneExplosionView.Look.ORIGINAL
	view.pack_fx = fx
	var w := W.world(&"gun", [&"gun_rune_explosion"])
	W.run(w, 6, 0, W.S)
	var reader := WorldReader.new(w)
	view.sync(reader)
	assert_eq(view.hold.count(), 1)
	view.look = 3
	view.sync(reader)
	assert_eq(view.hold.count(), 0)
	assert_eq(view._floors.size(), 0)
	assert_true(view._nova.pulse.visible)
	view.look = 0
	view.sync(reader)
	assert_eq(view.hold.count(), 1)
	assert_false(view._nova.pulse.visible)
