extends GutTest
## Rendering exercises for the hand-built rigs. No actor is registered or moved.
const Trial := preload("res://src/app/character_trial/world.gd")
const Bursts := preload("res://src/app/character_trial/spirit_bursts.gd")
const Decoy := preload("res://src/app/character_trial/decoy.gd")
const Pet := preload("res://src/app/character_trial/menagerie.gd")
const RigView := preload("res://src/app/character_trial/machines.gd")
const Rig := preload("res://src/app/character_trial/machine_rig.gd")
const Moon := preload("res://src/presentation/world_view/summoner_avatar.gd")
const Smith := preload("res://src/presentation/world_view/engineer_avatar.gd")
var _calm: bool
var _density: String


func before_each() -> void:
	_calm = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"


func after_each() -> void:
	ViewPrefs.reduced_motion = _calm
	ViewPrefs.effects_density = _density


func _pet(kind: int) -> Pet:
	var pet := Pet.new()
	add_child_autofree(pet)
	pet.build(kind, 0)
	return pet


func test_grounded_summons_keep_paws_planted_while_breathing() -> void:
	for kind in [Pet.FOX, Pet.Kind.RAM, Pet.Kind.WOLF, Pet.Kind.CAT, Pet.Kind.SENTINEL]:
		var pet := _pet(kind)
		assert_eq(pet.paws.size(), 2 if kind == Pet.Kind.SENTINEL else 4)
		for tick in range(0, 42, 3):
			pet.pose(Vector2.ZERO, 0, tick, -100, 1.0)
			for paw in pet.paws:
				assert_almost_eq(paw.global_position.y, 0.063, 0.004)
		var before := pet.head.rotation.z
		pet.pose(Vector2.ZERO, 0, 40, 36, 1.0)
		assert_lt(pet.head.rotation.z, before - 0.1)


func test_travel_drives_foot_contact_and_repeated_sync_does_not_advance_the_pose() -> void:
	var pet := _pet(Pet.Kind.WOLF)
	for tick in 32:
		pet.pose(Vector2.RIGHT * tick * Pet.STRIDE / 30.0, 2048, tick, -100, 1.0)
	var planted := pet.paws[0].global_position
	for tick in range(32, 42):
		pet.pose(Vector2.RIGHT * tick * Pet.STRIDE / 30.0, 2048, tick, -100, 1.0)
	assert_lt(planted.distance_to(pet.paws[0].global_position), 0.015)
	assert_gt(pet.basis.x.x, 0.99)
	var held := pet.paws[1].global_transform
	pet.pose(Vector2.RIGHT * 41 * Pet.STRIDE / 30.0, 2048, 41, -100, 1.0)
	assert_true(held.is_equal_approx(pet.paws[1].global_transform))
	pet.pose(Vector2(15, 9), 2048, 42, -100, 1.0)
	assert_eq(pet.position, SimPlane.to_3d(Vector2(15, 9)))
	assert_lt(pet.basis.x.x, -0.99)


func test_only_fliers_hover_and_their_appendages_respect_reduced_motion() -> void:
	for kind in [Pet.Kind.MOTH, Pet.Kind.SHADE]:
		var pet := _pet(kind)
		pet.pose(Vector2.ZERO, 0, 0, -100, 1.0)
		var rest := pet.wings[0].transform
		pet.pose(Vector2.ZERO, 0, 6, -100, 1.0)
		assert_gt(pet.body.position.y, 0.75)
		assert_false(pet.wings[0].transform.is_equal_approx(rest))
		ViewPrefs.reduced_motion = true
		pet.pose(Vector2.ZERO, 0, 9, -100, 1.0)
		rest = pet.wings[0].transform
		pet.pose(Vector2.ZERO, 0, 19, -100, 1.0)
		assert_true(pet.wings[0].transform.is_equal_approx(rest))
		ViewPrefs.reduced_motion = false


