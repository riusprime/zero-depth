extends GutTest

const Bake := preload("res://scripts/assets/bake_stage_meshes.gd")


func test_scenery_models_preserve_bounds_uvs_normals_and_material_ownership() -> void:
	var library := KitModels._stage_library
	assert_not_null(library)
	if library == null:
		return
	assert_eq(library.get_meta_list().size(), Bake.TARGETS.size())
	for id: StringName in Bake.TARGETS:
		var piece := KitModels.get_piece(id)
		assert_false(piece.is_empty(), id)
		if piece.is_empty():
			continue
		var full: ArrayMesh = piece.mesh
		var decor: bool = KitModels.SPECS[id]["role"] == &"decor"
		var low: ArrayMesh = (
			KitModels.decor_mesh(full) if decor else piece.get("stage_mesh") as ArrayMesh
		)
		assert_not_null(low, id)
		if low == null:
			continue
		assert_ne(full, low, id)
		assert_lt(low.surface_get_array_index_len(0), full.surface_get_array_index_len(0), id)
		assert_lt((low.get_aabb().size - full.get_aabb().size).length(), 0.003, id)
		assert_lt((low.get_aabb().position - full.get_aabb().position).length(), 0.003, id)
		assert_not_null(piece.material, id)
		assert_null(low.surface_get_material(0), id)
		var data := low.surface_get_arrays(0)
		var count: int = data[Mesh.ARRAY_VERTEX].size()
		assert_eq(data[Mesh.ARRAY_TEX_UV].size(), count, id)
		assert_eq(data[Mesh.ARRAY_NORMAL].size(), count, id)
		assert_eq(data[Mesh.ARRAY_TANGENT].size(), 4 * count, id)
		assert_not_null(data[Mesh.ARRAY_COLOR], id)
		if data[Mesh.ARRAY_COLOR] == null:
			continue
		var field: PackedColorArray = data[Mesh.ARRAY_COLOR]
		assert_eq(field.size(), count, id)
		var darkest := 1.0
		var lightest := 0.0
		var opaque := true
		for c: Color in field:
			darkest = minf(c.r, darkest)
			lightest = maxf(c.r, lightest)
			opaque = opaque and c.a == 1.0
		assert_true(opaque, id)
		assert_gte(darkest, 0.37, id)
		assert_gt(lightest - darkest, 0.08, id)


func test_reward_geometry_is_left_alone() -> void:
	assert_false(KitModels.get_piece(&"chest").has("stage_mesh"))
	assert_false(KitModels.get_piece(&"gamble_shrine").has("stage_mesh"))
