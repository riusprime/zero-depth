extends GutTest

const Trial := preload("res://src/app/character_trial/world.gd")
const Roster := preload("res://src/app/character_trial/roster.gd")
const ATTACK := InputFrame.PRIMARY
const POWER := InputFrame.SKILL
const USE := InputFrame.INTERACT

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _make(mode: int, solo := false) -> Trial:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"ruins")
	var trial: Trial = PlaygroundScenario.build(_repo, &"gun", biome, Vector2i(2, 2), false, Trial)
	trial.prepare(mode, solo)
	trial.fights = false
	return trial


func _tick(w: Trial, press := 0, at := Vector2(3, 0), held := 0) -> void:
	w.step(InputFrame.make(Vector2i.ZERO, Kin.angle_of(at), roundi(at.length() * 100), held, press))


func _wait(w: Trial, count: int) -> void:
	for i in count:
		_tick(w)


func test_hunters_split_and_full_recall_spends_both_banks() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	w.add_dummy(w.player_pos() + Vector2(2, 0), 0.38, 250)
	w.add_dummy(w.player_pos() + Vector2(0, 2), 0.38, 250)
	_tick(w, ATTACK)
	_wait(w, 7)
	_tick(w, ATTACK, Vector2(0, 2))
	_wait(w, 85)
	assert_ne(w.hunt.pair[0].target, w.hunt.pair[1].target)
	assert_eq(w.hunt.bank(), 6)
	var prior := w.actors.hp[1]
	_tick(w, USE)
	_wait(w, 16)
	assert_eq(w.hunt.bank(), 0)
	assert_gt(prior - w.actors.hp[1], 60)
	assert_eq(w.skill_cd, 0)
	assert_eq(w.player_projectiles(), 0)


func _controls(w: Trial) -> PlayerInput:
	var pad := PlayerInput.new(null, WorldReader.new(w))
	autofree(pad)
	Roster.bind_controls(pad, w)
	return pad


func _order(w: Trial, pad: PlayerInput, stick: Vector2, press := false) -> void:
	pad._sample_pad(Vector2.ZERO, stick)
	var latch := InputLatch.new()
	if press:
		latch.note_pressed(ATTACK)
	w.step(latch.close_frame(Vector2.ZERO, pad.raw_aim(), pad._last_dist))


func test_summoner_stick_can_address_two_targets_on_the_same_bearing() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	var pad := _controls(w)
	var east := Vector2(1, -1).normalized()
	w.add_dummy(w.player_pos() + Vector2.RIGHT * 3.0, 0.3, 500)
	w.add_dummy(w.player_pos() + Vector2.RIGHT * 9.0, 0.3, 500)
	_order(w, pad, east * 0.4, true)
	assert_eq(w.hunt.pair[0].target, w.actors.ids[1])
	_wait(w, 6)
	_order(w, pad, east, true)
	assert_eq(w.hunt.pair[1].target, w.actors.ids[2])
	assert_eq(w.aim_dist_cm, 1200, "Full tilt reaches the end of Hunter range")
	var full := pad.raw_aim()
	for amount in [0.72, 0.32, 0.0]:
		_order(w, pad, east * amount)
		assert_eq(pad.raw_aim(), full, "Release does not drag the point back")
		assert_eq(w.hunt.aimed, w.actors.ids[2])
	_order(w, pad, east * 0.4)
	assert_eq(w.hunt.aimed, w.actors.ids[1], "A fresh light tilt selects the closer enemy")
	_order(w, pad, east)
	_order(w, pad, east * 0.4)
	_order(w, pad, east * 0.4)
	assert_eq(w.hunt.aimed, w.actors.ids[1], "Holding a shorter tilt also adjusts distance")


func test_stick_reach_tracks_form_swaps_and_keeps_a_steady_heading() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	var pad := _controls(w)
	for form in Trial.Hunt.BASE + 1:
		w.hunt.configure(form, [], w.player_pos())
		_order(w, pad, Vector2.RIGHT)
		assert_eq(w.aim_dist_cm, [1200, 900, 660, 900, 850, 850, 850][form])
		var angle := w.aim_angle
		_order(w, pad, Vector2.RIGHT.rotated(0.01))
		assert_eq(w.aim_angle, angle, "Small changes in grip cannot flick the mark")
		_order(w, pad, Vector2.DOWN)
		assert_ne(w.aim_angle, angle, "A deliberate turn takes effect immediately")
	var other := _controls(_make(Trial.Kit.WORKSHOP))
	other._sample_pad(Vector2.LEFT, Vector2.ZERO)
	assert_almost_eq(other.raw_aim().x, -InputLatch.C45, 0.001)
	other._sample_pad(Vector2.ZERO, Vector2.RIGHT)
	assert_eq(other._last_dist, PlayerInput.STICK_AIM_DIST_M, "Other kits retain their pad range")


