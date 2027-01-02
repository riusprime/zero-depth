extends GutTest
## Pose and cloth checks in actual model space. Nothing here steps the combat model.
const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")
const Tailored := preload("res://src/presentation/world_view/tailored_avatar.gd")
const Figure := preload("res://src/presentation/menus/roster_figure.gd")
const Cloth := preload("res://src/presentation/world_view/heroes/garment.gd")
const Step := preload("res://src/presentation/world_view/heroes/stride.gd")
const DT := 1.0 / 60.0
var _calm: bool


func before_each() -> void:
	_calm = ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false


func after_each() -> void:
	ViewPrefs.reduced_motion = _calm


func _mount(rig: GDScript) -> PlayerAvatar:
	var actor: PlayerAvatar = rig.new()
	actor.sets_energy = false
	add_child_autofree(actor)
	actor.setup()
	actor.set_process(false)
	_move(actor, 0, Vector2.ZERO)
	return actor


func _move(h: PlayerAvatar, tick: int, at: Vector2, dash := false, dead := false, dt := DT) -> void:
	h.position = Vector3(at.x, 0, -at.y)
	h.apply_state(
		{"tick": tick, "pos": at, "aim": 0, "dashing": dash, "dead": dead, "swing_t": 0, "combo": 0}
	)
	h.advance(dt)


func test_keeper_hood_has_a_flat_panel_between_its_back_seams() -> void:
	var actor := _mount(Heroes.Keeper)
	var hood := actor.hood.get_node("KeeperHood") as MeshInstance3D
	var verts := hood.mesh.get_faces()
	var plane := hood.mesh.get_aabb().position.x
	var back := 0
	for i in range(0, verts.size(), 3):
		var tri := verts.slice(i, i + 3)
		if not is_equal_approx(maxf(tri[0].x, maxf(tri[1].x, tri[2].x)), plane):
			continue
		back += 1
		for p: Vector3 in tri:
			assert_true(absf(p.z) > 0.12 or absf(p.y) > 0.13, "no seam meeting at the centre")
	assert_eq(back, 6, "eight seam points joined across the back")


func test_two_joint_legs_keep_each_weight_bearing_sole_still_on_the_ground() -> void:
	for rig: GDScript in Heroes.LINEUP:
		var actor := _mount(rig)
		var gait := actor.stride
		for i in 2:
			assert_eq(gait.knees[i].get_parent(), actor.legs[i])
			assert_eq(gait.ankles[i].get_parent(), gait.knees[i])
		var pos := Vector2.ZERO
		var tick := 0
		for speed: float in [1.2, 3.8, 6.0, -3.0]:
			var holds := [0, 0]
			var max_drift := 0.0
			var height := 0.0
			var previous := [Vector3.ZERO, Vector3.ZERO]
			var locked := [false, false]
			for f in 94:
				tick += 1
				pos.x += speed * DT
				_move(actor, tick, pos)
				for k in 2:
					var sole := gait.ankles[k].to_global(Vector3.DOWN * Step.ANKLE)
					height = maxf(height, sole.y)
					if locked[k] and gait.planted[k]:
						max_drift = maxf(
							max_drift, maxf(absf(sole.y), sole.distance_to(previous[k]))
						)
						holds[k] += 1
					locked[k] = gait.planted[k]
					previous[k] = sole
			var tag := "%s at %.1f m/s" % [rig.resource_path.get_file(), speed]
			assert_gt(mini(holds[0], holds[1]), 7, tag)
			assert_lt(max_drift, 0.0001, tag)
			assert_gt(height, 0.085, tag)


func test_step_phase_follows_distance_even_when_the_same_frame_is_presented_twice() -> void:
	var fast := _mount(Heroes.Keeper)
	var slow := _mount(Heroes.Keeper)
	for t in range(1, 97):
		var pos := Vector2(0, 0.056 * t)
		_move(fast, t, pos)
		var phase := fast.stride._travel
		fast.advance(DT * 0.5)
		assert_eq(fast.stride._travel, phase)
		if t % 2 == 0:
			_move(slow, t, pos, false, false, DT * 2.0)
			assert_almost_eq(slow.stride._travel, phase, 0.00002)
	assert_gt(fast.stride._travel, 0.02)
	_move(fast, 97, Vector2(100, 50))
	assert_eq(fast.stride._travel, 0.0)
	assert_eq(fast.stride.planted, [false, false])
	_move(slow, 5, Vector2.ZERO)
	assert_eq(slow.stride._travel, 0.0)
	assert_eq(slow.stride.planted, [false, false])


