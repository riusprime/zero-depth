extends GutTest
## v0.9.0 CL (owner: "collectibles are fine", COLLECTIBLES.md as drafted) through main.tscn with real input only:
## 1. Run seed 27's floor-2 save (a Blood Shrine) is continued from the menu (Enter); God from the dev panel (clicked);
##    the stick walks up to the shrine, E pays its price, the Blood Coin shows beside it (drawn), the stick walks onto
##    it: the profile has it at once, a toast says "Added to the Rune Archive", the run's fragments rise by one. The
##    pause menu goes to the hub: its first floor rune is lit and the Blood Coin's niche on the Archive's shelf glows;
##    E at the Rune Archive opens the Codex on its Collectibles page, the Blood Coin found (name and lore when the
##    arrows reach it), the rest "?".
## 2. A profile with 12 found: Play; the hub's north gate is open and the Keystone waits on the alcove's pedestal; the
##    stick walks through the gate to it: taken (the profile, its fragment), its rune lit, the hub's line says so.

## v0.11.0 O13b: seed 5's floor 2 (Ruins) now has a Wire Weaver string its cable across the walk; the stick pushed
## into it until the hero died (the dev panel's God lasts only while the panel is open). Seed 27's floor 2 (Frozen
## Shore) holds a Blood shrine and the Blood Coin with a clear walk.
const BLOOD_SEED := 27
const FLOOR := 2


func after_each() -> void:
	E2e.center_sticks()
	TranslationServer.set_locale("en")


func _front(w: World, at: Vector2) -> Vector2:
	var f := w.floor_layout
	return Gamble.front(at, f.door_approaches(f.room_of(at), 1.0)[0])


