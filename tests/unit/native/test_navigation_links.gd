extends GutTest
## Native links must preserve both region labels and the exact ordered movement list.


func _parity(size: Vector2i, bits: int, kernel: Object) -> bool:
	var field := NavField.new()
	field.size = size
	for i in size.x * size.y:
		field.blocked.append((bits >> i) & 1)
	field._label_regions()
	field._build_adjacency()
	var arrays: Array = kernel.nav_links(size, field.blocked)
	return (
		arrays.size() == 4
		and arrays[0] == field.region
		and arrays[1] == field._adj_start
		and arrays[2] == field._adj
		and arrays[3] == field._adj_w
	)


func test_every_three_by_three_mask_and_all_narrow_corridors() -> void:
	var kernel := NativeWorld.make()
	var bad := 0
	for size: Vector2i in [
		Vector2i.ONE, Vector2i(1, 7), Vector2i(7, 1), Vector2i(2, 2), Vector2i(3, 3)
	]:
		for bits in 1 << (size.x * size.y):
			if not _parity(size, bits, kernel):
				bad += 1
	assert_eq(bad, 0)
	assert_true(kernel.nav_links(Vector2i.ZERO, PackedByteArray()).is_empty())
	assert_true(kernel.nav_links(Vector2i(-3, -3), PackedByteArray()).is_empty())
	assert_true(kernel.nav_links(Vector2i(2, 2), PackedByteArray([1])).is_empty())


func test_native_wall_cells_match_rotations_and_near_tangent_contacts() -> void:
	var kernel := NativeWorld.make()
	var field := NavField.new()
	field.size = Vector2i(23, 21)
	var bad := 0
	# Include an exact centre at zero as well as origins far from the map centre.
	for shift: Vector2 in [Vector2.ZERO, Vector2(-188.3, 106.9), Vector2(1.0, -0.5)]:
		field.origin = shift - Vector2(5.25, 5.25)
		for i in 256:
			var offset := 0.0000001 * ((i % 7) - 3)
			var dir := Kin.dir(i * 16)
			var walls: Array[Obb] = [
				Obb.make(shift + dir * (0.85 + offset), Vector2(0.25, 2.0), i * 16),
				Obb.make(shift - Vector2(3.2, 1.0), Vector2(0.1, 0.62), 53 * i),
				Obb.make(shift + Vector2(4.0, 4.0), Vector2(1.3, 2.1), 271 * i),
			]
			field._block_walls(walls)
			var expected := field.blocked.duplicate()
			if not field._native_blocked(walls, kernel) or field.blocked != expected:
				bad += 1
	assert_eq(bad, 0)
	assert_true(
		(
			kernel
			. nav_blocked(
				Vector2.ZERO,
				Vector2i(1, 1),
				0.5,
				0.6,
				PackedFloat32Array([0.0]),
				PackedInt32Array()
			)
			. is_empty()
		)
	)


func _assert_same_graph(w: World) -> void:
	var slow := NavField.new()
	slow.build(w.walls)
	var dense := NavField.new()
	dense.build(w.walls, w.native)
	for key: StringName in [
		&"origin", &"size", &"blocked", &"dist", &"region", &"_adj_start", &"_adj", &"_adj_w"
	]:
		assert_true(slow.get(key) == dense.get(key), String(key))
	assert_eq(dense._adj_start[dense.blocked.size()], dense._adj.size())
	assert_eq(dense._adj.size(), dense._adj_w.size())


func test_floor_and_final_approach_graphs_match_with_the_exit_open_and_sealed() -> void:
	_assert_same_graph(SaveLab.floor_world(14, 2))
	var arena := FinalLab.approach(FinalLab.run_state(20261022))
	_assert_same_graph(arena)
	arena.add_walls_now(arena.floor_layout.light_walls)
	_assert_same_graph(arena)
