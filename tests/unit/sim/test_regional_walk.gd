extends GutTest
## Every floor uses the same hero input and actual collision data. No teleport,
## no wall removal. The hero is invulnerable and the boss fight is expedited.
## These walks complement the real-screen, pad-driven purple portal test.
const VOID := Routes.Route.DEEP
const BLUE := Routes.Route.NORMAL


func _move(w: World, target: Vector2, close: float, stop: Callable = Callable()) -> bool:
	var nav := NavField.new()
	nav.build(E2e.walk_walls(w, target))
	nav.flood(E2e._free_goal(nav, target))
	var frame := InputFrame.new()
	var delta := Vector2.ZERO
	for tick in 3600:
		var p := w.player_pos()
		delta = target - p
		if stop.is_valid() and stop.call():
			return true
		if not stop.is_valid() and delta.length() < close:
			CombatLab.idle(w, 10)
			return true
		var dir := nav.direction(p)
		if dir == Vector2.ZERO and delta.length() >= 1.5:
			for reach: float in [0.6, 1.0]:
				for a in 8:
					var v := Kin.dir(a * 512)
					if dir == Vector2.ZERO and nav.direction(p + v * reach) != Vector2.ZERO:
						dir = v
		if dir == Vector2.ZERO or delta.length() < 1.5:
			dir = delta.normalized()
		frame.move = Vector2i(roundi(dir.x * SimTick.MOVE_MAX), roundi(dir.y * SimTick.MOVE_MAX))
		w.step(frame)
	gut.p("STALLED from %s to %s (%s)" % [w.player_pos(), target, delta])
	return false


func _use(w: World) -> void:
	w.step(InputFrame.make(Vector2i.ZERO, 0, 1000, InputFrame.INTERACT, InputFrame.INTERACT))
	CombatLab.idle(w, 3)


func _clear_boss(w: World) -> void:
	for i in range(1, w.actors.size()):
		if w.actors.dead[i] == 0 and w.actors.teams[i] == ActorStore.TEAM_ENEMY:
			w.actors.invuln[i] = 0
			var p := w.actors.pos(i)
			Damage.hit(w, i, 9999999, 0, 0, w.take_root(), 0, p, p)
	CombatLab.idle(w, BossFlow.PORTAL_FORM_TICKS + 8)


func test_walk_from_the_entry_to_an_earned_route_in_each_region() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var ids := def.biomes.duplicate()
	ids.append(&"void")
	for i in ids.size():
		var id: StringName = ids[i]
		var run := SaveLab.run_state(42, 3, &"gun")
		if id == &"void":
			run.routes[2] = VOID
			run.purple_floors.append(2)
		else:
			run.biome_order[2] = i
		var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
		plan.repo = repo
		plan.build()
		assert_eq(plan.err, "")
		assert_eq(plan.biome.id, id)
		var w := plan.world
		var f := w.floor_layout
		var b := w.boss_flow
		w.actors.invuln[0] = 60000
		CombatLab.idle(w, b.arrive_left + 1)
		assert_not_null(w.purple, id)
		if w.purple == null:
			continue
		var there := _move(w, f.purple_pos, 1.38)
		assert_true(there, "%s dais" % id)
		if not there:
			continue
		_use(w)
		assert_true(PurpleRunes.earned(w), id)
		assert_eq(b.route_taken, -1)
		there = _move(w, f.boss_door_outside(0.9), 0.53)
		assert_true(there, "%s door" % id)
		if not there:
			continue
		_use(w)
		CombatLab.idle(w, BossFlow.DOOR_OPEN_TICKS + 1)
		assert_eq(b.door, BossFlow.Door.OPEN, id)
		there = _move(w, f.boss_door_inside(2.0), 0.0, func() -> bool: return b.door_sealed())
		assert_true(there, "%s inside" % id)
		if not there:
			continue
		_clear_boss(w)
		assert_true(b.gate_open(VOID))
		assert_true(b.gate_open(BLUE))
		var route := VOID if i % 2 == 1 else BLUE
		var gate := f.deep_portal_pos if route == VOID else f.portal_pos
		var at_gate := func() -> bool: return b.state == BossFlow.State.ENTERING
		assert_true(_move(w, gate, 0.0, at_gate), "%s exit" % id)
		assert_eq(b.route_taken, route, id)
		assert_false(w.player_dead())
		gut.p("REGION_WALK %s route %d tick %d" % [id, b.route_taken, w.tick])
