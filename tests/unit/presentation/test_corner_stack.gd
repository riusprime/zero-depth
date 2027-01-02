extends GutTest
## Only controls and automatic spells stay in the corner. The build remains
## readable while inspecting a long run at either window size.

const W := preload("res://tests/support/mx4_world.gd")
const Hero := preload("res://src/app/character_trial/hero_world.gd")
const Roster := preload("res://src/app/character_trial/roster.gd")
const SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(1280, 720)]


func _full_build() -> World:
	var items: Array = []
	for f in DirAccess.get_files_at("res://data/items"):
		items.append(StringName(f.get_basename()))
	items = (
		items
		. filter(func(i: StringName) -> bool: return not String(i).begins_with("shared_"))
		. slice(0, 14)
	)
	var w := W.world(&"gun", items, [], [&"blink"])
	w.floor_layout = _layout()
	w.reward_table = ContentCompiler.compile_rewards(W.repo().get_def(&"rewards", &"floor"))
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	for s in 12:
		Stats.add_card(w, s, s % 3)
	Stats.add_card(w, Stats.Stat.DAMAGE, 0)
	for k in RunPowers.IDS.size():
		RunPowers.take(w, k)
	Offers.apply(w, Offers.spell_code(Spells.FROST_NOVA))
	return w


func _rects(hud: Hud) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for row: Control in hud.call("_corner_rows"):
		if row == hud.ability_squares:
			out.append(hud.ability_squares.drawn_rect())
		elif row == hud.spell_squares:
			var r := hud.spell_squares.rect_of(0)
			for k in hud.spell_squares.slot_count():
				r = r.merge(hud.spell_squares.rect_of(k))
			out.append(Rect2(r.position + hud.spell_squares.global_position, r.size))
		else:
			out.append(row.get_global_rect())
	return out


func test_a_full_build_stacks_in_order_without_overlap_at_both_sizes() -> void:
	for size in SIZES:
		var host: Control = add_child_autofree(Control.new())
		host.size = size
		var hud := Hud.new()
		host.add_child(hud)
		var w := _full_build()
		hud.sync(WorldReader.new(w))
		await wait_process_frames(3)
		hud.sync(WorldReader.new(w))
		await wait_process_frames(3)
		var rows := _rects(hud)
		assert_gt(hud.stat_row.get_child_count(), 6, "many stat cards")
		assert_gt(hud.item_icon_count(), 10, "many items")
		assert_gt(hud.ability_squares.shown().size(), 2, "the abilities")
		assert_true(hud.spell_squares.visible, "a spell")
		assert_eq(hud.power_row.get_child_count(), RunPowers.IDS.size())
		assert_eq(rows.size(), 2)
		assert_false(hud.still.roots().has(hud.ability_squares))
		assert_true(hud.still.roots().has(hud.spell_squares))
		assert_false(hud.power_row.is_visible_in_tree())
		assert_false(hud.stat_row.is_visible_in_tree())
		var floor_y := size.y - Hud.BOTTOM_LINE
		var prev_top := floor_y + 1.0
		for k in rows.size():
			var r := rows[k]
			if r.size.y <= 0.0:
				continue  # an empty row takes no room
			assert_lte(r.end.y, prev_top, "row %d sits above the one under it at %s" % [k, size])
			assert_gte(r.position.x, 0.0, "row %d inside the screen" % k)
			assert_lte(r.end.x, size.x, "row %d inside the screen" % k)
			prev_top = r.position.y
		assert_gt(prev_top, 150.0, "the stack stays under the top plates at %s" % size)
		var plate := (hud.get("_hp_frame") as Control).get_global_rect()
		for r in rows:
			assert_false(r.intersects(plate), "no row crosses the HP plate at %s" % size)


func test_select_and_tab_inspect_a_long_build_without_moving_the_controls() -> void:
	InputDefaults.apply()
	for index in SIZES.size():
		var screen := SIZES[index]
		var host: Control = add_child_autofree(Control.new())
		host.size = screen
		var hud := Hud.new()
		host.add_child(hud)
		var w := _full_build()
		for i in w.item_tables.size():
			if (
				w.items_owned.size() < 36
				and not w.items_owned.has(i)
				and not w.item_tables[i].retired
			):
				w.add_item(i)
		var r := WorldReader.new(w)
		hud.sync(r)
		await wait_process_frames(4)
		var position := hud.ability_squares.drawn_rect()
		assert_gte(hud.item_icon_count(), 31)
		var button := _map_button(index, true)
		Input.parse_input_event(button)
		await wait_process_frames(2)
		hud.sync(r)
		await wait_process_frames(6)
		assert_true(hud.minimap.full_map_showing())
		assert_true(hud.minimap.inspection.is_visible_in_tree())
		var inspection := hud.minimap.inspection
		var panel := inspection._panel
		var panel_rect := panel.get_global_rect()
		var map_rect := hud.minimap.full_map.get_global_rect()
		assert_almost_eq(panel_rect.get_center().x, screen.x * 0.5, 1.0)
		assert_almost_eq(map_rect.get_center().x, screen.x * 0.5, 1.0)
		assert_gt(panel_rect.position.y, map_rect.end.y)
		assert_false(hud.minimap.full_map.draws_backdrop())
		assert_false(map_rect.intersects(position))
		assert_lt(panel_rect.size.x, screen.x * 0.40)
		assert_eq(panel_rect.size.y, BuildInspection.FOOT)
		assert_false(panel_rect.intersects(position))
		assert_false(hud.stat_row.is_visible_in_tree())
		assert_false(hud.power_row.is_visible_in_tree())
		var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
		assert_lt(style.bg_color.a, 0.45)
		assert_eq(style.border_color.r, 1.0)
		assert_eq(style.border_color.g, 1.0)
		assert_eq(style.border_color.b, 1.0)
		assert_eq(style.border_width_top, 1)
		for child in inspection.get_children():
			assert_false(child is ColorRect, "No screen dimmer behind the map")
		var locale := TranslationServer.get_locale()
		for lang in ["en", "es"]:
			TranslationServer.set_locale(lang)
			hud.sync(r)
			await wait_process_frames(3)
			assert_false(inspection._title.text.is_empty())
			assert_true(panel_rect.encloses(inspection._title.get_global_rect()))
			var visible_badges := 0
			for row: Control in inspection._rows:
				for tile: Control in row.get_children():
					if tile.is_visible_in_tree():
						visible_badges += 1
						assert_true(panel_rect.encloses(tile.get_global_rect()))
			assert_between(visible_badges, 1, 3)
		TranslationServer.set_locale(locale)
		Input.parse_input_event(_map_button(index, false))
		await wait_process_frames(2)
		hud.sync(r)
		await wait_process_frames(2)
		assert_eq(hud.ability_squares.drawn_rect(), position)
		assert_false(inspection.is_visible_in_tree())


