extends GutTest
## v0.9.0 DP (owner Q26b: "the purple portal should be linked to one of the new puzzles or events, not be there as
## default"; "one of the event rooms, in a big room, has activation purple runes, that make the screen shake so you
## know something happened, but then when you kill the boss the purple portal appears") through
## main.tscn with real input only. The dev panel (backtick, mouse clicks: God mode for the walks, Kill boss) stands in
## for the fights, as in test_e2e_routes (opened again on floor 2: a new floor drops it). Run seed SEED: floor 1 has
## no purple runes and its boss opens the gate alone; the stick walks into it. Floor 2 holds the purple-rune room
## (asserted below): the stick walks to the dais, the shared prompt reads "Awaken", E awakens it: the runes light one
## after another while the camera vibrates. The boss then opens the violet Purple Portal beside the gate; the stick
## walks into it, and floor 3 is The Void (its card says so, its enemies are ×1.25 on top of the floor, its epic
## altar stands, the dedicated cliff and abyss replace the old haze, T + 1).

## Run seed SEED: floor 2 holds the purple runes (found with SaveLab.floor_world(SEED, 2), asserted below).
const SEED := 1
const LEG_FRAMES := 7000


func after_each() -> void:
	E2e.center_sticks()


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
	return done.call()


## Opens the boss door (E), walks in, kills the boss (the dev panel). True once the boss is dead.
func _beat_boss(e: E2e) -> bool:
	var w := e.world()
	var f := w.floor_layout
	assert_true(await e.open_boss_door(), "E opened the boss door")
	var into := Kin.dir(f.boss_door_angle)
	var sealed: bool = await _walk(
		e, f.boss_door_inside(2.0), func() -> bool: return w.boss_flow.door_sealed(), into
	)
	e.stick_toward(Vector2.ZERO)
	assert_true(sealed, "walked through the boss door")
	if not sealed:
		return false
	await e.frames(30)
	await e.click_dev("KillBoss")
	await e.frames(3)
	return w.boss_flow.portal_active()


## Walks into the gate at `pos` facing `angle` until the way in starts, then waits for floor `next`.
func _take_gate(e: E2e, main: Main, pos: Vector2, angle: int, next: int) -> bool:
	var w := e.world()
	await e.frames(BossFlow.PORTAL_FORM_TICKS + 5)
	var facing := Kin.dir(angle)
	var entered: bool = await _walk(
		e,
		pos + facing * 1.0,
		func() -> bool: return w.boss_flow.state == BossFlow.State.ENTERING,
		-facing
	)
	e.stick_toward(Vector2.ZERO)
	assert_true(entered, "the gate takes the hero")
	var held := 0
	while main.run.floor_index < next and held < 300:
		held += 1
		await e.frames(1)
	assert_eq(main.run.floor_index, next, "floor %d started" % next)
	return entered and main.run.floor_index == next