func test_wardens_follow_the_two_live_fronts_and_drop_expired_bites() -> void:
	var repo := ContentRepository.load_all()
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"ruins")
	var w: Trial = PlaygroundScenario.build(repo, &"gun", biome, Vector2i(2, 2), false, Trial)
	w.prepare(Trial.Kit.CRESCENT, false)
	w.hunt.configure(Trial.Hunt.Form.WARDENS, [], w.player_pos())
	var hero := Moon.new()
	add_child_autofree(hero)
	hero.setup()
	var view := RigView.new()
	add_child_autofree(view)
	view.build(w, hero, false)
	for i in 2:
		var s := w.hunt.pair[i]
		s.posted = true
		s.pos = w.player_pos() + Vector2.RIGHT * (2 * i - 1)
		s.anchor = s.pos
		s.ripple = 1.1 + 0.6 * i
	w.flash(w.player_pos(), 0.5, &"bite")
	w.tick += 3
	var stamp := w.state_hash()
	for redraw in 2:
		view.sync()
		var pool := view._bursts.waves
		assert_eq(pool.visible_instance_count, 2)
		assert_eq(view._bursts.cuts.visible_instance_count, 1)
		for i in 2:
			var s := w.hunt.pair[i]
			assert_almost_eq(view._items[i].position.x, s.anchor.x, 0.001)
			# The dummy rendering server discards all MultiMesh transforms on write.
			if RenderingServer.get_rendering_device() != null:
				var front := pool.get_instance_transform(i)
				assert_almost_eq(front.basis.x.length(), s.ripple, 0.001)
				assert_almost_eq(front.origin.x, s.anchor.x, 0.001)
			assert_true(view._items[i].is_physics_interpolated())
		assert_eq(w.state_hash(), stamp)
	w.tick += 13
	w.hunt.pair[0].ripple = 0.0
	view.sync()
	assert_eq(view._bursts.waves.visible_instance_count, 1)
	assert_eq(view._bursts.cuts.visible_instance_count, 0)
	if RenderingServer.get_rendering_device() != null:
		var remaining := view._bursts.waves.get_instance_transform(0)
		assert_almost_eq(remaining.origin.x, w.hunt.pair[1].pos.x, 0.001)


func test_guardian_uses_one_spark_per_cast_and_a_still_outline_for_reduced_motion() -> void:
	var bursts := Bursts.new()
	add_child_autofree(bursts)
	var pack: PackFx = add_child_autofree(PackFx.new())
	var fx := {"style": &"guardian", "at": 3, "r": 3.5}
	for tick in [5, 5, 6]:
		bursts.begin(tick)
		bursts.hit(fx, Vector3.ZERO, (tick - 3) / 24.0, pack)
		assert_eq(bursts.waves.visible_instance_count, 2)
		assert_eq(bursts.sparks.visible_instance_count, 1)
	assert_eq(pack.spawned, 1)
	ViewPrefs.reduced_motion = true
	var still := Transform3D.IDENTITY
	for tick in [7, 8]:
		bursts.begin(tick)
		bursts.hit(fx, Vector3.ZERO, (tick - 3) / 24.0, pack)
		assert_eq(bursts.waves.visible_instance_count, 1)
		assert_eq(bursts.sparks.visible_instance_count, 0)
		if RenderingServer.get_rendering_device() != null:
			var tf := bursts.waves.get_instance_transform(0)
			assert_almost_eq(tf.basis.x.length(), 3.5, 0.001)
			if tick == 7:
				still = tf
			else:
				assert_true(still.is_equal_approx(tf))
	assert_eq(pack.spawned, 1)
	bursts.begin(28)
	assert_eq(bursts.waves.visible_instance_count, 0)
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "low"
	bursts.begin(30)
	bursts.front(Vector3.ZERO, 2.0, Bursts.ICE)
	assert_eq(bursts.waves.visible_instance_count, 1)
	assert_eq(bursts.sparks.visible_instance_count, 0)


