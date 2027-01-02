extends GutTest
## Regression coverage for the former Bell landing bug. Only attacks rewind.
## Exercise the same cast and contact functions used in the real beat scheduler.

const R := preload("res://src/sim/ai/boss_rewind.gd")


func _cast(kind: int, hero := Vector2(5.2, 0.0)) -> World:
	var s := JudgeLab.fight(hero)
	var w: World = s[0]
	var i := w.actors.index_of(s[1])
	var phase := 2 if kind == R.FACES else 1
	JudgeLab.set_phase(w, s[1], phase)
	BossAi.table_of(w, i).speed = 0.0
	w.step(InputFrame.new())
	w.boss_fight.beat_k = 0 if kind == R.HAND else 2
	if kind == R.FAN:
		BossSlow.apply(w, s[1], 750)
	assert_true(R.begin_bell(w, i, phase))
	assert_eq(w.boss_fight.time_bell_pattern, kind)
	return w


func _at(w: World, age: int) -> Dictionary:
	var fs := w.boss_fight
	var i := w.actors.index_of(fs.time_boss)
	var t := BossAi.table_of(w, i)
	w.tick = fs.time_bell_from + t.time.bell_cast_ticks + age
	return R.state(w, i)


func _advance(w: World) -> void:
	var i := w.actors.index_of(w.boss_fight.time_boss)
	R.advance(w, i, BossAi.table_of(w, i))


func test_each_pattern_keeps_the_hero_in_control_through_start_pause_and_return() -> void:
	for kind: int in [R.HAND, R.FAN, R.FACES]:
		var w := _cast(kind)
		var stage := _at(w, -120)
		assert_eq(stage["bell"], 0)
		assert_false(stage.has("land"))
		assert_false(stage.has("copy"))
		var shifted := false
		for age in range(-120, R.duration(kind) + 1):
			var p := Vector2(4.0, -6.0 + age * 0.03)
			w.actors.set_pos(0, p)
			_at(w, age)
			_advance(w)
			shifted = shifted or p != w.player_pos()
		assert_false(shifted, "the Bell never changes the player's position")
		assert_eq(w.boss_fight.time_bell_at, -1, "the beat ends")
		assert_eq(JudgeLab.effects(w, R.REVERSE).size(), 1)
		assert_true(JudgeLab.effects(w, R.SNAP).is_empty())


func test_second_verdict_retraces_the_exact_arc_with_a_real_opening() -> void:
	var w := _cast(R.HAND)
	var at := w.player_pos()
	var start := _at(w, 0)
	var end := _at(w, R.duration(R.HAND) - 1)
	assert_eq(start["angle"], end["angle"])
	var forward := _at(w, R.SWEEP_TICKS / 2)
	_advance(w)
	assert_lt(w.actors.hp[0], JudgeLab.LONG, "the solid outbound hand hits")
	var hp := w.actors.hp[0]
	w.actors.invuln[0] = 0
	_advance(w)
	assert_eq(w.actors.hp[0], hp, "only one hit per stroke")
	var paused := _at(w, R.SWEEP_TICKS)
	var edge := Kin.dir(paused["angle"])
	w.actors.set_pos(0, edge * 8.0)
	_advance(w)
	assert_eq(w.actors.hp[0], hp, "the stopped hand deals no damage")
	assert_true(paused["reverse"])
	assert_true(paused["frozen"])
	_at(w, R.SWEEP_TICKS + R.FREEZE_TICKS)
	w.actors.set_pos(0, at)
	_advance(w)
	var i := w.actors.index_of(w.boss_fight.time_boss)
	assert_gt(w.bosses.exposed_t[BossAi.entry_of(w, i)], 0, "counterattack window")
	var back := _at(w, R.duration(R.HAND) - 1 - R.SWEEP_TICKS / 2)
	assert_eq(back["angle"], forward["angle"])
	_advance(w)
	assert_eq(w.actors.hp[0], hp, "the returning hand's notch is safe")
	w.actors.set_pos(0, Kin.dir(back["angle"]) * 8.0)
	_advance(w)
	assert_lt(w.actors.hp[0], hp, "the outer section is still live")


