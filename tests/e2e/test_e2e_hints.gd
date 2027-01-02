extends GutTest
## The arrival floor, a real Gun firing into empty space, and one deliberate Vent.


func after_each() -> void:
	for a in [&"shoot", &"primary", &"dash", &"vent", &"move_down", &"map"]:
		Input.action_release(a)


func _focused(main: Main) -> Control:
	return main.get_viewport().gui_get_focus_owner()


func _key_to(e: E2e, main: Main, key: Key, target: StringName, budget: int = 14) -> bool:
	for k in budget:
		if _focused(main) != null and _focused(main).name == target:
			return true
		await e.tap(key)
	return _focused(main) != null and _focused(main).name == target


func _restart(e: E2e, main: Main) -> void:
	await e.tap(KEY_ESCAPE)
	await e.frames(2)
	assert_true(await _key_to(e, main, KEY_DOWN, &"Restart"))
	await e.tap(KEY_ENTER)
	await e.frames(4)
	await e.landed()


func test_markings_follow_input_and_return_on_restart() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var marks := main.view.get_node("GroundControls") as GroundControls
	assert_true(marks.visible)
	assert_true(main.view.stage.floor_material.get_shader_parameter(&"carved"))
	Input.action_press(&"map")
	await e.frames(2)
	assert_true(main._hud.minimap.full_map_showing())
	assert_false(main.view.stage.floor_material.get_shader_parameter(&"carved"))
	marks.refresh()
	assert_false(main.view.stage.floor_material.get_shader_parameter(&"carved"))
	Input.action_release(&"map")
	await e.frames(2)
	assert_true(main.view.stage.floor_material.get_shader_parameter(&"carved"))
	assert_eq(marks.attack, &"primary")
	assert_eq(marks.keys.slice(0, 4), PackedStringArray(["W", "A", "S", "D"]))
	assert_eq(marks.keys[-2], OS.get_keycode_string(KEY_SPACE))
	assert_eq(marks.keys[-1], AbilitySquares.glyph_text(&"primary", false))
	assert_false(main.hints.showing())
	e.joy_button(JOY_BUTTON_LEFT_STICK, true)
	await e.frames(1)
	e.joy_button(JOY_BUTTON_LEFT_STICK, false)
	await e.frames(1)
	assert_eq(marks.keys[0], tr("HINT_PAD_LEFT_STICK"))
	assert_eq(marks.keys[-2], AbilitySquares.glyph_text(&"dash", true))
	assert_eq(marks.keys[-1], AbilitySquares.glyph_text(&"primary", true))
	var start := main.driver.reader.player_pos()
	e.key(KEY_S, true)
	await e.frames(78)
	e.key(KEY_S, false)
	var walked := main.driver.reader.player_pos() - start
	assert_gt(walked.dot(GroundControls.FRONT), GroundControls.OFFSET_M, "walk across the cuts")
	assert_eq(marks.keys[-2], OS.get_keycode_string(KEY_SPACE))
	await _restart(e, main)
	assert_true((main.view.get_node("GroundControls") as GroundControls).visible)
	assert_false(main.hints.showing())