func test_each_machine_follows_its_device_and_reacts_on_the_correct_tick() -> void:
	for kind in 7:
		var rig := Rig.new()
		add_child_autofree(rig)
		rig.build(kind)
		var unit := Rig.Device.new(Vector2(1.0, -0.5))
		unit.finish = unit.pos + Vector2.RIGHT * 3
		unit.end = unit.finish
		unit.next = 60
		for tick in 15:
			rig.pose(unit, tick, 0.93)
		assert_eq(rig.position, SimPlane.to_3d(unit.pos))
		var rest := rig.carrier.transform
		unit.fired = 15
		unit.landing = 39
		unit.pos += Vector2.RIGHT * 0.19
		rig.pose(unit, 15, 0.93)
		assert_eq(rig.position, SimPlane.to_3d(unit.pos))
		match kind:
			Rig.FORM.MORTAR:
				assert_false(rig.shell.visible, "mark the target before firing")
				rig.pose(unit, 19, 0.93)
				assert_true(rig.shell.visible)
				rig.pose(unit, 27, 0.93)
				assert_gt(rig.shell.position.y, 2.4)
				rig.pose(unit, 39, 0.93, 0.65)
				var target := SimPlane.to_3d(unit.finish, 0.65)
				assert_true(rig.shell.global_position.is_equal_approx(target))
				unit.landing = -1
				rig.pose(unit, 39, 0.93)
				assert_false(rig.shell.visible)
			Rig.FORM.SAW:
				assert_true(
					rig.carrier.global_position.is_equal_approx(SimPlane.to_3d(unit.finish, 0.432))
				)
			Rig.FORM.ROVER:
				assert_almost_eq(rig.axle.rotation.x, 0.19 / 0.39 + 15 * 0.013, 0.001)
				assert_eq(
					(rig.axle as MeshInstance3D).mesh.resource_path,
					"res://assets/models/summons/seeker.res"
				)
			Rig.FORM.MINE:
				rig.pose(unit, 59, 0.93)
				assert_gt(rig.carrier.position.y, rest.origin.y)
			Rig.FORM.PRISM:
				assert_gt(rig.axle.position.y, 0.08)
			_:
				assert_lt(rig.carrier.position.y, rest.origin.y)


func test_each_mortar_or_drone_site_lights_once_even_when_frames_repeat() -> void:
	var view := RigView.new()
	add_child_autofree(view)
	var w := RigView.Trial.new(5, PlayerTable.starting_values())
	view.world = w
	view._pack_fx = add_child_autofree(PackFx.new())
	w.flash(Vector2.ZERO, 2.0, &"mortar")
	w.flash(Vector2.RIGHT * 0.1, 2.0, &"mortar")
	w.flash(Vector2.DOWN * 3.0, 1.0, &"drone_blast")
	w.tick += 1
	view._one_shots()
	view._one_shots()
	assert_eq(view._pack_fx.live_count(&"explosion"), 2)
	w.flash(Vector2.ZERO, 2.0, &"mortar_echo")
	w.tick += 1
	view._one_shots()
	assert_eq(view._pack_fx.spawned, 2)
	w.tick += 24
	w.flash(Vector2.ZERO, 2.0, &"mortar")
	w.tick += 1
	view._one_shots()
	assert_eq(view._pack_fx.spawned, 3)


func test_short_cast_settles_into_a_held_pose_then_releases() -> void:
	for hero in [Moon.new(), Smith.new()]:
		add_child_autofree(hero)
		hero.setup()
		hero.command(true, true, false)
		for tick in 32:
			hero.advance(1.0 / 60)
		assert_eq(hero.gesture, hero.FLOURISH_TIME)
		assert_eq(hero.channel, 1.0)
		if hero is Moon:
			assert_true(hero.torso.get_node("Echo0").visible)
		else:
			assert_gt(hero.wrists[0].rotation.z * -1.0, 0.10)
		hero.command(false, false, false)
		for tick in 15:
			hero.advance(1.0 / 60)
		assert_eq(hero.channel, 0.0)