func test_a_find_in_a_run_is_kept_and_the_hub_shows_it() -> void:
	var run := SaveLab.run_state(BLOOD_SEED, FLOOR, &"blade")
	var saved := SaveLab.build_floor(run)
	var store := RunSaveStore.new("")
	assert_true(store.write(RunSaver.payload_of(saved, run, BLOOD_SEED, PackedByteArray())))
	var profile := ProfileStore.new("")
	var e := E2e.new(self)
	var main: Main = await e.boot(profile, store, BLOOD_SEED)
	e.key(KEY_ENTER, true)
	e.key(KEY_ENTER, false)
	await main.loads.finished
	await e.landed()
	assert_eq(main.run.floor_index, FLOOR, "floor 2 continues")
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	await e.tap(KEY_QUOTELEFT)
	var w := e.world()
	assert_true(w.shrine != null and w.shrine.kind == ShrineTable.Kind.BLOOD, "a Blood Shrine")
	assert_true(main.driver.reader.has_collectibles(), "the floor holds collectibles")
	if w.shrine == null or w.collect == null:
		return
	var k := w.collect.ids.find("blood_coin")
	assert_gte(k, 0, "the Blood Coin is armed")
	if k < 0:
		return
	assert_true(await e.walk_to(_front(w, w.shrine.pos), 0.5), "walked up to the Blood Shrine")
	E2e.center_sticks()
	await e.frames(3)
	await e.tap(KEY_E)
	await e.frames(3)
	assert_gt(w.shrine.paid, 0, "E took the deal")
	assert_gte(w.collect.shown_tick[k], 0, "the Blood Coin shows")
	var gem := (
		main.view.collectibles.gem_of(&"blood_coin") if main.view.collectibles != null else null
	)
	assert_not_null(gem, "drawn where it lies")
	if gem != null:
		assert_true(gem.position.distance_to(SimPlane.to_3d(w.collect.pos[k])) < 1.0, "at its spot")
	var fragments := main.run.fragments_done
	assert_true(await e.walk_to(w.collect.pos[k], 0.4), "walked onto it")
	await e.frames(3)
	assert_gte(w.collect.taken_tick[k], 0, "taken")
	assert_true(CollectibleBook.found(profile, &"blood_coin"), "in the profile at once")
	assert_eq(int(profile.section("collectibles")["blood_coin"]), main.run.run_seed, "with its run")
	assert_true(main.run.collected_run.has(&"blood_coin"), "the run knows it")
	assert_eq(
		main.run.fragments_done, fragments + main.run.fragment_table.collectible, "its fragment"
	)
	assert_not_null(main.view.actors.actor_node(main.driver.reader.actor_id(0)))
	assert_eq(main.achievements.stat(&"archive:secrets"), 1)
	var toast := main.toast
	assert_true(
		toast.current_id() == &"blood_coin" or toast.queued_ids().has(&"blood_coin"),
		"a toast: added to the Rune Archive"
	)
	if toast.current_id() == &"blood_coin":
		assert_eq(toast.header.text, tr("COLLECTIBLE_TOAST"))
	var walk := HubWalk.new(e)
	assert_true(await walk.from_run(), "the pause menu goes to the hub")
	var hub := main.hub
	if hub == null:
		return
	assert_not_null(hub.reveal, "the hall recognizes the actual new discovery")
	if hub.reveal != null:
		assert_eq(hub.reveal.batch[0].id, &"blood_coin")
		assert_true(hub.driver.paused)
		await e.tap(KEY_E)
		assert_null(hub.reveal)
		assert_false(hub.driver.paused)
	assert_true(hub.view.rune_lit(0), "one floor rune lit")
	assert_false(hub.view.rune_lit(1), "one only")
	var slot := (
		hub
		. collectibles
		. map(func(d: CollectibleDefinition) -> StringName: return d.id)
		. find(&"blood_coin")
	)
	var slots: Array = hub.view.stations[&"archive"]["slots"]
	assert_true(bool((slots[slot] as Node).get_meta(&"lit", false)), "its niche glows")
	assert_false(bool((slots[0] as Node).get_meta(&"lit", false)), "the Cold Lantern's doesn't")
	await walk.use(&"archive")
	var codex := main.get_node_or_null("UI/CodexView") as CodexView
	assert_not_null(codex, "the Rune Archive opens the Codex")
	if codex == null:
		return
	assert_eq(codex.page, CodexView.COLLECTIBLES, "on its Collectibles")
	var page := codex.archive_page
	assert_true(page.visible, "the shelves show")
	assert_true(page.tile(&"blood_coin").found, "the Blood Coin found")
	assert_false(page.tile(&"cold_lantern").found, "the Cold Lantern not")
	assert_eq(page.name_label.text, "?", "the first niche: a ? only")
	assert_eq(page.shelf_label.text, tr("COLLECTIBLE_SHELF_STONE"), "and its shelf's name")
	assert_eq(page.lore_label.text, "", "no hint")
	await e.tap(KEY_DOWN)  # the Sealed shelf, its first
	for i in 4:
		await e.tap(KEY_RIGHT)
	await e.frames(2)
	assert_eq(page.shown().def.id, &"blood_coin", "the arrows reach it")
	assert_eq(page.name_label.text, tr("COLLECTIBLE_BLOOD_COIN"), "its name")
	assert_eq(page.lore_label.text, tr("COLLECTIBLE_BLOOD_COIN_LORE"), "its lore")
	assert_eq(codex.progress.text, tr("UI_CODEX_FOUND") % [1, 16], "1 of 16")
	gut.p("CL_E2E| blood coin seed=%d fragments_before=%d" % [BLOOD_SEED, fragments])
	assert_eq(get_errors().size(), 0, "no engine or script error")


func test_twelve_open_the_gate_and_the_keystone_waits() -> void:
	var repo := ContentRepository.load_all()
	var defs := CollectibleBook.defs(repo)
	var profile := ProfileStore.new("")
	for k in 12:
		CollectibleBook.record(profile, defs[k].id, 1)
	var before := MetaProgress.fragments(profile)
	var e := E2e.new(self)
	e.real_start = true  # v0.11.1 T1: Play goes to the hub (the full path)
	var main: Main = await e.boot(profile)
	var walk := HubWalk.new(e)
	assert_true(await walk.enter(), "Play: the hub")
	var hub := main.hub
	if hub == null:
		return
	assert_true(hub.layout.gate_open, "12 found: the gate's slab is gone")
	assert_true(hub.view.gate_open(), "the north gate is drawn open")
	assert_true(hub.view.rune_lit(11) and not hub.view.rune_lit(12), "12 runes lit")
	assert_true(hub.view.keystone_shown(), "the Keystone waits on the pedestal")
	var a := hub.hub.alcove_at
	var r := hub.hub.radius_m
	var path: Array[Vector2] = [
		Vector2(-6, -6), Vector2(-6, 6), Vector2(-1.2, r - 3.5), Vector2(0, r - 1.0), a
	]
	await walk.walk_through(path, 0.9)
	await e.frames(3)
	assert_true(CollectibleBook.found(profile, &"keystone"), "walking up to it takes it")
	assert_false(hub.view.keystone_shown(), "gone from the pedestal")
	assert_true(hub.view.rune_lit(12), "its rune lit: 13")
	assert_false(main.achievements.is_unlocked(&"city_remembers"))
	assert_false(hub.view.hero.has_node("LittleEcho"))
	var rules := MetaProgress.definition(repo)
	assert_eq(MetaProgress.fragments(profile), before + rules.collectible, "its fragment banked")
	assert_eq(hub.hud.station_name(), tr("COLLECTIBLE_KEYSTONE"), "the hub's line names it")
	assert_eq(hub.hud.prompt_text(), tr("COLLECTIBLE_TOAST"), "added to the Rune Archive")
	gut.p("CL_E2E| keystone fragments %d -> %d" % [before, MetaProgress.fragments(profile)])
	assert_eq(get_errors().size(), 0, "no engine or script error")


