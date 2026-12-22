extends GutTest

const TrialRewards := preload("res://src/app/the_trials/rewards/trial_rewards.gd")
const RewardText := preload("res://src/app/the_trials/rewards/trial_reward_text.gd")
const RewardScreen := preload("res://src/app/the_trials/rewards/trial_reward_screen.gd")


func test_opening_altar_sets_the_build_and_an_immediate_path_to_mastery() -> void:
	var starters := [&"thorn_guard", &"pilgrims_thread", &"storm_quill"]
	var magic := [&"blood_thorns", &"fireball", &"sky_strike"]
	var first := [&"heartbloom", &"fork", &"rapid_conduit"]
	var second := [&"thorn_fence", &"afterburn", &"storm_chain"]
	for index in 3:
		var run := TrialRewards.new(index)
		assert_eq(run.phase, &"relic")
		assert_eq(run.spells.size(), 0)
		assert_false(run.clear_wave(1))
		assert_false(run.choose(-1))
		assert_false(run.choose(3))
		for i in 3:
			assert_eq(run.offers[i].id, starters[i])
		assert_true(run.choose(index))
		assert_eq(run.relics, [starters[index]])
		assert_eq(run.spells, [magic[index]])
		assert_eq(run.mutations, [first[index]])
		assert_false(run.choose(0))
		assert_false(run.clear_wave(2))
		assert_true(run.clear_wave(1))
		assert_eq(run.phase, &"draft")
		assert_false(run.clear_wave(1))
		assert_eq(run.crowns, 3)
		assert_eq(run.offers[0].id, second[index])
		assert_false(run.mastered(magic[index]))
		assert_true(run.mastered(magic[index], second[index]))
		var face := RewardText.face(run, run.offers[0])
		assert_eq(face.level_text, tr("TR_MASTERY") % RewardText.title(magic[index]))
		assert_true(run.choose(0))
		assert_true(run.mastered(magic[index]))
		assert_false(run.clear_wave(1))
		assert_eq(run.crowns, 3)


func test_funding_the_legendary_requires_skipping_the_first_visit() -> void:
	for index in [-1, 0, 1]:
		var run := TrialRewards.new(17)
		run.choose(0)
		_reach_shop(run, 3)
		assert_eq(run.crowns, 9)
		assert_eq(run.offers.size(), 3)
		var legend := run.offers[2].id
		assert_has(TrialRewards.LEGENDARY, legend)
		assert_has(TrialRewards.MUTATIONS, run.offers[1].id)
		for i in 3:
			assert_eq(run.offers[i].price, [3, 7, 16][i])
		assert_false(run.choose(2))
		assert_eq(run.crowns, 9)
		assert_true(run.choose(index))
		assert_false(run.pending())
		assert_false(run.choose(0))
		_reach_shop(run, 6)
		var saved := 18 if index == -1 else 18 - int(TrialRewards.PRICES[index])
		assert_eq(run.crowns, saved)
		assert_eq(run.choose(2), index == -1)
		if index == -1:
			assert_eq(run.crowns, 2)
			assert_eq(run.upgrades, TrialRewards.LEGENDARY[legend])
		else:
			assert_true(run.choose(-1))
		assert_false(run.pending())
		assert_eq(run.relics.size(), 2)


func _reach_shop(run: TrialRewards, wave: int) -> void:
	for i in range(run.wave + 1, wave + 1):
		assert_true(run.clear_wave(i))
		assert_true(run.choose(2))
		if run.phase == &"bonus_relic":
			assert_true(run.choose(0))
	assert_eq(run.phase, &"shop")


func test_luck_grows_without_shifting_future_rolls() -> void:
	var base := TrialRewards.new(0)
	assert_eq(base._roll_permille(), 200)
	assert_eq(base._rare_permille(1000), 100)
	base.luck = 5
	assert_eq(base._rare_permille(2), 120)
	assert_eq(base._roll_permille(), 250)
	base.luck = 13
	assert_eq(base._rare_permille(10), 360)
	assert_eq(base._roll_permille(), 330)
	assert_eq(base._rare_permille(1000), 950)
	base.luck = 100
	assert_eq(base._roll_permille(), 950)
	var extra := 0
	var better := 0
	for seed_value in 12:
		var a := TrialRewards.new(seed_value)
		var b := TrialRewards.new(seed_value)
		b.luck = 15
		a.choose(0)
		b.choose(0)
		var qa := RngStream.derive(seed_value, "compare_quality")
		var qb := RngStream.derive(seed_value, "compare_quality")
		for wave in range(1, 32):
			a.clear_wave(wave)
			b.clear_wave(wave)
			assert_false(a.roll_won and not b.roll_won)
			extra += int(b.roll_won) - int(a.roll_won)
			var original := a._quality(qa)
			var improved := b._quality(qb)
			assert_gte(improved, original)
			better += int(improved > original)
			for run in [a, b]:
				while run.pending():
					run.choose(-1 if run.phase == &"shop" else 0)
	assert_gt(extra, 0)
	assert_gt(better, 0)


