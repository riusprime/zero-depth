extends GutTest
## Summoner's second press can follow a seal that did not exist on the first press.
const Hero := preload("res://src/app/character_trial/hero_world.gd")


func _hero(run: RunState) -> Hero:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var plan := FloorPlan.next_floor(run, def.biomes, {}, true)
	plan.repo = repo
	plan.build()
	assert_eq(plan.err, "")
	var w := plan.world as Hero
	w.boss_flow.arrive_left = 0
	w.actors.invuln[0] = 10000
	w.step(InputFrame.new())
	return w


func _cast(w: Hero, angle := 0, cm := 200) -> void:
	w.step(InputFrame.make(Vector2i.ZERO, angle, cm, InputFrame.SKILL, InputFrame.SKILL))


func test_cannot_swap_out_after_entering_the_void_before_the_heart_rises() -> void:
	var w := _hero(SaveLab.run_state(42, 2, &"summoner", Routes.Route.DEEP))
	var f := w.floor_layout
	for room in f.pillar_rooms:
		w.actors.set_pos(0, f.rooms[room].get_center() + Vector2.RIGHT * 1.5)
		CombatLab.idle(w, VoidPillars.CHARGE_TICKS)
	CombatLab.idle(w, VoidPillars.PAN_TICKS + 5)
	assert_eq(w.boss_flow.door, BossFlow.Door.OPEN)
	w.actors.set_pos(0, f.boss_door_outside(1.0))
	_cast(w, f.boss_door_angle + 2048)
	var lure := w.skill.at
	assert_true(w.skill.active(w.tick))
	assert_ne(f.room_of(lure), f.boss_room)
	for k in 100:
		w.step(FinalLab.walk(w, f.boss_door_center + Kin.dir(f.boss_door_angle) * 6.0))
		if w.boss_flow.door_sealed():
			break
	assert_true(w.boss_flow.door_sealed())
	assert_eq(w.boss_fight.abyss.state, AbyssState.Mode.APPROACH)
	assert_false(w.blink_may_land(w.player_pos(), lure))
	_cast(w)
	assert_false(w.skill.swapped)
	assert_eq(w.skill.at, lure)
	assert_eq(f.room_of(w.player_pos()), f.boss_room)
	for k in 240:
		w.step(FinalLab.walk(w, w.boss_fight.abyss.center))
		if w.boss_fight.abyss.sealed():
			break
	assert_true(w.boss_fight.abyss.sealed())


func test_rejected_exchange_at_the_altar_can_still_use_the_stairs() -> void:
	var w := _hero(FinalLab.run_state(42, &"summoner"))
	var center := w.floor_layout.altar_pos
	var axis := Kin.dir(FinalArena.START_ANGLE)
	w.actors.set_pos(0, center + axis * 4.2)
	_cast(w, FinalArena.START_ANGLE + 2048, 420)
	var lure := w.skill.at
	assert_lt(lure.distance_to(center), 0.1)
	var outside := center - axis * 4.2
	w.actors.set_pos(0, outside)
	_cast(w)
	assert_false(w.skill.swapped)
	assert_eq(w.player_pos(), outside)
	assert_eq(w.skill.at, lure)
	w.actors.set_pos(0, center + axis * 4.2)
	_cast(w)
	assert_true(w.skill.swapped)
	assert_eq(w.player_pos(), lure)
	assert_eq(w.approach.state, FinalApproach.State.WALK)


func test_a_lure_on_the_causeway_cannot_leave_the_sealed_crown_fight() -> void:
	var w := _hero(FinalLab.run_state(42, &"summoner"))
	var f := w.floor_layout
	var axis := Kin.dir(FinalArena.START_ANGLE)
	var radius := FinalArena.radius_of(f)
	w.approach.press(w, 0)
	w.approach.press(w, 1)
	CombatLab.idle(w, w.approach.buildup_ticks - 10)
	w.actors.set_pos(0, axis * (radius - 1.6))
	_cast(w, FinalArena.START_ANGLE, 590)
	var lure := w.skill.at
	assert_gt(lure.length(), radius)
	assert_true(w.blink_may_land(w.player_pos(), lure))
	CombatLab.idle(w, 14)
	assert_eq(w.approach.state, FinalApproach.State.FIGHT)
	assert_false(w.blink_may_land(w.player_pos(), lure))
	assert_true(w.blink_may_land(w.player_pos(), w.player_pos() - axis * 2.0))
	_cast(w)
	assert_false(w.skill.swapped)
	assert_lt(w.player_pos().length(), radius)
