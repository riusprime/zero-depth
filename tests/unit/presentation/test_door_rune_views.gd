extends GutTest
## DoorRuneViews: which doorways get which rune (the room beyond holds a reward, shop, shrine or event), none for combat
## rooms, the boss door, the Overrun or secret rooms, and the dim once the room is entered.


func _world(run_seed: int) -> World:
	var w := RunLab.new(SharedContent.repo(), run_seed, &"blade").floor_world()
	w.actors.invuln[0] = 1000000
	return w


func _rooms_with_kinds(reader: WorldReader) -> Dictionary:
	var out := {}
	for p in DoorRuneViews.plan(reader):
		out[p["room"]] = p["kind"]
	return out


func test_runes_stand_outside_doors_of_signposted_rooms_only() -> void:
	var seen_kinds := {}
	for s in 6:
		var w := _world(300 + s)
		var reader := WorldReader.new(w)
		var plan := DoorRuneViews.plan(reader)
		assert_gt(plan.size(), 0, "seed %d: some rooms are signposted" % s)
		var bad := [reader.boss_room(), reader.floor_start_room()]
		bad.append_array(reader.hidden_rooms())
		if reader.overrun()["active"]:
			bad.append(int(reader.overrun()["room"]))
		for p in plan:
			seen_kinds[p["kind"]] = true
			assert_false(bad.has(p["room"]), "no rune for the boss, start, secret or Overrun room")
			assert_ne(p["door"], reader.floor_boss_door(), "never the boss door")
			var rooms := reader.floor_door_rooms(p["door"])
			assert_true(
				p["room"] == rooms.x or p["room"] == rooms.y, "the door leads into the room"
			)
			assert_ne(reader.floor_room_of(p["pos"]), p["room"], "the rune is outside the room")
		var kinds := _rooms_with_kinds(reader)
		if reader.has_shop() and not bad.has(reader.shop_room()):
			assert_eq(kinds.get(reader.shop_room()), DoorRuneViews.Kind.SHOP, "the shop's room")
	assert_gt(seen_kinds.size(), 1, "more than one rune shape turns up")


func test_a_plain_room_gets_none() -> void:
	var w := _world(301)
	var reader := WorldReader.new(w)
	var marked := _rooms_with_kinds(reader)
	var plain := 0
	for room in reader.floor_room_count():
		if not marked.has(room):
			plain += 1
			for p in DoorRuneViews.plan(reader):
				assert_ne(p["room"], room)
	assert_gt(plain, 0, "the floor has plain rooms")


func test_a_visited_room_dims_its_runes() -> void:
	var w := _world(302)
	var reader := WorldReader.new(w)
	var v := DoorRuneViews.new()
	add_child_autofree(v)
	v.setup(reader)
	assert_gt(v.runes.size(), 0)
	var room: int = v.runes[0]["room"]
	for i in v.runes.size():
		assert_false(v.is_dim(i), "unvisited: lit")
	var f := w.floor_layout
	w.actors.set_pos(0, f.rooms[room].get_center())
	CombatLab.idle(w, 2)
	v.sync(reader)
	for i in v.runes.size():
		assert_eq(v.is_dim(i), v.runes[i]["room"] == room, "only that room's runes dim")
	var m := (v.runes[0]["node"] as MeshInstance3D).material_override as StandardMaterial3D
	assert_lt(
		m.albedo_color.r,
		DoorRuneViews.COLORS[v.runes[0]["kind"]].r * DoorRuneViews.ENERGY,
		"dimmer"
	)


func test_each_kind_has_its_own_glyph() -> void:
	var seen := {}
	for k in DoorRuneViews.Kind.values():
		var img := DoorRuneViews.glyph(k).get_image()
		seen[img.get_data().hex_encode().sha256_text()] = true
	assert_eq(seen.size(), DoorRuneViews.Kind.size(), "a distinct shape each")


func test_rooms_entered_before_a_resume_start_dim() -> void:
	var w := _world(302)
	var reader := WorldReader.new(w)
	var v := DoorRuneViews.new()
	add_child_autofree(v)
	v.setup(reader)
	var room: int = v.runes[0]["room"]
	var entered := PackedByteArray()
	entered.resize(w.floor_layout.rooms.size())
	entered[room] = 1
	v.seed_visited(entered)
	for i in v.runes.size():
		assert_eq(v.is_dim(i), v.runes[i]["room"] == room, "only the entered room's runes dim")