func test_last_keystone_lights_the_full_ring_and_grants_the_companion() -> void:
	var profile := ProfileStore.new("")
	var defs := CollectibleBook.defs(ContentRepository.load_all())
	for def in defs:
		if def.id != &"keystone":
			CollectibleBook.record(profile, def.id, 1)
	var e := E2e.new(self)
	e.real_start = true
	var main: Main = await e.boot(profile)
	var walk := HubWalk.new(e)
	assert_true(await walk.enter())
	var hub := main.hub
	assert_eq(main.achievements.stat(&"archive:secrets"), 15)
	assert_false(main.achievements.is_unlocked(&"city_remembers"))
	assert_false(hub.view.hero.has_node("LittleEcho"))
	var r := hub.hub.radius_m
	var path: Array[Vector2] = [
		Vector2(-6, -6),
		Vector2(-6, 6),
		Vector2(-1.2, r - 3.5),
		Vector2(0, r - 1.0),
		hub.hub.alcove_at
	]
	await walk.walk_through(path, 0.9)
	await e.frames(3)
	assert_true(hub.view.rune_lit(15))
	assert_true(main.achievements.is_unlocked(&"city_remembers"))
	assert_eq(main.achievements.stat(&"archive:secrets"), 16)
	assert_true(hub.view.hero.has_node("LittleEcho"))
	assert_true(main.codex.echo_enabled())


func test_the_empty_pedestal_answers_three_knocks_and_can_finish_the_ring() -> void:
	var profile := ProfileStore.new("")
	var repo := ContentRepository.load_all()
	for def in CollectibleBook.defs(repo):
		if def.id not in [&"keystone", &"aligned_key"]:
			CollectibleBook.record(profile, def.id, 1)
	var e := E2e.new(self)
	e.real_start = true
	var main: Main = await e.boot(profile)
	main.achievements.add_stat(RunicStone.PURPLE_STAT)
	var walk := HubWalk.new(e)
	assert_true(await walk.enter())
	var hub := main.hub
	assert_false(hub.pedestal_ready(), "the original Keystone is still on the pedestal")
	var mid := hub.hub.alcove_at
	var path: Array[Vector2] = [
		Vector2(-6, -6), Vector2(-6, 6), Vector2(-1.2, 12.5), Vector2(0, 15), mid
	]
	await walk.walk_through(path, 0.9)
	assert_true(hub.pedestal_ready())
	assert_false(hub.view.keystone_shown())
	var before := MetaProgress.fragments(profile)
	await e.tap(KEY_E)
	await e.tap(KEY_E)
	assert_string_contains(hub.hud.prompt_text(), tr("HUB_KNOCK"))
	assert_eq(hub.runic.bubble.mode, RuneBubble.Mode.DOTS)
	assert_false(CollectibleBook.found(profile, &"aligned_key"))
	await walk.walk_through([Vector2(0, 15)], 0.5)
	assert_false(hub.runic.bubble.is_open())
	await walk.walk_through([mid], 0.9)
	main.audio.played_log.clear()
	await e.tap(KEY_E)
	await e.frames(9)
	await e.tap(KEY_E)
	await e.frames(30)
	assert_false(
		CollectibleBook.found(profile, &"aligned_key"), "walking away reset the two knocks"
	)
	e.joy_button(JOY_BUTTON_X, true)
	await e.frames(1)
	e.joy_button(JOY_BUTTON_X, false)
	await e.frames(4)
	assert_eq(main.audio.played_log.count(&"rock_hit"), 3)
	assert_true(CollectibleBook.found(profile, &"aligned_key"))
	assert_eq(hub.runic.bubble.rows, RuneCipher.wrap(RuneCipher.encode(HubRunic.ANSWER)))
	assert_eq(hub.hud.station_name(), tr("COLLECTIBLE_ALIGNED_KEY"))
	assert_true(main.achievements.is_unlocked(&"city_remembers"))
	assert_true(hub.view.rune_lit(15))
	assert_true(hub.view.hero.has_node("LittleEcho"))
	assert_false(hub.pedestal_ready())
	for i in 3:
		await e.tap(KEY_E)
	assert_eq(MetaProgress.fragments(profile), before + MetaProgress.definition(repo).collectible)
	assert_eq(main.audio.played_log.count(&"rock_hit"), 3, "the reward cannot be farmed")


