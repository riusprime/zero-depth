extends GutTest
## Every procedural blocker must use the installed model's ground footprint.


func test_the_dresser_and_sim_agree_on_every_regional_piece() -> void:
	for id: StringName in RegionalRooms.SIZE:
		assert_true(KitModels.SPECS.has(id), String(id))
		if not KitModels.SPECS.has(id):
			continue
		var spec: Dictionary = KitModels.SPECS[id]
		assert_eq(spec["role"], &"biome", String(id))
		assert_eq(spec["foot"], RegionalRooms.SIZE[id], String(id))
		assert_gt(spec["height"], 0.0, String(id))
		assert_eq(StageDresser.role_of(id), &"", "%s keeps its named model" % id)


func test_market_sun_and_sand_stay_warm_under_the_sky_fill() -> void:
	var market: BiomeDefinition = load("res://data/biomes/hanging_market.tres")
	var mood := market.mood
	var daylight := mood.sun_color * mood.sun_energy + mood.ambient_color * mood.ambient_energy
	assert_gt(daylight.r, daylight.b)
	for key in ["ground", "ground_alt", "edge"]:
		var sand: Color = market.palette[key]
		assert_gt(sand.r, sand.g, key)
		assert_gt(sand.g, sand.b, key)


func test_market_basins_keep_their_shape_and_cover_the_whole_blocker() -> void:
	const Scenery := preload("res://src/presentation/world_view/region_scenery.gd")
	var dressing := Scenery.new()
	add_child_autofree(dressing)
	for size: Vector3 in [Vector3(2.29, .68, 2.29), Vector3(2.2, .60, 1.6), Vector3(1.6, .6, 2.2)]:
		var bowl := MeshInstance3D.new()
		dressing.add_child(bowl)
		var site := Vector3(4, 0, -6)
		bowl.transform = Transform3D(Basis(Vector3.UP, .73) * Basis.from_scale(size), site)
		dressing._seat_basin(bowl)
		var fit := bowl.basis.get_scale()
		assert_almost_eq(fit.x, minf(size.x, size.z), .0001)
		assert_almost_eq(fit.z, fit.x, .0001)
		assert_almost_eq(fit.y / fit.z, .65 / 2.29, .0001)
		assert_eq((bowl.get_node("Inlay") as Node3D).global_transform, bowl.global_transform)
		if size.x == size.z:
			assert_eq(bowl.position, site)
			assert_false(bowl.has_node("BasinStep"))
			continue
		var step := bowl.get_node("BasinStep") as Node3D
		assert_almost_eq(step.global_position, site, Vector3.ONE * .0001)
		var foot := step.global_basis.get_scale()
		assert_almost_eq(foot.x, size.x, .0001)
		assert_almost_eq(foot.z, size.z, .0001)
		assert_almost_eq(foot.y, bowl.position.y, .0001)
