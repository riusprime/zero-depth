extends GutTest

const K := ActorStore.Kind


func test_clicking_a_live_flag_aims_at_its_hit_volume_without_moving_the_world_target() -> void:
	InputDefaults.apply()
	var w := CombatLab.world()
	var a := w.actors
	a.set_pos(0, Vector2(5, 0))
	var id := Elites.spawn(w, K.STANDARD_BEARER, Vector2.ZERO, Elites.Source.DEV)
	w.add_enemy(K.CHARGER, Vector2(0, -3))
	a.cd[1] = 0
	a.cd[2] = 5000
	var reader := WorldReader.new(w)
	var views := ActorViews.new()
	add_child_autofree(views)
	views.sync(reader)
	for tick in 155:
		w.step(InputFrame.new())
		views.sync(reader)
		views._process(1.0 / 60.0)
		if ElitePatterns.planted(a, 1):
			break
	assert_true(ElitePatterns.planted(a, 1))
	var rig := IsoRig.new()
	add_child_autofree(rig)
	rig.snap_to(SimPlane.to_3d(a.pos(1)))
	var assist := AimAssist.make(null, null)
	var controls := PlayerInput.new(rig, reader, assist)
	controls.actors = views
	autofree(controls)
	var avatar := views.actor_node(id).get_meta(&"enemy_avatar") as EliteAvatar
	var original := w.state_hash()
	var skin := avatar.posing.rig
	for side: StringName in [&"BannerA3", &"BannerC3"]:
		var local := skin.socket(side).lerp(skin.socket(&"BannerB3"), .3)
		var point := avatar.body.to_global(local)
		var mouse := InputEventMouseMotion.new()
		mouse.position = rig.camera.unproject_position(point)
		controls._input(mouse)
		var ground: Vector2 = controls.mouse_world(mouse.position) - w.player_pos()
		var aim := controls.sample()
		var expected := a.pos(1) - a.pos(0)
		assert_gt(absf(ground.angle_to(expected)), deg_to_rad(12), "above the normal cone")
		assert_almost_eq(controls.raw_aim(), ground, Vector2.ONE * .001)
		assert_almost_eq(aim[2], ground.length(), .001)
		assert_almost_eq(aim[1].angle_to(expected), 0.0, .001, "the flag is clickable")
		assert_almost_eq(aim[1].length(), ground.length(), .001)
		controls.order_reach = func(): return 10.0
		assert_eq(controls.sample()[1], assist.assisted(ground, reader), "keep ground orders")
		controls.order_reach = Callable()
		assist._def.strength_percent = 0
		assert_eq(controls.sample()[1], ground, "respect disabled assist")
		assist._def.strength_percent = 10
	assert_eq(w.state_hash(), original)
	var off := InputEventMouseMotion.new()
	off.position = rig.camera.unproject_position(Vector3(-2, 2.4, 1.8))
	controls._input(off)
	var sample := controls.sample()
	assert_eq(sample[1], assist.assisted(controls.raw_aim(), reader), "off cloth")
	off.position = rig.camera.unproject_position(avatar.body.to_global(skin.socket(&"BannerB3")))
	controls._input(off)
	a.lock_len[1] = -1
	sample = controls.sample()
	assert_eq(sample[1], assist.assisted(controls.raw_aim(), reader), "the banner has shattered")
