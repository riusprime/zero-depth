extends GutTest
## Exercise controller routing through the screen itself. Build a deliberately
## uneven grid to expose row skipping and focus lost beyond the scroll clip.

const SIZES := [Vector2i(1024, 768), Vector2i(2560, 1080)]
const LANGS := ["en", "es"]
const IDS := [&"ruins", &"frozen_shore", &"red_canyon", &"night_rocks", &"starfall"]
var original_locale := ""
var entries: Array[Dictionary] = []
var added_accept: InputEvent


func before_all() -> void:
	original_locale = TranslationServer.get_locale()
	# A standalone SubViewport bypasses Main's InputDefaults.apply().
	var button := InputDefaults.make_event([&"button", InputDefaults.UI_PAD[&"ui_accept"][0]])
	if not InputMap.action_has_event(&"ui_accept", button):
		added_accept = button
		InputMap.action_add_event(&"ui_accept", button)
	for e: Dictionary in CodexCatalog.build(SharedContent.repo()).entries(&"cards"):
		if AstralCardArt.has_icon(e.id):
			entries.append(e)


func after_all() -> void:
	if added_accept != null:
		InputMap.action_erase_event(&"ui_accept", added_accept)


func after_each() -> void:
	TranslationServer.set_locale(original_locale)


func _history(count: int) -> Array[Dictionary]:
	var path: Array[Dictionary] = []
	for n in count:
		var route := &"ROUTE_NORMAL"
		if n % 5 == 1:
			route = &"ROUTE_DEEP" if n < 10 else &"ROUTE_VOID"
		var biome: StringName = &"void" if route == &"ROUTE_VOID" else IDS[n % 5]
		path.append({"route": route, "biome": biome, "cleared": n < count - 1})
	return path


func _crowded() -> Array[Dictionary]:
	# Stress every page group and partial row with real painted entries.
	var cards: Array[Dictionary] = []
	var sizes := [12, 4, 33, 12, 6]
	assert_gte(entries.size(), 67)
	for group in sizes.size():
		for n in sizes[group]:
			var e := entries[cards.size()]
			cards.append(
				RunRecap._entry(
					e.id, e.name_key, RunDetails.GROUP_ORDER[group], 1 + cards.size(), group == 2
				)
			)
	return cards


func _screen(dim: Vector2i, count: int, cards: Array[Dictionary], won := false) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = dim
	add_child_autofree(vp)
	var data := {
		"floor": 1 + (count - 1) % 5,
		"floors": 5,
		"loop": ceili(float(count) / 5),
		"journey": _history(count),
		"build": cards,
		"seconds": 4801,
		"kills": 54321,
		"threat": 18,
		"threat_peak": 24,
		"damage_dealt": 9007199254740993,
		"damage_taken": 4294967299,
		"fragments": 1432,
		"fragments_total": 9941,
		"record_loop": true,
		"partial_tally": true,
	}
	if won:
		data.record_time = true
		data.final_reached = true
		data.true_ending = true
		data.loop_bonus_permille = 2500
		data.journey[-1].cleared = true
		data.loops_cleared = data.loop
		data.shards = 52344
		data.inscription = {"id": &"doorstep", "desc_key": &"LORE_DOORSTEP"}
		var rules := PackedStringArray()
		for rule: StringName in LoopRules.POOL:
			rules.append(LoopRules.name_key(rule))
		data.rules = rules
	var panel := EndPanel.new(won, WorldReader.KIND_CHARGER, &"", data)
	vp.add_child(panel)
	await wait_physics_frames(3)
	panel.focus_first()
	vp.notify_mouse_entered()
	return vp


