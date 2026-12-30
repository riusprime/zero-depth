extends "fold_review.gd"
## Live 4.8 wall regression after actual portal loads and death restarts.
## -- void D:/folder [resume]. The replayed save uses Spanish. Stage each boss to
## isolate the covered transitions. Use the normal driver callbacks, colliders,
## input frames, stage build queue, snapshot restore and camera throughout.

const SEED := 1
const PURPLE := Routes.Route.DEEP
const BLUE := Routes.Route.NORMAL


func _initialize() -> void:
	Main.fixed_seed = SEED
	super._initialize()


func _plan() -> FloorPlan:
	var def: RunDefinition = _repo.get_def(&"run", RunSaver.RUN_ID)
	var run := RunState.start(SEED, ContentCompiler.compile_run(def), &"gun")
	run.floor_index = 2
	run.routes.append(BLUE)
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.stage_seed = SEED
	plan.repo = _repo
	plan.build()
	if _variant == "resume":
		TranslationServer.set_locale("es")
		var data := RunSaver.payload_of(plan.world, run, SEED, PackedByteArray())
		plan = FloorPlan.continued(RunSaver.RUN_ID, bytes_to_var(var_to_bytes(data)), false)
		plan.repo = _repo
		plan.build()
	_check(plan.err == "", plan.err)
	return plan


func _check(success: bool, why: String) -> void:
	if not success:
		push_error(why)
		_failed = true


func _region() -> void:
	_main.ui.show()
	await _walls("02-start", 2, false)
	for route: int in [PURPLE, PURPLE, BLUE]:
		if _failed:
			return
		var floor_no := _main.run.floor_index
		if floor_no == 3:
			await _rewards()
		await _travel(route)
		if _failed:
			return
		await _walls("0%d-arrive" % (floor_no + 1), floor_no + 1, route == PURPLE)
	for n in 2:
		if _failed:
			return
		await _die_and_restart(n)
		if _failed:
			return
		await _walls("restart-%d" % (n + 1), 1, false)


func _tick(frame: InputFrame) -> void:
	_world.step(frame)
	_main.driver.ticked.emit()
	if not _main.loads.busy():
		_main.driver.frame_ticked.emit()


func _interact() -> void:
	_tick(InputFrame.make(Vector2i.ZERO, 0, 1000, InputFrame.INTERACT, InputFrame.INTERACT))


func _take() -> void:
	var pick := InputFrame.new()
	pick.pick = 1
	_tick(pick)
	_step(2)
	_check(_world.choosing == -1, "reward stayed open")


func _rewards() -> void:
	var r := _world.rewards
	var i := r.index_of(_world.boss_flow.epic_altar_id)
	_check(i >= 0, "missing epic altar")
	if _failed:
		return
	_put(r.pos(i) + Vector2(0.52, 0))
	_step(1)
	_interact()
	_check(_world.choosing == _world.boss_flow.epic_altar_id, "epic altar did not open")
	if _failed:
		return
	_check(Curses.offer_curse(_world, _world.choosing, 0) < 0, "epic altar offered a curse")
	await _save("03-epic", 218)
	_take()
	for j in r.size():
		if r.kind[j] != RewardStore.Kind.CHEST or Arenas.locked(_world, j):
			continue
		_world.ev.force_curse = true
		_world.shards = 999
		_put(r.pos(j) + Vector2(0.47, 0))
		_step(1)
		_interact()
		if _world.choosing < 0:
			continue
		_check(Curses.offer_curse(_world, _world.choosing, 0) >= 0, "forced cursed offer missing")
		await _save("03-curse", 178)
		_take()
		_check(_world.curses_owned.size() == 1, "curse did not carry")
		print("CROSSING_CURSE ", _world.curses_owned)
		return
	_check(false, "no eligible chest")


func _break_anchors(z: AbyssState, how_many: int) -> void:
	_check(z.state == AbyssState.Mode.CONSUME and z.need == how_many, "missing threshold")
	if _failed:
		return
	for j in how_many:
		# Stage position, but let the real dash and crystal cooldown run.
		for tick in 201:
			if _world.dash_cooldown_left <= 0:
				break
			_step(1)
		_check(_world.dash_cooldown_left <= 0, "dash did not recharge")
		if _failed:
			return
		var angle := j * 1024
		_put(z.anchor(_world, j) - Kin.dir(angle) * 1.73)
		var frame := InputFrame.new()
		frame.aim_angle = angle
		frame.pressed = InputFrame.DASH
		_tick(frame)
		_step(_world.player.dash_ticks + 2)
		_check(AbyssAnchors.count(z.broken) == j + 1, "crystal stayed attached")
		if _failed:
			return
	_step(z.rules(_world).active_ticks + 1)
	_check(z.state == AbyssState.Mode.RUPTURE, "Heart stayed closed")
	_check(AbyssAnchors.count(z.consumed) == how_many and z.failures == 0, "missing crystal")


func _clear_heart(z: AbyssState) -> void:
	var a := _world.actors
	# The doorway seals before the hero reaches the larger court's inner edge.
	_put(z.center + Vector2(9.5, 0.0))
	for tick in _world.tuning.boss_intro_ticks + 45:
		var index := a.index_of(z.actor_id)
		if index > 0 and z.state == AbyssState.Mode.IDLE and a.invuln[index] == 0:
			break
		_step(1)
	_check(z.state == AbyssState.Mode.IDLE, "Heart did not finish rising")
	if _failed:
		return
	for j in 2:
		var actor := a.index_of(z.actor_id)
		_check(actor > 0 and a.dead[actor] == 0, "missing Heart")
		if _failed:
			return
		# This driver records the crossing, so stage the end of a successful defense.
		AbyssAnchors.begin(_world, actor, z)
		_break_anchors(z, j + 2)
		if _failed:
			return
		var id := a.ids[0]
		var amount := Damage.hit(
			_world, actor, 9999999, id, id, _world.take_root(), 0, _world.player_pos(), z.center
		)
		print("CROSSING_HIT ", j, " hit ", amount, " state ", z.state, " need ", z.need)
	_check(z.state == AbyssState.Mode.VICTORY, "death did not trigger")
	print("CROSSING_HEART ", _main.run.floor_index, " first ", z.first_clear, " ticks ", z.length)
	_step(z.length + 2)
	_check(z.state == AbyssState.Mode.CLEARED, "victory did not resolve")


