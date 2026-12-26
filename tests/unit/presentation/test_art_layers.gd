extends GutTest

const STOCK_DIRT := "res://assets/textures/kit/ground_b.png"

var _prior := ArtLayers.ALL


func before_each() -> void:
	_prior = ArtLayers.active


func after_each() -> void:
	ArtLayers.active = _prior


func test_selection_is_opt_in_for_reviews_and_combinations_are_stable() -> void:
	assert_eq(ArtLayers.parse([]), ArtLayers.ALL)
	assert_eq(ArtLayers.parse(["--art-only=boost"]), 0)
	assert_eq(ArtLayers.parse(["--art-only=all"]), ArtLayers.ALL)
	assert_eq(ArtLayers.parse(["--art-only=grade,light", "--art-off=light"]), ArtLayers.GRADE)
	for label: String in ArtLayers.NAMES:
		var flag := int(ArtLayers.NAMES[label])
		assert_eq(ArtLayers.parse(["--art-only=" + label]), flag)
		assert_eq(ArtLayers.parse(["--art-off=" + label]), ArtLayers.ALL ^ flag)


func test_baseline_does_not_mutate_shared_biome_data() -> void:
	for id: StringName in ArtLayers.ORIGINAL:
		var biome := load("res://data/biomes/%s.tres" % id) as BiomeDefinition
		ArtLayers.active = ArtLayers.ALL
		assert_same(ArtLayers.mood_for(id, biome.mood), biome.mood)
		var palette := biome.palette.duplicate()
		var sunlight := biome.mood.sun_color
		var art := ArtLayers.palette_for(id, biome.palette)
		if id in ArtLayers.GROUND:
			assert_eq(art["ground"], ArtLayers.GROUND[id])
			assert_ne(art["ground"], palette["ground"])
		ArtLayers.active = 0
		var stock := ArtLayers.mood_for(id, biome.mood)
		assert_not_same(stock, biome.mood)
		assert_true(stock.problems().is_empty())
		assert_eq(ArtLayers.palette_for(id, biome.palette), palette)
		for layer: int in ArtLayers.ORIGINAL[id]:
			var values: Dictionary = ArtLayers.ORIGINAL[id][layer]
			for key: String in values:
				var found: Variant = stock.get(key)
				assert_eq(found, values[key], "%s %s" % [id, key])
		assert_eq(palette, biome.palette)
		assert_eq(sunlight, biome.mood.sun_color)


func test_all_four_stone_floors_can_be_reverted_before_warmup() -> void:
	ArtLayers.active = 0
	for id: StringName in StageView.District.STONE_STYLES:
		assert_eq(StageView.District.ground_path(id), STOCK_DIRT)
		assert_false(StageView.wall_textures(id).has("stone_fields"))
		var textures := StageView.District.surface_textures(id)
		assert_true(load(STOCK_DIRT) in textures)
		var ground := StageView.District.paving(id, STOCK_DIRT, Color.WHITE, 8.0)
		assert_same(ground.get_shader_parameter("ground_texture"), load(STOCK_DIRT))
		assert_eq(ground.get_shader_parameter("art_light"), false)
		assert_eq(ground.get_shader_parameter("art_stone"), false)


func test_review_widgets_belong_to_the_menu_and_commit_only_on_play() -> void:
	ArtLayers.active = ArtLayers.ALL
	var view := preload("res://src/app/art_review.tscn").instantiate()
	add_child_autofree(view)
	assert_eq(view._rows.size(), 7)
	assert_true(view.is_ancestor_of(view._go))
	assert_true(view.is_ancestor_of(view._readout))
	view._preset(0)
	assert_eq(view._readout.text, "Boost look")
	view._rows[0].button_pressed = true
	view._rows[2].button_pressed = true
	var mask := ArtLayers.GRADE | ArtLayers.LIGHT
	assert_eq(view._mask, mask)
	assert_eq(view._readout.text, "2 / 7 layers")
	assert_eq(ArtLayers.active, ArtLayers.ALL)
	watch_signals(view)
	view._go.pressed.emit()
	view._go.pressed.emit()
	assert_signal_emit_count(view, "selected", 1)
	assert_eq(ArtLayers.active, mask)


func test_matte_stone_warms_the_same_programs_and_leaves_ice_and_stock_alone() -> void:
	ArtLayers.active = ArtLayers.ALL
	var original: Shader = StageView.District.Ground
	assert_same(StageView.District.ground_program(&"frozen_shore"), original)
	assert_same(StageView.District.ground_program(&""), original)
	for style: StringName in (
		StageView.District.STONE_STYLES.keys() + StageView.District.COURSES.keys()
	):
		var program: Shader = StageView.District.ground_program(style)
		assert_string_contains(program.code, "diffuse_lambert, specular_disabled")
		var ground: ShaderMaterial = StageView.District.paving(
			style, StageView.District.ground_path(style), Color.WHITE, 8.0
		)
		assert_same(ground.shader, program)
		var courses: bool = style in StageView.District.COURSES
		var look := {"courses": true} if courses else {"stone_fields": true}
		for faded: bool in [true, false]:
			var built := WallCalm.for_look(faded, look, ProceduralWall.FADED_ALPHA)
			var warm := WallCalm.wall_shader(
				faded, courses, ProceduralWall.FADED_ALPHA, not courses
			)
			assert_same(built, warm)
			assert_string_contains(built.code, "diffuse_lambert, specular_disabled")
			assert_eq(built.code.contains("ALPHA = "), faded)
	var plain := WallCalm.for_look(false, {}, ProceduralWall.FADED_ALPHA)
	assert_false(plain.code.contains("specular_disabled"))
	ArtLayers.active = 0
	assert_same(StageView.District.ground_program(&"ruins"), original)
	assert_same(StageView.District.ground_program(&"wispwood"), original)
	assert_same(WallCalm.for_look(false, {"stone_fields": true}, ProceduralWall.FADED_ALPHA), plain)


func test_rebaking_stage_shade_preserves_all_original_mesh_channels_exactly() -> void:
	var mesh: ArrayMesh = KitModels._stage_library.get_meta(&"grass_tuft")[2]
	var size: Vector3 = KitModels.get_piece(&"grass_tuft")["size"]
	var rebaked := preload("res://scripts/assets/stage_occlusion.gd").shade(mesh, size)
	assert_not_null(rebaked)
	assert_eq(mesh.get_aabb(), rebaked.get_aabb())
	var src := mesh.surface_get_arrays(0)
	var dst := rebaked.surface_get_arrays(0)
	for channel in [
		Mesh.ARRAY_VERTEX,
		Mesh.ARRAY_NORMAL,
		Mesh.ARRAY_TANGENT,
		Mesh.ARRAY_INDEX,
		Mesh.ARRAY_TEX_UV,
		Mesh.ARRAY_COLOR
	]:
		assert_true(src[channel] == dst[channel], "channel %d" % channel)
