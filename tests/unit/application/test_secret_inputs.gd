extends GutTest
## Exercise the same world scripts the portal selects, including the two
## campaign heroes whose commands are filtered before World.step.

enum Move { DASH, BURST, BLINK, ROOTED, NO_MOVEMENT }
const Roster := preload("res://src/app/character_trial/roster.gd")
const SEED := 40  # test_e2e_cracked_wall's ordinary room, without forcing a crack.
const FINAL_SEED := 52


func _heroes() -> Array[StringName]:
	var ids: Array[StringName] = []
	for def: BuildDefinition in Roster.portal_defs(SharedContent.repo()):
		ids.append(def.id)
	for id: StringName in [&"blade", &"gun", &"summoner", &"engineer"]:
		assert_true(ids.has(id), String(id))
	return ids


func _room(id: StringName, final: bool, fresh := true) -> World:
	var repo := SharedContent.repo()
	var plan: FloorPlan
	if final:
		var run := FinalLab.run_state(FINAL_SEED, id)
		run.heart_room = true
		var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
		plan = FloorPlan.next_floor(run, def.biomes.duplicate(), {}, true)
	else:
		plan = FloorPlan.new_run(RunSaver.RUN_ID, SEED, id, true)
	plan.repo = repo
	plan.build()
	var w := plan.world
	assert_eq(plan.err, "")
	assert_eq(plan.run.build_id, id)
	assert_eq(w is Roster.Hero, Roster.enabled(id))
	assert_true(w.breakables != null and w.breakables.has_crack(), String(id))
	w.boss_flow.set_transit(true, false)
	w.spawner = null
	# Continue restores into the original floor before the first tick raises the slab.
	if fresh:
		w.step(InputFrame.new())
		assert_eq(w.breakables.crack_up, 1)
	return w


func _enter(w: World, kind: int) -> void:
	var press := InputFrame.DASH
	var distance := 1.15
	match kind:
		Move.BLINK:
			assert_true(Abilities.grant(w, Abilities.index_of_kind(w, AbilityTable.Kind.BLINK)))
			assert_true(Abilities.blink_ready(w))
			press = InputFrame.UTILITY
		Move.ROOTED:
			assert_true(Curses.add(w, EventLab.curse_index(w, &"rooted")))
			distance = 0.62
		Move.NO_MOVEMENT:
			w.player.dash_distance_m = 0.0
			distance = 0.62
		Move.BURST:
			# One simulated tick crosses the entire slab, including a turned arena.
			w.player.dash_ticks = 1
			w.player.dash_distance_m = 4.0
	CrackLab.face_wall(w, distance)
	var start := w.player_pos()
	var tick := w.tick
	CrackLab.press(w, press, w.player.dash_ticks + 2)
	if kind in [Move.NO_MOVEMENT, Move.ROOTED]:
		assert_eq(w.dash_cooldown_left, 0)
		assert_eq(w.dash_ticks_left, 0)
		assert_lt(w.player_pos().distance_to(start), 0.02)
	elif kind == Move.BLINK:
		assert_gte(w.blink_tick, tick)
		assert_false(Abilities.blink_ready(w))
	else:
		assert_gt(w.dash_cooldown_left, 0)
	if kind == Move.BURST:
		assert_lte(w.breakables.crack_break_tick, tick + 1)


