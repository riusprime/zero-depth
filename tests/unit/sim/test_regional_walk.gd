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
		_aim_at_live_wire(w, frame)
		w.step(frame)
	gut.p("STALLED from %s to %s (%s)" % [w.player_pos(), target, delta])
	return false


## Wire Weavers can close the route after the field has been computed. Use
## the equipped gun on the nearer post to break a live cable in our way.
func _aim_at_live_wire(w: World, frame: InputFrame) -> void:
	frame.held = 0
	var p := w.player_pos()
	var best := INF
	for k in w.ruins_rocks.cable_count():
		if RuinsRocks.cable_distance(w, k, p) > 1.8:
			continue
		for post in RuinsRocks.cable_ends(w, k):
			var to := post - p
			var d := to.length()
			if d < best:
				best = d
				frame.aim_angle = Kin.angle_of(to)
				frame.aim_dist_cm = roundi(100.0 * d)
				frame.held = InputFrame.SHOOT


func _use(w: World) -> void:
	w.step(InputFrame.make(Vector2i.ZERO, 0, 1000, InputFrame.INTERACT, InputFrame.INTERACT))
	CombatLab.idle(w, 3)


## Walk the disc, stage a successful defense and drive each real delivery
## with movement, cooldowns, contact and crystal travel time.
func _clear_heart(w: World) -> void:
	var z := w.boss_fight.abyss
	var inside := func() -> bool: return z.state != AbyssState.Mode.APPROACH
	if not _move(w, z.center, 0.0, inside):
		fail_test("did not enter the Heart court")
		return
	CombatLab.idle(w, w.tuning.boss_intro_ticks + 2)
	for need in [2, 3]:
		AbyssAnchors.begin(w, w.actors.index_of(z.actor_id), z)
		assert_eq(z.state, AbyssState.Mode.CONSUME)
		assert_eq(z.need, need)
		var first := ((Kin.angle_of(w.player_pos() - z.center) + 512) / 1024) % 4
		for tick in z.duration + z.rules(w).active_ticks:
			if z.state != AbyssState.Mode.CONSUME or z.failures > 0:
				break
			var frame := InputFrame.new()
			var count := AbyssAnchors.count(z.broken)
			if count < need:
				var to := z.anchor(w, (first + count) % 4) - w.player_pos()
				frame.aim_angle = Kin.angle_of(to)
				if to.length() > 1.2:
					frame.move = InputLatch.quantize_move(to.normalized())
				if to.length() < 3.2 and not w.is_dashing() and w.dash_cooldown_left == 0:
					frame.pressed = InputFrame.DASH
					frame.move = InputLatch.quantize_move(to.normalized())
			w.step(frame)
		assert_eq(z.failures, 0)
		assert_eq(AbyssAnchors.count(z.consumed), need)
		assert_eq(z.state, AbyssState.Mode.RUPTURE)
		if z.state != AbyssState.Mode.RUPTURE:
			return
		_hit_heart(w, z)
	assert_eq(z.state, AbyssState.Mode.VICTORY)
	CombatLab.idle(w, z.length + 2)
	assert_eq(z.state, AbyssState.Mode.CLEARED)


func _hit_heart(w: World, z: AbyssState) -> void:
	var i := w.actors.index_of(z.actor_id)
	Damage.hit(w, i, 9999999, 0, 0, w.take_root(), 0, z.center, z.center)


func _clear_boss(w: World) -> void:
	if w.boss_fight.abyss != null:
		_clear_heart(w)
		CombatLab.idle(w, BossFlow.PORTAL_FORM_TICKS + 8)
		return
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
		var there := false
		if id == &"void":
			assert_null(w.purple)
			assert_false(WorldReader.new(w).has_deep_portal())
			assert_eq(f.pillar_rooms.size(), 3)
			for room in f.pillar_rooms:
				var at := f.rooms[room].get_center()
				assert_true(_move(w, at, 1.65), "reach chamber %d" % room)
				CombatLab.idle(w, VoidPillars.CHARGE_TICKS)
			CombatLab.idle(w, VoidPillars.PAN_TICKS + 1)
			assert_eq(b.door, BossFlow.Door.OPEN)
		else:
			assert_not_null(w.purple, id)
			if w.purple == null:
				continue
			there = _move(w, f.purple_pos, 1.38)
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
		assert_eq(b.gate_open(VOID), id != &"void")
		assert_true(b.gate_open(BLUE))
		var route := VOID if id != &"void" and i % 2 == 1 else BLUE
		var gate := f.deep_portal_pos if route == VOID else f.portal_pos
		var at_gate := func() -> bool: return b.state == BossFlow.State.ENTERING
		assert_true(_move(w, gate, 0.0, at_gate), "%s exit" % id)
		assert_eq(b.route_taken, route, id)
		assert_false(w.player_dead())
		gut.p("REGION_WALK %s route %d tick %d" % [id, b.route_taken, w.tick])
