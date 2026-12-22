extends GutTest
## The run through real input only (v0.3.0 PLAN L3-L4, B): floor 1 shows its card and "Floor 1 · <biome>"; the
## left stick walks to the nearest altar (E and Enter take a card: an item to carry), then through the boss door,
## which seals behind you and starts the biome guardian or a boss from floor 1's pool. The dev
## panel (backtick, then mouse clicks: God mode for the long walk, Kill boss) stands in for the fight; the portal
## opens, the stick walks into it, and floor 2 loads with the items and half the shards kept (v0.5.5 Q-S4), a
## 40 % heal, its own card and HUD line. Pause: Esc freezes the sim and Enter resumes; Restart run from the pause
## menu starts a fresh run.

const LEG_FRAMES := 7000


func after_each() -> void:
	Input.action_release(&"pause")
	for a in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(a)


## Walks the left stick along the flow field toward `target` until `done` is true (or the frame limit).
func _walk(e: E2e, target: Vector2, done: Callable, push: Vector2 = Vector2.ZERO) -> bool:
	var w := e.world()
	var nav := NavField.new()
	nav.build(E2e.walk_walls(w, target))
	nav.flood(target)
	for k in LEG_FRAMES:
		if done.call():
			break
		var p := w.player_pos()
		var dir := nav.direction(p)
		if (target - p).length() < 1.5 or dir == Vector2.ZERO:
			dir = (target - p).normalized() if (target - p).length() > 0.2 else push
		e.stick_toward(dir)
		await e.frames(1)
		if w.player_dead():
			break
	e.stick_toward(Vector2.ZERO)
	return done.call()