func test_summoner_mouse_placement_uses_the_world_hit_without_stick_filtering() -> void:
	InputDefaults.apply()
	var w := _make(Trial.Kit.CRESCENT)
	var rig := IsoRig.new()
	add_child_autofree(rig)
	rig.snap_to(SimPlane.to_3d(w.player_pos()))
	var input := PlayerInput.new(rig, WorldReader.new(w))
	autofree(input)
	Roster.bind_controls(input, w)
	input.device = PlayerInput.Device.GAMEPAD
	input._sample_pad(Vector2.ZERO, Vector2.RIGHT)
	var mouse := InputEventMouseMotion.new()
	var point := w.player_pos() + Vector2(2.2, 1.4)
	mouse.position = rig.camera.unproject_position(SimPlane.to_3d(point, SimPlane.CORE_HEIGHT))
	input._input(mouse)
	var sampled := input.sample()
	assert_eq(input.device, PlayerInput.Device.MOUSE_KEYBOARD)
	assert_almost_eq(sampled[1], point - w.player_pos(), Vector2.ONE * 0.001)
	assert_almost_eq(sampled[2], (point - w.player_pos()).length(), 0.001)


func _machine_cadence(form: int, speed: int) -> Vector2i:
	var w := _make(Trial.Kit.WORKSHOP)
	w.machine.configure([], form)
	w.machine.cells.clear()
	Stats.grow(w, Stats.Stat.ATTACK_SPEED)
	w.stat_values[Stats.Stat.ATTACK_SPEED] = speed
	w.add_dummy(w.player_pos() + Vector2.RIGHT * 2.0, 0.28, 1000000)
	var unit := WorkshopDevice.new(w.player_pos() + Vector2.RIGHT * 1.5)
	unit.end = unit.pos + Vector2.RIGHT * 4.0
	unit.powered = true
	w.machine.devices.append(unit)
	var held := ATTACK if form == WorkshopParts.Form.PRISM else 0
	var counts := Vector2i.ZERO
	for tick in 360:
		var before := w.tick
		var arc := unit.arc_tick
		w.step(InputFrame.make(Vector2i.ZERO, 0, 350, held, held if tick == 0 else 0))
		counts.x += int(unit.fired == before)
		counts.y += int(unit.arc_tick != arc)
	return counts


func test_attack_speed_reaches_every_machine_without_losing_powered_pulses() -> void:
	for form in WorkshopParts.BASE + 1:
		var base := _machine_cadence(form, 1000)
		var fast := _machine_cadence(form, 1500)
		assert_gt(base.x, 0)
		assert_gt(fast.x, base.x, "Form %d makes more attacks over six seconds" % form)
		assert_gte(fast.y, base.y, "Form %d also keeps up with its powered arc" % form)
		if form == WorkshopParts.Form.PRISM:
			var common := _machine_cadence(form, 1060)
			assert_gte(common.y, base.y, "A single speed card cannot cost an arc")


func test_bomb_rolls_along_facing_and_keeps_that_line_after_launch() -> void:
	for stop_first in [false, true]:
		var w := _make(Trial.Kit.WORKSHOP)
		var left := Vector2i.LEFT * SimTick.MOVE_MAX
		if stop_first:
			w.step(InputFrame.make(left, 0, 325, 0, 0))
			_tick(w)
		w.step(InputFrame.make(Vector2i.ZERO if stop_first else left, 0, 325, 0, USE))
		var tool := w.machine.tool
		var start: Vector2 = tool.pos
		var goal := start + Vector2.LEFT * 3.25
		assert_eq(tool.facing, Kin.angle_of(Vector2.LEFT))
		assert_almost_eq(tool.end, goal, Vector2.ONE * 0.001)
		assert_gt(w.machine.target.x, start.x, "Placement still follows aim")
		w.step(InputFrame.make(Vector2i.UP * SimTick.MOVE_MAX, 1024, 100, 0, 0))
		assert_lt(tool.pos.x, start.x)
		assert_almost_eq(tool.end, goal, Vector2.ONE * 0.001)
		_tick(w, USE)
		assert_true(w.machine.tool.is_empty(), "A second press still detonates")


func test_turning_on_the_throw_tick_checks_the_wall_ahead_instead_of_the_cursor() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	w.step(InputFrame.make(Vector2i.LEFT * SimTick.MOVE_MAX, 0, 100, 0, 0))
	var p := w.player_pos()
	var walls := w.walls.duplicate()
	walls.append(Obb.make(p + Vector2.UP * 1.8, Vector2(2.0, 0.1), 0))
	w.set_walls(walls)
	w.step(InputFrame.make(Vector2i.UP * SimTick.MOVE_MAX, 1024, 800, 0, USE))
	var tool := w.machine.tool
	assert_eq(tool.facing, Kin.angle_of(Vector2.UP))
	assert_almost_eq(tool.end.x, p.x, 0.001)
	assert_between(p.y - tool.end.y, 1.4, 1.5)
	_wait(w, 40)
	assert_almost_eq(tool.pos, tool.end, Vector2.ONE * 0.001)


