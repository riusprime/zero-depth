extends GutTest
## Validate the attachments independently of any one generated room.
const Scenery := preload("res://src/presentation/world_view/region_scenery.gd")
const Detail := preload("res://src/presentation/world_view/region_details.gd")


func test_masonry_is_required_across_the_whole_mount_and_not_just_the_centre() -> void:
	var decor := Scenery.new()
	autofree(decor)
	decor._rooms = [Rect2(0, 0, 10, 10)]
	decor._support.append(Rect2(1, 10, 6, 1))
	var axis := Vector2.DOWN
	assert_false(decor._fit(0, Vector2(1, 10), axis, 3., .6), "unsupported end")
	assert_false(decor._fit(0, Vector2(6, 0), Vector2.UP, 3., .6), "no masonry")
	decor._reserved.append(Rect2(1., 9., 1.5, 2.))
	assert_false(decor._fit(0, Vector2(3, 10), axis, 2., .6), "clear of a door")
	decor._rooms.append(Rect2(1, 11, 9, 10))
	assert_false(decor._fit(0, Vector2(5, 10), axis, 2.1, 2.5), "no spill into the next room")
	assert_true(decor._fit(0, Vector2(5, 10), axis, 2.1, .6))
	assert_false(decor._fit(0, Vector2(5.2, 10), axis, 2., .6), "already occupied")


func test_attached_architecture_faces_into_the_room_on_all_four_sides() -> void:
	var decor := Scenery.new()
	autofree(decor)
	for axis: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
		var parent := decor._anchor(axis * 10., axis)
		assert_almost_eq(parent.basis.z, SimPlane.to_3d(-axis), Vector3.ONE * .0001)


func test_every_detail_is_a_single_textured_surface() -> void:
	for key: StringName in [
		&"root",
		&"seed",
		&"ivy",
		&"bloom",
		&"bracket",
		&"terrace",
		&"canopy",
		&"tapestry",
		&"rug",
		&"bell",
		&"inlay"
	]:
		for v in 2:
			var mesh := Detail.new(v).make(key, v)
			assert_eq(mesh.get_surface_count(), 1, String(key))
			assert_gt(mesh.surface_get_array_index_len(0), 0, String(key))
			var surface := mesh.surface_get_arrays(0)
			for slot in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
				assert_eq(surface[slot].size(), surface[Mesh.ARRAY_VERTEX].size(), String(key))


func test_scenery_and_guardian_share_only_matching_trim_variants() -> void:
	var book := {}
	var root := MeshInstance3D.new()
	var copy := MeshInstance3D.new()
	var other := MeshInstance3D.new()
	for part in [root, copy, other]:
		autofree(part)
	Detail.request(book, &"root", 1, root)
	Detail.request(book, &"root", 1, copy)
	Detail.request(book, &"root", 2, other)
	var q := ViewBuildQueue.new()
	q.add("trim", Detail.queue_meshes.bind(q, book))
	q.run_all()
	assert_true(book.is_empty())
	assert_same(root.mesh, copy.mesh)
	assert_not_same(root.mesh, other.mesh)
	var direct := Detail.new(1).make(&"root", 1)
	assert_eq(root.mesh.surface_get_arrays(0), direct.surface_get_arrays(0))