func test_weight_zero_fixes_shoulders_and_gravity_settles_the_hem() -> void:
	for rig: GDScript in Heroes.LINEUP:
		var actor := _mount(rig)
		var fabric := actor.fabric
		for i in 90:
			actor.advance(DT)
		var sag := 0.0
		for i in Cloth.N:
			assert_eq(fabric.vertex(i, 0.0, fabric.top[i]), fabric.top[i])
			var edge := fabric.vertex(i, 1.0, actor._spring_rest[i] + Cloth.HIP)
			assert_lt(edge.distance_to(fabric.hem[i]), 0.0001)
			sag += actor._spring_target[i].y - actor._spring_pos[i].y
		assert_gt(sag / Cloth.N, 0.004)
		assert_lt(sag / Cloth.N, 0.025)


func test_dashes_turns_and_collapses_keep_the_midpoints_and_hem_outside_the_backstop() -> void:
	for rig: GDScript in Heroes.LINEUP:
		var actor := _mount(rig)
		var fabric := actor.fabric
		var p := Vector2.ZERO
		var lag := 0.0
		var inward := 0.0
		var middle := 0.0
		var lowest := 1.0
		var all_finite := true
		for f in range(1, 122):
			var dash := f in range(22, 33)
			var fallen := f > 80
			if not fallen:
				p += Vector2.RIGHT.rotated(1.48 * floorf(f / 17.0)) * (0.39 if dash else 0.087)
			_move(actor, f, p, dash, fallen)
			for i in Cloth.N:
				var dv := actor._spring_pos[i] - actor._spring_target[i]
				var dm := fabric._mid[i] - fabric._goal[i]
				var axis := fabric._radial[i]
				lowest = minf(lowest, actor._spring_pos[i].y)
				lag = maxf(lag, dv.length())
				inward = maxf(inward, -dv.dot(axis))
				middle = maxf(middle, -dm.dot(axis))
				all_finite = all_finite and fabric.hem[i].is_finite() and dm.is_finite()
			if dash:
				assert_eq(actor.stride.planted, [false, false])
		var tag := rig.resource_path.get_file()
		assert_true(all_finite, tag)
		assert_gt(lag, 0.075, tag)
		assert_lt(lag, Cloth.MAX_LAG + 0.001, tag)
		assert_gt(lowest, 0.034, tag)
		assert_lt(inward, Cloth.BACKSTOP + 0.001, tag)
		assert_lt(middle, Cloth.BACKSTOP * 0.5 + 0.001, tag)


func test_reduced_motion_reduces_lift_and_garment_inertia() -> void:
	var full := _mount(Heroes.Engineer)
	var quiet := _mount(Heroes.Engineer)
	var peak := [0.0, 0.0]
	var drag := [0.0, 0.0]
	for f in range(1, 60):
		for h: PlayerAvatar in [full, quiet]:
			var k := int(h == quiet)
			ViewPrefs.reduced_motion = h == quiet
			_move(h, f, Vector2(0.092 * f, 0))
			peak[k] = maxf(peak[k], h.stride.ankles[0].global_position.y)
			drag[k] = maxf(drag[k], h._spring_pos[4].distance_to(h._spring_target[4]))
	assert_lt(peak[1], peak[0] - 0.02)
	assert_lt(drag[1], drag[0] * 0.85)


func test_only_open_roster_figures_hold_their_own_class_prop() -> void:
	ViewPrefs.reduced_motion = true
	for i in 4:
		var figure := Figure.new()
		add_child_autofree(figure)
		figure.present(i, {}, false, Color.WHITE)
		figure._pose_figure(0)
		var avatar := figure.avatar
		assert_eq(avatar.has_node("Portrait/Blade"), i == 0)
		assert_eq(avatar.has_node("Portrait"), i in [0, 1])
		if i == 1:
			var keeper := avatar as Heroes.Keeper
			assert_false(avatar.get_node("Portrait").visible)
			assert_eq(keeper.offering, 0.0)
		figure.show_robe({}, true, RobePreview.Slot.LOCKED)
		assert_false(figure.avatar.has_node("Portrait"))
		figure.show_robe({}, false, RobePreview.Slot.OPEN)
		assert_eq(figure.avatar.has_node("Portrait"), i in [0, 1])
		assert_false(figure.avatar.is_processing())


