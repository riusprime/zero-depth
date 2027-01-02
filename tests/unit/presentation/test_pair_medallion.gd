extends GutTest
## The element pair's medallion (PairMedallion): the two elements' whole card icons (AstralCardArt) in one ring split
## in their two colours. The HUD's pair badge and the ticker line of a pair that turned on draw it (not the old
## overlapped ItemIcons, ComboIconView); an offer card that would make a pair draws it in its corner gem's place (its
## own element on the left), and a card that makes no pair keeps its plain gem.

var _locale := ""


func before_each() -> void:
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_each() -> void:
	TranslationServer.set_locale(_locale)


func _world() -> World:
	var repo := SharedContent.repo()
	var w := FloorScenario.build(
		4,
		PlayerTable.starting_values(),
		ContentCompiler.compile_enemies(repo),
		ContentCompiler.compile_spawning(repo.get_def(&"spawning", &"floor_1"), repo),
		ContentCompiler.compile_items(repo)
	)
	w.set_combo_tables(ContentCompiler.compile_combos(repo))
	w.pair_table = WandCompiler.pairs(repo)
	return w


func _item(w: World, id: StringName) -> int:
	for k in w.item_tables.size():
		if w.item_tables[k].id == id:
			return k
	return -1


func _grant(w: World, id: StringName, lv: int) -> void:
	var k := _item(w, id)
	w.add_item(k)
	CardLevels.set_level(w, k, lv)


func _assert_draws(drawn: Dictionary, a: StringName, b: StringName, what: String) -> void:
	assert_eq(
		drawn.get("icons", []),
		[AstralCardArt.icon(a), AstralCardArt.icon(b)],
		what + ": the two card icons"
	)
	assert_eq(
		drawn.get("colors", []),
		[CardRoles.color(CardRoles.ELEMENT, a), CardRoles.color(CardRoles.ELEMENT, b)],
		what + ": the two element colours"
	)


func test_the_pair_badge_and_ticker_line_draw_the_medallion() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	var hud := Hud.new()
	add_child_autofree(hud)
	hud.sync(reader)
	_grant(w, &"ember_core", 1)
	_grant(w, &"frost_core", 1)
	Modifiers.book(w)
	# The combo row now draws inside the Select / Tab inspection panel.
	InputDefaults.apply()
	Input.action_press(&"map")
	hud.sync(reader)
	await wait_process_frames(2)
	Input.action_release(&"map")
	var badge := hud.find_child("PairBadge0", true, false)
	assert_not_null(badge, "Thermal Shock has a badge")
	var cards := reader.pair_card_ids(0)
	var m := badge.find_children("*", "PairMedallion", true, false)
	assert_eq(m.size(), 1, "the badge holds one medallion")
	assert_eq([m[0].id_a, m[0].id_b], [cards[0], cards[1]], "the pair's two elements, in order")
	_assert_draws(m[0].drawn, cards[0], cards[1], "the badge")
	assert_eq(
		badge.find_children("*", "ComboIconView", true, false).size(),
		0,
		"no old icons on the badge"
	)
	var t := hud.notices.find_children("*", "PairMedallion", true, false)
	assert_eq(t.size(), 1, "the ticker line shows the medallion")
	_assert_draws(t[0].drawn, cards[0], cards[1], "the ticker line")
	assert_eq(
		hud.notices.find_children("*", "ComboIconView", true, false).size(),
		0,
		"no old icons on the line"
	)


func test_a_pair_card_wears_the_medallion_and_a_plain_card_its_gem() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	_grant(w, &"ember_core", 1)
	Modifiers.book(w)
	var face := PickPanel.card_face(self, reader, _item(w, &"frost_core"))
	assert_eq(
		face.get("pair_ids", []),
		[&"frost_core", &"ember_core"],
		"its own element first, then its partner"
	)
	assert_eq(face.get("form_line", ""), "Pair: Thermal Shock", "the pair line stays")
	var slot := PickSlot.new(0)
	add_child_autofree(slot)
	slot.show_card(face)
	await wait_process_frames(2)
	var mark := slot.card.find_child("RoleMark", true, false) as RoleMark
	assert_true(mark.visible, "the element role shows")
	_assert_draws(mark.pair_drawn, &"frost_core", &"ember_core", "the pair card")
	var plain := PickPanel.card_face(self, reader, _item(w, &"ember_core"))
	assert_false(plain.has("pair_ids"), "Fire again makes no new pair")
	slot.show_card(plain)
	await wait_process_frames(2)
	assert_true(mark.visible, "its element role still shows")
	assert_eq(mark.pair_drawn, {}, "a card that makes no pair keeps its plain gem")
