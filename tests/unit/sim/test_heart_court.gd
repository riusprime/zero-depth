extends GutTest
## The approach outside the ceremonial room still belongs to the generated floor.
## Inside, the door, walkable area, Heart and exits stay put across the campaign.


func test_the_dedicated_court_keeps_its_ground_and_all_four_routes() -> void:
	var spec := BossArenaSpec.make(Vector2i(4, 5))
	spec.heart_court = true
	var different := {}
	for k in Seeds.count(1000):
		var seed_value := 5000 + k * 7919
		var f := FloorGenerator.generate(seed_value)
		var boss := BossRoomBuilder.attach(f, spec)
		var room := f.rooms[boss]
		var at := room.get_center()
		var tag := str(seed_value)
		assert_almost_eq(room.size, Vector2(44, 44), Vector2.ONE * 0.0001, tag)
		assert_eq(f.boss_spawn, at, tag)
		assert_eq(f.boss_door_angle, 1024, tag)
		assert_almost_eq(f.boss_door_center.x, at.x, 0.011, tag)
		assert_almost_eq(f.portal_pos.x, at.x, 0.001, tag)
		assert_gt(f.portal_pos.y, at.y + 18.0, tag)
		assert_eq(f.neighbours(boss), PackedInt32Array([f.boss_host_room]), tag)
		assert_eq(f.portal_room, boss, tag)
		assert_true(f.bounds.encloses(room), tag)
		different[f.boss_host_room] = true
		for other in boss:
			if f.room_cells[other].intersects(f.room_cells[boss]):
				fail_test(tag + " court overlaps reserved space")
				return
		for wall in f.walls:
			if wall.bounds().intersects(room.grow(-0.002)):
				fail_test(tag + " structural wall or prop inside fixed court")
				return
		var must := PackedVector2Array([f.boss_door_inside(1.6), f.portal_front_point(), at])
		for i in 4:
			must.append(at + Kin.dir(i * 1024) * 12.5)
			must.append(at + Kin.dir(i * 1024 + 512) * 17.55)
		for point in must:
			assert_true(_ground(f, point), tag)
		var walls := f.room_walls(boss)
		assert_true(FloorReach.whole(room, walls, 0.6, must), tag)
		_check_host(f, tag)
		if is_failing():
			return
	assert_gt(different.size(), 1, "the route leading to the same arena varies")


func _ground(f: FloorLayout, point: Vector2) -> bool:
	for area in f.ground:
		if area.has_point(point):
			return true
	return false


func _check_host(f: FloorLayout, tag: String) -> void:
	var host := f.boss_host_room
	var walls := f.room_walls(host)
	var entry := f.boss_door_outside(1.6)
	var reach := FloorReach.new()
	reach.build(f.rooms[host], walls, 0.6)
	var region := reach.region_at(entry)
	assert_gte(region, 0, tag)
	for i in f.boss_door_index:
		var pair := f.door_rooms[i]
		if host != pair.x and host != pair.y:
			continue
		var facing := Kin.dir(f.door_angles[i])
		var offset := f.door_depths[i] * 0.5 + 1.4
		var approach := f.door_centers[i] + facing * (offset if host == pair.y else -offset)
		assert_eq(region, reach.region_at(approach), tag)
	var into := Kin.dir(f.boss_door_angle)
	for wall in walls:
		if Collide.circle_vs_obb(entry, 0.6, wall) != Vector2.ZERO:
			fail_test(tag + " blocked entrance")
			return
	assert_gt((f.boss_spawn - entry).dot(into), 22.0, tag)