func test_reduced_dash_keeps_the_wake_without_ghosts_or_duplicate_samples() -> void:
	ViewPrefs.reduced_motion = true
	var trail := DashTrail.new()
	add_child_autofree(trail)
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	trail.sync(reader)
	w.step(InputFrame.make(Vector2i(127, 0), 0, 300, 0, InputFrame.DASH))
	trail.sync(reader)
	trail.sync(reader)
	assert_eq(trail.point_count(), 2)
	assert_eq(trail.ghost_count(), 0)
	trail._process(0.016)
	assert_eq(trail.wake.mesh.get_surface_count(), 1)
	for i in 30:
		trail._process(0.016)
	assert_eq(trail.wake.mesh.get_surface_count(), 0)


func test_decoy_marks_unspent_swap_and_respects_reduced_motion() -> void:
	var decoy := Decoy.new()
	add_child_autofree(decoy)
	decoy.pose(0, false)
	assert_true(decoy.waystone.visible)
	var start := decoy.moon.global_transform
	decoy.pose(18, false)
	assert_false(decoy.moon.global_transform.is_equal_approx(start))
	var moving := decoy.moon.global_transform
	decoy.pose(18, true)
	assert_false(decoy.waystone.visible)
	assert_true(decoy.moon.global_transform.is_equal_approx(moving))
	ViewPrefs.reduced_motion = true
	decoy.pose(24, false)
	assert_true(decoy.waystone.visible)
	var still := decoy.waystone.global_transform
	decoy.pose(90, false)
	assert_true(decoy.waystone.global_transform.is_equal_approx(still))
	decoy.pose(90, false, 0.45)
	assert_almost_eq(decoy.waystone.global_position.y, still.origin.y + 0.45, 0.001)


func test_stampede_uses_four_independently_weighted_hooves() -> void:
	var fixtures := RigView.new()
	add_child_autofree(fixtures)
	var pet := fixtures._spirit(Pet.Kind.RAM, 0)
	var ram := pet.find_child("Ram", true, false) as MeshInstance3D
	assert_not_null(ram)
	if not ram:
		return
	var skeleton := ram.get_node(ram.skeleton) as Skeleton3D
	assert_almost_eq(skeleton.scale.x, 0.85, 0.001)
	assert_eq(skeleton.get_bone_count(), 6)
	assert_eq(ram.skin.get_bind_count(), 6)
	var data := ram.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var weighted := {}
	for i in bones.size():
		if weights[i] > 0.9:
			weighted[bones[i]] = true
	assert_eq(weighted.size(), 6)
	for tick in 9:
		pet.pose(Vector2.RIGHT * tick * 0.04, 0, tick, -30, 1.0)
	for i in range(2, 6):
		assert_gt(skeleton.get_bone_pose(i).origin.length(), 0.005)
	assert_ne(skeleton.get_bone_pose(4), skeleton.get_bone_pose(5))


func test_sentry_tracks_without_turning_its_feet() -> void:
	var rig := Rig.new()
	add_child_autofree(rig)
	rig.build(Rig.Gear.BASE)
	var unit := Rig.Device.new(Vector2.ZERO)
	unit.finish = Vector2.RIGHT
	rig.pose(unit, 0, 1.0)
	rig.pose(unit, 14, 1.0)
	var feet := rig.get_node("SentryFeet") as MeshInstance3D
	var material := feet.material_override as StandardMaterial3D
	assert_almost_eq(material.albedo_color.srgb_to_linear().r, 1.15, 0.001)
	var planted := feet.global_transform
	var aim := rig.carrier.rotation.y
	unit.finish = Vector2.DOWN
	unit.fired = 15
	rig.pose(unit, 15, 1.0)
	assert_eq(feet.global_transform, planted)
	assert_gt(absf(angle_difference(aim, rig.carrier.rotation.y)), 1.5)
	assert_lt(rig.axle.position.x, 0.0)
	rig.pose(unit, 30, 1.0)
	assert_almost_eq(rig.carrier.position.y, 0.77, 0.001)


