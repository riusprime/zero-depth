extends GutTest

const FAMILIES := {
	&"ruins": {&"slab_concrete": 6, &"slab_wide": 3, &"crate_stack": 4, &"wall_pillar": 3},
	&"red_canyon": {&"mesa_chunk": 4},
	&"frozen_shore": {&"ice_rock": 4},
	&"starfall": {&"star_monolith": 4},
	&"night_rocks": {&"rock_large": 4, &"rock_spire": 3},
}


func test_every_replacement_has_one_painted_surface_inside_the_original_budget() -> void:
	var packs := load(StageKit.Cover.PATH)
	var bounds := AABB(Vector3(-0.5, 0.0, -0.5), Vector3.ONE)
	for style: StringName in FAMILIES:
		for id: StringName in FAMILIES[style]:
			var options: Array = packs.get_meta(id)
			var original: ArrayMesh = KitModels._stage_library.get_meta(id)[2]
			assert_eq(options.size(), FAMILIES[style][id], id)
			for mesh: ArrayMesh in options:
				assert_eq(mesh.get_surface_count(), 1)
				assert_null(mesh.surface_get_material(0))
				assert_true(mesh.get_aabb().is_equal_approx(bounds), id)
				assert_lt(
					mesh.surface_get_array_index_len(0), original.surface_get_array_index_len(0), id
				)
				var data := mesh.surface_get_arrays(0)
				var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
				var idx: PackedInt32Array = data[Mesh.ARRAY_INDEX]
				assert_eq(ns.size(), pts.size())
				assert_eq(data[Mesh.ARRAY_COLOR].size(), pts.size())
				var worst := 1.0
				for at in range(0, idx.size(), 3):
					var i := idx[at]
					var a := pts[idx[at + 2]] - pts[i]
					var b := pts[idx[at + 1]] - pts[i]
					var face := a.cross(b).normalized()
					worst = minf(worst, face.dot(ns[i]))
				assert_gt(worst, 0.998, "%s flat face normals match their winding" % id)


func test_adjacent_variants_are_distinct_stable_and_fade_with_the_original_wall() -> void:
	for style: StringName in FAMILIES:
		var pieces := []
		for id: StringName in FAMILIES[style]:
			for i in FAMILIES[style][id]:
				var xf := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(i * 2.7, 0, 0.1))
				pieces.append({"piece": id, "kind": &"cover", "wall": 0, "xform": xf})
		var first := _mount(pieces, style)
		var again := _mount(pieces, style)
		var placed := {}
		assert_eq(first.wall_pieces[0].size(), pieces.size())
		for i in pieces.size():
			var node := first.wall_pieces[0][i] as MeshInstance3D
			assert_true(node.has_meta(&"art_variant"))
			assert_false(placed.has(node.mesh), style)
			placed[node.mesh] = true
			assert_same(again.wall_pieces[0][i].mesh, node.mesh)
			assert_eq(node.transform, pieces[i].xform)
		var solid: Material = first.wall_pieces[0][0].material_override
		first.set_faded(PackedInt32Array([0]))
		var faded: Material = first.wall_pieces[0][0].material_override
		assert_not_same(solid, faded)
		for node: MeshInstance3D in first.wall_pieces[0]:
			assert_same(node.material_override, faded)
		first.set_faded(PackedInt32Array())
		for node: MeshInstance3D in first.wall_pieces[0]:
			assert_same(node.material_override, solid)


func _mount(pieces: Array, style: StringName) -> StageKit:
	var kit := StageKit.new()
	add_child_autofree(kit)
	kit.build(pieces, 1, Color.GRAY, BiomeMood.new(), {}, StageView.wall_textures(style))
	return kit