func test_luck_cards_grant_points_by_rarity_and_keep_both_rolls_private() -> void:
	var locale := TranslationServer.get_locale()
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var run := TrialRewards.new(28)
	run.choose(0)
	for tier in [0, 1, 2, 4]:
		var before := run.luck
		var bonus: int = {0: 5, 1: 8, 2: 12, 4: 15}[tier]
		var luck_card := TrialRewards.Offer.new(&"luck", tier)
		assert_eq(luck_card.amount, bonus)
		run.wave = 2 if tier != 4 else 3
		run.phase = &"draft"
		run.offers.assign([luck_card, TrialRewards.Offer.new(&"max_hp")])
		for lang in ["en", "es"]:
			TranslationServer.set_locale(lang)
			var face := RewardText.face(run, luck_card)
			assert_eq(face.level_text, tr("TR_PICK_LUCK_BONUS") % bonus)
			assert_eq(face.tier_text, tr(PickPanel.RARITY_KEYS[3 if tier == 4 else tier]))
			screen.present(run)
			assert_true(screen._balance.text.contains(tr("TR_LUCK") % before))
			assert_false(screen._balance.text.contains("/"))
			for caption in [
				face.level_text, face.sentence, screen._balance.text, screen._detail.text
			]:
				assert_false(caption.contains("%"), caption)
		assert_true(run.choose(0))
		assert_eq(run.luck, before + bonus)
	assert_eq(run.luck, 40)
	assert_eq(run.phase, &"shop")
	screen.present(run)
	assert_true(screen._balance.text.contains(tr("TR_LUCK") % 40))
	assert_false(screen._balance.text.contains("%"))
	TranslationServer.set_locale(locale)


func _fifth_spell_hand() -> TrialRewards:
	var run := TrialRewards.new(123)
	run.choose(1)
	run.clear_wave(1)
	run.choose(2, 1)
	run.clear_wave(2)
	run.choose(2, 3)
	run.clear_wave(3)
	run.choose(2, 2)
	run.choose(-1)
	run.clear_wave(4)
	return run


func test_school_preview_ends_after_choosing_the_fifth_spell() -> void:
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var run := _fifth_spell_hand()
	var start := run.spells.duplicate()
	var choices := run.school_offers.duplicate()
	var requests := []
	screen.requested.connect(func(index: int) -> void: requests.append([index, screen.school]))
	screen.present(run)
	assert_true(screen._schools.visible)
	assert_eq(run.spells.size(), 4)
	assert_string_contains(screen._detail.text, tr("TR_PICK_FINAL_SLOT"))
	assert_eq(screen._deal.count, run.offers.size())
	_key(screen, KEY_DOWN)
	var school := (run.default_school + 1) % 5
	assert_eq(screen.school, school)
	assert_eq(screen._focus, 2)
	assert_eq(screen._slots[2].card.title_text(), RewardText.title(choices[school].id))
	for mutation in RewardText.mutations_of(choices[school].id):
		assert_string_contains(screen._preview.text, RewardText.title(mutation))
	_key(screen, KEY_UP)
	assert_eq(screen._slots[2].card.title_text(), RewardText.title(run.offers[2].id))
	_key(screen, KEY_DOWN)
	assert_eq(requests.size(), 0)
	assert_eq(run.school_offers, choices)
	assert_eq(run.spells, start)
	_key(screen, KEY_ENTER)
	_key(screen, KEY_ENTER)
	assert_eq(requests, [[2, school]])
	assert_eq(run.spells, start)
	assert_true(run.choose(2, school))
	start.append(choices[school].id)
	assert_eq(run.spells, start)
	assert_eq(run.phase, &"bonus_relic")
	assert_true(run.choose(0))
	assert_true(run.clear_wave(5))
	screen.present(run)
	assert_false(screen._schools.visible)
	assert_eq(screen._hint.label.text, tr("TR_PICK_HINT"))
	assert_string_contains(screen._detail.text, tr("TR_PICK_SLOTS") % [5, 5])
	assert_false(screen._detail.text.contains(tr("TR_PICK_FINAL_SLOT")))
	screen._school(1)
	assert_eq(screen.school, -1)
	_key(screen, KEY_3)
	var id := run.offers[2].id
	assert_has(start, id)
	assert_eq(screen._slots[2].card.title_text(), RewardText.title(id))
	assert_false(screen._slots[2].card.ribbon.visible)
	_key(screen, KEY_ENTER)
	assert_eq(requests, [[2, school], [2, -1]])
	assert_true(run.choose(2))
	assert_eq(run.spell_rank(id), 1)
	assert_eq(run.spells, start)


