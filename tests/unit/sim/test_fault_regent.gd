extends GutTest
## A regional elite spends the existing slot. Every strip comes from the same
## locked obb for the warning and hit, across native stepping and Continue.
const K := ActorStore.Kind
const S := EnemyAi.State
const REGENT := K.FAULT_REGENT


func _wind(from: Vector2, wall := false, basic := false) -> World:
	var w := CombatLab.world()
	w.actors.set_pos(0, Vector2.ZERO)
	if wall:
		for d: int in [-1, 1]:
			w.add_wall_now(Obb.make(Vector2(0, 1.08 * d), Vector2(1.0, 0.21), 0))
	Elites.spawn(w, REGENT, from, Elites.Source.DEV)
	w.actors.cd[1] = 10000 if basic else 0
	w.actors.fire_cd[1] = 0 if basic else 10000
	var ticks := CombatLab.until(
		w, func(world: World) -> bool: return world.actors.state[1] == S.WINDUP, 90
	)
	assert_gte(ticks, 0)
	return w


func _strike(w: World) -> void:
	var ticks := CombatLab.until(
		w, func(world: World) -> bool: return world.actors.state[1] == S.ACTIVE, 110
	)
	assert_gte(ticks, 0)
	CombatLab.idle(w, 2)


func test_strips_leave_a_reachable_1_6_metre_escape_after_body_radius() -> void:
	for angle: int in [0, 83, 512, 973, 1024, 1400, 2048, 2261, 2660, 3099, 3852]:
		var w := _wind(Kin.dir(angle) * 5.41)
		var reader := WorldReader.new(w)
		assert_eq(reader.elite_indices(), PackedInt32Array([1]))
		assert_eq(reader.elite_name_key(1), &"ELITE_FAULT_REGENT")
		assert_eq(
			NativeKindTable.mode_of(REGENT, w.enemy_table(REGENT)), NativeKindTable.Mode.SCRIPT
		)
		var mark := reader.telegraph_cue(1)
		assert_eq(mark.shape, &"lanes")
		assert_true(mark.locked)
		assert_eq(mark.obbs.size(), 2)
		var left: Obb = mark.obbs[0]
		var right: Obb = mark.obbs[1]
		assert_almost_eq(left.center, Vector2.ZERO, Vector2.ONE * 0.002)
		var mid := left.center.lerp(right.center, 0.5)
		var free := left.center.distance_to(right.center) - 2 * (w.player.radius_m + left.half.y)
		assert_gt(free, 1.6)
		for signum: int in [-1, 0, 1]:
			for l: int in [-2, 0, 2]:
				var p := mid + left.axis_v * signum * 0.8 + left.axis_u * l
				for lane: Obb in mark.obbs:
					assert_eq(Collide.circle_vs_obb(p, w.player.radius_m, lane), Vector2.ZERO)
		w.actors.set_pos(0, mid)
		CombatLab.idle(w, 65)
		var locked: Array = reader.telegraph_cue(1).obbs
		assert_eq(locked[0].center, left.center)
		assert_eq(locked[1].center, right.center)
		_strike(w)
		assert_eq(CombatLab.player_damage(w).size(), 0)
		assert_true(reader.elite_vulnerable(1))
		CombatLab.idle(w, 84)
		assert_false(reader.elite_vulnerable(1))


func test_locked_collapse_survives_continue_and_both_lanes_hit_only_once() -> void:
	var w := _wind(Vector2(-3.3, 3.75))
	CombatLab.idle(w, 58)
	var copy := World.from_snapshot(WorldSnapshot.take(w), CombatLab.world())
	assert_not_null(copy)
	if copy == null:
		return
	assert_eq(copy.state_hash(), w.state_hash())
	var mark := WorldReader.new(w).telegraph_cue(1)
	var same := WorldReader.new(copy).telegraph_cue(1)
	assert_eq(mark.progress, same.progress)
	for i in 2:
		assert_eq(mark.obbs[i].center, same.obbs[i].center)
		assert_eq(mark.obbs[i].angle, same.obbs[i].angle)
	copy.actors.set_pos(0, mark.obbs[1].center)
	_strike(w)
	_strike(copy)
	assert_eq(CombatLab.player_damage(w), [34])
	assert_eq(CombatLab.player_damage(copy), [34])


func test_wall_check_finds_a_real_opening_and_cause_names_the_attack() -> void:
	var w := _wind(Vector2(-5.3, 0), true)
	var lanes := EliteAi.fault_lanes(w, 1)
	var mid := lanes[0].center.lerp(lanes[1].center, 0.5)
	assert_gt(absf(mid.x), 1.0)
	assert_true(EnemyAi.clear_of_walls(w, mid, w.player.radius_m))
	w.actors.hp[0] = 1
	_strike(w)
	assert_eq(BossCauses.key(w), &"CAUSE_ELITE_FAULT_REGENT_CRUSH")
	var punch := _wind(Vector2(-1.65, 0), false, true)
	punch.actors.hp[0] = 1
	_strike(punch)
	assert_eq(BossCauses.key(punch), &"CAUSE_ELITE_FAULT_REGENT_FIST")


func test_a_regent_is_one_normal_elite_defeat() -> void:
	var w := _wind(Vector2(-4.3, 0.4))
	assert_eq(Elites.alive(w), 1)
	var at := w.actors.pos(1)
	var before := w.kills
	Damage.hit(w, 1, 100000, 0, 0, w.take_root(), 0, at, at)
	CombatLab.idle(w, 4)
	assert_eq(w.kills, before + 1)
	assert_eq(Elites.alive(w), 0)
	assert_eq(w.elites.kill_pos, at)
	assert_gte(w.elites.kill_tick, w.tick - 4)


func test_only_selected_void_slots_change_and_every_shared_kind_remains() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := SaveLab.run_state(42, 4)
	run.routes[3] = Routes.Route.DEEP
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.repo = repo
	plan.build()
	assert_eq(plan.err, "")
	var w := plan.world
	var before := Elites.mark(
		w.floor_layout, w.elite_rules, w.floor_index, Lockdowns.taken_rooms(w)
	)
	if w.elites != null:
		assert_eq(before[0], w.elites.rooms)
		for k in w.elites.rooms.size():
			var kind := Elites.regional_kind(w, before[1][k], before[0][k])
			assert_eq(w.elites.room_kinds[k], kind)
	var regents := 0
	var remaining := {}
	for room in 300:
		var old: int = Elites.KINDS[room % 3]
		var replacement := Elites.regional_kind(w, old, room)
		if replacement == REGENT:
			regents += 1
		else:
			assert_eq(replacement, old)
			remaining[replacement] = true
	assert_between(regents, 65, 135)
	assert_eq(remaining.size(), 3)
	w.roster_kinds.clear()
	for room in 300:
		assert_eq(Elites.regional_kind(w, K.CONDUIT, room), K.CONDUIT)
