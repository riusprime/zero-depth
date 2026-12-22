extends GutTest

const Trial := preload("res://src/app/character_trial/world.gd")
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