func test_real_pointer_selects_the_fifth_school_then_levels_an_equipped_spell() -> void:
	var layer := CanvasLayer.new()
	# GUT draws its output over the right side at layer 128.
	layer.layer = 129
	add_child_autofree(layer)
	var screen := RewardScreen.new()
	layer.add_child(screen)
	var run := _fifth_spell_hand()
	var requests := []
	screen.requested.connect(func(index: int) -> void: requests.append([index, screen.school]))
	screen.present(run)
	screen._skip_deal()
	await get_tree().process_frame
	await get_tree().process_frame
	_click(screen._tabs[4].get_global_rect().get_center())
	assert_eq(screen.school, 4)
	assert_eq(requests.size(), 0)
	_click(screen._slots[2].card.get_global_rect().get_center())
	assert_eq(requests, [[2, 4]])
	var fifth := run.school_offers[4].id
	assert_true(run.choose(2, 4))
	assert_eq(run.spells[4], fifth)
	assert_true(run.choose(0))
	assert_true(run.clear_wave(5))
	screen.present(run)
	screen._skip_deal()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(screen._tabs[4].is_visible_in_tree())
	_click(screen._slots[2].card.get_global_rect().get_center())
	assert_eq(requests, [[2, 4], [2, -1]])


func test_future_shop_totals_and_spell_ranks_are_localized() -> void:
	var locale := TranslationServer.get_locale()
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var run := TrialRewards.new(396)
	run.choose(1)
	run.wave = 104
	run.crowns = 11
	run.clear_wave(105)
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		screen.present(run, 6)
		assert_true(screen._balance.text.contains("105"))
		assert_true(screen._detail.text.contains(tr("TR_PICK_SHOP_NEXT")))
		var face := RewardText.face(run, TrialRewards.Offer.new(&"fireball"))
		assert_eq(face.tier_text, tr("TR_PICK_POWER"))
		assert_true(face.sentence.contains("25"))
		assert_true(face.level_text.contains("1"))
	run.choose(2)
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		screen.present(run)
		assert_true(screen._description.text.contains("23"))
		assert_true(screen._description.text.contains("108"))
		assert_false(screen._description.text.contains("%d"))
		assert_not_null(screen._rows[1]._spell)
		assert_true(screen._rows[1]._description.size.y <= 138)
		_key(screen, KEY_DOWN)
		assert_eq(screen._description.text, tr("TR_PICK_SPEND") % [11, 20, 108])
	TranslationServer.set_locale(locale)


func test_all_reward_text_and_art_are_available_in_both_languages() -> void:
	var locale := TranslationServer.get_locale()
	var run := TrialRewards.new(100)
	var slot := PickSlot.new(0, 1.3)
	add_child_autofree(slot)
	for spell in TrialRewards.SPELLS:
		assert_eq(TrialRewards.MUTATIONS.values().count(spell), 2)
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		for id in RewardText.ICONS:
			var offer := TrialRewards.Offer.new(id)
			var face := RewardText.face(run, offer)
			assert_true(AstralCardArt.has_icon(face.id), String(id))
			assert_not_null(RewardText.icon(id), String(id))
			assert_false(String(face.title).begins_with("TR_PICK_"))
			assert_false(String(face.sentence).begins_with("TR_PICK_"))
			assert_false(String(face.sentence).contains("%d"))
			if id in TrialRewards.RELICS:
				var fits := TextFit.fits(HudStyle.font(false), face.sentence, 866.0, 90.0, 23, 2)
				assert_true(fits, "%s %s" % [lang, id])
			if id in TrialRewards.RELICS or id in TrialRewards.LEGENDARY:
				continue
			if id in TrialRewards.MUTATIONS:
				face["form_line"] = tr("TR_PICK_MUT_TIP")
			slot.show_card(face)
			assert_true(slot.card.text_fits(), "%s %s" % [lang, id])
			assert_false(slot.card.desc_rect().intersects(slot.card.gem_rect()))
	TranslationServer.set_locale(locale)