func test_returning_with_the_keystone_the_awake_stone_gives_the_knocking_clue() -> void:
	var profile := ProfileStore.new("")
	for def in CollectibleBook.defs(ContentRepository.load_all()):
		if def.id != &"aligned_key":
			CollectibleBook.record(profile, def.id, 1)
	var e := E2e.new(self)
	e.real_start = true
	var main: Main = await e.boot(profile)
	main.achievements.add_stat(RunicStone.PURPLE_STAT)
	var walk := HubWalk.new(e)
	assert_true(await walk.enter())
	var hub := main.hub
	assert_true(hub.pedestal_ready())
	assert_false(hub.view.keystone_shown())
	assert_true(await walk.walk_to(&"runic"))
	var stone := hub.runic.stone
	var original := stone.learned()
	assert_eq(hub.runic.bubble.rows, RuneCipher.wrap(RuneCipher.encode(HubRunic.HINT)))
	await e.tap(KEY_E)
	var line := stone.english(stone.newest_first()[0])
	assert_eq(hub.runic.bubble.rows, RuneCipher.wrap(RuneCipher.encode(line)))
	assert_eq(stone.learned(), original, "the knock clue keeps the ten original challenges intact")
	assert_false(CollectibleBook.found(profile, &"aligned_key"))


func test_returning_collector_can_toggle_the_companion_from_the_archive() -> void:
	var profile := ProfileStore.new("")
	for def in CollectibleBook.defs(ContentRepository.load_all()):
		CollectibleBook.record(profile, def.id, 1)
	var e := E2e.new(self)
	e.real_start = true
	var main: Main = await e.boot(profile)
	var walk := HubWalk.new(e)
	assert_true(await walk.enter())
	assert_true(main.achievements.is_unlocked(&"city_remembers"))
	var echo := main.hub.view.hero.get_node("LittleEcho") as LittleEcho
	assert_true(echo.visible)
	assert_true(echo.eyes.is_visible_in_tree())
	assert_eq(echo.cloth.albedo_color, main.hub.view.avatar.cloak_color)
	assert_true(echo.find_children("*", "PlayerAvatar", true, false).is_empty())
	await walk.use(&"archive")
	var codex := main.get_node("UI/CodexView") as CodexView
	var button := codex.archive_page.find_child("Companion", true, false) as Button
	assert_not_null(button)
	for i in 4:
		await e.tap(KEY_DOWN)
	assert_eq(main.get_viewport().gui_get_focus_owner(), button)
	await e.tap(KEY_ENTER)
	assert_false(echo.visible)
	assert_false(main.codex.echo_enabled())
	await e.click_at(button.get_global_rect().get_center())
	await e.frames(2)
	assert_true(echo.visible)
	assert_true(main.codex.echo_enabled())


func test_a_complete_archive_brings_the_companion_through_the_portal() -> void:
	var profile := ProfileStore.new("")
	for def in CollectibleBook.defs(ContentRepository.load_all()):
		CollectibleBook.record(profile, def.id, 1)
	var e := E2e.new(self)
	var main: Main = await e.boot(profile)
	await e.start_from_menu()
	var actor := main.view.actors.actor_node(main.driver.reader.actor_id(0))
	var avatar := actor.get_meta(&"avatar") as PlayerAvatar
	var echo := avatar.get_node_or_null("LittleEcho") as LittleEcho
	assert_not_null(echo, "travels with the model through portals")
	assert_true(echo.is_visible_in_tree())
	avatar.set_look(
		{"cloak": Color.TEAL, "under": Color.NAVY_BLUE, "glyph": 0, "rune": Color.WHITE}
	)
	await e.frames(2)
	assert_eq(echo.cloth.albedo_color, Color.TEAL)
	assert_eq(echo.lining.albedo_color, Color.NAVY_BLUE)