func test_awaken_the_purple_runes_and_the_boss_opens_the_purple_portal() -> void:
	var e := E2e.new(self)
	e.real_start = true  # v0.11.1 T1: the full path (the hub, the portal, the arrival)
	var main: Main = await e.boot(null, null, SEED)
	await e.start_from_menu()
	var w := e.world()
	var reader := main.driver.reader
	assert_null(w.purple, "this seed has no site on floor 1")
	assert_false(reader.has_deep_portal(), "this seed has no Purple Portal on floor 1")
	await e.tap(KEY_QUOTELEFT)  # the dev panel stays open (closing it drops its tools)
	await e.click_dev("God")
	assert_true(await _beat_boss(e), "floor 1's boss is dead")
	assert_true(reader.gate_open(WorldReader.ROUTE_NORMAL), "the gate is open")
	assert_false(reader.gate_open(WorldReader.ROUTE_DEEP), "and no Deep gate beside it")
	var f := w.floor_layout
	if not await _take_gate(e, main, f.portal_pos, f.portal_angle, 2):
		return
	await e.landed()
	var w2 := e.world()
	var f2 := w2.floor_layout
	reader = main.driver.reader
	assert_not_null(w2.purple, "floor 2 holds the purple runes")
	if w2.purple == null:
		return
	assert_false(reader.has_deep_portal(), "not earned yet")
	await e.tap(KEY_QUOTELEFT)  # a new floor's dev panel: God again for the walks
	await e.click_dev("God")
	var view := main.view.purple
	assert_not_null(view, "the dais and its runes are drawn")
	assert_false(view.lit, "dim")
	assert_true(await e.walk_to(f2.purple_pos, 1.0), "walked to the dais")
	await e.frames(2)
	var hud: Hud = main.get_node("UI/Hud")
	assert_eq(hud.interact.prompt_text(), tr("APPROACH_PYLON_PROMPT"), "the shared prompt: Awaken")
	var rig := main.view.rig
	await e.tap(KEY_E)
	await e.frames(2)
	assert_true(PurpleRunes.earned(w2), "E awakened the runes")
	assert_true(view.lit, "the runes light")
	var peak := 0.0
	for k in 90:
		peak = maxf(peak, rig.vibration_level())
		await e.frames(1)
	for j in PurpleRuneView.RUNES:
		assert_gte(view.glow[j], PurpleRuneView.LIT - 0.2, "rune %d lit" % j)
	if rig.shake_enabled and not ViewPrefs.reduced_motion:
		assert_gt(peak, 0.2, "the camera vibrated")
	assert_true(reader.has_deep_portal(), "the floor earned the Purple Portal")
	assert_true(await _beat_boss(e), "floor 2's boss is dead")
	assert_true(reader.gate_open(WorldReader.ROUTE_NORMAL), "the gate is open")
	assert_true(reader.gate_open(WorldReader.ROUTE_DEEP), "and the Purple Portal beside it")
	await e.frames(BossFlow.PORTAL_FORM_TICKS + 5)
	assert_false(main.view.deep_gate.is_sealed(), "drawn open")
	assert_true(
		(main.get_node("UI/Hud") as Hud).gate_text().begins_with(tr("HUD_PORTALS_OPEN")),
		"the HUD names both"
	)
	if not await _take_gate(e, main, f2.deep_portal_pos, f2.deep_portal_angle, 3):
		return
	var w3 := e.world()
	assert_true(main.run.is_deep(), "the run took the Deep route")
	assert_eq(main.run.routes, PackedInt32Array([0, 0, 1]), "floor 3 is Deep")
	assert_true(Routes.is_deep(w3), "a Deep floor")
	assert_true(
		(main.get_node("UI/Hud") as Hud).floor_card_text().begins_with(
			(tr("HUD_FLOOR_CARD") % 3) + " " + tr("BIOME_VOID")
		),
		"the card says so"
	)
	assert_gte(w3.boss_flow.epic_altar_id, 0, "the epic altar stands on the floor")
	assert_eq(Curses.threat(w3), 1, "T + 1")
	var t := main.run.table
	var hp_pm := SpawnTable.scale(SpawnTable.per_floor(t.enemy_hp_floor_permille, 3), 1250)
	for b in ContentCompiler.compile_enemies(ContentRepository.load_all()):
		assert_eq(
			w3.enemy_table(b.kind).hp, maxi(1, SpawnTable.scale(b.hp, hp_pm)), "×1.25 on the floor"
		)
	await e.frames(2)
	assert_eq(main.view.stage.prop_style, &"void")
	assert_not_null(main.view.stage.edge.fold, "the dedicated abyss replaces the old haze")
	assert_false(main.view.stage.deep, "no second violet haze over the native sky")
	assert_true(main.run.is_void())
	assert_eq(main.run_biome_id(), &"void")
	assert_null(w3.purple, "the Void cannot start another purple rune puzzle")
	assert_false(main.driver.reader.has_deep_portal(), "no consecutive Void gate")
	gut.p(
		(
			"PURPLE_E2E| seed=%d room=%d cells=%d vibration_peak=%.2f"
			% [SEED, f2.purple_room, f2.room_cell_count(f2.purple_room), peak]
		)
	)
	assert_eq(get_errors().size(), 0, "no engine or script error")