func test_shop_descriptions_fit_in_both_languages_and_show_the_target_spell() -> void:
	var locale := TranslationServer.get_locale()
	var run := TrialRewards.new(901)
	run.choose(2)
	_reach_shop(run, 3)
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var row := screen._rows[1]
	screen.present(run)
	await get_tree().process_frame
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		for id: StringName in TrialRewards.MUTATIONS.keys() + TrialRewards.LEGENDARY.keys():
			var mutation := id in TrialRewards.MUTATIONS
			var price := 7 if mutation else 16
			var offer := TrialRewards.Offer.new(id, 1 if mutation else 4, price)
			row.present(run, offer)
			await get_tree().process_frame
			var detail := row._description
			assert_eq(row._spell != null, mutation)
			assert_eq(detail.text, RewardText.description(run, offer))
			assert_eq(
				detail.get_visible_line_count(), detail.get_line_count(), "%s %s" % [lang, id]
			)
			assert_lte(detail.position.y + detail.size.y, row.size.y)
	TranslationServer.set_locale(locale)


func test_screen_emits_a_single_choice_and_only_the_caller_spends() -> void:
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var run := TrialRewards.new(20)
	var requests: Array[int] = []
	screen.requested.connect(func(index: int) -> void: requests.append(index))
	screen.present(run)
	assert_false(screen.visible)
	run.choose(0)
	run.clear_wave(1)
	screen.present(run)
	assert_true(screen._hand.visible)
	_key(screen, KEY_RIGHT)
	_key(screen, KEY_ENTER)
	_key(screen, KEY_ENTER)
	assert_eq(requests, [1])
	assert_eq(run.phase, &"draft")
	run.choose(1)
	_reach_shop(run, 3)
	screen.present(run)
	assert_true(screen._counter.visible)
	assert_false(screen._hand.visible)
	screen._rows[2].clicked.emit(2)
	assert_eq(requests, [1])
	var button := InputEventJoypadButton.new()
	button.pressed = true
	button.button_index = JOY_BUTTON_DPAD_DOWN
	screen._input(button)
	assert_eq(screen._focus, 0)
	button.button_index = JOY_BUTTON_B
	screen._input(button)
	assert_eq(requests, [1, -1])
	assert_eq(run.crowns, 9)
	assert_eq(run.phase, &"shop")


func test_remapped_interact_and_stick_require_one_press_per_choice() -> void:
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var run := TrialRewards.new(203)
	var requests: Array[int] = []
	screen.requested.connect(func(index: int) -> void: requests.append(index))
	run.choose(2)
	run.clear_wave(1)
	screen.present(run)
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	for value in [0.0, 0.9, 0.95, 1.0]:
		stick.axis_value = value
		screen._input(stick)
	assert_eq(screen._focus, 1)
	_remapped_input(screen, &"interact", [&"key", KEY_F10])
	assert_eq(requests, [1])


func test_remapped_right_stick_and_trigger_work_in_the_shop() -> void:
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var run := TrialRewards.new(8)
	var requests: Array[int] = []
	screen.requested.connect(func(index: int) -> void: requests.append(index))
	run.choose(2)
	_reach_shop(run, 3)
	screen.present(run)
	_remapped_input(screen, &"move_down", [&"axis", JOY_AXIS_RIGHT_Y, 1.0])
	assert_eq(screen._focus, 0)
	_remapped_input(screen, &"interact", [&"axis", JOY_AXIS_TRIGGER_LEFT, 1.0])
	assert_eq(requests, [0])
	assert_eq(run.crowns, 9)