func _map_button(index: int, pressed: bool) -> InputEvent:
	if index == 0:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_TAB
		key.pressed = pressed
		return key
	var select_button := InputEventJoypadButton.new()
	select_button.button_index = JOY_BUTTON_BACK
	select_button.pressed = pressed
	return select_button


func test_personal_and_keeper_form_names_match_the_build_page_in_both_languages() -> void:
	var old_locale := TranslationServer.get_locale()
	var hud: Hud = add_child_autofree(Hud.new())
	var inspection := hud.minimap.inspection
	var pips: SlotPips = add_child_autofree(SlotPips.new())
	for id in Roster.IDS:
		var plan := FloorPlan.new_run(Main.RUN_ID, 4404, id, true)
		plan.repo = W.repo()
		plan.build()
		var w := plan.world as Hero
		var reader := WorldReader.new(w)
		var base_key := "HERO_" + String(id).to_upper() + "_BASE"
		for lang in ["en", "es"]:
			TranslationServer.set_locale(lang)
			assert_eq(inspection._form(reader), tr(base_key))
		for k in Roster.FORMS:
			w.mod_slots = PackedInt32Array([w.card_base + k])
			var key := w.item_tables[w.card_base + k].name_key
			for lang in ["en", "es"]:
				TranslationServer.set_locale(lang)
				var translated := tr(key)
				assert_ne(translated, key)
				assert_eq(inspection._form(reader), translated)
				pips.show_wand(reader.wand())
				assert_string_contains(pips.text(), tr("UI_BUILD_FORM") % translated)
				if id == Roster.SPIRIT and k == 1:
					assert_eq(translated, "Stampede" if lang == "en" else "Estampida")
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		for row in FormCardText.slots().forms:
			var key := "ITEM_" + String(row.card).to_upper() if row.card != &"" else "UI_FORM_ORBS"
			assert_eq(String(FormCardText.name_key_of(row.id)), key)
	TranslationServer.set_locale(old_locale)


func test_empty_build_only_shows_the_form_below_the_map() -> void:
	InputDefaults.apply()
	for screen in SIZES:
		var host: Control = add_child_autofree(Control.new())
		host.size = screen
		var hud := Hud.new()
		host.add_child(hud)
		var w := W.world(&"gun", [], [], [&"blink"])
		w.floor_layout = _layout()
		Input.action_press(&"map")
		hud.sync(WorldReader.new(w))
		await wait_process_frames(4)
		var panel := hud.minimap.inspection
		assert_false(panel._icons.is_visible_in_tree())
		assert_false(panel._title.text.is_empty())
		assert_lte(panel._footer.size.y, 48.0)
		assert_false(panel._panel.get_global_rect().intersects(hud.ability_squares.drawn_rect()))
		Input.action_release(&"map")


func test_inventory_changes_leave_the_controls_in_place() -> void:
	var host: Control = add_child_autofree(Control.new())
	host.size = SIZES[0]
	var hud := Hud.new()
	host.add_child(hud)
	var w := _full_build()
	hud.sync(WorldReader.new(w))
	await wait_process_frames(3)
	var with_stats := hud.ability_squares.drawn_rect().position.y
	var bare := W.world(&"gun", [], [], [&"blink"])
	bare.floor_layout = _layout()
	hud.sync(WorldReader.new(bare))
	await wait_process_frames(3)
	assert_eq(hud.ability_squares.drawn_rect().position.y, with_stats)


func test_the_cooldown_squares_use_the_new_icon_set() -> void:
	assert_eq(AbilitySquares.card_icon(&"dash"), &"kinetic_dash")
	assert_eq(AbilitySquares.card_icon(&"lunge_cleave"), &"lunge_cleave")
	assert_ne(AstralCardArt.icon(&"lunge_cleave"), AstralCardArt.icon(&"lunge_step"))
	assert_eq(AbilitySquares.card_icon(&"skill"), &"scatter_blast")
	assert_ne(AstralCardArt.icon(&"scatter_blast"), AstralCardArt.icon(&"unknown"))
	assert_eq(AbilitySquares.card_icon(&"blink"), &"blink")
	for id: StringName in [
		&"combo_sword", &"pulse_gun", &"blink", &"aegis", &"dash", &"lunge_cleave"
	]:
		var tex := AstralCardArt.icon(AbilitySquares.card_icon(id))
		assert_ne(tex, AstralCardArt.icon(&"unknown"), "%s has its own icon" % id)


func _layout() -> FloorLayout:
	var map := RunContentCompiler.compile_map(W.repo().get_def(&"map", &"floor"))
	return FloorGenerator.one_room(9, PlaygroundScenario.CELLS, map)
