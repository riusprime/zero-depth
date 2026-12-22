extends GutTest
## Rendering exercises for the hand-built rigs. No actor is registered or moved.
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
				assert_gt(absf(rig.axle.rotation.x), 0.97)
				assert_lt(rig.fins[0].position.y * rig.fins[1].position.y, 0.0)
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
