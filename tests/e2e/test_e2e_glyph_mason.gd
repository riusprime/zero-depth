extends GutTest
## Use the real hub's prewarmed portraits, then follow the chosen hero to the floor.
const Roster := preload("res://src/app/character_trial/roster.gd")
const Fixtures := preload("res://src/app/character_trial/machines.gd")
const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")


func after_each() -> void:
	E2e.center_sticks()
	for key in [&"ui_accept", &"ui_right", &"ui_left", &"interact"]:
		Input.action_release(key)


func test_keeper_rest_and_glyph_mason_deployment_from_the_real_portal() -> void:
	var profile := ProfileStore.new("")
	for id in Roster.IDS:
		Roster.grant(profile, id)
	var e := E2e.new(self)
	e.real_start = true
	var main := await e.boot(profile)
	var walk := HubWalk.new(e)
	assert_true(await walk.enter())
	assert_true(await walk.use(&"portal"))
	var picker := main.get_node_or_null("UI/BuildPicker") as BuildPicker
	assert_not_null(picker)
	if not picker:
		return
	if picker.focused_id() == &"gun":
		await e.tap(KEY_LEFT)
	assert_eq(picker.focused_id(), &"blade")
	var hero := picker.cards[1].figure.avatar as Heroes.Keeper
	assert_not_null(hero)
	if not hero:
		return
	assert_false(hero.is_processing())
	var orb := hero.get_node("Portrait") as Node3D
	assert_false(orb.visible)
	await e.tap(KEY_RIGHT)
	assert_eq(picker.focused_id(), &"gun")
	await e.frames(42)
	assert_true(orb.visible)
	assert_gt(hero.palm_centre().y, 0.53)
	await e.frames(94)
	assert_eq(picker.focused_id(), &"gun")
	assert_false(orb.visible)
	assert_lt(hero.palm_centre().y, 0.34)
	assert_eq(hero.stride.step_out, 0.0)
	await e.tap(KEY_RIGHT)
	assert_eq(picker.focused_id(), &"summoner")
	await e.tap(KEY_RIGHT)
	assert_eq(picker.focused_id(), &"engineer")
	assert_true(picker.cards[3].figure.avatar is Heroes.Engineer)
	await e.tap(KEY_ENTER)
	await e.loaded()
	await e.frames(4)
	assert_true(await e.landed())
	assert_eq(main.run.build_id, &"engineer")
	var reader := main.driver.reader
	var player := main.view.actors.actor_node(reader.actor_id(0))
	assert_true(player.get_meta(&"avatar") is Heroes.Engineer)
	var fixtures: Fixtures
	for child in main.view.get_children():
		if child is Fixtures:
			fixtures = child
	assert_not_null(fixtures)
	if not fixtures:
		return
	await e.mouse_to(
		main.view.rig.camera.unproject_position(player.global_position + Vector3.RIGHT * 2.4)
	)
	e.mouse_button(MOUSE_BUTTON_LEFT, true)
	await e.frames(3)
	e.mouse_button(MOUSE_BUTTON_LEFT, false)
	await e.frames(12)
	assert_eq(fixtures._devices.size(), 1)
	if fixtures._devices.size() == 1:
		var device := fixtures._devices[0]
		assert_eq(device.form, Fixtures.Rig.Gear.BASE)
		assert_eq(device.axle.name, &"Sentry")
		assert_same((device.axle as MeshInstance3D).mesh, Fixtures.Rig.AIM_MESH)
