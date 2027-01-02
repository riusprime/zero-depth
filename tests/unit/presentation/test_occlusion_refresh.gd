extends GutTest
## The wall-fade index (Occlusion.build_index) is rebuilt when the floor's walls change, not only when the camera tilts.
## It used to compare its count with the list it was built from, which can never differ.


func _wall(x: float) -> Array:
	return [Vector2(x, 0), Vector2(2.0, 0.3), 0.0, 3.0]


func test_no_index_yet_is_stale() -> void:
	assert_true(WorldViewRoot.occlusion_stale({}, 2, 35.26))


func test_the_same_walls_and_pitch_keep_the_index() -> void:
	var index := Occlusion.build_index(35.26, [_wall(0), _wall(5)])
	assert_false(WorldViewRoot.occlusion_stale(index, 2, 35.26))


func test_a_wall_added_after_the_first_sync_makes_it_stale() -> void:
	var index := Occlusion.build_index(35.26, [_wall(0), _wall(5)])
	assert_true(
		WorldViewRoot.occlusion_stale(index, 3, 35.26), "a late slab or wall joins the cutaway"
	)
	assert_true(WorldViewRoot.occlusion_stale(index, 1, 35.26), "and one that went leaves it")


func test_a_new_pitch_makes_it_stale() -> void:
	var index := Occlusion.build_index(35.26, [_wall(0), _wall(5)])
	assert_true(WorldViewRoot.occlusion_stale(index, 2, 50.0))


func test_only_a_large_freestanding_prop_over_the_hero_fades() -> void:
	var kit := StageKit.new()
	add_child_autofree(kit)
	var nodes: Array[MeshInstance3D] = []
	var solid := StandardMaterial3D.new()
	var faded := StandardMaterial3D.new()
	kit._faded[solid] = faded
	var kinds: Array[int] = [1, 0, 1, 1, 1]
	var ids := [&"great_monolith", &"proc_wall", &"wall_2m", &"column_drum", &"great_monolith"]
	for i in ids.size():
		var node := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.6, 1.0 if i == 3 else 3.0, 1.6)
		node.mesh = box
		node.material_override = solid
		node.position = Vector3(0, box.size.y * 0.5, 6.9 if i == 4 else 0.0)
		node.set_meta(&"piece", ids[i])
		nodes.append(node)
		kit.add_child(node)
		kit.wall_pieces.append([node])
	var props := preload("res://src/presentation/world_view/prop_occlusion.gd").new()
	props.build(kit, kinds, [Rect2(-8, -8, 16, 16)])
	assert_eq(props.owners, PackedInt32Array([0]))
	var index := Occlusion.build_index(35.26, props.boxes)
	var camera := Vector2.RIGHT
	kit.set_faded(props.blocked(index, camera, Vector2(-1.5, 0)))
	assert_same(nodes[0].material_override, faded)
	for i in range(1, nodes.size()):
		assert_same(nodes[i].material_override, solid)
	# Behind the hero but still touching, beside the hero, and below the sight line.
	for p: Vector2 in [Vector2(1.0, 0), Vector2(-1.0, 0.86), Vector2(-6, 0)]:
		kit.set_faded(props.blocked(index, camera, p))
		assert_same(nodes[0].material_override, solid)
		assert_true(kit._faded_now.is_empty())
