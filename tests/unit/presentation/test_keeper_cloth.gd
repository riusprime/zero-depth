extends GutTest

const K := ActorStore.Kind
const TICK := 1.0 / 60.0
const Rigged := preload("res://src/presentation/world_view/keeper_rig.gd")


func _bearer() -> Rigged:
	var avatar := EliteAvatar.new()
	add_child_autofree(avatar)
	avatar.setup(K.STANDARD_BEARER)
	avatar.set_process(false)
	return avatar.posing.rig


func _healer() -> Rigged:
	var avatar := HordeAvatar.new()
	add_child_autofree(avatar)
	avatar.setup(K.MENDER)
	avatar.set_process(false)
	return avatar._rig


func test_bearer_keeps_the_pole_planted_while_the_standard_catches_the_air() -> void:
	var rig := _bearer()
	var hem := AABB()
	var cape := AABB()
	for tick in ElitePatterns.GUARD_TICKS:
		rig.sample(&"hold", tick, TICK, 1.4)
		var base := rig.socket(&"PoleBase")
		assert_almost_eq(base, Vector3(EliteAvatar.POLE_FORWARD, 0, 0), Vector3.ONE * .006)
		if tick == 0:
			hem = AABB(rig.socket(&"BannerHemC"), Vector3.ZERO)
			cape = AABB(rig.socket(&"CapeC4"), Vector3.ZERO)
		hem = hem.expand(rig.socket(&"BannerHemC"))
		cape = cape.expand(rig.socket(&"CapeC4"))
	assert_gt(hem.size.length(), .3)
	assert_gt(cape.size.length(), .03)


func test_the_banner_settles_after_the_pole_hits_the_floor() -> void:
	var rig := _bearer()
	rig.sample(&"plant", 58.0, 0.0)
	rig.sample(&"plant", 59.0, TICK)
	var last := rig.socket(&"BannerHemC")
	var travel := 0.0
	for tick in 16:
		rig.sample(&"hold", tick, TICK)
		var now := rig.socket(&"BannerHemC")
		assert_lt(now.distance_to(last), .13, "no jump when the pole stops")
		travel += now.distance_to(last)
		last = now
		assert_almost_eq(
			rig.socket(&"PoleBase"), Vector3(EliteAvatar.POLE_FORWARD, 0, 0), Vector3.ONE * .006
		)
	assert_gt(travel, .25, "the hem continues to move after contact")


func test_the_first_heading_is_not_a_turn_and_reusing_an_actor_clears_inertia() -> void:
	var original := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false
	for rig: Rigged in [_bearer(), _healer()]:
		var part := &"RobeC3" if rig.skeleton.find_bone(&"RobeC3") >= 0 else &"CapeC4"
		rig.sample(&"walk", 17.0, 0.0, 0.0)
		var rest := rig.socket(part)
		rig.reset()
		rig.sample(&"walk", 17.0, TICK, 2.4)
		assert_almost_eq(rig._drag, 0.0, .0001, "spawned facing left")
		rig.sample(&"walk", 17.0, TICK, 1.6)
		assert_gt(rig._drag, 0.0)
		for tick in 9:
			rig.sample(&"walk", 17.0, TICK, 1.6)
		var displaced := rig.socket(part).distance_to(rest)
		assert_gt(displaced, .0003, "the hem still trails a stopped turn")
		for tick in 56:
			rig.sample(&"walk", 17.0, TICK, 1.6)
		assert_almost_eq(rig.socket(part), rest, Vector3.ONE * .0001)
		rig.sample(&"walk", 17.0, TICK, -1.6)
		rig.reset()
		rig.sample(&"walk", 17.0, TICK, -1.6)
		assert_almost_eq(rig._drag, 0.0, .0001, "a pooled actor has no prior bearing")
	ViewPrefs.reduced_motion = original


func test_starting_and_stopping_while_healing_keeps_the_pulse_but_blends_the_robe() -> void:
	var rig := _healer()
	rig.sample(&"heal_walk", 19, 0.0)
	rig.sample(&"heal", 20, TICK)
	assert_almost_eq(rig.at, 20.0, .001)
	assert_gt(rig._blend, 0.0)
	for frame in range(21, 31):
		rig.sample(&"heal", frame, TICK)
	assert_almost_eq(rig.at, 0.0, .001)
	assert_almost_eq(rig._blend, 0.0, .0001)
	rig.sample(&"heal_walk", 1.0, 0.0)
	assert_eq(rig._blend, 0.0, "an instant sample can restore an exact pose")
