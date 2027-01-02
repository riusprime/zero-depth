extends RefCounted
## Campaign floors with real tables and an already chosen route. In-memory fixtures only.

const HEROES: Array[StringName] = [&"gun", &"blade", &"summoner", &"engineer"]


static func plan(
	seed_value: int,
	floor_number := 3,
	hero := &"gun",
	loop := 1,
	carry := {},
	legacy := false,
	void_floor := true,
	calm := false
) -> FloorPlan:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := SaveLab.run_state(seed_value, floor_number, hero, 0, repo)
	for cycle in range(2, loop + 1):
		run.loop = cycle
		run.loop_floors += run.table.floors
		run._draw_loop_biomes()
		LoopRules.draw(run)
	run.routes.resize(run.run_floor())
	if void_floor:
		run.routes[run.run_floor() - 1] = Routes.Route.DEEP
		run.purple_floors.append(run.run_floor() - 1)
	if legacy:
		run.forgotten_from = run.run_floor() + 1
	run.carry = carry
	var p := FloorPlan.next_floor(run, def.biomes, {}, calm)
	p.repo = repo
	p.stage_seed = seed_value
	p.build()
	return p


static func layout_error(w: World) -> String:
	var f := w.floor_layout
	var r := f.forgotten_room
	if r < 0 or f.pillar_rooms.size() != 3:
		return "missing chamber or pillars"
	if (
		Shop.present(w)
		or f.shop_room >= 0
		or not f.shop_solids.is_empty()
		or not f.shop_props.is_empty()
	):
		return "vendor"
	var shut := f.arena_rooms.duplicate()
	shut.append_array(f.lockdown_rooms)
	shut.append_array([f.overrun_room, f.timed_room, f.crack_room, f.rune_room])
	if (
		r == f.curse_room
		or shut.has(r)
		or r in [f.boss_room, f.start_room, f.boss_host_room, f.landmark_room, f.portal_room]
	):
		return "room conflict"
	if (
		w.ev.room.has(r)
		or f.pillar_rooms.has(r)
		or f.timed_switch_rooms.has(r)
		or f.purpose_of(r) != &""
	):
		return "reserved site"
	if (
		r in [f.timed_host, f.crack_host, f.rune_host, f.purple_room]
		or Shrines.site_rooms(w).has(r)
	):
		return "secret or shrine"
	if w.elites != null and w.elites.rooms.has(r):
		return "elite"
	if w.breakables != null and w.breakables.room.has(r):
		return "destructible"
	if w.boss_flow.epic_altar_id < 0 or not f.spawn_points[r].is_empty():
		return "spawn or missing epic"
	for pos in w.spawn_points:
		if f.room_of(pos) == r:
			return "ambient spawn"
	for i in w.rewards.size():
		if f.room_of(w.rewards.pos(i)) == r:
			return "reward"
	for pos in w.solids.center:
		if f.room_of(pos) == r:
			return "solid"
	if LockdownRooms.reached(f, shut)[r] == 0:
		return "unreachable"
	shut.append(r)
	var reached := LockdownRooms.reached(f, shut)
	for required in f.pillar_rooms + PackedInt32Array([f.boss_room, f.boss_host_room]):
		if reached[required] != 1:
			return "mandatory detour"
	return ""


static func next(p: FloorPlan) -> FloorPlan:
	p.run.finish_floor(p.world)
	var def: RunDefinition = p.repo.get_def(&"run", RunSaver.RUN_ID)
	var result := FloorPlan.next_floor(p.run, def.biomes, {}, false)
	result.repo = p.repo
	result.stage_seed = p.stage_seed
	result.build()
	return result


static func restore(data: Dictionary) -> FloorPlan:
	var p := FloorPlan.continued(RunSaver.RUN_ID, data, false)
	p.repo = SharedContent.repo()
	p.build()
	return p


static func resume(p: FloorPlan) -> FloorPlan:
	var store := RunSaveStore.new()
	store.write(RunSaver.payload_of(p.world, p.run, p.stage_seed, PackedByteArray()))
	return restore(store.read())


static func enter(w: World) -> void:
	w.boss_flow.arrive_left = 0
	var z := w.forgotten
	w.actors.set_pos(0, ForgottenEncounter.fit(w, z.spawn - Vector2(3.0, 0.0)))
	w.step(InputFrame.new())


static func duel(w: World) -> void:
	enter(w)
	CombatLab.idle(w, ForgottenState.INTRO_TICKS + ForgottenDuel.READY + 1)


static func lethal(w: World, i: int, owner: int) -> void:
	Damage.hit(
		w,
		i,
		99999,
		owner,
		owner,
		w.take_root(),
		SimEvent.TAG_PROJECTILE,
		w.actors.pos(i),
		w.actors.pos(i)
	)


static func finish(w: World) -> void:
	lethal(w, w.actors.index_of(w.forgotten.actor_id), w.actors.ids[0])
	CombatLab.until(
		w,
		func(world: World) -> bool: return world.forgotten.phase == ForgottenState.Phase.REVEAL,
		15
	)
