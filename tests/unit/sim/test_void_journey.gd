extends GutTest
## End-to-end travel with real floor contents and transit ticks. Only the trip
## to each dais and boss door is skipped. Gate approaches use movement input.
const BLUE := Routes.Route.NORMAL
const VOID := Routes.Route.DEEP
const K := ActorStore.Kind
var _repo: ContentRepository
var _definition: RunDefinition


func before_all() -> void:
	_repo = SharedContent.repo()
	_definition = _repo.get_def(&"run", RunSaver.RUN_ID)


func _plan(run: RunState) -> FloorPlan:
	var plan := FloorPlan.next_floor(run, _definition.biomes, {}, false)
	plan.repo = _repo
	plan.build()
	assert_eq(plan.err, "")
	assert_eq(plan.world.floor_index, run.floor_index)
	assert_eq(plan.world.seed_value, run.floor_seed())
	assert_eq(plan.world.deep_threat, run.routes.count(VOID))
	assert_eq(plan.biome.id, &"void" if run.is_void() else _definition.biomes[run.biome_of()])
	return plan


func _continue(plan: FloorPlan) -> FloorPlan:
	var data := RunSaver.payload_of(plan.world, plan.run, plan.run.floor_seed(), PackedByteArray())
	var copy := FloorPlan.continued(RunSaver.RUN_ID, bytes_to_var(var_to_bytes(data)), false)
	copy.repo = _repo
	copy.build()
	assert_eq(copy.err, "")
	assert_eq(copy.world.state_hash(), plan.world.state_hash())
	assert_eq(copy.run.routes, plan.run.routes)
	return copy


func _awaken(w: World) -> void:
	w.actors.set_pos(0, w.floor_layout.purple_pos + Vector2(0.35, 0))
	w.vel = Vector2.ZERO
	w.step(InputFrame.new())
	w.step(InputFrame.make(Vector2i.ZERO, 0, 1000, InputFrame.INTERACT, InputFrame.INTERACT))
	assert_true(PurpleRunes.earned(w))
	assert_eq(w.boss_flow.route_taken, -1)


## Route checks still use a large world hit for the boss. Both Heart gates stop
## even that hit. Drive the two delivery rounds before exercising the exits.
func _complete_heart(w: World) -> void:
	var z := w.boss_fight.abyss
	w.actors.set_pos(0, z.center + Vector2(6, 0))
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 2)
	var i := w.actors.index_of(z.actor_id)
	for n in [2, 3]:
		Damage.hit(w, i, 9999999, 0, 0, w.take_root(), 0, z.center, z.center)
		assert_eq(z.need, n)
		for j in n:
			w.actors.set_pos(0, z.center + Kin.dir(j * 1024) * (z.rules(w).distance_m - 3.0))
			w.dash_cooldown_left = 0
			var dash := InputFrame.new()
			dash.pressed = InputFrame.DASH
			dash.aim_angle = j * 1024
			w.step(dash)
			CombatLab.idle(w, w.player.dash_ticks)
		CombatLab.idle(w, z.rules(w).active_ticks)
		assert_eq(z.state, AbyssState.Mode.RUPTURE)
	Damage.hit(w, i, 9999999, 0, 0, w.take_root(), 0, z.center, z.center)
	CombatLab.idle(w, AbyssState.SKIP_AFTER)
	var skip := InputFrame.new()
	skip.pressed = InputFrame.INTERACT
	w.step(skip)
	w.step(InputFrame.new())
	assert_eq(z.state, AbyssState.Mode.CLEARED)
	assert_eq(w.boss_flow.state, BossFlow.State.OPEN)
	assert_eq(w.boss_flow.route_taken, -1)


func _boss(w: World) -> void:
	var b := w.boss_flow
	w.actors.set_pos(0, w.floor_layout.boss_door_inside(BossFlow.ENTRY_DEPTH_M + 1.2))
	w.vel = Vector2.ZERO
	CombatLab.idle(w, 4)
	assert_eq(b.state, BossFlow.State.FIGHT)
	if w.boss_fight.abyss != null:
		_complete_heart(w)
		return
	for i in range(1, w.actors.size()):
		if w.actors.dead[i] == 0 and w.actors.teams[i] == ActorStore.TEAM_ENEMY:
			w.actors.invuln[i] = 0
			var p := w.actors.pos(i)
			Damage.hit(w, i, 9999999, 0, 0, w.take_root(), 0, p, p)
	CombatLab.idle(w, 2)
	assert_eq(b.state, BossFlow.State.OPEN)
	assert_eq(b.route_taken, -1)


