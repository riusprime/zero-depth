extends GutTest

const Inlays := preload("res://src/presentation/world_view/regional_inlays.gd")
const Shafts := preload("res://src/presentation/world_view/regional_light.gd")


func test_all_paving_and_wall_atlases_ship_with_the_three_districts() -> void:
	for key: StringName in BiomeBackdrop.VISTAS:
		var texture := load(StageView.COURSES[key]) as Texture2D
		assert_not_null(texture)
		assert_eq(texture.get_width(), texture.get_height())
		assert_lte(texture.get_width(), 2048)
		var stage := StageView.new()
		autofree(stage)
		stage.mood = BiomeMood.new()
		stage.prop_style = key
		var m := stage._ground_material()
		assert_eq(m.get_shader_parameter("courses"), texture)
		assert_eq(m.get_shader_parameter("region"), BiomeBackdrop.VISTAS.find(key) + 1)


func test_inlays_stay_inside_the_room_and_clear_market_doors() -> void:
	for id: StringName in BiomeBackdrop.VISTAS:
		for size: Vector2 in [Vector2(12, 9), Vector2(16, 12), Vector2(45, 34)]:
			var dressing := Inlays.new()
			autofree(dressing)
			var room := Rect2(Vector2(24, -18), size)
			var door := Rect2(room.position + Vector2(size.x * 0.5, -1), Vector2(3, 2))
			dressing._rng.seed = 197
			dressing._room(id, room, [door])
			assert_gt(dressing._v.size(), 0)
			assert_eq(dressing.get_child_count(), 1)
			for vertex: Vector3 in dressing._v:
				var p := SimPlane.to_sim(vertex)
				if not room.has_point(p):
					fail_test("Room detail crossed the wall at %s" % p)
					break
				if id == &"hanging_market" and door.grow(0.6).has_point(p):
					fail_test("Floor mosaic crossed a door at %s" % p)
					break


func test_belfry_beams_touch_the_ground_inside_the_nave() -> void:
	var shafts := Shafts.new()
	autofree(shafts)
	var room := Rect2(-20, -15, 40, 30)
	shafts._room(room)
	assert_eq(shafts.get_child_count(), 1)
	var mesh := (shafts.get_child(0) as MeshInstance3D).mesh
	var arr := mesh.surface_get_arrays(0)
	assert_eq(arr[Mesh.ARRAY_VERTEX].size(), arr[Mesh.ARRAY_TEX_UV].size())
	for p: Vector3 in arr[Mesh.ARRAY_VERTEX]:
		if p.y < 0.1:
			assert_true(room.has_point(SimPlane.to_sim(p)))


func test_outpost_warmup_holds_the_same_textures_needed_by_the_room() -> void:
	const District := preload("res://src/presentation/world_view/regional_stage.gd")
	const Craft := preload("res://src/presentation/world_view/region_craft.gd")
	var layers := ArtLayers.active
	var density := ViewPrefs.effects_density
	ArtLayers.active = ArtLayers.ALL
	ViewPrefs.effects_density = "high"
	for key: StringName in [&"red_canyon", &"frozen_shore"]:
		assert_true(District.has_outposts(key))
		var held := District.surface_textures(key)
		var m := Craft.material(key, false)
		assert_has(held, m.get_shader_parameter("craft"))
		assert_has(held, m.get_shader_parameter("textile"))
	ViewPrefs.effects_density = "low"
	assert_false(District.has_outposts(&"red_canyon"))
	ViewPrefs.effects_density = density
	ArtLayers.active = layers
