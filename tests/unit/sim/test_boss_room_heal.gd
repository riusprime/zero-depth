extends GutTest
## Every boss room heals 30 % of max HP when its door seals, on every floor and every loop, capped at max HP, once.

const LONG := 1000000


func _repo() -> ContentRepository:
	return SharedContent.repo()


func _seal_at(w: World, hp: int) -> Array[SimEvent]:
	w.actors.invuln[0] = LONG
	w.actors.hp[0] = hp
	var seq := w.last_event_seq()
	w.actors.set_pos(0, w.floor_layout.boss_door_inside(BossFlow.ENTRY_DEPTH_M + 1.2))
	w.vel = Vector2.ZERO
	CombatLab.idle(w, 3)
	assert_true(w.boss_flow.door_sealed(), "the door sealed")
	var out: Array[SimEvent] = []
	for e in w.events_since(seq):
		if e.kind == SimEvent.Kind.HEAL and e.effect_id == &"boss_room_heal":
			out.append(e)
	return out


func _check(w: World, label: String) -> void:
	var mx := w.actors.max_hp[0]
	assert_eq(w.boss_room_heal_permille, 300, "%s: 30 %%" % label)
	var heals := _seal_at(w, 10)
	assert_eq(heals.size(), 1, "%s: one heal event" % label)
	assert_eq(w.actors.hp[0], 10 + mx * 300 / 1000, "%s: 30 %% of max HP" % label)


func test_floors_one_two_three_each_heal_thirty_percent_once() -> void:
	var lab := RunLab.new(_repo(), 91, &"blade")
	for f in 3:
		var w := lab.floor_world()
		assert_eq(lab.run.floor_index, f + 1)
		_check(w, "floor %d" % (f + 1))
		var hp := w.actors.hp[0]
		CombatLab.idle(w, 30)
		assert_eq(w.actors.hp[0], hp, "no second heal while sealed")
		lab.next_floor(w)


func test_a_loop_floor_heals_too() -> void:
	var lab := RunLab.new(_repo(), 92, &"blade")
	lab.run.loop = 2
	lab.run.loop_floors = lab.run.table.floors
	lab.run.floor_index = 1
	var w := lab.floor_world()
	assert_gt(lab.run.run_floor(), lab.run.table.floors)
	_check(w, "loop 2 floor 1")


func test_the_heal_never_passes_max_hp() -> void:
	var w := RunLab.new(_repo(), 93, &"blade").floor_world()
	var mx := w.actors.max_hp[0]
	var heals := _seal_at(w, mx - 5)
	assert_eq(w.actors.hp[0], mx, "capped at max HP")
	assert_eq(heals.size(), 1)
	assert_eq(heals[0].amount_applied, 5)
