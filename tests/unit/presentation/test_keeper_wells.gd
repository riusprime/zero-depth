extends "res://tests/support/keeper_wand_lab.gd"


func test_growth_and_pull_agree_from_release_through_return() -> void:
	var w := _world([&"gun_void", &"gun_accelerator", &"gun_expansion", &"gun_rewind"])
	var view := VoidView.new()
	add_child_autofree(view)
	var r := WorldReader.new(w)
	var outbound := 0
	var inbound := 0
	var last := 0.0
	var phase := 0.0
	var ratio := 0.0
	var final := 0.0
	var fastest := 0.0
	for tick in 240:
		W.run(w, 1, 0, W.S if tick == 0 else 0)
		var shots := r.void_shots()
		var hash_before := w.state_hash()
		view.sync(r)
		assert_eq(w.state_hash(), hash_before)
		if shots.is_empty():
			break
		var shot := shots[0]
		var speed: Variant = view._lenses[0].get_instance_shader_parameter(&"flight")
		assert_not_null(speed)
		if speed == null:
			return
		var current: float = view._lenses[0].get_instance_shader_parameter(&"orbit")
		var scale_x := view._lenses[0].scale.x / VoidView.LENS_SIZE
		assert_almost_eq(view._rings[0].scale.x, shot.aura, .001)
		assert_almost_eq(view._cores[0].scale.x / VoidView.CORE_SIZE, scale_x, .001)
		if tick == 0:
			ratio = float(shot.pull) / shot.aura
			assert_almost_eq(scale_x, .5, .001)
			assert_almost_eq(speed.y, .75, .001)
		assert_almost_eq(float(shot.pull) / shot.aura, ratio, .001)
		assert_almost_eq(scale_x, float(shot.size), .001)
		if not shot.returning:
			outbound += 1
			assert_gte(scale_x, last - .0001)
			fastest = maxf(fastest, speed.y)
			assert_gt(current, phase)
		else:
			if inbound == 0:
				final = scale_x
			inbound += 1
			assert_lt(speed.y, 0.0)
			assert_lt(current, phase)
			assert_almost_eq(scale_x, final, .001)
			assert_lt(cos(speed.x), -.99)
		phase = current
		last = scale_x
	assert_gt(outbound, 5)
	assert_gt(inbound, 3)
	assert_gt(final, 1.6, "late growth remains visible")
	assert_gt(fastest, 1.5)
	assert_eq(view.collapses, 1)
	assert_almost_eq(view.collapse_sizes[0], final, .001)


class Wells:
	extends WorldReader
	var wells: Array[Dictionary] = []

	func void_shots() -> Array[Dictionary]:
		return wells


func test_full_and_compact_wells_share_footprint_and_rewind() -> void:
	var w := _world([&"gun_void", &"ember_core", &"storm_core"])
	var view := VoidView.new()
	# Read the submitted transform directly, before presentation smoothing.
	# The real interpolation check runs in scripts/checks/void_interpolation.gd.
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child_autofree(view)
	var r := Wells.new(w)
	var density := ViewPrefs.effects_density
	for level in ["high", "low"]:
		ViewPrefs.effects_density = level
		for delta in [.375, 2.5, -2.5]:
			r.wells.clear()
			var back: bool = delta < 0
			for i in VoidView.VOIDS_MAX:
				(
					r
					. wells
					. append(
						{
							"id": 100 + i,
							"pos": Vector2(w.tick, i),
							"aura": absf(delta),
							"size": absf(delta),
							"dir": Vector2.LEFT if back else Vector2.RIGHT,
							"returning": back,
							"modified": true,
							"tempo": 1.75 if back else .8,
						}
					)
				)
			w.tick += 1
			view.sync(r)
			assert_eq(view.voids, VoidView.VOIDS_MAX)
			var disk := view._burst.disk
			assert_eq(disk.visible_instance_count, VoidView.VOIDS_MAX - VoidView.DETAIL)
			var state: Variant = view._lenses[0].get_instance_shader_parameter(&"flight")
			assert_not_null(state)
			if state == null:
				ViewPrefs.effects_density = density
				return
			assert_almost_eq(view.sizes[-1], absf(delta), .001)
			assert_eq(state.y < 0.0, back)
			var lens := view._lenses[0].scale.x
			assert_almost_eq(lens, VoidView.LENS_SIZE * absf(delta), .001)
			# In the headless renderer, reading any mesh returns identity and black.
			if DisplayServer.get_name() != "headless":
				var data := disk.get_instance_custom_data(disk.visible_instance_count - 1)
				assert_almost_eq(data.b, state.x, .002)
				assert_almost_eq(data.a, state.y, .002)
				assert_almost_eq(disk.get_instance_transform(0).basis.x.length(), lens, .001)
			assert_eq(view.puffs, 0, "elemental effects stay in the disk")
	r.wells = [{"id": 80, "pos": Vector2.ZERO, "aura": 1.0, "dir": Vector2.UP}]
	w.tick += 1
	view.sync(r)
	assert_eq(view._lenses[0].get_instance_shader_parameter(&"flight"), Vector2.ZERO)
	assert_lt(view.growth, .99)
	ViewPrefs.effects_density = density
