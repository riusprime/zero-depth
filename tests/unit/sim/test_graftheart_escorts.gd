extends GutTest
## Full tick order (including the native escort AI) and the authored petal fan.

const K := ActorStore.Kind
const S := EnemyAi.State


func _fan(phase: int, player := Vector2(6, 0)) -> World:
	var w := BossLab.world()
	w.bosses.arena = Rect2(-11, -11, 22, 22)
	w.actors.set_pos(0, player)
	w.actors.invuln[0] = 900
	var i := BossLab.ready_boss(w, &"graftheart")
	w.bosses.phase[0] = phase
	BossLab.start(w, i, &"petal_fan")
	return w


func test_a_single_thornback_walks_in_from_one_flank() -> void:
	var w := _fan(0)
	var a := w.actors
	CombatLab.idle(w, 1)
	assert_eq(a.size(), 3)
	assert_eq(a.kinds[2], K.THORNBACK)
	assert_gt(absf(a.pos(2).y), 4.0)
	var start := a.pos(2).distance_to(w.player_pos())
	CombatLab.idle(w, 60)
	assert_eq(a.state[1], S.WINDUP)
	assert_lt(a.pos(2).distance_to(w.player_pos()), start)
	BossLab.start(w, 1, &"petal_fan")
	CombatLab.idle(w, 1)
	assert_eq(a.size(), 3, "no stacking on the next fan")


func test_the_binder_marks_before_the_charge_across_its_lane_even_on_resume() -> void:
	for phase in [1, 2]:
		var w := _fan(phase)
		CombatLab.idle(w, 46)
		var a := w.actors
		assert_eq(a.size(), 3)
		assert_eq(a.kinds[2], K.ROOTBINDER)
		assert_eq(a.state[2], S.WINDUP)
		var copy := BossLab.world()
		assert_eq(WorldSnapshot.apply(copy, WorldSnapshot.take(w)), "")
		for fight: World in [w, copy]:
			CombatLab.idle(fight, 14)
			assert_eq(fight.actors.size(), 4)
			if fight.actors.size() < 4:
				continue
			assert_eq(fight.actors.kinds[3], K.BRIAR_CHARGER)
			assert_eq(fight.actors.state[3], S.SPAWN)
			var p := fight.player_pos()
			var lane := (fight.actors.pos(2) - p).normalized()
			var charge := (fight.actors.pos(3) - p).normalized()
			assert_lt(absf(lane.dot(charge)), 0.4)
			assert_gt(lane.y * charge.y, 0.0, "the opposite flank stays clear")
			CombatLab.idle(fight, 43)
			assert_eq(fight.actors.state[3], S.WINDUP)
			assert_ne(fight.actors.state[2], S.WINDUP)
		assert_eq(copy.state_hash(), w.state_hash())


func test_killing_the_binder_denies_its_follow_up() -> void:
	var w := _fan(1)
	CombatLab.idle(w, 44)
	w.actors.dead[2] = 1
	CombatLab.idle(w, 55)
	assert_false(w.actors.kinds.has(K.BRIAR_CHARGER))


func test_crowded_corners_cannot_force_a_spawn_on_the_player_or_outside_the_room() -> void:
	for point in [Vector2(10, -10), Vector2(-10, 10), Vector2(-10, -10), Vector2(10, 10)]:
		var w := _fan(1, point)
		CombatLab.idle(w, 65)
		for j in range(2, w.actors.size()):
			var at := w.actors.pos(j)
			assert_true(w.bosses.arena.grow(-0.5).has_point(at))
			assert_gt(at.distance_to(point), 4.0)


func test_the_pin_succeeds_with_live_escorts_and_no_new_group_while_pinned() -> void:
	for choice in 2:
		var w := _fan(1)
		CombatLab.idle(w, 103)
		assert_eq(w.actors.size(), 4)
		BossLab.start(w, 1, &"seed_snare")
		var view := WorldReader.new(w).regional_boss()
		var pod: Vector2 = view.spots[choice]
		w.actors.set_pos(0, pod * 1.15)
		CombatLab.idle(w, view.duration - view.window_ticks)
		for j in range(2, w.actors.size()):
			assert_ne(w.actors.state[j], S.WINDUP)
			assert_ne(w.actors.state[j], S.ACTIVE)
		w.actors.set_pos(0, Vector2(0, 6))
		CombatLab.idle(w, view.window_ticks)
		assert_true(WorldReader.new(w).boss_stunned(1))
		CombatLab.idle(w, w.bosses.stagger_t[0] - 1)
		assert_eq(w.actors.size(), 4)