func _remapped_input(screen: RewardScreen, action: StringName, spec: Array) -> void:
	var remap := InputDefaults.make_event(spec)
	var existed := InputMap.has_action(action)
	if not existed:
		InputMap.add_action(action)
	var mapped := InputMap.action_has_event(action, remap)
	if not mapped:
		InputMap.action_add_event(action, remap)
	if remap is InputEventJoypadMotion:
		var stick := InputEventJoypadMotion.new()
		stick.axis = remap.axis
		for value in [0.0, 0.9, 0.95, 1.0]:
			stick.axis_value = value
			screen._input(stick)
	elif remap is InputEventKey:
		_key(screen, remap.physical_keycode)
		_key(screen, remap.physical_keycode)
	if not mapped:
		InputMap.action_erase_event(action, remap)
	if not existed:
		InputMap.erase_action(action)


func _key(screen: RewardScreen, key: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = key
	screen._input(event)


func test_real_pointer_clicks_reach_the_card_and_the_mutation_shop_row() -> void:
	var layer := CanvasLayer.new()
	# GUT draws its output over the right side at layer 128.
	layer.layer = 129
	add_child_autofree(layer)
	var screen := RewardScreen.new()
	layer.add_child(screen)
	var run := TrialRewards.new(39)
	var requests: Array[int] = []
	screen.requested.connect(func(index: int) -> void: requests.append(index))
	run.choose(0)
	run.clear_wave(1)
	screen.present(run)
	await get_tree().process_frame
	await get_tree().process_frame
	_click(screen._slots[1].card.get_global_rect().get_center())
	assert_eq(requests, [1])
	assert_eq(run.phase, &"draft")
	run.choose(1)
	_reach_shop(run, 3)
	screen.present(run)
	await get_tree().process_frame
	await get_tree().process_frame
	_click(screen._rows[2].get_global_rect().get_center())
	assert_eq(requests, [1])
	_click(screen._rows[1].get_global_rect().get_center())
	assert_eq(requests, [1, 1])
	assert_eq(run.crowns, 9)


func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = Vector2.ONE
	get_viewport().push_input(motion, true)
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		mouse.position = point
		mouse.global_position = point
		get_viewport().push_input(mouse, true)


func test_spell_art_and_rank_labels_fit_all_twenty_five_attacks() -> void:
	var locale := TranslationServer.get_locale()
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var run := _fifth_spell_hand()
	run.choose(2)
	run.choose(0)
	run.clear_wave(5)
	run.extra_shots = PackedInt32Array([40, 85])
	screen.present(run)
	var cells := {}
	assert_true(AstralCardArt.has_icon(&"trial_spells"))
	for id in TrialRewards.SPELLS:
		var texture := RewardText.icon(id) as AtlasTexture
		assert_not_null(texture)
		assert_eq(texture.atlas, AstralCardArt.icon(&"trial_spells"))
		assert_true(Rect2(Vector2.ZERO, texture.atlas.get_size()).encloses(texture.region))
		assert_false(cells.has(texture.region))
		cells[texture.region] = true
		var others := TrialRewards.SPELLS.duplicate()
		others.erase(id)
		run.spells.assign(others.slice(0, 4))
		run.spells.append(id)
		run.offers[2] = TrialRewards.Offer.new(id, 3)
		run.spell_ranks[id] = 4
		for lang in ["en", "es"]:
			TranslationServer.set_locale(lang)
			screen._render(2)
			var card := screen._slots[2].card
			var context := "%s %s" % [lang, id]
			assert_eq(card.medallion.icon_texture(), texture)
			assert_true(card.text_fits(), context)
			assert_false(card.desc_rect().intersects(card.gem_rect()), context)
			await get_tree().process_frame
			_assert_note_spacing(card, context)
			assert_eq(card.level_text(), tr("UI_CARD_LEVEL_UP") % [5, 6])
			assert_eq(card.tier_text(), tr("TR_PICK_POWER"))
			assert_false(card.ribbon.visible)
	assert_eq(cells.size(), 25)
	TranslationServer.set_locale(locale)


func test_rendered_spell_and_mutation_notes_clear_the_description_and_gem() -> void:
	var locale := TranslationServer.get_locale()
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var run := TrialRewards.new(12345)
	run.choose(0)
	run.clear_wave(1)
	run.extra_shots = PackedInt32Array([40, 55])
	screen.present(run)
	screen._skip_deal()
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		for id in TrialRewards.SPELLS:
			var others := TrialRewards.SPELLS.duplicate()
			others.erase(id)
			run.spells.assign(others.slice(0, 4))
			run.offers[2] = TrialRewards.Offer.new(id, 3)
			screen._render(2)
			await get_tree().process_frame
			_assert_note_spacing(screen._slots[2].card, "%s %s" % [lang, id])
			var pair := RewardText.mutations_of(id)
			run.spells[0] = id
			for i in 2:
				run.offers[0] = TrialRewards.Offer.new(pair[i], 3)
				for mastery in 2:
					run.mutations.clear()
					if mastery == 1:
						run.mutations.append(pair[1 - i])
					screen._render(0)
					await get_tree().process_frame
					var context := "%s %s %d" % [lang, pair[i], mastery]
					_assert_note_spacing(screen._slots[0].card, context)
	TranslationServer.set_locale(locale)


func _assert_note_spacing(card: StoneCard, context: String) -> void:
	# Measure the actual shaped lines. A centred Label can wrap a word earlier
	# than the font's estimated multiline height.
	var desc := card._desc
	var last := desc.position.y
	for i in desc.get_line_count():
		last += desc.get_line_height(i)
	assert_lte(last, desc.position.y + desc.size.y + 1, context)
	if card._form.visible:
		assert_gt(card._form.position.y, last, context)
		last = card._form.position.y + card._form.size.y
	var limit := card.ribbon.position.y if card.ribbon.visible else card.gem.position.y
	assert_lt(last, limit, context)


func test_mutation_atlases_and_spell_atlas_keep_complete_paintings_in_each_cell() -> void:
	var images := []
	var regions := {}
	for sheet in RewardText.SHEETS:
		assert_true(AstralCardArt.has_icon(sheet.id))
		var file := AstralCardArt.icon(sheet.id).resource_path
		images.append(Image.load_from_file(ProjectSettings.globalize_path(file)))
	for spell in TrialRewards.SPELLS:
		var ids := RewardText.mutations_of(spell)
		ids.push_front(spell)
		for i in ids.size():
			var painting := RewardText.icon(ids[i]) as AtlasTexture
			assert_not_null(painting)
			var sheet: Dictionary = RewardText.SHEETS[i]
			assert_eq(painting.atlas, AstralCardArt.icon(sheet.id))
			var region := Rect2i(painting.region)
			var key := "%s %s" % [sheet.id, region]
			assert_false(regions.has(key))
			regions[key] = true
			assert_lt(_edge_opacity(images[i], region), 0.1, key)
	assert_eq(regions.size(), 75)


func _edge_opacity(image: Image, region: Rect2i) -> float:
	var peak := 0.0
	for x in range(region.position.x, region.end.x):
		peak = maxf(peak, image.get_pixel(x, region.position.y).a)
		peak = maxf(peak, image.get_pixel(x, region.end.y - 1).a)
	for y in range(region.position.y, region.end.y):
		peak = maxf(peak, image.get_pixel(region.position.x, y).a)
		peak = maxf(peak, image.get_pixel(region.end.x - 1, y).a)
	return peak


func test_beat_a_curse_for_the_guaranteed_upgrade_without_another_pause() -> void:
	var run := TrialRewards.new(273)
	run.choose(2)
	for phase in range(1, 8):
		assert_true(run.clear_wave(phase, phase == 7))
		if phase == 7:
			break
		run.choose(1)
		while run.pending():
			run.choose(-1 if run.phase == &"shop" else 0)
	assert_true(run.curse_lifted)
	assert_has([2, 4], run.offers[1].tier)
	var screen := RewardScreen.new()
	add_child_autofree(screen)
	var reveals: Array[int] = []
	screen.revealed.connect(func(tier: int) -> void: reveals.append(tier))
	screen.present(run)
	screen._skip_deal()
	screen._skip_deal()
	var highest := 0
	for offer in run.offers:
		if offer.id in TrialRewards.ATTRIBUTES:
			highest = maxi(highest, offer.tier)
	assert_eq(reveals, [highest])
	assert_true(screen._hand.visible)
	assert_true(run.choose(1))
	assert_false(run.pending())
	assert_true(run.clear_wave(8))
	assert_false(run.curse_lifted)