func test_keeper_lowers_palm_and_returns_to_standing_even_when_focus_stays_on_him() -> void:
	var figure := Figure.new()
	figure.present(1, {}, false, Color.WHITE)
	add_child_autofree(figure)
	figure.selected = true
	var keeper := figure.avatar as Heroes.Keeper
	assert_false(keeper.is_processing(), "the stage owns the only animation clock")
	var pulse := keeper.get_node("Portrait") as Node3D
	var rest := keeper.palm_centre().y
	var base := keeper.stride.ankles[0].position
	assert_false(pulse.visible)
	assert_lt(rest, 0.339)
	assert_lt(absf(keeper.stride.ankles[0].global_position.x), 0.11)
	keeper.play_flourish()
	for j in 45:
		figure._pose_figure(DT)
	assert_true(pulse.visible)
	assert_gt(keeper.offering, 0.98)
	assert_gt(pulse.position.y, keeper.palm_centre().y + 0.1)
	assert_gt(keeper.palm_centre().y, rest + 0.29)
	for j in 232:
		figure._pose_figure(DT)
		if j > 56:
			assert_false(pulse.visible)
	assert_eq(keeper.offering, 0.0)
	assert_eq(keeper.casting, 0.0)
	assert_lt(keeper.stride.ankles[0].position.distance_to(base), 0.022)
	assert_almost_eq(keeper.palm_centre().y, rest, 0.028)
	keeper.play_flourish()
	for j in 40:
		figure._pose_figure(DT)
	figure.selected = false
	for j in 28:
		figure._pose_figure(DT)
	assert_false(pulse.visible)
	assert_eq(keeper.offering, 0.0)


func test_reduced_motion_mid_flourish_returns_keeper_to_idle_without_another_animation_frame(
) -> void:
	var keeper := _mount(Heroes.Keeper) as Heroes.Keeper
	keeper.play_flourish()
	for i in 44:
		keeper.advance(DT)
	assert_gt(keeper.offering, 0.98)
	ViewPrefs.reduced_motion = true
	keeper.end_flourish(true)
	assert_eq(keeper.stride.step_out, 0.0)
	assert_lt(keeper.palm_centre().y, 0.34)
	keeper.play_flourish()
	for i in 60:
		keeper.advance(DT)
	assert_eq(keeper.offering, 0.0)


func test_keeper_gameplay_idle_is_relaxed_before_and_after_a_shot() -> void:
	var keeper := _mount(Heroes.Keeper) as Heroes.Keeper
	for i in range(1, 130):
		keeper.apply_state(
			{
				"tick": i,
				"pos": Vector2.ZERO,
				"aim": 0,
				"gun": true,
				"shooting": i >= 23 and i < 32,
				"shot": i == 23,
				"dashing": false,
				"dead": false,
				"swing_t": 0,
				"combo": 0
			}
		)
		keeper.advance(DT)
		assert_eq(keeper.offering, 0.0)
		if i < 23 or i > 83:
			assert_lt(keeper.palm_centre().y, 0.34)
		if i == 31:
			assert_gt(keeper.palm_centre().y, 0.5)
	assert_false(keeper.has_node("Portrait"))


func test_casting_turns_the_mason_and_summoner_toward_the_command_while_feet_keep_walking() -> void:
	for model: GDScript in [Heroes.Engineer, Heroes.Summoner]:
		var h := _mount(model) as Tailored
		var aim := Kin.angle_of(Vector2.UP)
		for f in range(1, 111):
			h.apply_state(
				{
					"tick": f,
					"pos": Vector2.RIGHT * f * .036,
					"gun": false,
					"aim": aim,
					"dead": false,
					"swing_t": 0,
					"combo": 0,
					"dashing": false
				}
			)
			h.command(f < 44, f == 2, false)
			h.advance(DT)
			if f == 42:
				assert_almost_eq(wrapf(h.body_yaw() - SimPlane.yaw_of(aim), -PI, PI), 0.0, 0.015)
				assert_almost_eq(h._leg_yaw, 0.0, 0.011)
		assert_almost_eq(h.body_yaw(), 0.0, 0.015)
