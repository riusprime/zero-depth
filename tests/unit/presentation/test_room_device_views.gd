extends GutTest


func test_device_views_follow_real_presses_and_stay_spent() -> void:
	const Devices := preload("res://src/sim/world/room_devices.gd")
	for b in Devices.THEMES:
		var w := World.new(5, PlayerTable.starting_values(), Vector2.DOWN)
		var floor_map := FloorLayout.new()
		floor_map.rooms.append(Rect2(-12, -12, 24, 24))
		w.floor_layout = floor_map
		Devices.place(w, Devices.THEMES[b], 0, Vector2.ZERO, Vector2.RIGHT * 8)
		w.add_dummy(Vector2(3, 0), 0.3, 200)
		var view := preload("res://src/presentation/world_view/room_device_view.gd").new()
		add_child_autofree(view)
		var reader := WorldReader.new(w)
		view.setup(reader)
		var cues := preload("res://src/presentation/audio/room_device_cues.gd").new()
		cues.prime(reader)
		var calls := []
		var prop := view.get_child(0)
		var pull := prop.get_node("Pull") as MeshInstance3D
		assert_true(pull.visible)
		assert_true(prop.has_node("Mechanism"))
		assert_true(prop.has_node("Frame"))
		w.step(InputFrame.make(Vector2i.ZERO, 0, 100, InputFrame.INTERACT, InputFrame.INTERACT))
		view._process(0.0)
		cues.collect(reader, calls)
		assert_eq(calls.size(), 1 if b == &"hanging_market" else 0)
		assert_false(pull.visible)
		CombatLab.idle(w, 32)
		cues.collect(reader, calls)
		assert_eq(calls.size(), 0 if b == &"wispwood" else 1)
		view._process(0.0)
		assert_gt(reader.interactable_state(0), 0)
		CombatLab.idle(w, 18)
		cues.collect(reader, calls)
		assert_eq(calls.size(), 1)
		cues.prime(reader)
		view._process(0.0)
		if b == &"wispwood":
			assert_eq(view.get_child(1).get_child_count(), 1, "vines on the one pinned foe")
		CombatLab.idle(w, 130)
		cues.collect(reader, calls)
		assert_eq(calls.size(), 1, "no repeated sound after reloading")
		view._process(0.0)
		assert_false(pull.visible)
		assert_eq(reader.interactable_state(0), -1)