func _walk(plan: FloorPlan, route: int) -> void:
	var w := plan.world
	var b := w.boss_flow
	var f := w.floor_layout
	var gate := f.portal_pos if route == BLUE else f.deep_portal_pos
	var angle := f.portal_angle if route == BLUE else f.deep_portal_angle
	var n := Kin.dir(angle)
	var start := gate + n * (BossFlow.EXIT_DEPTH_M + 0.79)
	var r := w.player.radius_m
	assert_true(EnemyAi.clear_of_walls(w, gate, r), "no invisible collider in the aperture")
	assert_true(EnemyAi.clear_of_walls(w, start, r))
	assert_almost_eq(EnemyAi.clear_run(w, start, angle + 2048, 1.7, r), 1.7, 0.001)
	w.actors.set_pos(0, start)
	w.vel = Vector2.ZERO
	CombatLab.idle(w, BossFlow.PORTAL_FORM_TICKS + 8)
	assert_eq(b.route_taken, -1)
	assert_eq(b.gate_progress(w, route), 1.0)
	var frame := InputFrame.new()
	frame.move = Vector2i(roundi(-n.x * SimTick.MOVE_MAX), roundi(-n.y * SimTick.MOVE_MAX))
	for tick in 72:
		w.step(frame)
		if b.route_taken >= 0:
			break
	assert_eq(b.route_taken, route)
	assert_false(b.gate_open(1 - route))
	CombatLab.idle(w, b.enter_ticks + 2)
	assert_true(b.exited())
	var exits := 0
	for e in w.events_since(0):
		if e.kind == SimEvent.Kind.FLOOR_EXIT:
			exits += 1
			assert_eq(e.amount, route)
	assert_eq(exits, 1)
	var f0 := plan.run.run_floor()
	plan.run.finish_floor(w)
	assert_eq(plan.run.run_floor(), f0 + 1)
	assert_eq(plan.run.routes.size(), f0 + 1)
	assert_eq(plan.run.route_of(f0 + 1), route)


func _scaled_once(plan: FloorPlan) -> void:
	var w := plan.world
	var t := plan.run.table
	var deep := t.deep_scale_permille if plan.run.is_void() else 1000
	var hp := SpawnTable.scale(SpawnTable.per_floor(t.enemy_hp_floor_permille, w.floor_index), deep)
	var dmg := SpawnTable.scale(
		SpawnTable.per_floor(t.enemy_damage_floor_permille, w.floor_index), deep
	)
	for e in ContentCompiler.compile_enemies(_repo):
		if (
			e.kind
			not in [
				K.VOID_KNIGHT,
				K.VOID_STALKER,
				K.VOID_SENTRY,
				K.VOID_RAY,
				K.VOID_BLOOM,
				K.VOID_WEAVER,
				K.VOID_MOTE,
				K.FAULT_REGENT
			]
		):
			continue
		var actual := w.enemy_table(e.kind)
		assert_eq(actual.hp, maxi(1, SpawnTable.scale(e.hp, hp)))
		assert_eq(actual.damage, SpawnTable.scale(e.damage, dmg))
		if e.elite != null:
			assert_eq(actual.elite.damage, SpawnTable.scale(e.elite.damage, dmg))
	var altars := 0
	for i in w.rewards.size():
		if Routes.is_epic_altar(w, i):
			altars += 1
			assert_eq(w.rewards.price[i], 0)
	assert_eq(altars, int(plan.run.is_void()))


