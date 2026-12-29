extends GutTest
## Attack at a crack with a real left trigger. Dash through it with the right bumper.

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
		await _grant(e, main, card)
		assert_eq(
			Modifiers.skill(w).form, AttackSpec.Form.RING, "the Ring makes the Blast a flying ring"
		)
	await e.tap(KEY_QUOTELEFT)
	var goal := CrackLab.before_wall(w, from_m)
	var to_wall := (f.door_centers[f.crack_door] - goal).normalized()
	assert_true(await e.walk_to(goal, 0.5))
	e.stick_toward(to_wall)
	await e.frames(3)
	e.stick_toward(Vector2.ZERO)
	e.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await e.frames(2)
	e.joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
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


func test_gun_dash_after_a_reshaped_blast() -> void:
	await _break_with_rb(&"gun", 4.0, &"gun_ring")
