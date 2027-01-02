extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const R := FusionRecipes.Recipe
const Meshes := preload("res://src/presentation/world_view/attack_forms/blade_fusion_meshes.gd")


func test_blade_facets_are_cached_and_have_depth() -> void:
	for id: StringName in Meshes.PARTS:
		var mesh := Meshes.new().build(id)
		assert_eq(mesh, Meshes.new().build(id))
		assert_gt(mesh.get_aabb().get_volume(), 0.045, String(id))
		var data := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		assert_eq(data[Mesh.ARRAY_NORMAL].size(), vertices.size())
		assert_eq(data[Mesh.ARRAY_TEX_UV].size(), vertices.size())
		assert_lt(vertices.size(), 1200)


func test_live_blade_fusions_reuse_their_prepared_layer_at_both_densities() -> void:
	var density := ViewPrefs.effects_density
	var still := ViewPrefs.reduced_motion
	for recipe in range(R.IRON_WAKE, R.BLADE_STITCH + 1):
		var id := FusionRecipes.id(recipe)
		var w := F.world(&"blade", [FusionRecipes.primary(recipe), FusionRecipes.secondary(recipe)])
		F.fuse(w, recipe)
		var reader := WorldReader.new(w)
		var canvas: AttackFormView = add_child_autofree(AttackFormView.new())
		canvas.sync(reader)
		var prepared := canvas.get_child_count()
		PlayerKit.swing_arc(w, 0, 100, w.take_root(), &"", 0)
		W.run(w, 4)
		for mode: String in ["low", "high"]:
			ViewPrefs.effects_density = mode
			ViewPrefs.reduced_motion = mode == "low"
			var before := w.state_hash()
			canvas.sync(reader)
			canvas.draw_at(w.tick)
			assert_eq(w.state_hash(), before, String(id))
			assert_eq(canvas.get_child_count(), prepared, String(id))
			var visible := 0
			for pool in canvas.get_children():
				if not pool is AttackFormPool or not String(pool.name).begins_with("Forged_"):
					continue
				visible += pool.used
				for i in pool.used:
					assert_true(pool.instance_transform(i).is_finite(), String(id))
			assert_gt(visible, 0, String(id))
			assert_lt(visible, 90, String(id))
	ViewPrefs.effects_density = density
	ViewPrefs.reduced_motion = still
