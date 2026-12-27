extends SceneTree
## godot --headless --path . -s res://scripts/assets/bake_stage_sets.gd
## Only the meshes ship. One surface per piece, with the original normalized
## cover dimensions and a lower triangle ceiling than its previous stage mesh.
const SceneryTool := preload("scenery_builder.gd")
const Ruins := preload("ruin_sets.gd")
const Minerals := preload("mineral_sets.gd")
const DEST := "res://src/presentation/world_view/cover_sets.res"


func _initialize() -> void:
	var packs := Ruins.library()
	packs.merge(Minerals.library())
	var catalog := Resource.new()
	var count := 0
	var max_cost := 0
	for id: StringName in packs:
		var library := KitModels._stage_library
		var budget: int = library.get_meta(id)[2].surface_get_array_index_len(0) / 3
		var option: Array[ArrayMesh] = []
		for draw: Callable in packs[id]:
			var shop := SceneryTool.new()
			draw.call(shop)
			var mesh := shop.finish()
			if mesh == null:
				push_error("Missing mesh for %s" % id)
				quit(2)
				return
			var triangles := mesh.surface_get_array_index_len(0) / 3
			var box := AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
			if not mesh.get_aabb().is_equal_approx(box) or triangles > budget or triangles < 24:
				push_error("Invalid %s: %s, %d/%d" % [id, mesh.get_aabb(), triangles, budget])
				quit(3)
				return
			option.append(mesh)
			count += 1
			max_cost = maxi(max_cost, triangles)
			print("SET ", id, " ", option.size(), " ", triangles, "/", budget)
		catalog.set_meta(id, option)
	var result := ResourceSaver.save(catalog, DEST, ResourceSaver.FLAG_COMPRESS)
	print("BAKED ", count, " replacements. Max ", max_cost, " triangles. Status ", result)
	quit(result)