func test_painted_spirits_are_bound_and_settle_in_reduced_motion() -> void:
	var fixtures := RigView.new()
	add_child_autofree(fixtures)
	for kind: int in RigView.Painted.MODELS:
		var pet := fixtures._spirit(kind, 0)
		var rig := pet.body as Skeleton3D
		assert_not_null(rig)
		var part := rig.get_child(0) as MeshInstance3D
		assert_eq(part.skin.get_bind_count(), rig.get_bone_count())
		var arrays := part.mesh.surface_get_arrays(0)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		assert_eq(bones.size(), 4 * arrays[Mesh.ARRAY_VERTEX].size())
		for bone in bones:
			if bone < 0 or bone >= rig.get_bone_count():
				fail_test("Invalid bone index")
				break
		ViewPrefs.reduced_motion = false
		for i in 12:
			pet.pose(Vector2.RIGHT * i * 0.05, 0, i, 6, 1.0)
		var last := rig.get_bone_count() - 1
		var active := rig.get_bone_pose(last)
		ViewPrefs.reduced_motion = true
		pet.pose(Vector2.RIGHT, 0, 12, 12, 1.0)
		var still := rig.get_bone_pose(last)
		assert_ne(active, still)
		pet.pose(Vector2.RIGHT, 0, 14, 12, 1.0)
		assert_eq(still, rig.get_bone_pose(last))


func test_both_warden_fists_lift_together_and_plant_on_the_shockwave() -> void:
	var pet := RigView.Painted.new()
	add_child_autofree(pet)
	pet.build(Pet.Kind.SENTINEL, 0)
	var rig := pet.body as Skeleton3D
	pet.windup(7, 48)
	pet.pose(Vector2.ZERO, 0, 48, -100, 1.0)
	var up: Array[Vector3] = []
	for i in 2:
		var hand := Vector3(0.23, 0.0, 0.29 if i == 0 else -0.29)
		up.append(rig.get_bone_pose(3 + i) * hand)
		assert_gt(up[i].y, 0.68)
	pet.windup(55, 0)
	pet.pose(Vector2.ZERO, 0, 55, -100, 1.0)
	for i in 2:
		var hand := Vector3(0.23, 0.0, 0.29 if i == 0 else -0.29)
		assert_almost_eq((rig.get_bone_pose(3 + i) * hand).y, 0.0, 0.001)


func test_moonwheel_keeps_its_heading_and_flexes_the_wing_tips() -> void:
	var pet := RigView.Painted.new()
	add_child_autofree(pet)
	pet.build(Pet.Kind.MOTH, 0)
	var rig := pet.body as Skeleton3D
	var low := INF
	var high := -INF
	for tick in 74:
		pet.pose(Vector2.RIGHT.rotated(tick * TAU / 74) * 1.5, 0, tick, -100, 1.0)
		var y: float = (rig.get_bone_pose(3) * Vector3(0, 0.24, 0.47)).y
		low = minf(low, y)
		high = maxf(high, y)
		assert_almost_eq(pet.rotation.y, 0.0, 0.001)
	assert_gt(high - low, 0.65)


func test_shade_hem_follows_the_hood_in_separate_folds() -> void:
	var pet := RigView.Painted.new()
	add_child_autofree(pet)
	pet.build(Pet.Kind.SHADE, 0)
	var rig := pet.body as Skeleton3D
	pet.pose(Vector2.ZERO, 0, 5, -100, 1.0)
	var sleeve := rig.get_bone_pose(1) * Vector3(0, 0.1, 0.47)
	assert_lt(sleeve.y, -0.05)
	assert_ne(rig.get_bone_pose(4), rig.get_bone_pose(7))
	var hem := rig.get_bone_pose(6)
	pet.pose(Vector2.ZERO, 0, 24, -100, 1.0)
	assert_ne(hem, rig.get_bone_pose(6))
