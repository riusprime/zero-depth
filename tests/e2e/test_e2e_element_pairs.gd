extends GutTest
## v0.9.5 EE3 (ELEMENTS.md X1) through the real game (main.tscn, input by Input.parse_input_event only): a Gun run holds
## Fire and Frost at Lv 3 (the dev panel's GrantMod, real clicks), the pair banner shows, and a bolt hits an enemy
## that is burning and frozen: a neighbour within 1.5 m takes Thermal Shock's burst. The pair's HUD badge shows its
## medallion (PairMedallion: the two elements' new card icons in one split ring).

const W := preload("res://tests/support/mx4_world.gd")


func after_each() -> void:
	Input.action_release(&"shoot")
	Input.action_release(&"map")
	for a in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(a)


## Grants card `id` through the dev panel until it is Lv `lv` (NextMod to pick it, GrantMod to give it).
func _grant(e: E2e, main: Main, id: StringName, lv: int) -> void:
	var w := e.world()
	var k := W.item(w, id)
	var guard := 0
	while main.driver.debug.mod_choice != k and guard < 300:
		await e.click_dev("NextMod")
		guard += 1
	var n := 0
	while (not w.items_owned.has(k) or CardLevels.level(w, k) < lv) and n < 6:
		await e.click_dev("GrantMod")
		await e.frames(3)
		n += 1


func test_fire_and_frost_at_level_3_wake_thermal_shock() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu(&"gun")
	var w := e.world()
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	await _grant(e, main, &"ember_core", 3)
	await _grant(e, main, &"frost_core", 3)
	await e.tap(KEY_QUOTELEFT)
	await e.frames(3)
	assert_eq(CardLevels.level(w, W.item(w, &"ember_core")), 3, "Fire Lv 3")
	assert_eq(CardLevels.level(w, W.item(w, &"frost_core")), 3, "Frost Lv 3")
	assert_true(ElementPairs.on(w, ElementPairs.X1), "Thermal Shock is on")
	var hud: Hud = main.get_node("UI/Hud")
	assert_true(hud.notices.texts().has(tr("PAIR_THERMAL_SHOCK")), "its name is a ticker line")
	assert_null(hud.find_child("PairTitle", true, false), "no big centred title any more")
	e.key(KEY_TAB, true)
	await e.frames(3)
	assert_true(hud.minimap.full_map_showing())
	var badge := hud.find_child("PairBadge0", true, false)
	assert_not_null(badge, "the pair's HUD badge shows")
	var medal := badge.find_children("*", "PairMedallion", true, false)
	assert_eq(medal.size(), 1, "the badge shows the pair's medallion")
	assert_eq(
		[medal[0].id_a, medal[0].id_b], [&"ember_core", &"frost_core"], "Fire's and Frost's icons"
	)
	assert_eq(
		medal[0].drawn.get("icons", []),
		[AstralCardArt.icon(&"ember_core"), AstralCardArt.icon(&"frost_core")],
		"drawn from their new card icons"
	)
	assert_eq(badge.find_children("*", "ComboIconView", true, false).size(), 0, "not the old icons")
	e.key(KEY_TAB, false)
	# TEST HELPER (labelled): two standing dummies 4 m away on a clear line, 1 m apart across it; the first is burning
	# and frozen (the statuses are set; the hit is the real bolt).
	var bomb := load("res://tests/e2e/test_e2e_laser.gd")  # v0.9.5 BR: the Bomb's test went; the same clear_spot
	var at: Vector2 = bomb.clear_spot(w, 4.0)
	assert_ne(at, Vector2.INF, "a clear line from the hero")
	var side := (at - w.player_pos()).normalized().orthogonal()
	w.dummy_speed = 0.0
	var first := w.add_dummy(at, 0.35, 9000)
	var near := w.add_dummy(at + side * 1.0, 0.35, 9000)
	await e.frames(2)
	var a := w.actors
	var i := a.index_of(first)
	a.burn_stacks[i] = 1
	a.burn_t[i] = 600
	a.burn_cd[i] = 600
	a.frozen_t[i] = 600
	var cam := main.view.rig.camera
	e.mouse_button(MOUSE_BUTTON_RIGHT, true)
	await e.mouse_to(cam.unproject_position(SimPlane.to_3d(at, SimPlane.CORE_HEIGHT)))
	var burst := 0
	for n in 240:
		await e.frames(1)
		burst = 0
		for ev in w.events_since(0):
			if (
				ev.kind == SimEvent.Kind.DAMAGE
				and ev.effect_id == SimEvent.EFFECT_PAIR_BURST
				and ev.target_id == near
			):
				burst += 1
		if burst > 0:
			break
	e.mouse_button(MOUSE_BUTTON_RIGHT, false)
	gut.p("EE3 e2e: %d burst hit(s) on the neighbour at 1 m" % burst)
	assert_gt(burst, 0, "the neighbour within 1.5 m took Thermal Shock's burst")
