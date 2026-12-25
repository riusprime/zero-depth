extends GutTest
## Verify the exact data passed back to script as well as gameplay outcomes.


func _point(rng: RngStream) -> Vector2:
	return Vector2(rng.range_int(-4000, 4000), rng.range_int(-3000, 3000)) / 100.0


func test_circle_offsets_and_row_order_include_remote_outliers() -> void:
	var rng := RngStream.derive(47, "queries")
	var slow := DenseGrid.new()
	var fast := DenseGrid.new()
	var writer := NativeWorld.make()
	for count in [1, 2, 8, 24, 53, 200, 320, 0]:
		var xs := PackedFloat32Array()
		var ys := PackedFloat32Array()
		var rs := PackedFloat32Array()
		for i in count:
			var p := _point(rng)
			if i == 199:
				p *= 152.5
			xs.append(p.x)
			ys.append(p.y)
			rs.append(rng.range_int(1, 200) / 100.0)
		fast.build_circles(xs, ys, rs, writer)
		slow.build_circles(xs, ys, rs)
		assert_eq(fast.size, slow.size)
		assert_eq(fast.origin, slow.origin)
		assert_eq(fast.cell, slow.cell)
		assert_eq(fast._pad, slow._pad)
		assert_eq(fast._start, slow._start)
		assert_eq(fast._items, slow._items)
		for j in 35:
			var rect := Rect2(_point(rng), Vector2(18, 12))
			assert_eq(fast.query_rect(rect), slow.query_rect(rect))


func test_native_box_cells_match_including_boundaries_rebuilds_and_doors() -> void:
	var slow := DenseGrid.new()
	var fast := DenseGrid.new()
	var writer := NativeWorld.make()
	var rng := RngStream.derive(242, "doors")
	var rects: Array[Rect2] = []
	for n in [0, 1, 2, 8, 64, 500, 1400, 400, 0]:
		rects.clear()
		for i in n:
			var p := _point(rng) if i % 2 else Vector2(i % 40 * 2 - 40, 4)
			if i == 401:
				p *= 284.0
			rects.append(Rect2(p, Vector2(i % 6, i % 7)))
		fast.build(rects, writer)
		slow.build(rects)
		for trial in 2:
			if trial == 1:
				var extra := Rect2(-315.125, -90.75, 38, 6)
				slow.add(extra)
				fast.add(extra, writer)
			assert_eq(fast.size, slow.size)
			assert_eq(fast.origin, slow.origin)
			assert_eq(fast.cell, slow.cell)
			assert_eq(fast._start, slow._start)
			assert_eq(fast._items, slow._items)
			for k in 24:
				var a := _point(rng)
				var b := _point(rng)
				var box := Rect2(a, Vector2(7, 3))
				assert_eq(fast.query_rect(box), slow.query_rect(box))
				assert_eq(fast.query_segment(a, b, 0.5, writer), slow.query_segment(a, b, 0.5))


func test_removing_cover_and_duplicate_walls_reuses_only_surviving_bounds() -> void:
	var w := World.new(551, PlayerTable.starting_values())
	var a := Obb.make(Vector2(1, 15), Vector2(5, 1), 141)
	var b := Obb.make(Vector2(6, -6), Vector2(0.5, 16), 600)
	var c := Obb.make(Vector2(-28, 16), Vector2(4, 12), 0)
	w.set_walls([a, b])
	w.add_barrier(a)
	w.add_barrier(c)
	w.add_barrier(b)
	var rev := w._wall_rev
	w.remove_barriers([c, b, a, c])
	assert_eq(w._wall_rev, rev + 1)
	assert_eq(w.walls, [a, b])
	var reference := DenseGrid.new()
	reference.build([a.bounds(), b.bounds()])
	assert_eq(w._wall_grid._items, reference._items)
	assert_eq(w._wall_grid._start, reference._start)
	assert_eq(w._wall_grid.count(), 2)
	assert_eq(w._wall_grid.query_rect(c.bounds()), reference.query_rect(c.bounds()))
	w.remove_barriers([a, b])
	assert_eq(w._wall_grid.count(), 0)
	assert_eq(w._wall_grid.size, Vector2i.ZERO)
	w.add_barrier(c)
	assert_eq(w._wall_grid.query_rect(c.bounds()), PackedInt32Array([0]))


func test_wall_segment_cells_match_the_reference_for_both_directions() -> void:
	var rng := RngStream.derive(803, "rays")
	var walls: Array[Rect2] = []
	for i in 200:
		walls.append(Rect2(_point(rng), Vector2(i % 6 + 0.4, i % 4 + 0.5)))
	var grid := DenseGrid.new()
	var writer := NativeWorld.make()
	grid.build(walls)
	for i in 500:
		var a := _point(rng)
		var b := _point(rng)
		if i % 8 == 1:
			b.x = a.x
		if i % 7 == 0:
			b.y = a.y
		var r := 0.0 if i % 2 == 0 else 0.73
		var expected := grid.query_segment(a, b, r)
		assert_eq(grid.query_segment(a, b, r, writer), expected)
		assert_eq(grid.query_segment(b, a, r, writer), expected)


