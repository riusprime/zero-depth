extends GutTest

const FX := preload("res://src/presentation/world_view/attack_forms/fusion_fx.gd")
const GEO := preload("res://src/presentation/world_view/attack_forms/fusion_meshes.gd")
const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")


func test_wake_has_soft_open_edges_and_a_raised_curl_shared_by_every_cast() -> void:
	var mesh := GEO.wake()
	assert_eq(mesh, GEO.wake())
	assert_gt(mesh.get_aabb().get_volume(), 0.35)
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	assert_eq(vertices.size(), colors.size())
	assert_lt(vertices.size(), 160)
	assert_gt(colors[4].a, 0.5)
	for i in colors.size():
		if i % 3 != 1 or i % 39 >= 36:
			assert_eq(colors[i].a, 0.0)


func test_conductors_and_fractures_are_cached_lit_three_dimensional_meshes() -> void:
	for id: StringName in [
		&"rail",
		&"stone",
		&"seam",
		&"chip",
		&"spark",
		&"arc",
		&"mine",
		&"teeth",
		&"plume",
		&"spike",
		&"crest",
		&"crystal",
		&"glass",
		&"seal",
		&"feather",
		&"thorn",
		&"cloud",
		&"icicle",
		&"heart",
		&"leaf",
	]:
		var shape := GEO.new().mesh(id)
		assert_eq(shape, GEO.new().mesh(id))
		assert_eq(shape.get_surface_count(), 1)
		var data := shape.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		assert_eq(vertices.size(), normals.size())
		assert_eq(vertices.size(), data[Mesh.ARRAY_TEX_UV].size())
		assert_gt(shape.get_aabb().get_volume(), 0.1)
		assert_lt(vertices.size(), 1200)
		assert_ne(normals[0], Vector3.ZERO)


func test_geometry_keeps_the_attack_visible_at_low_density_without_changing_the_sim() -> void:
	var w := F.world(&"gun", [&"gun_laser", &"storm_core", &"gun_twin"])
	F.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	W.run(w, 6, 0, W.S)
	var reader := WorldReader.new(w)
	var hash_before := w.state_hash()
	var canvas := AttackFormCanvas.new()
	add_child_autofree(canvas)
	var fx := FX.new()
	var density := ViewPrefs.effects_density
	var still := ViewPrefs.reduced_motion
	for mode: String in ["low", "medium", "high"]:
		ViewPrefs.effects_density = mode
		ViewPrefs.reduced_motion = mode == "low"
		canvas.set_density(mode)
		canvas.draw_at(w.tick)
		fx.draw(canvas, reader.fusion_effects())
		var rails := canvas.get_node_or_null("Forged_rail") as AttackFormPool
		assert_not_null(rails)
		if rails != null:
			assert_gt(rails.used, 1)
			assert_lt(rails.used, canvas.mesh_cap())
			assert_true(rails.instance_transform(0).is_finite())
		assert_eq(w.state_hash(), hash_before)
	ViewPrefs.effects_density = density
	ViewPrefs.reduced_motion = still


