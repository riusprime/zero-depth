extends GutTest
## Door runes through the real game (main.tscn): the floor view signposts the doorways of rooms that hold something,
## and walking into one with the stick dims its runes.


func after_each() -> void:
	for a in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(a)


func test_the_floor_shows_door_runes_and_entering_a_room_dims_them() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var runes := main.view.get_node_or_null("DoorRunes") as DoorRuneViews
	assert_not_null(runes, "the floor view carries the door runes")
	if runes == null:
		return
	assert_gt(runes.runes.size(), 0, "some doorways are signposted")
	await e.tap(KEY_QUOTELEFT)  # the dev panel: God mode for the long walk
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	var w := e.world()
	var room: int = runes.runes[0]["room"]
	assert_ne(
		w.floor_layout.room_of(w.player_pos()), room, "the first signposted room is not the start"
	)
	assert_false(runes.is_dim(0), "lit before the visit")
	# The stick walks into the signposted room.
	var mid := w.floor_layout.door_rect(runes.runes[0]["door"]).get_center()
	var target: Vector2 = mid * 2.0 - (runes.runes[0]["pos"] as Vector2)  # just inside, mirrored through the doorway
	var nav := NavField.new()
	nav.build(E2e.walk_walls(w, target))
	nav.flood(target)
	for k in 6000:
		if w.floor_layout.room_of(w.player_pos()) == room:
			break
		e.stick_toward(nav.direction(w.player_pos()))
		await e.frames(1)
		if w.player_dead():
			break
	e.stick_toward(Vector2.ZERO)
	await e.frames(3)
	assert_eq(w.floor_layout.room_of(w.player_pos()), room, "walked into the room")
	assert_true(runes.is_dim(0), "its rune dims")