func _travel(route: int) -> void:
	var f := _world.floor_layout
	var b := _world.boss_flow
	_check(_world.purple != null, "missing dais")
	if _failed:
		return
	_put(f.purple_pos + Vector2(0.35, 0))
	_step(1)
	_interact()
	_check(PurpleRunes.earned(_world), "runes did not activate")
	_put(f.boss_door_inside(BossFlow.ENTRY_DEPTH_M + 1.2))
	_step(4)
	_check(b.state == BossFlow.State.FIGHT, "boss room did not seal")
	var z := _world.boss_fight.abyss
	_check((z != null) == _main.run.is_void(), "unexpected guardian")
	if z != null:
		_clear_heart(z)
	if _failed:
		return
	var a := _world.actors
	for i in range(1, a.size()):
		if a.dead[i] == 0 and a.teams[i] == ActorStore.TEAM_ENEMY:
			a.invuln[i] = 0
			Damage.hit(_world, i, 9999999, 0, 0, _world.take_root(), 0, a.pos(i), a.pos(i))
	_step(2)
	_check(b.state == BossFlow.State.OPEN, "boss gate did not open")
	if _failed:
		return
	var pos := f.deep_portal_pos if route == PURPLE else f.portal_pos
	var n := Kin.dir(f.deep_portal_angle if route == PURPLE else f.portal_angle)
	var start := pos + n * (BossFlow.EXIT_DEPTH_M + 0.79)
	_put(start)
	_step(BossFlow.PORTAL_FORM_TICKS + 4)
	_focus(start)
	await _save("0%d-choice" % _main.run.floor_index, 112)
	var walking := InputFrame.new()
	walking.move = Vector2i(roundi(-n.x * SimTick.MOVE_MAX), roundi(-n.y * SimTick.MOVE_MAX))
	for tick in 240:
		_tick(walking if b.route_taken < 0 else InputFrame.new())
		if _main.loads.busy():
			break
	_check(b.route_taken == route and _main.loads.busy(), "gate did not start a covered transit")
	if _main.loads.busy():
		await _main.loads.finished


func _die_and_restart(n: int) -> void:
	var p := _world.player_pos()
	var kind := ActorStore.Kind.CHARGER
	var source := _world.add_enemy(kind, p + Vector2(1.0, 0))
	_world.actors.invuln[0] = 0
	Damage.hit(_world, 0, 9999999, source, source, _world.take_root(), 0, p + Vector2(1.0, 0), p)
	for tick in 250:
		_tick(InputFrame.new())
		if _main._end != null:
			break
	_check(_main._end != null, "no end panel")
	if _failed:
		return
	await _save("death-%d" % (n + 1), 30)
	_main._end.restart_pressed.emit()
	_check(_main.loads.busy(), "restart did not cover")
	if _main.loads.busy():
		await _main.loads.finished


func _walls(label: String, expected: int, in_void: bool) -> void:
	_main.driver.set_physics_process(false)
	_main.driver.set_process(false)
	_main.hints.hide()
	_main.toast.hide()
	_world = _main.driver.world
	_reader = _main.driver.reader
	_world.actors.invuln[0] = 10000000
	_world.spawner = null
	_step(_world.boss_flow.arrive_left + 4)
	_focus(_world.player_pos())
	_check(_main.run.floor_index == expected, "wrong floor")
	_check((_main.run_biome_id() == &"void") == in_void, "wrong biome")
	var before := _world.player_pos()
	var move := InputFrame.new()
	move.move = Vector2i(SimTick.MOVE_MAX, 0)
	_tick(move)
	_check(before != _world.player_pos(), "first move blocked")
	await _save(label, 84)
	# A large entrance can put the structural walls outside the normal camera.
	# Widen the diagnostic image only. A 40 m overview exceeds the regular
	# shadow camera's far clip at abyss depth. Restore it for the actual edge.
	var f := _world.floor_layout
	var room := f.rooms[f.start_room]
	var width := _main.view.rig.view_size
	var camera := _main.view.rig.camera
	var old_far := camera.far
	var old_near := camera.near
	_main.ui.hide()
	camera.near = 0.1
	camera.far = 155.0
	_focus(room.get_center(), maxf(width, 0.63 * (room.size.x + room.size.y)))
	await _save(label + "-walls", 14)
	camera.far = old_far
	camera.near = old_near
	_focus(room.position + room.size * Vector2(0.86, 0.14), width)
	await _save(label + "-edge", 14)
	_focus(_world.player_pos(), width)
	_main.ui.show()
	_check(camera.is_current(), "3D camera inactive at " + label)
	var stats := _main.view.stage.structural_wall_stats()
	_check(stats.nodes > 0 and stats.tris > 0, "no drawn structural walls at " + label)
	print(
		"CROSSING_WALLS ",
		label,
		" seed ",
		_main.run.run_seed,
		" floor ",
		_main.run.floor_index,
		" biome ",
		_main.run_biome_id(),
		" tick ",
		_world.tick,
		" input ",
		_world.player_pos() - before,
		" routes ",
		_main.run.routes,
		" walls ",
		stats,
		" live ",
		_reader.wall_count()
	)