func _key(vp: SubViewport, code: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		vp.push_input(ev, true)
	await wait_physics_frames(1)


func _pad(vp: SubViewport, button: JoyButton) -> void:
	for down: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = down
		vp.push_input(ev, true)
	await wait_physics_frames(1)


func _point(vp: SubViewport, point: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = point
	ev.global_position = point
	vp.push_input(ev, true)
	await wait_physics_frames(1)


func _rows(d: RunDetails) -> Array:
	var rows := []
	for line in d._cards.get_children():
		var grid: GridContainer = line.get_child(1)
		var all := grid.get_children()
		for i in range(0, all.size(), grid.columns):
			rows.append(all.slice(i, mini(i + grid.columns, all.size())))
	return rows


func _verify_focus(vp: SubViewport, d: RunDetails, card: Button) -> bool:
	var owner := vp.gui_get_focus_owner()
	if owner != card:
		fail_test("Expected focus on %s and got %s" % [card.name, str(owner)])
		return false
	var clip := d._scroll.get_global_rect().grow(2)
	assert_true(
		clip.encloses(card.get_global_rect()), "focused card %s is fully visible" % card.name
	)
	assert_eq(d._detail.text, card.tooltip_text, card.name)
	return true


func _full_build(dim: Vector2i) -> void:
	var vp := await _screen(dim, 498, _crowded())
	var p := vp.get_node("EndPanel") as EndPanel
	var d := p.details
	var rows := _rows(d)
	var first: Button = rows[0][0]
	var last: Button = rows[-1][-1]
	assert_false(d._scroll.get_global_rect().intersects(last.get_global_rect()))
	assert_eq(vp.gui_get_focus_owner(), p.box.get_node("Restart"))
	await _pad(vp, JOY_BUTTON_DPAD_RIGHT)
	assert_eq(vp.gui_get_focus_owner(), d._earlier)
	await _pad(vp, JOY_BUTTON_DPAD_DOWN)
	if not _verify_focus(vp, d, first):
		return
	for r in rows.size():
		var row: Array = rows[r]
		if r > 0:
			await _pad(vp, JOY_BUTTON_DPAD_DOWN)
		for j in row.size():
			if j > 0:
				await _pad(vp, JOY_BUTTON_DPAD_RIGHT)
			if not _verify_focus(vp, d, row[j]):
				return
		for j in range(row.size() - 2, -1, -1):
			await _pad(vp, JOY_BUTTON_DPAD_LEFT)
			if not _verify_focus(vp, d, row[j]):
				return
	assert_gt(d._scroll.scroll_vertical, 0)
	await _point(vp, last.get_global_rect().get_center())
	assert_eq(vp.gui_get_hovered_control(), last)
	assert_eq(d._detail.text, last.tooltip_text, "hover a card originally beyond the clip")
	await _key(vp, KEY_LEFT)
	assert_eq(vp.gui_get_focus_owner(), p.box.get_node("Hub"))
	await _key(vp, KEY_RIGHT)
	if not _verify_focus(vp, d, first):
		return
	await _point(vp, rows[0][1].get_global_rect().get_center())
	assert_eq(d._detail.text, rows[0][1].tooltip_text)
	assert_eq(d._scroll.scroll_vertical, 0)


func test_the_dpad_visits_all_67_icons_and_mouse_hover_follows_scroll() -> void:
	for language: String in LANGS:
		TranslationServer.set_locale(language)
		for dim: Vector2i in SIZES:
			await _full_build(dim)


func test_up_and_down_follow_short_rows_in_both_directions() -> void:
	var vp := await _screen(SIZES[1], 498, _crowded())
	var p := vp.get_node("EndPanel") as EndPanel
	var rows := _rows(p.details)
	var gaps: Array[String] = []
	for i in rows.size() - 1:
		for card: Button in rows[i]:
			if not rows[i + 1].has(card.find_valid_focus_neighbor(SIDE_BOTTOM)):
				gaps.append("%s down" % card.name)
		for card: Button in rows[i + 1]:
			if not rows[i].has(card.find_valid_focus_neighbor(SIDE_TOP)):
				gaps.append("%s up" % card.name)
	assert_eq(gaps.size(), 0, "rows skipped by " + str(gaps.slice(0, 5)))


func test_one_floor_and_partial_loop_histories_fit_without_losing_any_entry() -> void:
	for language: String in LANGS:
		TranslationServer.set_locale(language)
		for dim: Vector2i in SIZES:
			for count: int in [1, 2, 12, 23, 123, 498]:
				await _history_pages(dim, count)


func _history_pages(dim: Vector2i, count: int) -> void:
	var vp := await _screen(dim, count, [])
	var p := vp.get_node("EndPanel") as EndPanel
	var d := p.details
	var screen := Rect2(Vector2.ZERO, Vector2(dim)).grow(2)
	assert_true(screen.encloses(p.slab.get_global_rect()), "left page within " + str(dim))
	assert_true(screen.encloses(d.get_global_rect()), "right page within " + str(dim))
	assert_false(p.slab.get_global_rect().intersects(d.get_global_rect()))
	assert_eq(
		p.recap_line("Dealt"),
		tr("UI_RECAP_DEALT") % "9\u202f007\u202f199\u202f254\u202f740\u202f993"
	)
	assert_eq(p.recap_line("Taken"), tr("UI_RECAP_TAKEN") % "4\u202f294\u202f967\u202f299")
	assert_eq(p.recap_line("PartialTally"), tr("UI_RECAP_PARTIAL"))
	assert_eq(d.pages, ceili(float(count) / 20))
	assert_eq(d.page, d.pages - 1)
	assert_eq(d._detail.text, tr("UI_RECAP_NO_ITEMS"))
	var seen := 0
	if d.pages > 1:
		await _key(vp, KEY_RIGHT)
		assert_eq(vp.gui_get_focus_owner(), d._earlier)
	for n in range(d.pages - 1, -1, -1):
		assert_eq(d.page, n)
		if d.page != n:
			return
		for row in d._route.get_children():
			var loop := n * RunDetails.PAGE_SIZE + row.get_index() + 1
			assert_eq(row.name, StringName("Loop%d" % loop))
			assert_eq(row.get_child_count(), 6)
			for k in 5:
				var cell: Control = row.get_child(1 + k)
				var idx := (loop - 1) * 5 + k
				assert_eq(cell._empty, idx >= count)
				if idx >= count:
					continue
				seen += 1
				var step: Dictionary = d.journey[idx]
				assert_eq(cell._void, step.route == &"ROUTE_VOID")
				assert_eq(cell._cleared, idx < count - 1)
				var number: Label = cell.get_child(0)
				assert_eq(number.text, "%02d" % (k + 1))
				assert_true(cell.tooltip_text.contains(tr(step.route)))
				assert_eq(cell.tooltip_text.contains(tr("UI_RECAP_STOP")), idx == count - 1)
				assert_eq(cell._next, k < 4 and idx < count - 1)
				var prefix := "UI_ROUTE_" if step.biome in cell.SHORT else "BIOME_"
				assert_eq(cell.get_child(1).text, tr(prefix + String(step.biome).to_upper()))
				for label: Label in cell.get_children():
					assert_gte(label.position.x, 0.0, label.text)
					assert_lte(label.position.x + label.size.x, cell.size.x, label.text)
		if n > 0:
			await _key(vp, KEY_ENTER)
	assert_eq(seen, count)
	if d.pages > 1:
		assert_eq(vp.gui_get_focus_owner(), d._later)
		for n in d.pages - 1:
			await _pad(vp, JOY_BUTTON_A)
		assert_eq(d.page, d.pages - 1)
		assert_eq(vp.gui_get_focus_owner(), d._earlier)
	vp.queue_free()


func test_real_fused_ingredients_and_power_stacks_appear_once_with_localized_names() -> void:
	var w := FusionLab.world(&"gun", [&"gun_laser", &"storm_core"])
	CardLevels.set_level(w, Mx4World.item(w, &"storm_core"), 3)
	FusionLab.fuse(w, FusionRecipes.Recipe.LIVE_RAIL)
	for j in 3:
		RunPowers.take(w, RunPowers.Kind.BELL)
	var cards := RunRecap.build(WorldReader.new(w))
	for lang: String in LANGS:
		TranslationServer.set_locale(lang)
		var vp := await _screen(SIZES[0], 1, cards)
		var d := (vp.get_node("EndPanel") as EndPanel).details
		var names: Array[StringName] = []
		for row: Array in _rows(d):
			for card: Button in row:
				names.append(card.name)
				if card.name == &"Card_fusion_live_rail":
					for key in ["FUSION_LIVE_RAIL_NAME", "ITEM_GUN_LASER", "ITEM_STORM_CORE"]:
						assert_true(card.tooltip_text.contains(tr(key)), key)
					assert_true(card.tooltip_text.contains("3"))
				elif card.name == &"Card_bellringer":
					assert_true(card.tooltip_text.contains(tr("POWER_BELLRINGER")))
					assert_true(card.tooltip_text.contains("×3"))
		assert_eq(names.count(&"Card_fusion_live_rail"), 1)
		assert_eq(names.count(&"Card_bellringer"), 1)
		assert_false(names.has(&"Card_storm_core"))
		assert_false(names.has(&"Card_gun_laser"))


func test_mixed_input_clamps_to_the_last_icon_then_returns_to_an_active_history_button() -> void:
	var vp := await _screen(SIZES[1], 123, _crowded())
	var d := (vp.get_node("EndPanel") as EndPanel).details
	var rows := _rows(d)
	await _key(vp, KEY_RIGHT)
	await _key(vp, KEY_ENTER)
	assert_eq(d.page, d.pages - 2)
	await _pad(vp, JOY_BUTTON_DPAD_RIGHT)
	assert_eq(vp.gui_get_focus_owner(), d._later)
	await _key(vp, KEY_LEFT)
	assert_eq(vp.gui_get_focus_owner(), d._earlier)
	await _key(vp, KEY_DOWN)
	for j in 9:
		await _key(vp, KEY_RIGHT)
	if not _verify_focus(vp, d, rows[0][9]):
		return
	await _pad(vp, JOY_BUTTON_DPAD_DOWN)
	if not _verify_focus(vp, d, rows[1][1]):
		return
	await _key(vp, KEY_DOWN)
	if not _verify_focus(vp, d, rows[2][1]):
		return
	for j in 3:
		await _pad(vp, JOY_BUTTON_DPAD_UP)
	assert_eq(vp.gui_get_focus_owner(), d._earlier)


func test_a_complete_hundred_loop_victory_preserves_inscription_rewards_and_controls() -> void:
	for lang: String in LANGS:
		TranslationServer.set_locale(lang)
		for dim: Vector2i in SIZES:
			var vp := await _screen(dim, 500, _crowded(), true)
			var panel := vp.get_node("EndPanel") as EndPanel
			var screen := Rect2(Vector2.ZERO, Vector2(dim)).grow(2)
			assert_true(screen.encloses(panel.slab.get_global_rect()))
			assert_true(screen.encloses(panel.details.get_global_rect()))
			assert_eq(panel.recap_line("TrueEnding"), tr("UI_RECAP_TRUE_ENDING"))
			assert_eq(panel.recap_line("RecordTime"), tr("UI_RECAP_RECORD_TIME"))
			assert_eq(panel.recap_line("RecordLoop"), tr("UI_RECAP_RECORD_LOOP") % 100)
			assert_eq(panel.recap_line("Loops"), tr("UI_RECAP_LOOPS") % 100)
			assert_eq(panel.recap_line("Shards"), tr("UI_RECAP_SHARDS") % 52344)
			assert_eq(panel.recap_line("Fragments"), tr("UI_RECAP_FRAGMENTS") % [1432, 9941])
			assert_eq(panel.recap_line("Cause"), "")
			for id in LoopRules.POOL:
				assert_true(panel.recap_line("Rules").contains(tr(LoopRules.name_key(id))))
			var cell := panel.details._route.get_node("Loop100").get_child(5)
			assert_true(cell._cleared)
			await _key(vp, KEY_DOWN)
			await _pad(vp, JOY_BUTTON_DPAD_DOWN)
			assert_eq(vp.gui_get_focus_owner(), panel._switch)
			await _pad(vp, JOY_BUTTON_A)
			assert_true(panel._story.visible)
			assert_true(screen.encloses(panel._story.get_global_rect()))
			assert_eq(panel._story.get_node("Passage").text, tr("LORE_DOORSTEP"))
			assert_false(panel.details.visible)
			await _key(vp, KEY_ENTER)
			assert_false(panel._story.visible)
			assert_true(panel.details.visible)
			await _key(vp, KEY_UP)
			await _pad(vp, JOY_BUTTON_DPAD_RIGHT)
			assert_eq(vp.gui_get_focus_owner(), panel.details._first)
			vp.queue_free()


func _click(vp: SubViewport, at: Vector2) -> void:
	await _point(vp, at)
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		vp.push_input(ev, true)
	await wait_physics_frames(3)


func test_partial_pages_use_spare_route_space_without_moving_either_button() -> void:
	for dim: Vector2i in SIZES:
		for count: int in [23, 28, 33, 123]:
			await _partial_page(dim, count)


func _partial_page(dim: Vector2i, count: int) -> void:
	var vp := await _screen(dim, count, _crowded())
	var d := (vp.get_node("EndPanel") as EndPanel).details
	var prev := d._earlier.get_global_rect()
	var next := d._later.get_global_rect()
	var rows := d._route.get_child_count()
	var gained := RunDetails.ROW_PITCH * (4 - rows)
	var partial_y := d._scroll.position.y
	var partial_h := d._scroll.size.y
	var title_y := d._build_title.position.y
	assert_gt(gained, 0.0)
	for turn in 2:
		await _click(vp, prev.get_center())
		assert_eq(d.page, d.pages - 2)
		assert_eq(d._route.get_child_count(), 4)
		assert_eq(d._earlier.get_global_rect(), prev)
		assert_eq(d._later.get_global_rect(), next)
		assert_eq(d._build_title.position.y, title_y + gained)
		assert_eq(d._scroll.position.y, partial_y + gained)
		assert_eq(partial_h, minf(d._content_h, d._scroll.size.y + gained))
		assert_false(d._route.get_global_rect().intersects(d._build_title.get_global_rect()))
		assert_false(vp.gui_get_focus_owner().disabled)
		await _click(vp, next.get_center())
		assert_eq(d.page, d.pages - 1)
		assert_eq(d._route.get_child_count(), rows)
		assert_eq(d._earlier.get_global_rect(), prev)
		assert_eq(d._later.get_global_rect(), next)
		assert_eq(d._build_title.position.y, title_y)
		assert_eq(d._scroll.position.y, partial_y)
		assert_eq(d._scroll.size.y, partial_h)
		assert_false(d._route.get_global_rect().intersects(d._build_title.get_global_rect()))
		assert_eq(vp.gui_get_focus_owner(), d._earlier)
	await _pad(vp, JOY_BUTTON_DPAD_DOWN)
	if not _verify_focus(vp, d, d._first):
		return
	var last: Button = _rows(d)[-1][-1]
	last.grab_focus()
	await wait_physics_frames(2)
	d.set_page(0)
	await wait_physics_frames(3)
	_verify_focus(vp, d, last)
	vp.queue_free()
