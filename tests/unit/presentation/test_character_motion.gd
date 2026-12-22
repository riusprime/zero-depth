extends GutTest
## Rendering exercises for the hand-built rigs. No actor is registered or moved.
const Pet := preload("res://src/app/character_trial/menagerie.gd")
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
				assert_true(rig.shell.visible)
				rig.pose(unit, 27, 0.93)
				assert_gt(rig.shell.position.y, 2.4)
				unit.landing = -1
				rig.pose(unit, 39, 0.93)
				assert_false(rig.shell.visible)
			Rig.FORM.SAW:
				assert_true(
					rig.carrier.global_position.is_equal_approx(SimPlane.to_3d(unit.finish, 0.432))
				)
			Rig.FORM.ROVER:
				assert_gt(absf(rig.wheels[0].rotation.z), 0.97)
			Rig.FORM.MINE:
				rig.pose(unit, 59, 0.93)
				assert_gt(rig.carrier.position.y, rest.origin.y)
			Rig.FORM.PRISM:
				assert_gt(rig.axle.position.y, 0.08)
			_:
				assert_lt(rig.carrier.position.y, rest.origin.y)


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
