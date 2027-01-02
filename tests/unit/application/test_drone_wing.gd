extends GutTest

const Roster := preload("res://src/app/character_trial/roster.gd")
const Hero := preload("res://src/app/character_trial/hero_world.gd")
const Wing := preload("res://src/app/character_trial/drone_wing.gd")
const P := WorkshopParts.Part
var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _floor() -> FloorPlan:
	var plan := FloorPlan.new_run(Main.RUN_ID, 4404, Roster.RIG, true)
	plan.repo = _repo
	plan.build()
	_wait(plan.world, 200)
	return plan


func _wait(w: World, count: int) -> void:
	for t in count:
		w.step(InputFrame.new())


func _take(w: Hero, codes: Array) -> void:
	for code in codes:
		var idx: int = w.card_base + code
		assert_true(ItemPool.usable(w, idx))
		assert_true(BuildSlots.take(w, idx))
	w.refresh_forms()


func test_flight_crew_stacks_without_consuming_form_or_machine_charges() -> void:
	var w := _floor().world as Hero
	_take(w, [17, 17, 18, 19])
	_wait(w, 1)
	assert_eq(w.machine.drones.size(), 4)
	assert_eq(w.machine.charges, 2)
	assert_eq(w.machine.devices.size(), 0)
	assert_eq(w.machine.form, WorkshopParts.BASE)
	assert_true(w.payloads.has(P.GUN_DRONE))
	assert_true(w.payloads.has(P.BOMBER))
	assert_false(w.payloads.has(P.MEDIC))
	_take(w, [17, 18, 18, 19, 19, WorkshopParts.Form.MORTAR])
	_wait(w, 2)
	assert_eq(w.machine.drones.size(), 6)
	assert_eq(w.machine.form, WorkshopParts.Form.MORTAR)
	for i in 3:
		assert_eq(w.machine.drones[i].kind, P.GUN_DRONE)
	assert_eq(w.machine.drones[3].kind, P.MEDIC)
	for i in [4, 5]:
		assert_eq(w.machine.drones[i].kind, P.BOMBER)
	w.machine.configure([P.MEDIC])
	Wing.step(w, w.machine)
	assert_eq(w.machine.drones.size(), 1)
	assert_eq(w.machine.drones[0].kind, P.MEDIC)


func test_closed_wall_blocks_both_guns_and_bombs() -> void:
	var w := _floor().world as Hero
	_take(w, [17, 19])
	var p := w.player_pos()
	var walls := w.walls.duplicate()
	walls.append(Obb.make(p + Vector2(0.7, 0), Vector2(0.09, 4), 0))
	w.set_walls(walls)
	w.add_dummy(p + Vector2.RIGHT * 2.7, 0.28, 900)
	_wait(w, 67)
	assert_eq(w.hits, 0)
	assert_eq(w.machine.upgrades.triggers[P.BOMBER], 0)
	assert_eq(w.machine.upgrades.triggers[P.GUN_DRONE], 0)
	walls.pop_back()
	w.set_walls(walls)
	_wait(w, 32)
	assert_gt(w.hits, 0)
	assert_eq(w.machine.upgrades.triggers[P.BOMBER], 1)
	assert_eq(w.machine.upgrades.triggers[P.GUN_DRONE], 1)


func test_holding_attack_selects_a_more_distant_target_and_bomb_stays_committed() -> void:
	var w := _floor().world as Hero
	_take(w, [17, 19])
	var p := w.player_pos()
	w.add_dummy(p + Vector2.LEFT * 1.35, 0.26, 900)
	w.add_dummy(p + Vector2.RIGHT * 3.0, 0.26, 900)
	w.step(InputFrame.make(Vector2i.ZERO, 0, 300, InputFrame.PRIMARY, 0))
	var gun := w.machine.drones[0]
	var bomber := w.machine.drones[1]
	assert_eq(gun.goal, p + Vector2.RIGHT * 3.0)
	assert_eq(bomber.goal, gun.goal)
	assert_eq(bomber.due, bomber.fired + Wing.FLIGHT)
	var locked: Vector2 = bomber.goal
	_wait(w, Wing.FLIGHT - 1)
	assert_eq(bomber.goal, locked)
	var before := w.hits
	_wait(w, 1)
	assert_gt(w.hits, before)
	assert_eq(bomber.due, -1)
	assert_eq(w.machine.upgrades.triggers[P.BOMBER], 1)