func test_both_exits_at_every_earned_stop_on_a_real_five_floor_campaign() -> void:
	var run := SaveLab.run_state(42, 1)
	var schedule := run.biome_order.duplicate()
	var earned := 0
	for level in range(1, 5):
		var plan := _plan(run)
		_scaled_once(plan)
		var w := plan.world
		w.actors.invuln[0] = 30000
		CombatLab.idle(w, w.boss_flow.arrive_left + 1)
		if run.is_void():
			assert_not_null(w.purple, "the next visit still needs fresh runes")
		var late := earned % 2 == 1
		if w.purple != null and not late:
			_awaken(w)
		_boss(w)
		if w.purple != null:
			if late:
				CombatLab.idle(w, BossFlow.PORTAL_FORM_TICKS)
				assert_false(w.boss_flow.gate_open(VOID))
				_awaken(w)
				assert_eq(w.boss_flow.gate_progress(w, BLUE), 1.0)
				assert_lt(w.boss_flow.gate_progress(w, VOID), 0.15)
			earned += 1
			# Fork the same post-boss room. The paused Continue copy takes blue.
			var other := _continue(plan)
			_walk(other, BLUE)
			assert_eq(other.run.biome_order, schedule)
			var ordinary := _plan(other.run)
			assert_eq(ordinary.biome.id, _definition.biomes[schedule[level]])
			assert_false(ordinary.world.boss_flow.deep)
			_scaled_once(ordinary)
			_walk(plan, VOID)
		else:
			_walk(plan, BLUE)
		assert_eq(run.biome_order, schedule)
	var last := _plan(run)
	_scaled_once(last)
	assert_true(last.world.boss_flow.ascension)
	assert_true(last.world.boss_flow.deep)
	assert_null(last.world.purple)
	assert_gte(earned, 2)
	assert_eq(run.routes.count(VOID), earned)


func test_the_last_void_gate_waits_for_the_reveal_and_preserves_history_on_both_branches() -> void:
	for two: bool in [false, true]:
		var profile := ProfileStore.new("")
		if two:
			profile.section("unlocks")[LoopAccess.KEY] = true
		var run := SaveLab.run_state(332, 5)
		run.routes[3] = VOID
		run.routes[4] = VOID
		var plan := _plan(run)
		var w := plan.world
		LoopAccess.prepare(profile, w, false, false)
		var reader := WorldReader.new(w)
		assert_eq(reader.has_loop_device(), two)
		assert_null(w.purple)
		assert_false(reader.has_deep_portal())
		w.actors.invuln[0] = 30000
		CombatLab.idle(w, w.boss_flow.arrive_left + 1)
		_boss(w)
		assert_gte(reader.reveal_tick(), 0)
		assert_false(reader.portal_active())
		w.actors.set_pos(0, reader.loop_device_pos() if two else reader.portal_pos())
		CombatLab.idle(w, Ascension.PORTAL_AT + 5)
		assert_true(reader.portal_active())
		assert_false(reader.gate_open(VOID))
		assert_false(reader.loop_device_active())
		# Resume while the camera owns the scene. The device underfoot must
		# first become fully live, then wait for a fresh approach.
		var copy := _continue(plan)
		w = copy.world
		LoopAccess.prepare(profile, w, false, false)
		reader = WorldReader.new(w)
		assert_gt(reader.reveal_tick(), Ascension.PORTAL_AT)
		CombatLab.idle(w, Ascension.length_ticks(two) - reader.reveal_tick() + 4)
		assert_eq(reader.reveal_tick(), -1)
		assert_eq(reader.loop_device_active(), two)
		assert_eq(w.boss_flow.route_taken, -1)
		assert_eq(w.boss_flow.ascend_choice, Ascension.Choice.NONE)
		var expected := Ascension.Choice.LOOP if two else Ascension.Choice.ASCENSION
		assert_eq(w.boss_flow.gate_underfoot, expected)
		var target := reader.loop_device_pos() if two else reader.portal_pos()
		var outward := Kin.dir(reader.loop_device_angle() if two else reader.portal_angle())
		w.actors.set_pos(0, target + outward * 2.45)
		w.vel = Vector2.ZERO
		CombatLab.idle(w, 3)
		assert_eq(w.boss_flow.gate_underfoot, -1)
		var frame := InputFrame.new()
		frame.move = Vector2i(
			roundi(-outward.x * SimTick.MOVE_MAX), roundi(-outward.y * SimTick.MOVE_MAX)
		)
		for tick in 78:
			w.step(frame)
			if w.boss_flow.route_taken >= 0:
				break
		assert_eq(w.boss_flow.ascend_choice, expected)
		CombatLab.idle(w, w.boss_flow.enter_ticks + 2)
		assert_true(w.boss_flow.exited())
		copy.run.finish_floor(w)
		assert_true(copy.run.is_void(5))
		assert_eq(copy.run.routes.count(VOID), 2)
		assert_eq(copy.run.final_fight, not two)
		assert_eq(copy.run.loop, 2 if two else 1)
		assert_eq(copy.run.run_floor(), 6 if two else 5)
