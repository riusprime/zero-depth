extends GutTest
## Match the actual transparent mesh emitted for both kits, with and without the library.
const Machines := preload("res://src/app/character_trial/machines.gd")
const Trial := preload("res://src/app/character_trial/hero_world.gd")


func _geometry(writer: Object, tick: int) -> Array:
	var view := Machines.new()
	view._drawing = writer
	view.world = Trial.new(5, BossLab.world().player)
	view.world.tick = tick
	var mesh := view._line_mesh
	var a := Vector2(-4.33, 5.01)
	var b := Vector2(0.113, -0.02)
	var tint := Color("#FF6E40", 0.41)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: float in [-0.1, 0.0, 0.05, 0.333, 2.45, 10.1]:
		view._ring(a, r, tint, 0.19, 0.67)
	view._ring(a, 2.1, tint, 0.0)
	view._shadow(a, 0.669, 0.56)
	view._beam(a, b, 0.17, tint, 0.2)
	view._lane(a, b, 1.65, tint)
	view._lane(a, a, 0.8, tint)
	view._strip(b, a, 0.41, tint)
	view._elements.assign([Color("#906AFF"), tint])
	view._halo(a, 0.51, 0.9, 0.16)
	view._halo(b, 1.112, 0.12, 0.44)
	mesh.surface_end()
	var data := mesh.surface_get_arrays(0)
	view.free()
	return data


func test_native_ability_vertices_and_colours_match_including_glints() -> void:
	if not ClassDB.class_exists(&"ZdEffects"):
		pending("the effects writer is not loaded")
		return
	var writer := ClassDB.instantiate(&"ZdEffects") as Object
	var reduced := ViewPrefs.reduced_motion
	var density := ViewPrefs.effects_density
	ViewPrefs.effects_density = "high"
	for tick in [0, 17, 31, 32, 5049]:
		ViewPrefs.reduced_motion = tick == 32
		var expected := _geometry(null, tick)
		var drawn := _geometry(writer, tick)
		assert_eq(drawn.size(), Mesh.ARRAY_MAX)
		if drawn.size() != Mesh.ARRAY_MAX or expected.size() != Mesh.ARRAY_MAX:
			break
		var a: PackedVector3Array = expected[Mesh.ARRAY_VERTEX]
		var b: PackedVector3Array = drawn[Mesh.ARRAY_VERTEX]
		assert_gt(a.size(), 500)
		assert_eq(a.size(), b.size())
		assert_true(expected[Mesh.ARRAY_COLOR] == drawn[Mesh.ARRAY_COLOR])
		var worst := 0.0
		for i in mini(a.size(), b.size()):
			worst = maxf(worst, a[i].distance_to(b[i]))
		assert_lt(worst, 0.00001)
	ViewPrefs.reduced_motion = reduced
	ViewPrefs.effects_density = density


func test_cached_wall_queries_match_script_with_crowds_empty_rooms_and_pitch_changes() -> void:
	if not ClassDB.class_exists(&"ZdVisibility"):
		pending("the visibility query is not loaded")
		return
	var query := ClassDB.instantiate(&"ZdVisibility") as Object
	var rng := RandomNumberGenerator.new()
	rng.seed = 131523
	var walls := []
	for i in 200:
		var p := Vector2(rng.randf_range(-32, 32), rng.randf_range(-22, 22))
		walls.append([p, Vector2(2.4, 0.3), 0.0 if i % 2 else rng.randf() * TAU, 2.85])
	for pitch: float in [22, 35.26, 53]:
		var index := Occlusion.build_index(pitch, walls)
		assert_true(query.prepare(walls, index.reach, index.near))
		for step in 90:
			var hero := Vector2(rng.randf_range(-32, 32), rng.randf_range(-22, 22))
			var cam := Vector2.from_angle(0.33 * step)
			var xs := PackedFloat32Array()
			var ys := PackedFloat32Array()
			var focus: Array[Vector2] = []
			for k in step:
				var point := hero + Vector2.from_angle(k * 0.71) * rng.randf_range(0, 15)
				if k == 0:
					point = hero
				xs.append(point.x)
				ys.append(point.y)
				if focus.size() <= 24 and (point - hero).length() <= 10.0:
					focus.append(point)
			var original := Occlusion.select_in(cam, index, focus, walls)
			assert_eq(query.faded(cam, hero, xs, ys, 10.0, 24), original)


func test_fire_keeps_the_same_pool_counts_at_both_capacity_thresholds() -> void:
	if not ClassDB.class_exists(&"ZdEffects"):
		pending("the effects writer is not loaded")
		return
	var fast := VfxLayer.new()
	var script := VfxLayer.new()
	autofree(fast)
	autofree(script)
	script._fire_writer = null
	for left in [2000, 604, 603, 600, 5, 4, 0]:
		for layer: VfxLayer in [fast, script]:
			layer.begin(115.875)
			layer._cam_basis = Basis.from_euler(Vector3(-0.579, 0.63, 0.085))
			layer._sprite_left = left
			for slot in 4:
				layer.prop_fire(Vector3(slot, 3, 5), slot * 7919 + 13)
			layer.finish()
		assert_eq(fast.pieces_thinned, script.pieces_thinned)
		assert_eq(fast.sprites_asked, script.sprites_asked)
		assert_eq(fast._sprite_left, script._sprite_left)
		for id in [&"spark", &"flame"]:
			assert_eq(fast.used(id), script.used(id))
			if DisplayServer.get_name() != "headless":
				_compare_live_sprites(fast, script, id)


func _compare_live_sprites(fast: VfxLayer, slow: VfxLayer, id: StringName) -> void:
	var a: MultiMesh = fast.pools[id].mm
	var b: MultiMesh = slow.pools[id].mm
	for i in fast.used(id):
		var aa := a.get_instance_transform(i)
		var bb := b.get_instance_transform(i)
		assert_true(aa.is_equal_approx(bb), "the particle's position and facing")
		assert_true(a.get_instance_color(i).is_equal_approx(b.get_instance_color(i)))
		assert_true(a.get_instance_custom_data(i).is_equal_approx(b.get_instance_custom_data(i)))
