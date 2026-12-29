extends GutTest
## v0.9.5 FC3 (FORM_COMBOS.md V4) through the real game (main.tscn, input by Input.parse_input_event only): a Gun run
## takes the Void at an altar (E and the pick panel) and Homing with the dev panel's Grant (real clicks), then holds the
## shoot button with the mouse on a clear line. Four standing dummies sit in a group 3 m to the side of that line, well
## outside a plain void's 1.0 m aura (and its pull leaves them outside it): the homing void drifts toward the group and
## damages all four.

const W := preload("res://tests/support/mx4_world.gd")
const VoidE2e := preload("res://tests/e2e/test_e2e_void.gd")


func after_each() -> void:
	Input.action_release(&"shoot")
	for a in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(a)


## Takes card `id` at the nearest altar (its offer forced: TEST HELPER). True when taken.
func _take_at_altar(e: E2e, main: Main, id: StringName, others: Array) -> bool:
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	var i := E2e.nearest_reward(w, RewardStore.Kind.ALTAR)
	assert_gte(i, 0, "an altar on the floor")
	if i < 0:
		return false
	var offer := PackedInt32Array([W.item(w, id)])
	for o: StringName in others:
		offer.append(W.item(w, o))
	w.rewards.set_offer(i, offer)
	assert_true(await e.walk_to(w.rewards.pos(i), w.reward_table.interact_radius_m * 0.6))
	await e.tap(KEY_E)
	await e.frames(2)
	var panel := hud.pick_panel()
	assert_true(panel.is_open(), "E opened the altar")
	for k in 240:
		if panel.deal.done():
			break
		await e.frames(1)
	await e.tap(KEY_1)
	await e.tap(KEY_ENTER)
	await e.frames(70)
	return w.items_owned.has(W.item(w, id))


func _grant(e: E2e, main: Main, w: World, id: StringName) -> void:
	var k := W.item(w, id)
	var guard := 0
	while main.driver.debug.mod_choice != k and guard < 300:
		await e.click_dev("NextMod")
		guard += 1
	await e.click_dev("GrantMod")
	await e.frames(3)


func test_a_homing_void_drifts_to_a_group_off_the_aim_and_damages_it() -> void:
	var e := E2e.new(self)
	# Legacy Gun Void owners retain the form even before their first Heart clear.
	var profile := ProfileStore.new("")
	profile.section("progress")["portal"] = true
	assert_false(MetaProgress.heart_cleared(profile))
	var main: Main = await e.boot(profile, null, VoidE2e.VOID_SEED)
	await e.start_from_menu(&"gun")
	var w := e.world()
	assert_true(ItemPool.usable(w, W.item(w, &"gun_void")))
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	await e.frames(2)
	assert_true(await _take_at_altar(e, main, &"gun_void", [&"gun_twin"]), "took the Void")
	# TEST HELPER (labelled): the dev panel's Grant, by real clicks, takes Homing.
	await e.tap(KEY_QUOTELEFT)
	await e.frames(2)
	await _grant(e, main, w, &"gun_homing")
	await e.tap(KEY_QUOTELEFT)
	await e.frames(2)
	assert_true(w.items_owned.has(W.item(w, &"gun_homing")), "Homing is in the wand")
	assert_true(VoidMods.mask(Modifiers.bolt(w)) & VoidMods.HOMING != 0, "the void reads Homing")
	# TEST HELPER (labelled): the floor's own enemies are cleared (they would shove the hero and feed the pull).
	for i in range(1, w.actors.size()):
		if w.actors.teams[i] == ActorStore.TEAM_ENEMY:
			w.actors.dead[i] = 1
	var dir := VoidE2e.void_lane(w, true)
	assert_ne(dir, Vector2.ZERO, "the straight shot and its turn have room")
	if dir == Vector2.ZERO:
		return
	var hero := w.player_pos()
	var side := dir.orthogonal()
	var far := hero + dir * 6.0
	var centre := hero + dir * 5.0 + side * 3.0
	w.dummy_speed = 0.0
	var group: Array[int] = []
	for off: Vector2 in [Vector2(0, 0), Vector2(0.6, 0), Vector2(0, 0.6), Vector2(0.6, 0.6)]:
		group.append(w.add_dummy(centre + dir * off.x + side * off.y, 0.35, 5000))
	var cam := main.view.rig.camera
	var drawn := 0
	await VoidE2e.fire_at(e, cam.unproject_position(SimPlane.to_3d(far, SimPlane.CORE_HEIGHT)))
	for k in 150:
		await e.frames(1)
		if k == 5:
			assert_gt(Kin.dir(w.aim_angle).dot(dir), 0.99, "aim follows the real mouse position")
		drawn = maxi(drawn, main.view.voids.voids)
	e.mouse_button(MOUSE_BUTTON_RIGHT, false)
	var a := w.actors
	var hurt := []
	for id: int in group:
		var j := a.index_of(id)
		hurt.append(j >= 0 and a.hp[j] < a.max_hp[j])
	gut.p("FC3 e2e: the four dummies hurt %s, voids drawn at most %d" % [hurt, drawn])
	for h: bool in hurt:
		assert_true(h, "a dummy of the group off the aim was damaged by the homing void")
	assert_gt(drawn, 0, "the void is drawn in flight")
