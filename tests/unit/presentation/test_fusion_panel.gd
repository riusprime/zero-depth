extends GutTest

const F := preload("res://tests/support/fusion_lab.gd")
const W := preload("res://tests/support/mx4_world.gd")
const PANEL := preload("res://src/presentation/hud/fusion_panel.gd")
const BOOK := preload("res://src/presentation/hud/fusion_book.gd")
const LIVE_RAIL := &"fusion_live_rail"
const CARDS := [&"gun_laser", &"storm_core"]


func _panel(w: World, picks: Array) -> Control:
	var panel := PANEL.new()
	add_child_autofree(panel)
	panel.picked.connect(func(pick: int) -> void: picks.append(pick))
	w.step(W.frame(InputFrame.INTERACT))
	panel.sync(WorldReader.new(w))
	assert_true(panel.visible)
	return panel


func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = k
	return e


func _pad(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.pressed = true
	e.button_index = b
	return e


func _click(p: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.pressed = true
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = p
	return e


func test_browsing_a_missing_partner_allows_leaving_and_revisiting() -> void:
	var w := F.world(&"gun", [&"gun_laser"])
	var picks := []
	var panel := _panel(w, picks)
	for k in 4:
		panel._input(_key(KEY_ENTER))
	assert_eq(picks, [])
	assert_true(panel._rows.is_empty())
	panel._input(_key(KEY_ESCAPE))
	assert_eq(picks, [InputFrame.PICK_CANCEL])
	F.pick(w, picks[0])
	panel.sync(WorldReader.new(w))
	assert_false(panel.visible)
	assert_eq(w.forge.used_tick, -1)
	assert_true(BuildSlots.take(w, W.item(w, &"storm_core")))
	w.step(W.frame(InputFrame.INTERACT))
	panel.sync(WorldReader.new(w))
	assert_true(panel.visible)


func test_controller_can_back_out_and_repeat_never_confirms() -> void:
	var w := F.world(&"gun", CARDS)
	var picks := []
	var panel := _panel(w, picks)
	panel._input(_pad(JOY_BUTTON_DPAD_RIGHT))
	panel._input(_pad(JOY_BUTTON_A))
	panel._input(_pad(JOY_BUTTON_A))
	assert_eq(picks, [])
	panel._input(_pad(JOY_BUTTON_B))
	var repeat := _key(KEY_ENTER)
	repeat.echo = true
	panel._input(repeat)
	panel._input(_key(KEY_ENTER))
	assert_eq(picks, [])
	panel._input(_key(KEY_ENTER))
	panel._input(_key(KEY_ENTER))
	assert_eq(picks, [InputFrame.PICK_FUSION_BASE + FusionRecipes.Recipe.LIVE_RAIL])


func test_mouse_clicks_choose_individual_sockets_then_the_confirmation_button() -> void:
	var w := F.world(&"gun", CARDS)
	var reader := WorldReader.new(w)
	var picks := []
	var panel := _panel(w, picks)
	var first := BOOK.LIST.position + Vector2(70, 27)
	panel._mouse(_click(first))
	panel._mouse(_click(first))
	assert_eq(picks, [])
	panel._mouse(_click(first + Vector2(333, 0)))
	assert_eq(picks, [])
	panel._mouse(_click(BOOK.ACTION.get_center()))
	assert_eq(picks, [InputFrame.PICK_FUSION_BASE + FusionRecipes.Recipe.LIVE_RAIL])
	F.pick(w, picks[0])
	panel.sync(reader)
	assert_false(panel.visible)
	assert_eq(reader.fusion_shrine().result, LIVE_RAIL)


func test_pick_forecast_replacement_and_codex_use_the_result_identity() -> void:
	var w := F.world(&"gun", CARDS)
	var reader := WorldReader.new(w)
	var catalog := CodexCatalog.build(W.repo())
	var store := CodexStore.new(ProfileStore.new(""))
	var recorder := CodexRecorder.new(store, catalog)
	recorder.attach(reader)
	F.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	recorder.observe(reader)
	var panel := PANEL.new()
	add_child_autofree(panel)
	var face := PickPanel.card_face(panel, reader, W.item(w, &"gun_laser"))
	assert_eq(face.id, LIVE_RAIL)
	assert_eq(face.title, tr("FUSION_LIVE_RAIL_NAME"))
	assert_eq(face.form_line, tr("FUSION_LIVE_RAIL_UP"))
	assert_eq(face.held_level, 1)
	assert_eq(face.gain.new, 2)
	var swap := PickPanel.card_face(panel, reader, W.item(w, &"gun_wave"))
	assert_eq(swap.replaces_id, LIVE_RAIL)
	assert_eq(swap.replaces_text, tr("FUSION_REPLACES") % face.title)
	assert_eq(store.count(&"cards", LIVE_RAIL, &"taken"), 1)
	assert_eq(store.count(&"cards", LIVE_RAIL, &"level"), 1)
	recorder.detach()


func test_pause_page_names_both_invested_cards_and_the_next_upgrade() -> void:
	var w := F.world(&"gun", CARDS)
	CardLevels.set_level(w, W.item(w, &"storm_core"), 3)
	F.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	var reader := WorldReader.new(w)
	var page := BuildPage.new()
	add_child_autofree(page)
	page.open(reader.wand(), Wand.slots(w), reader)
	var detail := page.find_child("PersonalEffects", true, false) as Label
	assert_not_null(detail)
	if detail != null:
		assert_true(detail.text.contains(tr("ITEM_GUN_LASER")))
		assert_true(detail.text.contains(tr("ITEM_STORM_CORE")))
		assert_true(detail.text.contains(tr("UI_WAND_LEVEL") % 3))
		assert_true(detail.text.contains(tr("FUSION_LIVE_RAIL_UP")))


func test_a_reserved_partner_becomes_a_real_upgrade_in_shop_pause_and_codex() -> void:
	var locale := TranslationServer.get_locale()
	for language: String in ["en", "es"]:
		TranslationServer.set_locale(language)
		_shop_recipe(language)
	TranslationServer.set_locale(locale)
	await wait_physics_frames(2)


func _shop_recipe(language: String) -> void:
	var w := F.world(&"gun", CARDS)
	var primary := W.item(w, &"gun_laser")
	var partner := W.item(w, &"storm_core")
	w.shop_table = ContentCompiler.compile_shop(W.repo().get_def(&"shop", &"terminal"))
	w.shop.rolled = true
	w.shop.offer = PackedInt32Array([partner, W.item(w, &"gun_wave"), -1, -1])
	w.shards = 10000
	w.floor_index = 5
	w.run_floor = 5
	var reader := WorldReader.new(w)
	var catalog := CodexCatalog.build(W.repo())
	var store := CodexStore.new(ProfileStore.new(""))
	var recorder := CodexRecorder.new(store, catalog)
	recorder.attach(reader)
	F.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	recorder.observe(reader)
	assert_eq(w.shop.offer[0], primary)
	w.shop.id = w.take_root()
	w.shop.pos = Vector2.RIGHT
	w.input_buffer[3] = 1
	assert_true(Shop.interact(w))
	recorder.observe(reader)
	var panel: ShopPanel = add_child_autofree(ShopPanel.new())
	panel.sync(reader)
	assert_true(panel.entry(0).enabled)
	var card := panel.card_slot(0).card
	assert_eq(card.icon_id(), LIVE_RAIL)
	assert_eq(card.title_text(), tr("FUSION_LIVE_RAIL_NAME"))
	assert_eq(card.desc_text(), tr("FUSION_LIVE_RAIL_DESC"))
	assert_eq(card.form_text(), tr("FUSION_LIVE_RAIL_UP"))
	assert_true(card.text_fits(), language)
	assert_eq(
		panel.card_slot(1).replaces_text(), tr("FUSION_REPLACES") % tr("FUSION_LIVE_RAIL_NAME")
	)
	var price := Shop.price(w, primary)
	assert_eq(panel.card_price_text(0), str(price))
	assert_true(Shop.buy(w, 0))
	assert_eq(w.shards, 10000 - price)
	assert_false(Shop.buy(w, 0))
	recorder.observe(reader)
	recorder.detach()
	assert_eq(reader.wand().cards[0].level, 2)
	assert_eq(reader.wand().cards[0].fusion.primary_level, 1)
	assert_eq(reader.wand().cards[0].fusion.secondary_level, 1)
	assert_eq(store.count(&"cards", LIVE_RAIL, &"taken"), 2)
	assert_eq(store.count(&"cards", LIVE_RAIL, &"offered"), 1)
	assert_eq(store.count(&"cards", LIVE_RAIL, &"level"), 2)
	assert_eq(store.count(&"cards", &"storm_core", &"offered"), 0)
	var codex: CodexView = add_child_autofree(CodexView.new(catalog, store))
	codex.open(&"cards")
	var tile := codex.tile(LIVE_RAIL)
	assert_not_null(tile)
	if tile != null:
		codex._show(tile.entry)
		assert_eq(codex.card.icon_id(), LIVE_RAIL)
		assert_eq(codex.card.title_text(), tr("FUSION_LIVE_RAIL_NAME"))
		assert_true(codex.matchup_label.text.contains(tr("ITEM_GUN_LASER")))
		assert_true(codex.matchup_label.text.contains(tr("ITEM_STORM_CORE")))
		assert_true(codex.matchup_label.text.contains(tr("FUSION_LIVE_RAIL_UP")))
		assert_true(codex.card.text_fits(), language)


func test_shrine_discovery_is_personal_and_requires_a_real_commit() -> void:
	var w := F.world(&"gun", CARDS)
	var reader := WorldReader.new(w)
	var profile := ProfileStore.new("")
	var store := CodexStore.new(profile)
	var catalog := CodexCatalog.build(W.repo())
	var recorder := CodexRecorder.new(store, catalog)
	recorder.attach(reader)
	# Even an old profile with an orphaned offer counter must not reveal the result.
	store.add(&"cards", LIVE_RAIL, &"offered")
	var hidden: CodexView = add_child_autofree(CodexView.new(catalog, store))
	assert_null(hidden.tile(LIVE_RAIL))
	assert_false(hidden._shelves().has(&"fusions"))
	var panel: FusionPanel = add_child_autofree(PANEL.new())
	panel.codex = store
	w.step(W.frame(InputFrame.INTERACT))
	panel.sync(reader)
	assert_eq(panel._rows.size(), 1)
	assert_eq(panel._rows[0].id, &"")
	assert_eq(panel._rows[0].name_key, &"FUSION_UNKNOWN")
	assert_eq(panel._rows[0].desc_key, &"FUSION_DISCOVERY")
	assert_eq(panel._rows[0].gain_key, &"")
	assert_false(panel._book._icons.has(LIVE_RAIL))
	F.pick(w, InputFrame.PICK_CANCEL)
	panel.sync(reader)
	recorder.observe(reader)
	assert_false(store.knows_fusion(LIVE_RAIL))
	F.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	recorder.observe(reader)
	recorder.detach()
	var known := CodexStore.new(profile)
	assert_true(known.knows_fusion(LIVE_RAIL))
	var next := F.world(&"gun", CARDS)
	next.step(W.frame(InputFrame.INTERACT))
	panel.codex = known
	panel.sync(WorldReader.new(next))
	assert_eq(panel._rows[0].id, LIVE_RAIL)
	assert_eq(panel._rows[0].gain_key, &"FUSION_LIVE_RAIL_UP")
	var book: CodexView = add_child_autofree(CodexView.new(catalog, known))
	assert_eq(book._shelves()[&"fusions"].size(), 1)
	assert_eq(book.tiles[0].entry.id, LIVE_RAIL)
	assert_null(book.tile(&"fusion_sunwheel"))
	assert_false(CodexStore.new(ProfileStore.new("")).knows_fusion(LIVE_RAIL))
	await wait_physics_frames(2)


func test_continued_ownership_recovers_a_recipe_without_double_counting_the_pickup() -> void:
	var w := F.world(&"gun", CARDS)
	F.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	var store := CodexStore.new(ProfileStore.new(""))
	var recorder := CodexRecorder.new(store, CodexCatalog.build(W.repo()))
	var reader := WorldReader.new(w)
	recorder.enabled = false
	recorder.attach(reader)
	assert_false(store.knows_fusion(LIVE_RAIL))
	recorder.enabled = true
	recorder.attach(reader)
	recorder.observe(reader)
	recorder.detach()
	assert_true(store.knows_fusion(LIVE_RAIL))
	assert_eq(store.count(&"cards", LIVE_RAIL, &"taken"), 0)


func test_every_earned_recipe_shows_ingredients_effect_and_upgrade_in_both_languages() -> void:
	var store := CodexStore.new(ProfileStore.new(""))
	for k in FusionRecipes.ROWS.size():
		store.add(&"cards", FusionRecipes.id(k), &"taken")
	var catalog := CodexCatalog.build(W.repo())
	var book: CodexView = add_child_autofree(CodexView.new(catalog, store))
	var locale := TranslationServer.get_locale()
	for language in ["en", "es"]:
		TranslationServer.set_locale(language)
		for k in FusionRecipes.ROWS.size():
			var id := FusionRecipes.id(k)
			var entry := book.tile(id).entry
			var ingredient := catalog.entry(&"cards", FusionRecipes.primary(k))
			assert_eq(entry.category, ingredient.category, String(id))
			book._show(entry)
			assert_eq(book.card.icon_id(), id)
			assert_eq(book.card.title_text(), tr(FusionRecipes.key(k)))
			assert_eq(book.card.desc_text(), tr(FusionRecipes.key(k, "_DESC")))
			for part: StringName in entry.ingredients:
				assert_true(book.matchup_label.text.contains(tr(part)))
			assert_true(book.matchup_label.text.contains(tr(entry.gain_key)))
			assert_true(book.card.text_fits(), "%s %s" % [language, id])
	TranslationServer.set_locale(locale)
	await wait_physics_frames(2)