func test_through_the_boss_door_and_down_the_portal_to_floor_two() -> void:
	var e := E2e.new(self)
	e.real_start = true  # v0.11.1 T1: the full path (the hub, the portal, the arrival)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var w := e.world()
	var f := w.floor_layout
	var hud: Hud = main.get_node("UI/Hud")
	assert_eq(main.run.floor_index, 1, "a run starts on floor 1")
	assert_eq(w.floor_count, 5, "of five (v0.9.0 FV)")
	var biome_1: BiomeDefinition = ContentRepository.load_all().get_def(
		&"biomes", main.run_biome_id()
	)
	assert_eq(hud.floor_text(), tr("HUD_FLOOR") % [1, tr(biome_1.name_key)], "the HUD names it")
	assert_true(hud.floor_card_showing(), "the floor-title card shows on arrival")
	assert_not_null(main.view.boss_door, "the boss door stands in the layout")
	assert_true(main.view.boss_door.from_model, "the biome's model is in the real floor")
	assert_true(main.view.gate.is_sealed(), "the gate starts dark")
	await e.tap(KEY_QUOTELEFT)
	assert_true(main.is_dev_panel_open())
	await e.click_dev("God")
	assert_true(main.driver.debug.god, "a click on God mode turns it on")
	# Leg 1: the nearest free altar (v0.3.0 E): walk up, E opens its 3-card pick, Enter takes the focused card.
	var altar := E2e.nearest_reward(w, RewardStore.Kind.ALTAR)
	assert_gte(altar, 0, "the floor has an altar")
	var reached: bool = await e.walk_to(
		w.rewards.pos(altar), w.reward_table.interact_radius_m * 0.6
	)
	assert_true(reached, "walked up to an altar")
	await e.tap(KEY_E)
	await e.frames(2)
	assert_gte(w.choosing, 0, "E opened the altar's pick")
	await e.tap(KEY_ENTER)
	await e.frames(2)
	# v0.4.0 BS: an altar's first (focused) card is a new ability while a slot is free.
	assert_eq(w.ability_owned.size(), 2, "took the card: a second ability slot")
	var item := w.ability_owned[1] if w.ability_owned.size() > 1 else -1
	# Leg 2: through the boss door. v0.8.0 BD (owner O83): it stays shut until E opens it.
	var into := Kin.dir(f.boss_door_angle)
	var shut_walls := w.walls.size()
	await e.walk_to(f.boss_door_outside(0.9), 0.5)
	assert_eq(w.boss_flow.door, BossFlow.Door.SHUT, "the boss door is shut")
	assert_eq(hud.boss_door.prompt_text(), tr("BOSS_DOOR_PROMPT"), "its prompt shows by it")
	for k in 60:
		e.stick_toward(into)
		await e.frames(1)
	e.stick_toward(Vector2.ZERO)
	await e.frames(2)
	assert_lt(f.boss_door_depth(w.player_pos()), 0.0, "walking into it: it blocks the way")
	assert_eq(main.view.boss_door.open_amount, 0.0, "its slab is up")
	main.audio.played_log.clear()
	await e.tap(KEY_E)
	assert_eq(w.boss_flow.door, BossFlow.Door.OPENING, "E opens it")
	assert_has(main.audio.played_log, &"boss_door_opening")
	assert_eq(hud.boss_door.prompt_text(), "", "no prompt while it opens")
	await e.frames(BossFlow.DOOR_OPEN_TICKS / 2)
	assert_between(main.view.boss_door.open_amount, 0.2, 0.8, "the slab slides down with the sim")
	await e.frames(BossFlow.DOOR_OPEN_TICKS / 2 + 10)
	assert_eq(w.boss_flow.door, BossFlow.Door.OPEN, "open")
	assert_has(main.audio.played_log, &"boss_door_impact")
	assert_eq(w.walls.size(), shut_walls - 1, "the passage is clear")
	var walls_before := w.walls.size()
	var sealed: bool = await _walk(
		e, f.boss_door_inside(2.0), func() -> bool: return w.boss_flow.door_sealed(), into
	)
	assert_true(sealed, "walking past the boss door seals it")
	if not sealed:
		return
	assert_eq(w.walls.size(), walls_before + 1, "the door is a wall now")
	assert_true(w.boss_alive(), "the boss is up")
	var tower_cues := main.audio.played_log.filter(
		func(cue: StringName) -> bool: return String(cue).begins_with("boss_door_")
	)
	assert_eq(tower_cues, [&"boss_door_opening", &"boss_door_impact"], "the boom is last")
	var boss_i := w.actors.index_of(w.boss_id)
	if biome_1.guardian_id != &"":
		assert_eq(w.boss_tables[w.boss_flow.boss_index].id, biome_1.guardian_id)
	else:
		var pool := ContentCompiler.compile_boss_pool(ContentRepository.load_all(), 1)
		assert_has(pool, w.boss_flow.boss_index, "floor 1's boss comes from floor 1's pool")
	assert_eq(
		w.actors.kinds[boss_i], w.boss_tables[w.boss_flow.boss_index].kind, "the real boss (C's)"
	)
	var arena := w.boss_tables[w.boss_flow.boss_index].arena_cells
	var cells := f.room_cells[f.boss_room].size
	assert_true(
		cells == arena or cells == Vector2i(arena.y, arena.x), "the room has the boss's arena size"
	)
	# A boss room is empty: no interior piece nor solid prop stands in it (BossSchemas.ARENA_MECHANIC_PIECES)
	var inside := f.rooms[f.boss_room].grow(-0.2)
	var pieces := 0
	for i in range(f.slab_first, f.walls.size()):
		if f.walls[i].bounds().intersects(inside):
			pieces += 1
	assert_eq(pieces, 0, "no obstacle in the boss room")
	for k in w.solids.size():
		assert_false(inside.has_point(w.solids.center[k]), "no solid prop in the boss room")
	await e.frames(30)
	assert_true(main.view.boss_door.is_sealed(), "the door view shut")
	assert_lt(main.view.boss_door.open_amount, 0.5, "and its slab is up")
	assert_true(main.view.gate.is_sealed(), "the gate stays dark while the boss lives")
	# The fight is C's: the dev panel's Kill boss stands in.
	await e.click_dev("KillBoss")
	await e.frames(3)
	assert_false(w.boss_alive(), "Kill boss killed it")
	assert_true(main.driver.reader.portal_active(), "the boss's death opens the portal")
	assert_false(main.view.gate.is_sealed(), "the gate lights up")
	# v0.8.0 N18 (owner O76): PB's "explore the rest of the floor" line is gone
	# v0.9.0 DP (owner Q26b): floor 1 never earns the Purple Portal, so its boss opens the gate alone
	assert_eq(hud.gate_text(), tr("HUD_PORTAL_OPEN"), "floor 1 opens one portal")
	var hp_before := w.actors.hp[0]
	var owned := w.ability_owned.duplicate()
	var levels := w.ability_levels.duplicate()
	var items := w.items_owned.duplicate()
	var shards := w.shards  # kills on the way and the boss's purse
	assert_has(owned, item)
	# Leg 3: into the portal.
	var gone: bool = await _walk(
		e,
		f.portal_pos + f.portal_facing() * 1.0,  # in the gate's opening
		func() -> bool: return main.run.floor_index == 2,
		-f.portal_facing()
	)
	assert_true(gone, "walking into the portal goes down")
	if not gone:
		return
	await e.loaded()  # v0.8.0 N12: floor 2 builds over frames behind the portal's cover
	await e.frames(2)
	var w2 := e.world()
	assert_ne(w2, w, "a new floor")
	assert_eq(w2.floor_index, 2)
	assert_eq(w2.ability_owned, owned, "the abilities came along, in slot order")
	assert_eq(w2.ability_levels, levels, "at their levels")
	assert_eq(w2.items_owned, items, "and the items")
	# v0.5.5 EC (owner Q-S4, "Keep half"): half the unspent shards, rounded down.
	assert_eq(w2.shards, shards / 2, "half the shards came along")
	assert_eq(
		w2.player.weapons, PlayerTable.WEAPON_BLADE, "the run's build came along (v0.3.0 L15)"
	)
	assert_eq(w2.floor_index, 2, "chest prices and boss shards read floor 2")
	# v0.9.0 SV: healed 60 % of floor 1's max HP, then the floor's +15 max HP arrives filled
	assert_eq(w2.actors.max_hp[0], 115, "the hero grew 15 max HP")
	assert_eq(w2.actors.hp[0], mini(100, hp_before + 60) + 15, "healed 60 % of max HP, then the 15")
	assert_lt(w2.run_ticks, 30, "the danger clock restarts")
	assert_eq(w2.seed_value, main.run.floor_seed(2), "with floor 2's seed")
	var hud2: Hud = main.get_node("UI/Hud")
	var biome_2: BiomeDefinition = ContentRepository.load_all().get_def(
		&"biomes", main.run_biome_id()
	)
	assert_eq(hud2.floor_text(), tr("HUD_FLOOR") % [2, tr(biome_2.name_key)])
	assert_true(hud2.floor_card_showing(), "floor 2's card")
	assert_string_contains(hud2.floor_card_text(), tr("HUD_MAX_HP_GROWN") % 15, false)
	assert_eq(hud2.item_icon_count(), items.size(), "the carried items' icons")
	assert_true(hud2.ability_squares.visible, "the ability squares (v0.9.5 HU)")
	assert_true(hud2.ability_squares.shown().has(&"attack"), "with the attack")
	assert_true(
		main.get_node("UI/LoadingCover").visible,
		"the floor opens from the portal's cover (v0.8.0 N3)"
	)
	assert_eq(get_errors().size(), 0, "no engine or script error")