func test_continue_inside_the_void_and_restart_the_floor_then_the_run() -> void:
	var run := SaveLab.run_state(42, 3, &"gun")
	run.routes[2] = Routes.Route.DEEP
	run.purple_floors.append(2)
	var w := SaveLab.build_floor(run)
	var store := RunSaveStore.new("")
	assert_true(store.write(RunSaver.payload_of(w, run, run.run_seed, PackedByteArray())))
	var e := E2e.new(self)
	e.real_start = true
	var main: Main = await e.boot(null, store, run.run_seed)
	var focus := main.get_viewport().gui_get_focus_owner()
	assert_eq(focus.name if focus != null else &"", &"Continue")
	await e.tap(KEY_ENTER)
	await e.loaded()
	assert_true(await e.landed())
	assert_eq(main.run_biome_id(), &"void")
	assert_not_null(main.view.stage.edge.fold)
	assert_eq(main.run.routes, run.routes)
	var before := e.world()
	await e.tap(KEY_F10)
	var panel := main.get_node_or_null("UI/DevMasterPanel") as DevMasterPanel
	assert_not_null(panel)
	if panel == null:
		return
	var restart: Button
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.text == "UI_DEVM_RESTART":
			restart = button
	assert_not_null(restart)
	if restart == null:
		return
	restart.grab_focus()
	await e.tap(KEY_ENTER)
	await e.frames(4)
	assert_true(await e.landed())
	assert_ne(e.world(), before)
	assert_eq(main.run.floor_seed(), run.floor_seed())
	assert_eq(main.run_biome_id(), &"void")
	assert_not_null(main.view.stage.edge.fold)
	assert_eq(Curses.threat(e.world()), 1)
	assert_null(e.world().purple, "restarting a Void floor keeps the second gate disabled")
	await e.tap(KEY_ESCAPE)
	await e.tap(KEY_DOWN)  # Resume to Build
	await e.tap(KEY_DOWN)  # Build to Restart run
	await e.tap(KEY_ENTER)
	await e.loaded()
	assert_true(await e.landed())
	assert_eq(main.run.floor_index, 1)
	assert_ne(main.run_biome_id(), &"void")
	assert_eq(main.run.routes, PackedInt32Array([Routes.Route.NORMAL]))
	assert_false(main.run.is_void())
	assert_false(main.driver.reader.has_deep_portal())
	assert_eq(Curses.threat(e.world()), 0)
	assert_eq(get_errors().size(), 0, "no engine or script error")


func test_continue_after_void_five_keeps_the_route_off_the_final_arena_card() -> void:
	var repo := SharedContent.repo()
	var def: RunDefinition = repo.get_def(&"run", RunSaver.RUN_ID)
	var run := SaveLab.run_state(42, 5, &"gun")
	for f in range(3, 6):
		run.routes[f - 1] = Routes.Route.DEEP
		run.purple_floors.append(f - 1)
	run.final_fight = true
	var plan := FloorPlan.next_floor(run, def.biomes, {}, false)
	plan.repo = repo
	plan.stage_seed = run.run_seed
	plan.build()
	assert_eq(plan.err, "")
	var store := RunSaveStore.new("")
	assert_true(store.write(RunSaver.payload_of(plan.world, run, run.run_seed, PackedByteArray())))
	var e := E2e.new(self)
	e.real_start = true
	var main: Main = await e.boot(null, store, run.run_seed)
	await e.tap(KEY_ENTER)
	await e.loaded()
	assert_true(main.driver.reader.final_arena())
	assert_true(main.run.is_void(5), "the journey remembers the fifth floor")
	assert_eq(main.run_biome_id(), run.table.final_arena)
	var hud := main.get_node("UI/Hud") as Hud
	var arena := (tr("HUD_FLOOR_CARD") % 5) + " " + tr("FINAL_ARENA")
	assert_true(hud.floor_card_text().begins_with(arena), hud.floor_card_text())
	assert_eq(get_errors().size(), 0, "no engine or script error")
