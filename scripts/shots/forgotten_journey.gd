extends "forgotten_self.gd"
## Follow the duel through the three pillars, Heart, two portal loads,
## death and restart. Wear the real blessing. Stage travel and unrelated
## bosses, as in transition_route and the Heart save checks. QA only.
## -s scripts/shots/forgotten_journey.gd -- void build/route normal blade 10 3

var _soul_id: StringName
var _old_views: Array[WeakRef] = []


func _region() -> void:
	await super._region()
	if _failed or _args.has("--play"):
		return
	_record = false
	_soul_id = _world.soul.id
	if not await _heart():
		return
	for destination in range(_destination + 1, mini(6, _destination + 3)):
		if destination > _destination + 1 and not await _ordinary_boss():
			return
		if not await _gate(destination):
			return
	await _restart()


func _require(condition: bool, message: String) -> bool:
	if not condition:
		_failed = true
		push_error("ROUTE " + message)
	return condition


func _stage(at: Vector2) -> void:
	_put(at)
	_main.view.rig.snap_to(SimPlane.to_3d(at, 0.55))


func _heart() -> bool:
	var w := _world
	var b := w.boss_flow
	var f := w.floor_layout
	if not _require(
		b.door == BossFlow.Door.SHUT and b.pillar_ticks.count(0) == 3,
		"the optional fight touched the Heart gate"
	):
		return false
	w.actors.invuln[0] = 1 << 23
	w.spawner = null
	for k in f.pillar_rooms.size():
		var p := f.rooms[f.pillar_rooms[k]].get_center()
		_stage(p + Vector2(1.48, 0))
		_step(VoidPillars.CHARGE_TICKS)
		if not _require(b.pillar_ticks[k] == VoidPillars.CHARGE_TICKS, "pillar %d" % k):
			return false
		if k == 1:
			await _save("pillars", 12)
	_step(VoidPillars.PAN_TICKS + 1)
	if not _require(b.door == BossFlow.Door.OPEN, "the Heart gate did not open"):
		return false
	var z := w.boss_fight.abyss
	_stage(z.center + Vector2(5.1, -6.9))
	_step(w.tuning.boss_intro_ticks + 8)
	if not _require(z.defending(), "Heart defense missing"):
		return false
	await _save("heart", 12)
	z.phase = 2
	z.shift(AbyssState.Mode.RUPTURE, 540)
	w.bosses.phase[0] = 2
	var i := w.actors.index_of(z.actor_id)
	Damage.share(w, i, w.actors.max_hp[i], w.actors.ids[0], z.center, &"echo")
	if not _require(z.state == AbyssState.Mode.VICTORY, "Heart final strike failed"):
		return false
	_step(z.length + BossFlow.PORTAL_FORM_TICKS + 2)
	print(
		"ROUTE pillars=",
		b.pillar_ticks,
		" heart=",
		z.state,
		" reward=",
		w.legendary_id,
		" first=",
		z.first_clear,
		" bonus=",
		w.legendary_picks,
		" soul=",
		w.soul.carry()
	)
	await _save("altar", 8)
	return _require(b.portal_active() and w.legendary_id > 0, "missing altar or gate")


func _ordinary_boss() -> bool:
	_world.actors.invuln[0] = 1 << 23
	_world.spawner = null
	_stage(_world.floor_layout.boss_door_inside(2.5))
	_step(_world.tuning.boss_intro_ticks + 6)
	var i := _world.actors.index_of(_world.boss_id)
	if not _require(i > 0, "missing ordinary boss"):
		return false
	_world.actors.invuln[i] = 0
	Lab.lethal(_world, i, 0)  # Existing world-owned boss shortcut bypasses phase gates.
	_step(BossFlow.PORTAL_FORM_TICKS + 12)
	return _require(_world.boss_flow.portal_active(), "ordinary boss gate stayed shut")