func _one_opening(id: StringName, final: bool, mode: int) -> void:
	var w := _room(id, final)
	var b := w.breakables
	var f := w.floor_layout
	var reader := WorldReader.new(w)
	var tag := "%s, final=%s, action=%s" % [id, final, Move.keys()[mode]]
	var count := w.rewards.size()
	var loot := b.crack_reward_id
	assert_true(reader.hidden_rooms().has(f.crack_room), tag)
	if not final:
		assert_true(reader.reward_hidden(w.rewards.index_of(loot)), tag)
	_enter(w, mode)
	assert_eq(b.crack_broken, 1, tag)
	assert_eq(b.crack_up, 0, tag)
	assert_false(reader.hidden_rooms().has(f.crack_room), tag)
	assert_gte(b.crack_break_tick, 0, tag)
	assert_eq(b.crack_hit_tick, b.crack_break_tick, tag)
	assert_eq(w.rewards.size(), count)
	if final:
		assert_true(w.heart.relic_here(w))
		assert_eq(w.heart.door, HeartRoom.Door.SEALED)
		assert_false(HeartRoom.door_opens(w))
	else:
		assert_eq(b.crack_reward_id, loot)
		assert_false(reader.reward_hidden(w.rewards.index_of(loot)), tag)


func test_the_complete_portal_roster_can_dash_or_blink_through_both_doors() -> void:
	for id in _heroes():
		for final: bool in [false, true]:
			for mode: int in [Move.DASH, Move.BURST, Move.BLINK]:
				_one_opening(id, final, mode)


func test_contextual_input_opens_only_the_crack_on_both_maps_for_every_hero() -> void:
	for id in _heroes():
		for final: bool in [false, true]:
			for mode: int in [Move.ROOTED, Move.NO_MOVEMENT]:
				_one_opening(id, final, mode)


func test_saved_discoveries_and_rewards_do_not_repeat_for_any_campaign_hero() -> void:
	for id in _heroes():
		for final: bool in [false, true]:
			var w := _room(id, final)
			_enter(w, Move.DASH)
			var before := w.breakables.crack_break_tick
			var loot := w.breakables.crack_reward_id
			var count := w.rewards.size()
			var snap := WorldSnapshot.take(w)
			var restored := _room(id, final, false)
			assert_eq(WorldSnapshot.apply(restored, snap), "", String(id))
			assert_eq(restored.state_hash(), w.state_hash(), String(id))
			restored.dash_cooldown_left = 0
			CrackLab.dash(restored)
			assert_eq(restored.breakables.crack_break_tick, before)
			assert_eq(restored.breakables.crack_reward_id, loot)
			assert_eq(restored.rewards.size(), count)
			if final:
				var at := restored.floor_layout.heart_door
				restored.actors.set_pos(0, at + Vector2.UP * 1.2)
				restored.dash_cooldown_left = 0
				var press := InputFrame.DASH | InputFrame.INTERACT
				var aim := Kin.angle_of(Vector2.DOWN)
				restored.step(InputFrame.make(Vector2i.ZERO, aim, 300, press, press))
				HeartRoom.press_door(restored)
				assert_eq(restored.heart.door, HeartRoom.Door.SEALED)
				assert_eq(restored.heart.door_tick, -1)


func test_parallel_dashes_and_a_real_nearby_explosion_never_open_the_room() -> void:
	for id in _heroes():
		var w := _room(id, false)
		CrackLab.face_wall(w, 0.65)
		var aim := CrackLab.toward_wall(w)
		var side := Kin.dir(aim)
		var move := Vector2i(Vector2(-side.y, side.x) * SimTick.MOVE_MAX)
		var dash := InputFrame.DASH
		# The stick determines travel even though the reticle is on the crack.
		w.step(InputFrame.make(move, aim, 300, dash, dash))
		assert_gt(w.dash_ticks_left, 0)
		for j in w.player.dash_ticks + 1:
			w.step(InputFrame.new())
		assert_eq(w.breakables.crack_broken, 0)
		var b := w.breakables
		b.add(CrackLab.before_wall(w, 0.71), Breakables.Kind.EXPLOSIVE, 0, 0, 0)
		var barrel := b.pos.size() - 1
		Breakables.hit(w, barrel)
		for j in 65:
			w.step(InputFrame.new())
		assert_eq(b.broken[barrel], 1)
		assert_eq(b.crack_up, 1, String(id))
		assert_eq(b.crack_hit_tick, -1)