func test_vent_holds_at_the_perfect_window_until_an_actual_refund_then_only_warns() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu(&"gun")
	var reader := main.driver.reader
	var marks := main.view.get_node("GroundControls") as GroundControls
	assert_eq(marks.attack, &"shoot")
	assert_eq(marks.keys[-1], AbilitySquares.glyph_text(&"shoot", false))
	var meter := main._hud.heat_meter
	e.mouse_button(MOUSE_BUTTON_RIGHT, true)
	for i in 1150:
		if main.vent_lesson.waiting:
			break
		await e.frames(1)
	e.mouse_button(MOUSE_BUTTON_RIGHT, false)
	await e.frames(3)
	assert_true(main.vent_lesson.waiting, "the first real charge stops before the stall")
	if not main.vent_lesson.waiting:
		return
	var tick := reader.tick()
	assert_between(meter.fill(), 0.899, 0.91)
	assert_true(meter.teaching and meter.warning())
	assert_eq(main.hints.current_id(), &"vent")
	assert_string_contains(main.hints.text(), "[F]")
	await e.tap(KEY_SPACE)
	await e.frames(90)
	assert_eq(reader.tick(), tick, "a different button cannot consume the lesson")
	await e.tap(KEY_ESCAPE)
	await e.frames(2)
	assert_false(main.hints.visible)
	await e.tap(KEY_ESCAPE)
	await e.frames(2)
	assert_true(main.hints.visible)
	assert_eq(reader.tick(), tick, "resume returns to the lesson")
	var seq := reader.last_event_seq()
	e.joy_button(JOY_BUTTON_B, true)
	e.joy_button(JOY_BUTTON_B, false)
	await e.frames(4)
	assert_false(main.driver.paused)
	assert_false(meter.teaching)
	assert_eq(meter.heat(), 0.0)
	assert_eq(reader.dash_cooldown(), 0)
	assert_false(reader.is_dashing(), "the earlier dash press did not leak")
	var refunds := 0
	for ev in reader.events_since(seq):
		if ev.kind == SimEvent.Kind.DASH_REFUND:
			refunds += 1
	assert_eq(refunds, 1)
	assert_eq(main.hints.current_id(), &"dash")
	assert_string_contains(main.hints.text(), AbilitySquares.glyph_text(&"dash", true))
	assert_true(main.hint_store.seen(VentLesson.ID))
	await _restart(e, main)
	assert_true(main.hint_store.seen(VentLesson.ID))
	meter = main._hud.heat_meter
	e.mouse_button(MOUSE_BUTTON_RIGHT, true)
	var warned := false
	for i in 1150:
		await e.frames(1)
		warned = warned or meter.warning()
		if meter.stalled():
			break
	e.mouse_button(MOUSE_BUTTON_RIGHT, false)
	assert_true(warned)
	assert_true(meter.stalled(), "the second charge runs through to a normal stall")
	assert_false(main.driver.paused)
	await e.tap(KEY_ESCAPE)
	await e.frames(2)
	assert_true(await _key_to(e, main, KEY_DOWN, &"Options"))
	await e.tap(KEY_ENTER)
	await e.frames(2)
	assert_true(await _key_to(e, main, KEY_DOWN, &"TabAccessibility"))
	await e.tap(KEY_RIGHT)
	assert_true(await _key_to(e, main, KEY_DOWN, &"ResetHints"))
	await e.tap(KEY_ENTER)
	await e.frames(2)
	assert_true(main.hint_store.due(VentLesson.ID))


func test_a_hidden_boss_hint_cannot_pause_the_fight_or_spend_the_lesson() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu(&"gun")
	var w := e.world()
	var id := w.spawn_boss(
		BossLab.table_index(w, &"heart_of_the_abyss"), w.player_pos() + Vector2(7, 0)
	)
	w.heat.milli = w.heat.table.perfect_vent_milli
	main.vent_lesson.observe()
	assert_true(main.driver.reader.boss_alive())
	assert_false(main.vent_lesson.waiting)
	assert_false(main.driver.paused)
	assert_true(main.hint_store.due(VentLesson.ID))
	w.actors.dead[w.actors.index_of(id)] = 1
	main.vent_lesson.observe()
	assert_true(
		main.vent_lesson.waiting, "the first eligible charge after combat still teaches Vent"
	)
	assert_true(main.driver.paused)


func test_show_hints_off_shows_none() -> void:
	var profile := ProfileStore.new("")
	profile.section("settings")["hints"] = "off"
	var e := E2e.new(self)
	var main: Main = await e.boot(profile)
	await e.start_from_menu()
	assert_false((main.view.get_node("GroundControls") as GroundControls).visible)
	assert_false(main.view.stage.floor_material.get_shader_parameter(&"carved"))
	assert_false(main.hints.showing())
	assert_eq(main.profile.section("hints")["seen"], [])