func test_borrowed_seconds_always_leaves_a_path_and_each_pickup_removes_one_lane() -> void:
	var w := _cast(R.FAN)
	var first := _at(w, 20)
	var lanes: Array = first["lanes"]
	assert_eq(lanes.size(), 8)
	var last := R.duration(R.FAN) - 1 - 20
	var endpoint := _at(w, last)
	assert_eq(lanes, endpoint["lanes"], "each bolt retraces the very same line")
	var open := true
	for age in R.duration(R.FAN):
		var state := _at(w, age)
		var bolt: Vector2 = state["lanes"][0]["bolt"]
		w.actors.set_pos(0, Vector2(bolt.length(), 0.0))
		_advance(w)
		open = open and w.actors.hp[0] == JudgeLab.LONG
	assert_true(open, "the middle lane is always safe with zero pickups")
	var i := w.actors.index_of(w.boss_fight.time_boss)
	var t := BossAi.table_of(w, i).time
	for k in 3:
		w.actors.set_pos(0, lanes[k]["bolt"])
		BossPickups.place(w, w.actors.ids[i], t.orb, w.player_pos())
		BossPickups.advance(w)
		var reversed := _at(w, last)
		var missing := 0
		for lane: Dictionary in reversed["lanes"]:
			if lane["cleared"]:
				missing += 1
		assert_eq(missing, k + 1)
		_advance(w)
		assert_eq(w.actors.hp[0], JudgeLab.LONG, "cancelled return bolt cannot hit")
	_at(w, 20)
	_advance(w)
	assert_lt(w.actors.hp[0], JudgeLab.LONG, "the outbound bolt still hits")


func test_striking_hour_matches_each_announced_face_then_reverses() -> void:
	var w := _cast(R.FACES, Vector2(10.0, -10.0))
	var faces: Array = _at(w, -60)["faces"]
	assert_eq(faces.size(), 3)
	for face: Dictionary in faces:
		assert_true(w.bosses.arena.grow(-float(face["radius"])).has_point(face["centre"]))
	var order := [0, 1, 2, 2, 1, 0]
	var due := 0
	var last := -100
	for age in R.duration(R.FACES):
		var state := _at(w, age)
		if due < order.size():
			var face: Dictionary = state["faces"][order[due]]
			if int(face["progress"]) == 1000 and not face["finished"]:
				assert_gte(age - last, 54, "each strike leaves a walking window")
				last = age
				due += 1
		_advance(w)
	var hits := JudgeLab.effects(w, R.BELL_VERDICT)
	assert_eq(due, 6, "six windups")
	assert_eq(hits.size(), 6, "six impacts")
	for n in hits.size():
		assert_eq(hits[n].pos, faces[order[n]]["centre"])
	assert_eq(hits[3].tick - hits[2].tick, R.FREEZE_TICKS)


func test_phase_gate_cancels_the_return_immediately() -> void:
	var w := _cast(R.HAND)
	_at(w, R.SWEEP_TICKS)
	var i := w.actors.index_of(w.boss_fight.time_boss)
	w.actors.state[i] = BossAi.GATE
	_advance(w)
	assert_eq(w.boss_fight.time_bell_at, -1)
	assert_false(WorldReader.new(w).boss_time().has("pattern"))
	assert_true(JudgeLab.effects(w, R.SNAP).is_empty())


func test_slow_build_can_walk_the_entire_route_without_dashing_from_any_corner() -> void:
	for x: float in [-11.4, 11.4]:
		for y: float in [-11.4, 11.4]:
			var s := JudgeLab.fight(Vector2(x, y))
			var w: World = s[0]
			var i := w.actors.index_of(s[1])
			JudgeLab.hush(w, s[1])
			JudgeLab.set_phase(w, s[1], 2)
			w.player.move_speed = 3.0 / 60.0
			w.step(InputFrame.new())
			var t := BossAi.table_of(w, i)
			t.speed = 0.0
			BossTime.resolve_wave(
				w, i, BossAi.entry_of(w, i), t.attacks[t.attack_index(&"time_wave")]
			)
			assert_eq(w.bosses.pk_x.size(), 3)
			var first := -1
			for tick in 240:
				if w.bosses.pk_x.is_empty():
					break
				var target := Vector2(w.bosses.pk_x[0], w.bosses.pk_y[0])
				var dir := (target - w.player_pos()).normalized() * 127.0
				w.step(InputFrame.make(Vector2i(dir.round()), 0, 0, 0, 0))
				if first < 0 and BossSlow.cut(w) < 750:
					first = tick
			assert_between(first, 0, 60, "first orb within one second")
			assert_eq(BossSlow.cut(w), 0, "all speed back within four seconds")
