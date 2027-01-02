extends GutTest
## Visual rigs only. These tests never register a build or change combat.

const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")
const Figure := preload("res://src/presentation/menus/roster_figure.gd")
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
	var hero := Heroes.Summoner.new()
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


func test_mason_reaches_and_turns_the_wrist_without_stretching_either_link() -> void:
	var hero := Heroes.Engineer.new()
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
			assert_almost_eq(a.distance_to(b), Heroes.Engineer.LINK * hero.scale.x, 0.0001)
			assert_almost_eq(b.distance_to(c), Heroes.Engineer.FORE * hero.scale.x, 0.0001)
			assert_gt(absf(c.z), 0.21)
		reached = reached or hero.wrists[0].global_position.distance_to(rest) > 0.135
		turned = turned or absf(hero.wrists[1].rotation.y) > 0.97
	assert_true(reached and turned)
	assert_lt(hero.wrists[0].global_position.distance_to(rest), 0.045)


func test_bomb_gesture_uses_the_committed_facing_then_releases_to_placement() -> void:
	var hero := Heroes.Engineer.new()
	_mount(hero)
	hero._aim_yaw = SimPlane.yaw_of(0)
	hero.command(true, true, false, 2048)
	for i in 16:
		hero.advance(DT)
	assert_lt(cos(hero._body_yaw), -0.95, "The throw faces left while the cursor is right")
	assert_almost_eq(hero._aim_yaw, SimPlane.yaw_of(0), 0.001)
	for i in 24:
		hero.advance(DT)
	assert_gt(cos(hero._body_yaw), 0.95, "Held placement aims normally after the throw")


func test_dash_streams_and_then_releases_each_coat() -> void:
	for rig: GDScript in Heroes.LINEUP:
		var model: PlayerAvatar = rig.new()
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
	var hero := Heroes.Summoner.new()
	var smith := Heroes.Engineer.new()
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


func test_unlocking_a_silhouette_preserves_the_portal_model() -> void:
	for i in Heroes.LINEUP.size():
		var figure := Figure.new()
		add_child_autofree(figure)
		figure.present(i, {}, true, Color.WHITE)
		assert_eq(figure.avatar.get_script(), Heroes.LINEUP[i])
		assert_true(figure.silhouette)
		figure.show_robe({}, false, RobePreview.Slot.OPEN)
		assert_eq(figure.avatar.get_script(), Heroes.LINEUP[i])
		assert_false(figure.avatar.sets_energy)
		assert_false(figure.silhouette)


func test_dash_afterimages_keep_the_boots_sleeves_and_gauntlets() -> void:
	var reader := WorldReader.new(CombatLab.world())
	for rig: GDScript in Heroes.LINEUP:
		var trail := DashTrail.new()
		add_child_autofree(trail)
		trail.actors = ActorViews.new()
		add_child_autofree(trail.actors)
		trail.actors.hero_rig = rig
		trail.actors.sync(reader)
		var hero: PlayerAvatar = trail.actors.actor_node(reader.actor_id(0)).get_meta(&"avatar")
		trail._ghost(Vector3.ZERO, reader)
		var meshes := []
		for part in trail._ghosts[0][0].get_children():
			meshes.append(part.mesh)
		assert_eq(meshes.count(hero.legs[0].get_node("Knee/Ankle/Gaiter").mesh), 2)
		if rig == Heroes.Engineer:
			for name in ["Gauntlet0", "Gauntlet1", "Gauntlet2", "Palm"]:
				assert_has(meshes, hero.find_child(name, true, false).mesh)
		if rig == Heroes.Summoner:
			assert_has(meshes, hero.find_child("BellSleeve", true, false).mesh)


func test_a_pleat_shares_its_four_seams_and_casts_light_across_the_crease() -> void:
	var cloth := preload("res://src/presentation/world_view/heroes/garment.gd").new()
	var edges := [
		Vector3(0.18, 0.72, -0.07),
		Vector3(0.18, 0.72, 0.07),
		Vector3(0.25, 0.27, 0.14),
		Vector3(0.25, 0.27, -0.14)
	]
	cloth._st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cloth.pleat(edges[0], edges[1], edges[2], edges[3], Color("#794584"))
	var arrays := cloth._st.commit_to_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var dyes := {}
	var planes := {}
	for p: Vector3 in edges:
		assert_true(points.has(p))
	for i in points.size():
		var p := points[i]
		var normal := normals[i]
		assert_true(normal.is_normalized())
		assert_gt(normal.x, 0.0, "the folds all face outward")
		dyes[tones[i]] = true
		planes[normal] = true
		if not edges.has(p):
			assert_between(p.y, 0.28, 0.71, "the ridges stop inside the panel")
	assert_gte(dyes.size(), 3)
	assert_gte(planes.size(), 4)
