extends GutTest
## Fire a skill or a Ring at a crack using its trigger. Dash through it with the right bumper.

const SEED := 40  # test_e2e_cracked_wall's


func after_each() -> void:
	E2e.center_sticks()


func _grant(e: E2e, main: Main, id: StringName) -> void:
	var w := e.world()
	var guard := 0
	while (
		(main.driver.debug.mod_choice < 0 or w.item_tables[main.driver.debug.mod_choice].id != id)
		and guard < 160
	):
		await e.click_dev("NextMod")
		guard += 1
	assert_gte(main.driver.debug.mod_choice, 0)
	assert_eq(w.item_tables[main.driver.debug.mod_choice].id, id, "the requested card is selected")
	await e.click_dev("GrantMod")
	await e.frames(3)


func _break_with_rb(build: StringName, from_m: float, card := &"") -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot(null, null, SEED)
	await e.start_from_menu(build)
	var w := e.world()
	assert_true(w.breakables != null and w.breakables.has_crack(), "this floor has a cracked wall")
	if w.breakables == null or not w.breakables.has_crack():
		return
	var f := w.floor_layout
	var b := w.breakables
	var view := main.view.breakables
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	if card != &"":
		var original := Modifiers.skill(w).form
		await _grant(e, main, card)
		assert_eq(Modifiers.bolt(w).form, AttackSpec.Form.RING, "Ring reshapes the primary shot")
		assert_eq(Modifiers.skill(w).form, original, "Scatter Blast stays the secondary attack")
	await e.tap(KEY_QUOTELEFT)
	var goal := CrackLab.before_wall(w, from_m)
	var to_wall := (f.door_centers[f.crack_door] - goal).normalized()
	assert_true(await e.walk_to(goal, 0.5))
	e.stick_toward(to_wall)
	await e.frames(3)
	e.stick_toward(Vector2.ZERO)
	var trigger := JOY_AXIS_TRIGGER_LEFT if card == &"" else JOY_AXIS_TRIGGER_RIGHT
	e.joy_axis(trigger, 1.0)
	await e.frames(2)
	e.joy_axis(trigger, 0.0)
	if card != &"":
		assert_gt(w.ab.ring_pos.size(), 0, "the controller fired a real travelling Ring")
	await e.frames(45)
	assert_eq(b.crack_broken, 0, "attacks leave the secret closed")
	assert_false(view.revealed)
	assert_true(await e.walk_to(CrackLab.before_wall(w, 1.35), 0.46))
	e.stick_toward(to_wall)
	await e.frames(3)
	e.joy_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await e.frames(2)
	e.joy_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	e.stick_toward(Vector2.ZERO)
	await e.frames(42)
	assert_eq(b.crack_broken, 1, "one inward dash by %s" % build)
	assert_true(view.revealed)
	gut.p("CRACK_PAD_E2E| build=%s seed=%d dashes=1" % [build, SEED])


func test_gun_dash_after_scatter_blast() -> void:
	await _break_with_rb(&"gun", 1.4)


func test_blade_dash_after_lunge_cleave() -> void:
	await _break_with_rb(&"blade", 1.4)


func test_gun_dash_after_a_ring_shot() -> void:
	await _break_with_rb(&"gun", 4.0, &"gun_ring")