func test_esc_pauses_and_enter_resumes() -> void:
	var e := E2e.new(self)
	e.real_start = true  # v0.11.1 T1: the full path (the hub, the portal, the arrival)
	var main: Main = await e.boot()
	await e.start_from_menu()
	await e.frames(5)
	await e.tap(KEY_ESCAPE)
	assert_not_null(main.get_node_or_null("UI/PauseMenu"), "Esc opens the pause menu")
	var tick := e.world().tick
	await e.frames(10)
	assert_eq(e.world().tick, tick, "no ticks while paused")
	await e.tap(KEY_ENTER)  # Resume has focus
	assert_null(main.get_node_or_null("UI/PauseMenu"))
	await e.frames(5)
	assert_gt(e.world().tick, tick, "the sim runs again")


func test_restart_run_from_the_pause_menu() -> void:
	var e := E2e.new(self)
	e.real_start = true  # v0.11.1 T1: the full path (the hub, the portal, the arrival)
	var main: Main = await e.boot()
	await e.start_from_menu()
	await e.frames(5)
	var w := e.world()
	var run_seed := main.run.run_seed
	await e.tap(KEY_ESCAPE)
	await e.tap(KEY_DOWN)  # Resume -> Build (v0.6.5 WN2)
	await e.tap(KEY_DOWN)  # -> Restart run
	await e.tap(KEY_ENTER)
	await e.loaded()  # v0.8.0 N12: the new run builds over frames behind the cover
	await e.frames(3)
	assert_null(main.get_node_or_null("UI/PauseMenu"), "the pause menu closed")
	assert_ne(e.world(), w, "a fresh run")
	assert_eq(main.run.run_seed, run_seed + 1, "with the next seed")
	assert_eq(main.run.floor_index, 1)
	await e.landed()  # v0.8.0 N11: the hero lands on the receiver first
	assert_gt(e.world().tick, 0, "and it runs")