func _gate(floor_number: int) -> bool:
	var f := _world.floor_layout
	var at := f.portal_pos + Kin.dir(f.portal_angle) * (FloorLayout.GATE_HALF_DEPTH + 0.6)
	var first := floor_number == _destination + 1
	if first and _soul_id == BoundSoul.COLLECTOR:
		ShardDrops.collect_all(_world)
		_world.shards = 81
		ShardDrops.drop(_world, f.boss_spawn + Vector2.UP, 22)
	if first and _soul_id == BoundSoul.FORSAKEN:
		_world.actors.hp[0] = 10
	var old := _main.driver
	_old_views.append(weakref(_main.view.forgotten))
	_stage(at)
	for n in 180:
		_input_tick(InputFrame.new())
		if _reader.outcome() == 3:
			break
		await process_frame
	if not _require(_reader.outcome() == 3, "portal crossing timed out"):
		return false
	if not await _arrive(old, floor_number):
		return false
	var s := _world.soul
	if not _require(
		s != null and s.id == _soul_id and _main.view.forgotten != null, "soul lost at load"
	):
		return false
	print(
		"ROUTE f",
		floor_number,
		" ",
		_main.run_biome_id(),
		" ",
		s.read(_world),
		" hp=",
		_world.actors.hp[0],
		"/",
		_world.actors.max_hp[0],
		" shards=",
		_world.shards,
		" lost=",
		_world.shards_left_behind,
		" rooms=",
		_world.floor_layout.rooms.size()
	)
	if first and not _check_receipt(s):
		return false
	_step(_world.boss_flow.arrive_left + 2)
	_main.view.rig.settle_follow()
	await _save("arrival-%d" % floor_number, 12)
	print("RECEIPT ", _main._hud._floor_card_shards.text, " ", _main._hud._floor_card_hp.text)
	_main._hud._process(3.0)
	_main.view.rig.settle_follow()
	print("FILM biome ", floor_number, " ", Engine.get_frames_drawn())
	for n in 150:
		var frame := InputFrame.make(Vector2i(84, 84) if n < 83 else Vector2i.ZERO, 512, 400, 0, 0)
		_input_tick(frame)
		if first and _args.has("--movie"):
			await _capture_frame()
		else:
			await RenderingServer.frame_post_draw
	await _save("biome-%d" % floor_number, 8)
	print("FILM end ", floor_number, " ", Engine.get_frames_drawn())
	await _wall("walls-%d" % floor_number)
	var visible := _main.view.forgotten.follower.ball.is_visible_in_tree()
	return _require(visible != s.spent, "soul visibility after portal")


func _check_receipt(s: BoundSoul) -> bool:
	match _soul_id:
		BoundSoul.COLLECTOR:
			return _require(
				_world.shards == 77 and _world.shards_left_behind == 26, "wrong Collector receipt"
			)
		BoundSoul.FORSAKEN:
			return _require(s.healed > 0, "missing Forsaken receipt")
		BoundSoul.DEVOURER:
			return _require(s.read(_world).ready, "Devourer did not refresh")
	return true


func _arrive(old: SimDriver, floor_number: int) -> bool:
	for frame in 3600:
		await process_frame
		if _main.driver == null or _main.driver == old or _main.view == null:
			continue
		if _main.loads.busy() or _main.loads.cover.showing():
			continue
		if not _require(_main.run.floor_index == floor_number, "unexpected floor after load"):
			return false
		_main.driver.set_physics_process(false)
		_main.driver.set_process(false)
		_main.hints.set_covered(true)
		_world = _main.driver.world
		_reader = _main.driver.reader
		return true
	return _require(false, "load timed out")


func _wall(label: String) -> void:
	var layout := _world.floor_layout
	var edge := layout.door_approaches(layout.start_room, 2.1)[0]
	_stage(edge)
	_step(3)
	_main.view.rig.settle_follow()
	await _save(label, 14)


func _restart() -> void:
	var old := _main.driver
	_world.actors.invuln[0] = 0
	Lab.lethal(_world, 0, 999)
	if not _world.player_dead():
		_step(BoundSoul.GRACE + 5)
		Lab.lethal(_world, 0, 999)
	_step(Main.END_PANEL_DELAY_TICKS + 2)
	if not _require(
		_main._end != null and _main.run_recap().get("soul", {}).get("id") == _soul_id,
		"missing soul in death recap"
	):
		return
	await _save("recap", 18)
	_old_views.append(weakref(_main.view.forgotten))
	_main.restart()
	if not await _arrive(old, 1):
		return
	_step(_world.boss_flow.arrive_left + 2)
	_main._hud._process(3.0)
	_main.view.rig.settle_follow()
	await _save("restart", 50)
	await _wall("restart-wall")
	for ref in _old_views:
		_require(ref.get_ref() == null, "old soul view retained")
	_require(_world.soul == null and _main.view.forgotten == null, "soul survived restart")
	print(
		"ROUTE restart seed=",
		_main.run.run_seed,
		" floor=",
		_main.run.floor_index,
		" biome=",
		_main.run_biome_id(),
		" failed=",
		_failed
	)