func test_all_recipes_prepare_only_their_own_pools_and_draw_without_new_allocations() -> void:
	var density := ViewPrefs.effects_density
	var still := ViewPrefs.reduced_motion
	var by_recipe := [
		[&"rail", &"rail_pulse", &"rail_arc"],
		[&"moon", &"moon_link", &"moon_burst"],
		[&"well", &"swallow", &"shard", &"eclipse"],
		[&"crack", &"eruption"],
		[&"mill", &"mill_lift", &"mill_return", &"ice_sparks"],
		[&"spike", &"crest"],
		[&"fin", &"surge", &"ice_break"],
		[&"seal", &"rune_gather", &"seal_break", &"inward"],
		[&"feather", &"feather_call", &"fork"],
		[&"choir", &"offering", &"ember_ball", &"choir_burst"],
		[&"sunwheel"],
		[&"briar_bud", &"briar_bloom"],
		[&"thunderhead", &"thunderbolt"],
		[&"glass_lance", &"splinter", &"ice_sparks"],
		[&"iron_wake"],
		[&"counterweight"],
		[&"scissor_blades"],
		[&"blade_halo"],
		[&"undertow"],
		[&"outer_edge"],
		[&"harpoon"],
		[&"piston"],
		[&"backswing"],
		[&"fault_fan"],
		[&"crosscut"],
		[&"blade_stitch"],
		[&"orrery"],
		[&"crownfall"],
		[&"starcrusher"],
		[&"prism_bloom"],
		[&"afterimage"],
		[&"relay_sigil"],
		[&"murmuration"],
		[&"comet_nest"],
		[&"twin_reap"],
		[&"riptide"],
		[&"fault_star"],
		[&"fireflies"],
	]
	assert_eq(by_recipe.size(), FusionRecipes.ROWS.size())
	for recipe in by_recipe.size():
		var pair := [FusionRecipes.primary(recipe), FusionRecipes.secondary(recipe)]
		var w := F.world(&"gun" if FusionRecipes.gun(recipe) else &"blade", pair)
		var reader := WorldReader.new(w)
		var canvas := AttackFormCanvas.new()
		add_child_autofree(canvas)
		var fx := FX.new()
		var base := canvas.get_child_count()
		fx.prepare(canvas, reader)
		assert_eq(canvas.get_child_count(), base)
		F.fuse(w, recipe)
		assert_eq(reader.fusion_count(), 1)
		assert_eq(reader.fusion_id(0), FusionRecipes.id(recipe))
		fx.prepare(canvas, reader)
		var warmed := canvas.get_child_count()
		assert_eq(warmed, base + FX.SHARED.size() + FX.LAYERS[reader.fusion_id(0)].size())
		for kind: StringName in by_recipe[recipe]:
			w.forge.marks.clear()
			var m := w.forge.add(recipe, kind, Vector2.LEFT, Vector2.RIGHT, 26, 12, 0.6)
			m.left = 17
			m.points = PackedVector2Array([m.a, Vector2.ZERO, m.b])
			m.n = 2
			m.hits = PackedInt32Array([1, 3, 5])
			for mode: String in ["low", "high"]:
				ViewPrefs.effects_density = mode
				ViewPrefs.reduced_motion = mode == "low"
				canvas.set_density(mode)
				canvas.draw_at(w.tick)
				fx.draw(canvas, reader.fusion_effects())
				assert_eq(canvas.get_child_count(), warmed, str(kind))
				var count := 0
				for pool in canvas.get_children():
					if not pool is AttackFormPool or not String(pool.name).begins_with("Forged_"):
						continue
					for j in pool.used:
						count += 1
						assert_true(pool.instance_transform(j).is_finite(), str(kind))
				if kind != &"ice_sparks" or mode == "high":
					assert_gt(count, 0, str(kind) + " " + mode)
	ViewPrefs.effects_density = density
	ViewPrefs.reduced_motion = still


func test_furnace_orb_replaces_both_ordinary_shot_layers_and_tracks_the_current_tick() -> void:
	var w := F.world(&"gun", [&"gun_wisps", &"gun_big_shot"])
	F.fuse(w, FusionRecipes.Recipe.FURNACE_CHOIR)
	W.run(w, FurnaceChoir.gap(w, Modifiers.bolt(w)), 0, W.S)
	W.run(w, 6)
	var reader := WorldReader.new(w)
	var marks := F.marks(w, &"ember_ball")
	assert_eq(marks.size(), 1)
	if marks.is_empty():
		return
	var before := w.state_hash()
	var current := reader.projectile_pos(0)
	var forms: AttackFormView = add_child_autofree(AttackFormView.new())
	var pulses: HeroPulseViews = add_child_autofree(HeroPulseViews.new())
	pulses.forms = forms
	pulses.sync(reader)
	assert_eq(pulses.count(), 0)
	forms.sync(reader)
	forms.draw_at(w.tick)
	var hearts := forms.get_node_or_null("Forged_heart") as AttackFormPool
	assert_not_null(hearts)
	if hearts != null:
		assert_eq(hearts.used, 1)
		var rendered := hearts.instance_transform(0).origin
		assert_almost_eq(rendered.x, current.x, 0.001)
		assert_almost_eq(rendered.z, -current.y, 0.001)
	assert_eq(w.state_hash(), before)
	pulses.forms = null
	pulses.sync(reader)
	assert_eq(pulses.count(), 1, "Without the form renderer, retain the ordinary fallback")
