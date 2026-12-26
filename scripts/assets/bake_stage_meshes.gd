extends SceneTree
## Offline scenery preparation. Keep the texture seams and lighting normals of
## the normalized kit. A shipped resource contains meshes only, no game state.
## Run "extract", scripts/assets/simplify_stage.py in Blender, then "pack".
## Run "shade" to refresh just the vertex colors on the checked-in low meshes.
const Occlusion := preload("stage_occlusion.gd")
const WORK := "res://build/stage-meshes/"
const DEST := "res://src/presentation/world_view/detail_kit.res"
const TARGETS := {
	&"grass_tuft": 570,
	&"rubble_small": 640,
	&"debris_low": 520,
	&"star_crystal": 280,
	&"meteorite": 240,
	&"ice_shard": 270,
	&"bone_pile": 340,
	&"dry_shrub": 405,
	&"boulder_small": 235,
	&"mushroom_cluster": 320,
	&"rock_large": 2600,
	&"fire_barrel": 2200,
	&"crate_stack": 2600,
	&"dead_tree": 2900,
	&"wall_1m": 3300,
	&"wall_2m": 3600,
	&"wall_broken": 3200,
	&"wall_pillar": 3000,
	&"brazier_pole": 3200,
	&"slab_wide": 3300,
	&"slab_concrete": 2950,
	&"star_monolith": 1250,
	&"rock_spire": 1440,
	&"ice_rock": 1340,
	&"mesa_chunk": 2120,
	&"column_broken": 1500,
	&"root_buttress": 1690,
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var result := 1
	if args.has("extract"):
		result = _extract()
	elif args.has("pack"):
		result = _pack(false)
	elif args.has("shade"):
		result = _pack(true)
	else:
		push_error("Specify extract, pack or shade after --")
	KitModels.clear_cache()
	quit(result)


func _extract() -> int:
	if DirAccess.make_dir_recursive_absolute(WORK) != OK:
		return 2
	var plan := {}
	for id: StringName in TARGETS:
		var piece := KitModels.get_piece(id)
		if piece.is_empty():
			push_error("Scenery source missing: %s" % id)
			return 3
		var m: ArrayMesh = piece.mesh
		var data := m.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var n := points.size()
		if n != normals.size() or n != uv.size() or indices.size() < 3 or indices.size() % 3 != 0:
			push_error("Bad mesh data: %s" % id)
			return 4
		var file := FileAccess.open(WORK + id + ".full", FileAccess.WRITE)
		if file == null:
			return 5
		file.store_32(n)
		file.store_32(indices.size())
		for column: Variant in [points, normals, uv, indices]:
			file.store_buffer(column.to_byte_array())
		file.close()
		plan[id] = TARGETS[id]
	var plan_file := FileAccess.open(WORK + "plan.json", FileAccess.WRITE)
	if plan_file == null:
		return 6
	plan_file.store_string(JSON.stringify(plan))
	plan_file.close()
	print("Extracted ", plan.size(), " normalized scenery meshes.")
	return 0


func _load_mesh(id: StringName) -> ArrayMesh:
	var file := FileAccess.open(WORK + id + ".reduced", FileAccess.READ)
	if file == null:
		return null
	var n := file.get_32()
	var count := file.get_32()
	if n == 0 or count == 0 or count % 3 != 0 or file.get_length() != 8 + 32 * n + 4 * count:
		return null
	var points := file.get_buffer(12 * n).to_vector3_array()
	var normals := file.get_buffer(12 * n).to_vector3_array()
	var uv := file.get_buffer(8 * n).to_vector2_array()
	var indices := file.get_buffer(4 * count).to_int32_array()
	file.close()
	for i in n:
		if not points[i].is_finite() or not normals[i].is_normalized() or not uv[i].is_finite():
			return null
	for k in indices:
		if k < 0 or k >= n:
			return null
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = indices
	var st := SurfaceTool.new()
	st.create_from_arrays(data)
	st.generate_tangents()
	# Tangents are regenerated after decimation. Preserve seams and the original
	# surface orientation. No material gets copied into the geometry library.
	return st.commit()


func _pack(shade_only: bool) -> int:
	var library := Resource.new()
	var n := 0
	for id: StringName in TARGETS:
		var low: ArrayMesh
		if shade_only:
			var previous: Array = KitModels._stage_library.get_meta(id)
			low = previous[2]
		else:
			low = _load_mesh(id)
		if low == null:
			push_error("Missing or invalid simplified mesh: %s" % id)
			return 7
		var full: ArrayMesh = KitModels.get_piece(id).mesh
		var verts := full.surface_get_array_len(0)
		var indices := full.surface_get_array_index_len(0)
		var reduced := low.surface_get_array_index_len(0)
		var size_error := (low.get_aabb().size - full.get_aabb().size).length()
		var base_error := (low.get_aabb().position - full.get_aabb().position).length()
		if reduced < 150 or reduced >= indices or maxf(size_error, base_error) > 0.003:
			push_error("Invalid detail level %s, %d/%d" % [id, reduced, indices])
			return 8
		var shaded := Occlusion.shade(low, KitModels.get_piece(id)["size"])
		if shaded == null or shaded.surface_get_array_index_len(0) != reduced:
			push_error("Shading failed for %s" % id)
			return 11
		library.set_meta(id, [verts, indices, shaded])
		n += 1
		print("MODEL ", id, " ", indices / 3, " -> ", reduced / 3)
	if ResourceSaver.save(library, DEST, ResourceSaver.FLAG_COMPRESS) != OK:
		return 9
	var verified := ResourceLoader.load(DEST, "", ResourceLoader.CACHE_MODE_IGNORE)
	if verified == null or verified.get_meta_list().size() != n:
		return 10
	print("Saved ", n, " validated stage meshes.")
	return 0
