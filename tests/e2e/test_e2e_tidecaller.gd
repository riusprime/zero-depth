extends GutTest
## v0.9.0 NB1 (BOSSES_4_5.md N1): The Tidecaller reaches the real game. Through main.tscn with real input only: a
## floor-4 save (floor 4's pool holds the Tidecaller; built with SaveLab as Main builds floors) continued from the menu
## (Enter); God from the dev panel (clicked); the stick walks to the boss door, E opens it, the stick walks in and the
## door seals; the Tidecaller rises (its model, its name on the boss bar) and fights: its Pull comes, the water drawn
## round it (TideViews) and the hero, standing still, drawn toward it; then, the shield down, the hero closes in and
## the mouse's attack lands hits on it. Brought to its second phase, its Riptide row comes and its four strips are drawn
## on the real room's, three struck and the sim's safe one dry (TideDanceViews). In its third phase its High Tide
## comes: the light pillar rises from the dry circle through the cast, the hero reaches the circle before the 4 s
## cast ends and the water is up, and the pillar is gone once it is.

const FLOOR := 4
const LEG_FRAMES := 900


func after_each() -> void:
	E2e.center_sticks()


func _walk(e: E2e, target: Vector2, done: Callable) -> bool:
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
			dir = (target - p).normalized() if (target - p).length() > 0.2 else Vector2.ZERO
		e.stick_toward(dir)
		await e.frames(1)
	e.stick_toward(Vector2.ZERO)
	return done.call()


