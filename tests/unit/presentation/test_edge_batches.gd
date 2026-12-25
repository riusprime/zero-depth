extends GutTest
## Verify that batching the edge leaves the twinkling sky as one ordered MultiMesh.
## Test node counts in dummy mode as that renderer doesn't retain the transform buffers.


func test_islands_split_both_sides_of_zero_and_leave_room_for_drift() -> void:
	var edge := BiomeEdge.new()
	autofree(edge)
	var mesh := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	var xforms := []
	for i in 36:
		var cell := (i % 3) - 1
		var point := Vector3((cell + 0.25) * BiomeEdge.EDGE_CELL_M, -1.0, float(i % 12))
		xforms.append(Transform3D(Basis.IDENTITY, point))
	var first := edge._multi("Islands", mesh, xforms, mat)
	var parts: Array[MultiMeshInstance3D] = [first]
	for node in first.get_children():
		parts.append(node as MultiMeshInstance3D)
	assert_eq(parts.size(), 3)
	var count := 0
	for part in parts:
		assert_same(part.material_override, mat)
		assert_same(part.multimesh.mesh, mesh)
		assert_false(part.multimesh.use_colors)
		assert_eq(part.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_gt(part.extra_cull_margin, StarVoid.DRIFT_M)
		assert_eq(part.multimesh.instance_count, 12)
		count += part.multimesh.instance_count
	assert_eq(count, xforms.size())


func test_coloured_stars_remain_in_one_ordered_batch() -> void:
	var edge := BiomeEdge.new()
	autofree(edge)
	var xforms := []
	var colors := []
	for i in 48:
		var xf := Transform3D(Basis.IDENTITY, Vector3(i * 6.0, -30.0, -1.0))
		xforms.append(xf)
		colors.append(Color(0.7, 0.8, i / 48.0))
	var stars := edge._multi(
		"Stars", StarVoid.star_mesh(), xforms, StarVoid.star_material(), colors
	)
	assert_eq(stars.get_child_count(), 0)
	assert_eq(stars.multimesh.instance_count, xforms.size())
	assert_true(stars.multimesh.use_colors)
	if DisplayServer.get_name() != "headless":
		for i in xforms.size():
			assert_eq(stars.multimesh.get_instance_transform(i), xforms[i])