func test_medic_requires_combat_and_only_spends_charge_when_hurt() -> void:
	for combat in [false, true]:
		var w := _floor().world as Hero
		_take(w, [18, 18])
		var max_hp := w.actors.max_hp[0]
		w.actors.hp[0] = max_hp - 5
		if combat:
			w.add_dummy(w.player_pos() + Vector2.UP * 3.0, 0.3, 9999)
		_wait(w, 8)
		assert_eq(w.actors.hp[0], max_hp - 5)
		w.step(InputFrame.make(Vector2i.RIGHT * 100, 0, 200, 0, InputFrame.DASH))
		_wait(w, 9)
		assert_eq(w.actors.hp[0], max_hp if combat else max_hp - 5)
		assert_eq(w.machine.upgrades.triggers[P.MEDIC], 1 if combat else 0)
		if combat:
			assert_gt(w.machine.drones[0].next, w.tick + 300)


func _cadence(speed: int, fast_hands := 1000) -> Dictionary:
	var w := _floor().world as Hero
	_take(w, [17, 19])
	Stats.grow(w, Stats.Stat.FAST_HANDS)
	w.stat_values[Stats.Stat.ATTACK_SPEED] = speed
	w.stat_values[Stats.Stat.FAST_HANDS] = fast_hands
	w.add_dummy(w.player_pos() + Vector2.RIGHT * 2.2, 0.3, 1000000)
	var shots := []
	var launches := []
	for tick in 240:
		var before := w.tick
		w.step(InputFrame.new())
		var gun := w.machine.drones[0]
		var bomber := w.machine.drones[1]
		if gun.fired == before:
			shots.append(tick)
		if bomber.fired == before:
			launches.append(tick)
			assert_eq(bomber.due - before, Wing.FLIGHT, "Flight time is independent of haste")
	return {"gun": shots, "bomb": launches, "position": w.machine.drones[0].pos}


func test_attack_speed_scales_drone_bursts_without_double_counting_the_period() -> void:
	var base := _cadence(1000)
	var fast := _cadence(1500)
	var stacked := _cadence(2500, 800)
	assert_eq(base.gun.slice(0, 4), [0, 4, 8, 53])
	assert_eq(fast.gun.slice(0, 4), [0, 3, 6, 35])
	assert_eq(stacked.gun.slice(0, 4), [0, 2, 4, 22])
	assert_eq(base.bomb.slice(0, 2), [0, 114])
	assert_eq(fast.bomb.slice(0, 2), [0, 76])
	assert_eq(stacked.bomb.slice(0, 2), [0, 46])
	for key in ["gun", "bomb"]:
		assert_gt(fast[key].size(), base[key].size())
		assert_gt(stacked[key].size(), fast[key].size())
	assert_eq(stacked.position, base.position, "Orbit speed is unchanged")


func test_save_during_volley_preserves_fuse_and_burst_across_reload() -> void:
	var plan := _floor()
	var w := plan.world as Hero
	_take(w, [17, 17, 18, 19])
	w.add_dummy(w.player_pos() + Vector2.RIGHT * 2.2, 0.3, 9999)
	_wait(w, 2)
	assert_gt(w.machine.drones.back().due, w.tick)
	assert_gt(w.machine.drones.front().rounds, 0)
	var save := RunSaver.payload_of(w, plan.run, plan.stage_seed, PackedByteArray())
	var back := FloorPlan.continued(Main.RUN_ID, bytes_to_var(var_to_bytes(save)), true)
	back.repo = _repo
	back.build()
	assert_eq(back.err, "")
	assert_not_null(back.world)
	if back.world:
		assert_eq(back.world.state_hash(), w.state_hash())
		_wait(w, 65)
		_wait(back.world, 65)
		assert_eq(back.world.state_hash(), w.state_hash())


func test_old_workshop_snapshot_gets_empty_wing_and_expanded_counters() -> void:
	var plan := _floor()
	var w := plan.world as Hero
	var save := RunSaver.payload_of(w, plan.run, plan.stage_seed, PackedByteArray())
	var old: Dictionary = save.world.world.machine
	old.erase("drones")
	old.upgrades.triggers = old.upgrades.triggers.slice(0, 11)
	old.upgrades.last_trigger = old.upgrades.last_trigger.slice(0, 11)
	var back := FloorPlan.continued(Main.RUN_ID, bytes_to_var(var_to_bytes(save)), true)
	back.repo = _repo
	back.build()
	assert_eq(back.err, "")
	if back.world:
		assert_eq(back.world.state_hash(), w.state_hash())