func test_machine_install_unlocks_ranged_arcs_independent_of_shield() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	w.add_dummy(w.player_pos() + Vector2(5, 0), 0.4, 300)
	w.machine.cells[0] = w.player_pos()
	_tick(w, ATTACK, Vector2(1.0, 0))
	assert_eq(w.machine.devices.size(), 1)
	assert_eq(w.actors.hp[1], 300)
	_tick(w)
	assert_eq(w.machine.tool_cd, 0)
	assert_false(w.machine.carrying)
	assert_true(w.machine.devices[0].powered)
	assert_lt(w.actors.hp[1], 300)
	_tick(w, POWER)
	assert_not_null(w.skill.shield)
	var before := w.hits
	_wait(w, 27)
	assert_eq(w.hits, before)


func test_original_fire_and_scatter_are_suppressed_but_dash_works() -> void:
	for kit in 2:
		var w := _make(kit)
		var at := w.player_pos()
		_tick(w, InputFrame.DASH | POWER, Vector2.RIGHT, InputFrame.SHOOT)
		assert_gt(w.player_pos().distance_to(at), 0.05)
		assert_eq(w.player_projectiles(), 0)


func test_scenarios_use_identical_waves_and_a_real_boss() -> void:
	for boss in [false, true]:
		for kit in 2:
			var w := _make(kit, boss)
			w.fights = true
			_wait(w, 100)
			assert_eq(w.wave, 1)
			assert_gt(w.actors.size(), 1)
			assert_eq(w.boss_alive(), boss)
			assert_false(w.player_dead())


func test_all_kits_damage_gatekeeper_after_intro_without_gunfire() -> void:
	for kit in 2:
		var w := _make(kit, true)
		w.fights = true
		for t in 290:
			var delta := Vector2(6, 0)
			if w.boss_alive():
				delta = w.actors.pos(w.actors.index_of(w.boss_id)) - w.player_pos()
			var press := ATTACK if t % 12 == 0 else 0
			_tick(w, press, delta)
		assert_gt(w.hits, 0, "kit %d" % kit)
		assert_eq(w.player_projectiles(), 0)


func test_third_press_rotates_the_oldest_out_and_a_wall_clips_the_preview() -> void:
	var w := _make(Trial.Kit.WORKSHOP)
	var aim := Vector2(5.5, 2.4)
	_tick(w, ATTACK, aim)
	var initial := w.machine.devices[0].pos
	assert_lt(initial.x, w.centre.x + 2.5)
	assert_true(w.sees(w.player_pos(), initial))
	_wait(w, 54)
	_tick(w, ATTACK, Vector2.LEFT)
	_wait(w, 54)
	_tick(w, ATTACK, Vector2.DOWN * 2)
	assert_eq(w.machine.devices.size(), 2)
	assert_eq(w.machine.devices[0].pos, initial)
	_wait(w, EngineerRig.REFILL - 110)
	_tick(w, ATTACK, Vector2.DOWN * 2)
	assert_ne(w.machine.devices[0].pos, initial)


func test_danger_markers_only_cover_visible_hostile_shots() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	w.add_dummy(w.player_pos() + Vector2(4, 0), 0.3, 800)
	w.dummy_fire_period = 1
	w.actors.fire_cd[1] = 1
	_wait(w, 4)
	var marks := preload("res://src/app/character_trial/danger_shots.gd").new()
	marks.sync(w)
	var count := w.projectiles.size()
	assert_gt(count, 1)
	assert_eq(marks.multimesh.visible_instance_count, count)
	if count > 1:
		w.projectiles.team[0] = ActorStore.TEAM_PLAYER
		w.projectiles.pos_x[1] += 30.0
		marks.sync(w)
		assert_eq(marks.multimesh.visible_instance_count, count - 2)
	marks.free()


func test_guardian_keeps_its_target_and_brakes_within_slam_range() -> void:
	var w := _make(Trial.Kit.CRESCENT)
	var hero := w.player_pos()
	var pack := w.hunt
	pack.guard_pos = hero
	pack.guard_until = w.tick + 300
	w.add_dummy(hero + Vector2(5, 0), 0.35, 3000)
	_tick(w)
	assert_eq(pack.guard_target, w.actors.ids[1])
	w.add_dummy(hero + Vector2(-1, 0), 0.35, 3000)
	var peak := 0.0
	for k in 85:
		var old := pack.guard_pos
		_tick(w)
		peak = maxf(peak, old.distance_to(pack.guard_pos))
	assert_between(peak, 0.09, 0.104)
	assert_eq(pack.guard_target, w.actors.ids[1])
	assert_almost_eq(pack.guard_pos.distance_to(w.actors.pos(1)), 1.35, 0.02)
	assert_lt(w.actors.hp[1], 3000)