func test_continue_floor_4_and_fight_the_tidecaller_through_its_pull() -> void:
	# v0.9.0 NB2: floor 4 draws the Tidecaller or the Twin Wardens: the first seed that draws the Tidecaller.
	var run_seed: int = preload("res://tests/e2e/test_e2e_twin_wardens.gd").seed_for(&"tidecaller")
	var e := E2e.new(self)
	var run := SaveLab.run_state(run_seed, FLOOR, &"blade")
	var saved := SaveLab.build_floor(run)
	var store := RunSaveStore.new("")
	assert_true(store.write(RunSaver.payload_of(saved, run, run_seed, PackedByteArray())))
	var main: Main = await e.boot(null, store, run_seed)
	e.key(KEY_ENTER, true)
	e.key(KEY_ENTER, false)
	await main.loads.finished
	assert_eq(main.run.floor_index, FLOOR, "floor 4 continues")
	await e.landed()
	var w := e.world()
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	assert_true(main.driver.debug.god, "God mode for the fight")
	await e.tap(KEY_QUOTELEFT)
	assert_true(await e.open_boss_door(), "E opened the boss door")
	var f := w.floor_layout
	var sealed: bool = await _walk(
		e, f.boss_door_inside(2.5), func() -> bool: return w.boss_flow.door_sealed()
	)
	assert_true(sealed, "walked in: the door sealed")
	if not sealed:
		return
	var reader := main.driver.reader
	for k in 300:
		if reader.boss_index() >= 0:
			break
		await e.frames(1)
	var bi := reader.boss_index()
	assert_gte(bi, 0, "the boss rose")
	if bi < 0:
		return
	assert_eq(
		reader.actor_kind(bi), WorldReader.KIND_TIDECALLER, "floor 4's boss is the Tidecaller"
	)
	var bid := reader.actor_id(bi)
	var hud: Hud = main.get_node("UI/Hud")
	var avatar: Node = null
	for n in main.view.actors.find_children("*", "Node3D", true, false):
		if n is TidecallerAvatar:
			avatar = n
	assert_true(avatar is TidecallerAvatar, "its avatar")
	assert_not_null((avatar as TidecallerAvatar).imported, "the owner's model")
	# Up to it across its big room (the stick), then the hero stands still.
	await _walk(
		e,
		w.actors.pos(bi),
		func() -> bool:
			var j := w.actors.index_of(bid)
			return j < 0 or w.player_pos().distance_to(w.actors.pos(j)) < 9.0
	)
	# Its Pull: comes within its cadence; the hero stands still and is drawn in.
	var pulled := false
	for k in 60 * 25:
		await e.frames(1)
		var i := w.actors.index_of(bid)
		if i < 0:
			break
		if int(reader.boss_tide(i).get("phase", 0)) == WorldReader.TIDE_PULL:
			pulled = true
			break
	assert_true(pulled, "the Pull came")
	if not pulled:
		return
	var i0 := w.actors.index_of(bid)
	var d0 := w.player_pos().distance_to(w.actors.pos(i0))
	await e.frames(60)
	var i1 := w.actors.index_of(bid)
	var d1 := w.player_pos().distance_to(w.actors.pos(i1))
	assert_gt(
		d0 - d1, 0.6, "standing still, the hero was drawn about 1.2 m in (%.2f m)" % (d0 - d1)
	)
	assert_gt(main.view.tides.strength(), 0.3, "the water drawn round it")
	assert_true(hud.boss_bar.visible, "its bar")
	# v0.9.5 BH4: the ring stream and the crossing waves run beside its attacks, in the real boss room: a wave's foam line
	# is drawn at a wall of the room, then the band crosses it.
	var line_seen := false
	var band_seen := false
	var room := w.bosses.arena
	for k in 60 * 10:
		await e.frames(1)
		line_seen = line_seen or main.view.tide_waves.lines_shown() > 0
		band_seen = band_seen or main.view.tide_waves.bands_shown() > 0
		if line_seen and band_seen:
			break
	assert_true(room.has_area(), "the boss room's rectangle is the waves' room")
	assert_true(line_seen, "a wave's foam line was drawn on the floor")
	assert_true(band_seen, "and the wave crossed the room")
	var rings := w.bosses.str_ring_n
	assert_false(rings.is_empty(), "the ring stream is running")
	assert_gt(rings[0], 0, "and has fired")
	# The tide over and the shell down, the hero closes in and strikes.
	for k in 400:
		if not reader.boss_shielded(w.actors.index_of(bid)):
			break
		await e.frames(1)
	var hp0 := w.actors.hp[w.actors.index_of(bid)]
	await _walk(
		e,
		w.actors.pos(w.actors.index_of(bid)),
		func() -> bool:
			var j := w.actors.index_of(bid)
			return j < 0 or w.player_pos().distance_to(w.actors.pos(j)) < w.actors.radius[j] + 1.2
	)
	for k in 6:
		await e.mouse_button(MOUSE_BUTTON_LEFT, true)
		await e.frames(10)
		await e.mouse_button(MOUSE_BUTTON_LEFT, false)
		await e.frames(10)
	var j := w.actors.index_of(bid)
	assert_true(j < 0 or w.actors.hp[j] < hp0, "the hero's hits landed on it")
	if j < 0:
		return
	# Its Riptide (phase 2) in the real boss room. TEST HELPER: its HP is set just under the second phase's threshold
	# (a real fight to it is minutes long); everything after is the game: the phase gate, the Pull it opens with, the
	# 10 s to the first row, real frames.
	w.actors.hp[j] = w.actors.max_hp[j] * 650 / 1000
	var td: TideDanceViews = main.view.tide_dance
	var rip := {}
	for k in 60 * 30:
		await e.frames(1)
		rip = reader.boss_dance().get("riptide", {})
		if not rip.is_empty() and td.strips_shown() > 0:
			break
	assert_false(rip.is_empty(), "a Riptide row began")
	if rip.is_empty():
		return
	assert_eq(td.strips_shown(), 4, "its four strips are drawn")
	var strips: Array = reader.boss_dance()["strips"]
	var struck := 0
	for k in 4:
		assert_true(td.strip_rect(k).is_equal_approx(strips[k]), "on the room's strip %d" % k)
		if td.strip_struck(k):
			struck += 1
	assert_eq(struck, 3, "three struck, one dry")
	assert_false(td.strip_struck(int(rip["safe"])), "the dry one is the sim's safe strip")
	# Its High Tide (phase 3): the room floods but for one dry circle at least 12 m off, a light pillar rises from it,
	# and the cast leaves time to reach it. TEST HELPER: its HP is set just under the third phase's threshold, as
	# above; the rest is the game.
	w.actors.hp[j] = w.actors.max_hp[j] * 320 / 1000
	var ht := {}
	var pillars := []
	# Move to the dry strip just shown by the warning. Standing
	# on the boss instead would leave the hero caught in the Maelstrom's eye.
	var safe_strip: Rect2 = strips[int(rip["safe"])]
	var lane := safe_strip.get_center()
	for k in 60 * 40:
		var to := lane - w.player_pos()
		e.stick_toward(to.normalized() if to.length() > 0.5 else Vector2.ZERO)
		await e.frames(1)
		ht = reader.boss_dance().get("high_tide", {})
		pillars = td.pillar.shown()
		if not ht.is_empty() and int(ht["cast"]) >= 0 and not pillars.is_empty():
			break
	e.stick_toward(Vector2.ZERO)
	assert_true(safe_strip.has_point(w.player_pos()), "moved onto the marked dry strip")
	assert_false(ht.is_empty(), "a High Tide began")
	if ht.is_empty():
		return
	assert_eq(pillars.size(), 1, "a High Tide's cast: a light pillar over the dry circle")
	if pillars.size() == 1:
		assert_almost_eq((pillars[0]["centre"] as Vector2).distance_to(ht["centre"]), 0.0, 0.01)
	assert_true(td.pillar.is_visible_in_tree(), "drawn in the real world view")
	var c: Vector2 = ht["centre"]
	var from := w.tick
	# The wall field cannot see the Maelstrom. Steer against its drift in the open
	# arena and dash straight to the pillar once the dry circle is in reach.
	var dance := BossAi.table_of(w, w.actors.index_of(bid)).dance
	var dash_reach := float(ht["radius"]) + w.player.dash_distance_m
	var reached := false
	for k in 240:
		var to := c - w.player_pos()
		if w.dash_cooldown_left == 0 and to.length() <= dash_reach:
			e.stick_toward(to.normalized())
			await e.tap(KEY_SPACE)
		else:
			var drift := BossMaelstrom.drift_of(w, w.actors.index_of(bid), dance)
			e.stick_toward((to.normalized() * BossTide.run_speed(w) - drift).normalized())
			await e.frames(1)
		if reader.boss_dance().get("high_tide", {}).get("inside", false):
			reached = true
			break
	e.stick_toward(Vector2.ZERO)
	assert_true(reached, "reached the dry circle with the stick and dash")
	var now: Dictionary = reader.boss_dance().get("high_tide", {})
	assert_eq(int(now.get("flood", 0)), -1, "before the water is up")
	assert_gt(int(now.get("cast", -1)), 0, "with the cast still running")
	assert_lt(w.tick - from, 240, "inside the 4 s cast")
	for k in 60 * 10:
		await e.frames(1)
		ht = reader.boss_dance().get("high_tide", {})
		if ht.is_empty() or int(ht["cast"]) < 0:
			break
	await e.frames(1)
	assert_eq(td.pillar.shown(), [], "gone once the water is up")
