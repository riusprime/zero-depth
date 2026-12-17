extends GutTest
## Visual rigs only. These tests never register a build or change combat.

const Crescent := preload("res://src/presentation/world_view/summoner_avatar.gd")
const Pincer := preload("res://src/presentation/world_view/engineer_avatar.gd")
const DT := 1.0 / 60.0

var _calm: bool


func before_each() -> void:
	_calm = ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false


func after_each() -> void:
	ViewPrefs.reduced_motion = _calm


func _mount(model: PlayerAvatar) -> void:
	add_child_autofree(model)
	model.setup()
	model.set_process(false)
	model.advance(DT)


func test_crescent_opens_the_mantle_and_gathers_the_two_stones() -> void:
	var hero := Crescent.new()
	_mount(hero)
	var width := hero.cloak.get_aabb().size.z
	var y := hero.moon.position.y
	hero.play_flourish()
	for i in 57:
		hero.advance(DT)
	assert_gt(hero.cloak.get_aabb().size.z, width + 0.15)
	assert_gt(hero.moon.position.y, y + 0.055)
	assert_gt(hero.stone.position.y, hero.moon.position.y + 0.32)
	assert_true(hero.torso.get_node("Echo0").visible and hero.torso.get_node("Echo1").visible)
	for i in 105:
		hero.advance(DT)
	assert_false(hero.torso.get_node("Echo0").visible or hero.torso.get_node("Echo1").visible)
	assert_almost_eq(hero.cloak.get_aabb().size.z, width, 0.024)
	assert_almost_eq(hero.moon.position.y, y, 0.025)


func test_pincer_reaches_and_turns_each_tool_without_stretching_either_link() -> void:
	var hero := Pincer.new()
	_mount(hero)
	var rest := hero.wrists[0].global_position
	var reached := false
	var turned := false
	hero.play_flourish()
	for frame in 154:
		hero.advance(DT)
		for i in 2:
			var a := hero.sockets[i].global_position
			var b := hero.elbows[i].global_position
			var c := hero.wrists[i].global_position
			assert_almost_eq(a.distance_to(b), Pincer.LINK * hero.scale.x, 0.0001)
			assert_almost_eq(b.distance_to(c), Pincer.FORE * hero.scale.x, 0.0001)
			assert_gt(absf(c.z), 0.21)
		reached = reached or hero.wrists[0].global_position.distance_to(rest) > 0.135
		turned = turned or absf(hero.wrists[1].rotation.y) > 0.97
	assert_true(reached and turned)
	assert_lt(hero.wrists[0].global_position.distance_to(rest), 0.045)


func test_dash_streams_and_then_releases_both_coats() -> void:
	for model: PlayerAvatar in [Crescent.new(), Pincer.new()]:
		_mount(model)
		var state := {
			"tick": 0,
			"pos": Vector2.ZERO,
			"aim": 0,
			"dead": false,
			"swing_t": 0,
			"combo": 0,
			"dashing": false
		}
		model.apply_state(state)
		for tick in range(1, 9):
			state.tick = tick
			state.pos = Vector2(0.39 * tick, 0)
			state.dashing = true
			model.apply_state(state)
			model.advance(DT)
		assert_gt(model.cloak_offset(), 0.05)
		for tick in range(9, 161):
			state.tick = tick
			state.dashing = false
			model.apply_state(state)
			model.advance(DT)
		assert_lt(model.cloak_offset(), 0.025)
		assert_eq(model.cloak.mesh.get_surface_count(), 1)
		assert_true(model.cloak.get_aabb().is_finite())


func test_reduced_motion_holds_the_stone_steady_and_limits_the_ratchet() -> void:
	ViewPrefs.reduced_motion = true
	var hero := Crescent.new()
	var smith := Pincer.new()
	_mount(hero)
	_mount(smith)
	var rest := hero.stone.position
	for i in 60:
		hero.advance(DT)
	assert_eq(hero.stone.position, rest)
	hero.play_flourish()
	smith.play_flourish()
	for i in 60:
		hero.advance(DT)
		smith.advance(DT)
	assert_false(hero.torso.get_node("Echo0").visible)
	assert_lt(absf(smith.wrists[0].rotation.y), 0.6)