func test_nearby_and_sweep_rows_preserve_exact_candidates_and_live_filters() -> void:
	var rng := RngStream.derive(735, "contacts")
	var w := World.new(37, PlayerTable.starting_values())
	for i in 140:
		w.add_dummy(_point(rng), 0.13 + (i % 5) * 0.4, 20)
		if i % 7 == 0:
			w.actors.dead[i + 1] = 1
		if i % 13 == 3:
			w.actors.teams[i + 1] = ActorStore.TEAM_PLAYER
	var actors := w.actors
	w._actor_grid.build_circles(actors.pos_x, actors.pos_y, actors.radius)
	for j in 135:
		var a := _point(rng)
		var b := _point(rng) if j % 3 else a
		var radius := 0.44 + (j % 7) * 1.65
		w.queries = null
		var expected := w.enemies_near(a, radius)
		w.queries = w.native
		assert_eq(w.enemies_near(a, radius), expected)
		var rows := w.contact_candidates(a, b, radius)
		for i in range(1, actors.size()):
			var p := actors.pos(i)
			var near := a if a == b else Geometry2D.get_closest_point_to_segment(p, a, b)
			if p.distance_to(near) <= radius + actors.radius[i]:
				assert_true(rows.has(i))
		var sorted := rows.duplicate()
		sorted.sort()
		assert_eq(rows, sorted)


func test_nearby_threat_marks_match_sight_even_when_a_door_changes() -> void:
	var rng := RngStream.derive(71, "threats")
	var w := World.new(471, PlayerTable.starting_values())
	var marks := preload("res://src/app/character_trial/danger_shots.gd").new()
	add_child_autofree(marks)
	var walls: Array[Obb] = [Obb.make(Vector2(2, 0), Vector2(0.5, 1.5), 0)]
	for i in 16:
		walls.append(Obb.make(_point(rng) * 0.6, Vector2(0.31, 2.3), i * 117))
	w.set_walls(walls)
	NativeWorld.sync_walls(w)
	for i in 185:
		var team := ActorStore.TEAM_ENEMY if i % 7 != 2 else ActorStore.TEAM_PLAYER
		var point := _point(rng) * 0.45
		if i < 6:
			point = [
				Vector2(12, 0),
				Vector2(-12, 0),
				Vector2.ZERO,
				Vector2(1.5, 1.5),
				Vector2(2, 1.5),
				Vector2(0, -12)
			][i]
		w.projectiles.add(200 + i, 0, team, point, Vector2.RIGHT, 0.4, 240)
	for j in 128:
		var eye := Vector2.ZERO if j == 0 else _point(rng) * 0.3
		w.queries = null
		var expected := marks._visible(w, eye)
		w.queries = w.native
		assert_eq(marks._visible(w, eye), expected)
	var old := w._wall_rev
	w.set_walls([])
	assert_ne(old, w._wall_rev)
	var immediate := marks._visible(w, Vector2.ZERO)
	assert_true(immediate.has(0))
	assert_true(immediate.has(3))
	assert_false(immediate.has(2))
	NativeWorld.sync_walls(w)
	assert_eq(marks._visible(w, Vector2.ZERO), immediate)


func test_native_entry_matches_script_at_corners_and_during_layout_changes() -> void:
	var w := World.new(38, PlayerTable.starting_values())
	var rng := RngStream.derive(204, "entry")
	assert_true(w.queries != null and w.queries.has_method(&"wall_entry"))
	var walls: Array[Obb] = [Obb.make(Vector2(2, 0), Vector2(0.5, 1.5), 0)]
	w.set_walls(walls)
	NativeWorld.sync_walls(w)
	assert_eq(w.wall_entry(Vector2.ZERO, Vector2(1.5, 1.5), 0.0), 1.0)
	assert_eq(w.wall_entry(Vector2(1.5, 1.5), Vector2(1.5, 1.5), 0.0), 0.0)
	assert_eq(w.wall_entry(Vector2(1.25, 1.75), Vector2(1.25, 1.75), 0.25), 0.0)
	assert_true(w.sees(Vector2(1.49, -2.0), Vector2(1.49, 2.0)))
	w.set_walls([])
	assert_true(w.sees(Vector2.ZERO, Vector2(3.0, 0.0)))
	NativeWorld.sync_walls(w)
	w.set_walls(walls)
	assert_false(w.sees(Vector2.ZERO, Vector2(3.0, 0.0)))
	for j in 35:
		walls.append(Obb.make(_point(rng), Vector2(0.22, 3.0), j * 73))
	w.set_walls(walls)
	NativeWorld.sync_walls(w)
	for j in 1024:
		var a := _point(rng)
		var b := a if j % 19 == 0 else _point(rng)
		if j % 11 == 0:
			b.x = a.x
		var radius := float(j % 8) * 0.097
		w.queries = null
		var hit := w.wall_entry(a, b, radius)
		var clear := w.sees(a, b)
		w.queries = w.native
		assert_eq(w.wall_entry(a, b, radius), hit)
		assert_eq(w.sees(a, b), clear)


func test_native_query_handle_stays_with_the_restoring_world() -> void:
	var w := SaveLab.floor_world(5, 1)
	assert_same(w.queries, w.native)
	var errors := PackedStringArray()
	var snap := WorldSnapshot.take(w, errors)
	assert_true(errors.is_empty())
	var state: Dictionary = snap.world
	assert_false(state.has(&"queries"))
	assert_false(state._actor_grid.has(&"writer"))
	var restored := SaveLab.floor_world(5, 1)
	var original := restored.native
	assert_eq(WorldSnapshot.apply(restored, bytes_to_var(var_to_bytes(snap))), "")
	assert_same(restored.queries, original)
	assert_ne(restored.queries, w.queries)
	assert_eq(restored.state_hash(), w.state_hash())
