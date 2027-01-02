extends GutTest
## Walkable rooms get a textured lower course. A concealed room stays invisible until opened.
const Foundation := preload("res://src/presentation/world_view/floor_foundation.gd")


func test_the_profile_wraps_all_four_exterior_faces_below_the_floor() -> void:
	var arrays := Foundation.surface([Rect2(-4, 2, 8, 6)], Vector2(1.7, 2.2))
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	assert_gt(vertices.size(), 0)
	assert_eq(uv.size(), vertices.size())
	var sides := {}
	var height := AABB(vertices[0], Vector3.ZERO)
	for i in vertices.size():
		var normal := normals[i]
		assert_true(normal.is_normalized())
		assert_true(uv[i].is_finite())
		height = height.expand(vertices[i])
		if is_zero_approx(normal.y):
			sides[normal] = true
	assert_eq(sides.size(), 4)
	assert_lt(height.end.y, 0.0)
	assert_almost_eq(height.position.y, StarVoid.ROCK_FOOT, 0.001)
	assert_gt(height.size.x, 8.0)
	assert_gt(height.size.z, 6.0)


func _stage(world: World, id: StringName) -> StageView:
	var biome: BiomeDefinition = SharedContent.repo().get_def(&"biomes", id)
	var stage := StageView.new()
	stage.mood = biome.mood
	stage.look = biome.look
	stage.prop_style = id
	add_child_autofree(stage)
	stage.build(WorldReader.new(world), biome.palette, 60.0)
	return stage


func test_market_masonry_is_shared_and_secrets_stay_hidden() -> void:
	var w := CrackLab.world(&"blade")
	var reader := WorldReader.new(w)
	var before := reader.state_hash()
	var stage := _stage(w, &"hanging_market")
	var base := stage.get_node("Foundation") as MeshInstance3D
	assert_not_null(base)
	assert_not_null(stage.shards)
	assert_same(base.material_override, stage.kit.masonry)
	assert_eq(base.mesh.get_surface_count(), 1)
	assert_gt(base.get_child_count(), 0)
	for room: int in reader.hidden_rooms():
		var layer := base.get_node("HiddenFoundation%d" % room) as MeshInstance3D
		assert_false(layer.is_visible_in_tree())
		stage.reveal_hidden(room)
		assert_true(layer.is_visible_in_tree())
	assert_eq(reader.state_hash(), before)


func test_starfall_reuses_the_finished_foundation_without_a_second_slab() -> void:
	var stage := _stage(SaveLab.floor_world(405, 1), &"starfall")
	assert_same(stage.edge.underside, stage.get_node("Foundation"))
