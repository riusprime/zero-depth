extends GutTest
## The Crown pedestal shares the spawn footprint but has two independent
## pylon circuits. Combat warnings must remain readable across every course.
const SEED := 20261022
const CrownAltar := preload("res://src/presentation/world_view/crown_altar.gd")

var _calm := false
var _world: World
var _reader: WorldReader


func before_each() -> void:
	_calm = ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false
	_world = FinalLab.approach(FinalLab.run_state(SEED))
	CombatLab.idle(_world, 60)
	_reader = WorldReader.new(_world)


func after_each() -> void:
	ViewPrefs.reduced_motion = _calm


func _mount() -> FinalApproachView:
	var view := FinalApproachView.new()
	add_child_autofree(view)
	view.setup(_reader, null)
	return view


func _press(k: int) -> void:
	_world.actors.set_pos(0, _reader.approach_pylon_pos(k))
	_world.step(InputFrame.make(Vector2i.ZERO, 0, 1000, InputFrame.INTERACT, InputFrame.INTERACT))


func test_crown_courses_follow_the_starting_stair_heights_without_a_second_altar() -> void:
	var altar := _mount().altar
	assert_eq(altar.courses.size(), 3)
	assert_eq(altar.jewels.size(), 6)
	assert_null(altar.body.get_node_or_null("Model"))
	assert_false(altar.landing.visible)
	assert_eq(altar.surface.get_shader_parameter("seal"), CrownAltar.MEDALLION)
	assert_eq(altar.surface.get_shader_parameter("stone"), CrownAltar.GRAIN)
	assert_gt(altar.surface.get_shader_parameter("seal_radius"), 1.7)
	var count := 0
	for k in altar.courses.size():
		assert_eq(altar.courses[k].material_override, altar.surface)
		var mesh := altar.courses[k].mesh
		count += mesh.surface_get_array_index_len(0) / 3
		var point := AltarStage.MODEL_STEPS[k]
		assert_almost_eq(altar.height_at(Vector3.RIGHT * (point.x - 0.1)), point.y, 0.001)
		assert_almost_eq(mesh.get_aabb().size.x, point.x * 2, 0.015)
	assert_lt(count, 10000)
	assert_eq(altar.height_at(Vector3.RIGHT * 3.4), 0.0)


func test_either_pylon_only_lights_its_own_half_even_on_restore() -> void:
	for k in 2:
		if k > 0:
			_world = FinalLab.approach(FinalLab.run_state(SEED))
			CombatLab.idle(_world, 60)
			_reader = WorldReader.new(_world)
		_press(k)
		var altar := _mount().altar
		var dir := SimPlane.to_3d(_reader.approach_pylon_pos(k))
		assert_gt(altar.channels[k].emission_energy_multiplier, 1.0)
		assert_lt(altar.channels[1 - k].emission_energy_multiplier, 0.3)
		for j in altar.jewels.size():
			assert_eq(altar.jewel_glow_now(j) > 0.5, dir.dot(altar.jewels[j].position) > 0)
		for i in altar.runes.size():
			assert_eq(altar.runes[i].visible, dir.dot(altar.runes[i].position) > 0)


func test_each_body_drains_an_opposite_pair_and_the_inlay_clears_attack_warnings() -> void:
	_press(0)
	_press(1)
	CombatLab.idle(_world, FinalApproach.BUILDUP_TICKS + 75)
	var view := _mount()
	var altar := view.altar
	for part: MeshInstance3D in altar.body.find_children("*", "MeshInstance3D", true, false):
		var bounds := part.global_transform * part.mesh.get_aabb()
		assert_lt(bounds.end.y, TelegraphViews.Y - 0.002, part.name)
	for rune in altar.runes:
		assert_false(rune.visible)
	for phase in 3:
		FinalLab.past_rise(_world)
		view.sync(_reader)
		for j in 6:
			assert_eq(altar.jewel_glow_now(j) > 0, j % 3 >= phase)
		FinalLab.end_segment(_world)
		if phase < 2:
			FinalLab.through_shatter(_world)
	view.sync(_reader)
	assert_true(_reader.final_won())
	for j in 6:
		assert_eq(altar.jewel_glow_now(j), 0.0)


func test_calm_awakening_skips_the_burst_and_settles_without_driving_below_the_floor() -> void:
	ViewPrefs.reduced_motion = true
	var view := _mount()
	_press(0)
	_press(1)
	CombatLab.idle(_world, FinalApproach.BUILDUP_TICKS + 1)
	view.sync(_reader)
	assert_false(view.altar.shock.visible)
	assert_false(view.altar.dust.emitting)
	assert_false(view.altar.motes.emitting)
	assert_eq(view.altar.sunk, 1.0)
	assert_almost_eq(view.altar.height_at(Vector3.ZERO), CrownAltar.FLUSH, 0.0001)


func test_charge_lights_the_engraved_crown_without_covering_the_surface() -> void:
	var view := _mount()
	_press(0)
	_press(1)
	CombatLab.idle(_world, FinalApproach.BUILDUP_TICKS - 5)
	view.sync(_reader)
	assert_gt(view.altar.surface.get_shader_parameter("charge"), 0.90)
	assert_false(view.altar.swirl.visible)
	CombatLab.idle(_world, 90)
	view.sync(_reader)
	assert_eq(view.altar.surface.get_shader_parameter("charge"), 0.0)
