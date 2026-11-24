extends GutTest
## The Siege Engine's ammo cart reaches the real game as a reward. Through main.tscn with real input only
## (Input.parse_input_event): backtick opens the dev panel, clicks pick the Siege Engine and summon it (God keeps the
## player standing; hits still show as events), backtick closes it; the Engine is brought to its second phase (TEST
## HELPER: its HP is set just under the threshold; a real fight to it is minutes long), where its cart comes first.
## - Broken: the stick walks the Blade to the cart and the mouse swings at it until it breaks; its blast costs the
##   Engine 30 % of its max HP and the hero nothing.
## - Let through: the hero stands still; the cart arrives and the Engine wears the pack's fire for exactly its rage.


func _summon(e: E2e, main: Main) -> int:
	await e.tap(KEY_QUOTELEFT)
	await e.click_dev("God")
	var choice := main.get_node("UI/DevPanel").find_child("BossChoice", true, false) as Label
	var w := e.world()
	var name := tr(w.boss_tables[BossLab.table_index(w, &"siege_engine")].name_key)
	for k in 8:
		if choice.text == name:
			break
		await e.click_dev("NextBoss")
		await e.frames(1)
	await e.click_dev("SpawnBoss")
	await e.frames(2)
	await e.tap(KEY_QUOTELEFT)
	assert_false(main.is_dev_panel_open())
	var reader := main.driver.reader
	var bid := reader.actor_id(reader.boss_index())
	var j := w.actors.index_of(bid)
	w.actors.hp[j] = w.actors.max_hp[j] * 650 / 1000
	return bid


func test_a_broken_cart_costs_the_engine_30_percent_and_the_hero_nothing() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var bid := await _summon(e, main)
	var w := e.world()
	var reader := main.driver.reader
	var cam := main.view.rig.camera
	var seq := w.last_event_seq()
	var broken: SimEvent = null
	var hurt := 0
	for k in 60 * 40:
		await e.frames(1)
		for ev in w.events_since(seq):
			seq = ev.seq
			if ev.effect_id == BossDoom.BLAST_EFFECT and ev.target_id == w.actors.ids[0]:
				hurt += 1
			if ev.kind == SimEvent.Kind.STATUS_APPLY and ev.effect_id == BossDoom.DESTROYED:
				broken = ev
		if broken != null:
			break
		var cart: Dictionary = reader.boss_siege().get("cart", {})
		if cart.is_empty() or int(cart["id"]) < 0:
			e.stick_toward(Vector2.ZERO)
			continue
		var at: Vector2 = cart["position"]
		var to := at - reader.player_pos()
		e.stick_toward(to.normalized() if to.length() > 1.6 else Vector2.ZERO)
		if to.length() <= 2.2 and k % 6 == 0:
			await e.mouse_to(cam.unproject_position(SimPlane.to_3d(at, SimPlane.CORE_HEIGHT)))
			await e.mouse_button(MOUSE_BUTTON_LEFT, true)
			await e.mouse_button(MOUSE_BUTTON_LEFT, false)
	e.stick_toward(Vector2.ZERO)
	assert_not_null(broken, "the Blade broke the cart")
	if broken == null:
		return
	await e.frames(2)
	for ev in w.events_since(seq):
		if ev.effect_id == BossDoom.BLAST_EFFECT and ev.target_id == w.actors.ids[0]:
			hurt += 1
	var i := w.actors.index_of(bid)
	assert_eq(broken.amount, w.actors.max_hp[i] * 300 / 1000, "30 % of the Engine's max HP")
	assert_eq(hurt, 0, "its blast never touched the hero")
	assert_eq(int(reader.boss_siege()["rage"]), 0, "and the Engine does not rage")
	assert_false(main.view.siege_cart.rage_shown())


func test_a_cart_let_through_enrages_the_engine_and_its_fire_shows_for_the_rage() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	await _summon(e, main)
	var w := e.world()
	var reader := main.driver.reader
	var arrived := false
	for k in 60 * 40:
		await e.frames(1)
		if int(reader.boss_siege().get("rage", 0)) > 0:
			arrived = true
			break
	assert_true(arrived, "the cart arrived and the Engine rages")
	if not arrived:
		return
	assert_eq(SiegeLab.ticks_of(w, BossSiegeRage.RAGE).size(), 1)
	await e.frames(2)
	assert_true(main.view.siege_cart.rage_shown(), "its fire, without a word")
	var shown_to := -1
	for k in 700:
		await e.frames(1)
		if not main.view.siege_cart.rage_shown():
			shown_to = int(reader.boss_siege().get("rage", -1))
			break
	assert_eq(shown_to, 0, "the fire goes when the rage ends")
