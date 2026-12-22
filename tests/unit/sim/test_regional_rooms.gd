extends GutTest
## Real campaign footprints, landmark devices, layout history and legacy resume.

const SEEDS := {
	&"wispwood": [519, 524],
	&"belfry": [537, 523],
	&"hanging_market": [525, 548]
}
const FOCUS := {
	&"wispwood": &"wisp_hollow", &"belfry": &"belfry_yoke", &"hanging_market": &"rug_booth"
}


func _plan(seed_value: int, save: Dictionary = {}) -> FloorPlan:
	var plan := FloorPlan.new_run(RunSaver.RUN_ID, seed_value, &"gun", false)
	if not save.is_empty():
		plan = FloorPlan.continued(RunSaver.RUN_ID, save, false)
	plan.repo = SharedContent.repo()
	plan.build()
	return plan


func _keys(f: FloorLayout) -> PackedStringArray:
	var keys := PackedStringArray()
	for wall in f.walls:
		keys.append(FloorLayout.piece_key(wall))
	return keys


func _landmark(f: FloorLayout, biome: StringName, context: String) -> void:
	var room := f.landmark_room
	assert_gte(room, 0, context)
	if room < 0:
		return
	assert_eq(f.district, biome)
	assert_eq(f.layout_of(room), RegionalRooms.LANDMARKS[biome], context)
	assert_gte(f.room_cell_count(room), 6, context)
	var seen := {}
	for wall in f.room_walls(room):
		if not f.rooms[room].has_point(wall.center):
			continue
		var tag := f.piece_tag(wall)
		seen[tag] = true
	assert_true(seen.has(FOCUS[biome]), context)
	assert_gte(seen.size(), 4, context)


func test_a_live_campaign_has_a_themed_chamber_and_resumes_with_the_same_cover() -> void:
	for id: StringName in SEEDS:
		for s: int in SEEDS[id]:
			var plan := _plan(s)
			var w := plan.world
			var f := w.floor_layout
			_landmark(f, id, "campaign seed %d" % s)
			assert_eq(f.purpose_of(f.landmark_room), RegionalRooms.LANDMARKS[id])
			assert_ne(f.landmark_room, f.shop_room)
			assert_ne(f.landmark_room, f.curse_room)
			assert_false(WorldReader.new(w).hidden_rooms().has(f.landmark_room))
			if f.landmark_room != f.start_room:
				var live := false
				for device in w.interactables.devices:
					if w.interactables.ref[device.slot] == f.landmark_room:
						live = true
						assert_eq(w.interactables.kind[device.slot], RoomDevices.THEMES[id])
				assert_true(live, "usable combat prop in the themed room on seed %d" % s)
			var save := RunSaver.payload_of(w, plan.run, s, PackedByteArray())
			assert_eq(save.room_revision, RegionalRooms.REVISION)
			var again := _plan(s, save)
			assert_eq(again.err, "")
			assert_eq(again.world.floor_layout.piece_tags, f.piece_tags)
			assert_eq(_keys(again.world.floor_layout), _keys(f))
			assert_eq(again.world.state_hash(), w.state_hash())


func test_floors_stay_whole_and_each_footprint_deals_all_patterns_before_reuse() -> void:
	var repo := SharedContent.repo()
	var run := SaveLab.run_state(123, 1)
	var covered := {}
	var sizes := {}
	var count := 0
	var sample := 0
	for id: StringName in SEEDS:
		var p: FloorParams = RunSaver.floor_tables(run, repo, id)[&"map"]
		for i in 15:
			FloorShape.size_floor(run, p, 1 + i % 5)
			var seed_value := 1761 + sample * 701
			sample += 1
			var f := FloorGenerator.generate(seed_value, p)
			var context := "%s seed %d" % [id, seed_value]
			_landmark(f, id, context)
			var pockets := {}
			for room in f.room_count():
				count += 1
				if room != f.landmark_room and room != f.start_room:
					var shape := RoomLayouts.key(f.room_cells[room].size)
					var hand: Array = pockets.get(shape, [])
					if hand.size() == RegionalRooms.PATTERNS.size():
						hand.clear()
					assert_false(hand.has(f.layout_of(room)), context)
					hand.append(f.layout_of(room))
					pockets[shape] = hand
					covered[f.layout_of(room)] = true
					sizes[shape] = true
				_assert_clear(f, p, room, context)
			assert_true(_all_reachable(f, p.nav_clearance), context)
			assert_true(_all_reachable(f, 0.35), context)
	assert_eq(covered.size(), RegionalRooms.PATTERNS.size())
	assert_eq(sizes.size(), 8, "observed footprint families %s" % [sizes.keys()])
	gut.p("Regional floor sweep checked %d rooms" % count)


func _assert_clear(f: FloorLayout, p: FloorParams, room: int, context: String) -> void:
	var walls := f.room_walls(room)
	var boxes := FloorGenerator.door_boxes(f, p, room)
	for o in walls:
		if not f.rooms[room].has_point(o.center):
			continue
		assert_true(RegionalRooms.SIZE.has(f.piece_tag(o)), context)
		for box in boxes:
			assert_false(o.bounds().intersects(box), context)
	for q in f.spawn_points[room]:
		assert_true(FloorGenerator._clear_of(q, p.spawn_clearance, walls), context)
	for i in f.item_spots.size():
		if f.item_rooms[i] == room:
			assert_true(FloorGenerator._clear_of(f.item_spots[i], p.item_clearance, walls), context)
	if room != f.start_room:
		assert_true(f.item_rooms.has(room), context)
	if room == f.start_room:
		assert_true(FloorGenerator._clear_of(f.start_pos, p.start_clear_radius, walls), context)


func _all_reachable(f: FloorLayout, clearance: float) -> bool:
	var reach := FloorReach.new()
	reach.build(f.bounds, f.walls, clearance)
	var home := reach.region_at(f.start_pos)
	if home < 0 or reach.region_at(f.portal_front_point()) != home:
		return false
	for q in f.item_spots:
		if reach.region_at(q) != home:
			return false
	for room in f.room_count():
		for q in f.spawn_points[room]:
			if reach.region_at(q) != home:
				return false
		for q in f.door_approaches(room):
			if reach.region_at(q) != home:
				return false
	return true


func test_older_district_saves_keep_their_room_revision_through_a_second_save() -> void:
	var s := 519
	var current := _plan(s)
	var w := SaveLab.build_floor(current.run, &"", SharedContent.repo(), false, true)
	var before := _keys(w.floor_layout)
	assert_ne(before, _keys(current.world.floor_layout))
	var save := RunSaver.payload_of(w, current.run, s, PackedByteArray())
	save.erase("room_revision")
	for pass_index in 2:
		var restored := _plan(s, save)
		assert_eq(restored.err, "")
		assert_eq(restored.world.floor_layout.landmark_room, -1)
		assert_eq(_keys(restored.world.floor_layout), before)
		save = RunSaver.payload_of(restored.world, restored.run, s, PackedByteArray())
		assert_eq(save.room_revision, 0)
