extends GutTest
## The stat cards taken: the reader lists them per stat (count and added-up amounts), the bottom-right row and the
## pause panel show them on the owner's card icons (AstralCardArt.icon) with their counts and totals, in both languages.

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func after_each() -> void:
	TranslationServer.set_locale("en")
	await get_tree().process_frame  # Flush detached rows queued by language and build changes.


func _world() -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(t, _repo.get_def(&"build", &"blade"))
	var w := World.new(11, t)
	w.stat_tables = ContentCompiler.compile_stat_cards(_repo)
	return w


func _damage_amount(w: World, rarity: int) -> int:
	return w.stat_tables[Stats.Stat.DAMAGE].amounts[rarity]


func test_the_reader_lists_each_stat_taken_with_its_count_and_total() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	assert_eq(reader.stat_cards_taken().size(), 0, "none taken yet")
	Stats.add_card(w, Stats.Stat.DAMAGE, 0)
	Stats.add_card(w, Stats.Stat.CRIT_CHANCE, 1)
	Stats.add_card(w, Stats.Stat.DAMAGE, 2)
	var taken := reader.stat_cards_taken()
	assert_eq(taken.size(), 2, "one entry per stat")
	assert_eq(taken[0]["id"], &"damage", "in the order first taken")
	assert_eq(taken[0]["count"], 2)
	assert_eq(taken[0]["amount"], _damage_amount(w, 0) + _damage_amount(w, 2))
	assert_eq(taken[1]["id"], &"crit_chance")
	assert_eq(taken[1]["count"], 1)


func test_the_row_shows_the_new_icon_and_the_stack_count() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	var row := StatCardRow.new()
	add_child_autofree(row)
	row.sync(reader)
	assert_false(row.visible, "hidden before a card")
	Stats.add_card(w, Stats.Stat.DAMAGE, 0)
	row.sync(reader)
	assert_true(row.visible)
	assert_eq(row.icon_of(&"damage"), AstralCardArt.icon(&"damage"), "the new card icon")
	assert_eq(
		row.icon_of(&"damage").resource_path,
		"res://assets/ui/card_icons/icon_damage.png",
		"from the new set"
	)
	assert_eq(row.count_text(&"damage"), "", "one card: no number")
	assert_false(row.glowing(), "the first sync is not a gain")
	Stats.add_card(w, Stats.Stat.DAMAGE, 1)
	row.sync(reader)
	assert_eq(row.count_text(&"damage"), "×2", "the stack count")
	assert_eq(row.glowing(), not HudStyle.reduced_motion, "a gained card brightens its tile")
	Stats.add_card(w, Stats.Stat.MAX_HP, 0)
	row.sync(reader)
	assert_not_null(row.tile(&"max_hp"), "a second stat gets its tile")
	assert_eq(row.get_child_count(), 2)


func test_the_pause_panel_lists_every_taken_stat_in_both_languages() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	var panel := StatCardsPanel.new()
	add_child_autofree(panel)
	panel.sync(reader)
	assert_eq(panel.row_count(), 0)
	Stats.add_card(w, Stats.Stat.DAMAGE, 0)
	Stats.add_card(w, Stats.Stat.DAMAGE, 0)
	Stats.add_card(w, Stats.Stat.ATTACK_SPEED, 0)
	panel.sync(reader)
	assert_eq(panel.row_count(), 2, "one row per stat")
	assert_eq(panel.icon_of(&"damage"), AstralCardArt.icon(&"damage"), "the new icon")
	assert_eq(panel.name_text(&"damage"), "Power ×2", "its name and count")
	var total := GambleIcons.percent(2 * _damage_amount(w, 0))
	assert_eq(panel.total_text(&"damage"), "+%s%% damage" % total, "the total it adds")
	TranslationServer.set_locale("es")
	panel.sync(reader)
	assert_eq(panel.name_text(&"damage"), "Poder ×2", "worded again in Spanish")
	assert_eq(panel.total_text(&"damage"), "+%s %% de daño" % total)


func test_effective_crit_split_and_multipliers_match_on_cards_build_and_pause() -> void:
	var w := _world()
	w.loop = 3
	var cc := Stats.Stat.CRIT_CHANCE
	var cd := Stats.Stat.CRIT_DAMAGE
	var rarity := Stats.Rarity.COMMON
	var reader := WorldReader.new(w)
	Stats.grow(w, cc)
	w.stat_values[cc] = 1500 - w.player.crit_chance_permille - Stats.card_amount(w, cc, rarity)
	var face := PickPanel.card_face(self, reader, Offers.stat_code(cc, rarity))
	assert_string_contains(face["form_line"], "100% ×1.5")
	assert_string_contains(face["form_line"], "50% ×2.25")
	Stats.add_card(w, cc, rarity)
	var page: BuildPage = add_child_autofree(BuildPage.new())
	var pause: StatCardsPanel = add_child_autofree(StatCardsPanel.new())
	for language in ["en", "es"]:
		TranslationServer.set_locale(language)
		page.open({"cards": []}, 4, reader)
		pause.sync(reader)
		var a := page.find_child("CombatStats", true, false) as Label
		var b := pause.find_child("CombatStats", true, false) as Label
		assert_eq(a.text, b.text)
		assert_string_contains(a.text, "50")
		assert_string_contains(a.text, "×2.25" if language == "en" else "×2,25")
	w.stat_values[cc] = 1995 - w.player.crit_chance_permille
	var cap := PickPanel.card_face(self, reader, Offers.stat_code(cc, rarity))
	assert_eq(int(cap["gain"]["new"]), 2000, "last five per mille only")
	assert_eq(int(reader.card_info(Offers.stat_code(cc, rarity))["amount"]), 5)
	w.stat_values[cd] = 4000 - w.player.crit_mult_permille
	var high := PickPanel.card_face(self, reader, Offers.stat_code(cd, rarity))
	assert_string_contains(high["form_line"], "×10", "double cap")


func test_paused_and_finished_runs_show_effective_crit_and_converted_haste() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	for i in 12:
		Stats.add_card(w, Stats.Stat.CRIT_CHANCE, 2)
	var crit := reader.stat_cards_taken()[0]
	assert_gt(crit.amount, 750)
	assert_eq(crit.crit.hits, 750)
	assert_eq(crit.crit.double, 0)
	assert_eq(StatCardRow.total_line(self, crit), CardGain.critical(self, reader.combat_stats()))
	assert_false(reader.stat_cards_taken(false)[0].has("crit"))
	w.loop = 3
	Stats.add_card(w, Stats.Stat.ATTACK_SPEED, 0)
	w.stat_values[Stats.Stat.ATTACK_SPEED] = AttackRate.allowance(w) + 60
	var haste := reader.stat_cards_taken()[1]
	var cards := RunRecap.build(reader)
	var pause: StatCardsPanel = add_child_autofree(StatCardsPanel.new())
	var details: RunDetails = add_child_autofree(RunDetails.new({"build": cards}))
	assert_eq(haste.damage, 30)
	assert_eq(haste.rate, reader.combat_stats().rate)
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		pause.sync(reader)
		var described := 0
		for e in cards:
			if not e.has("stat"):
				continue
			assert_string_contains(details._description(e), pause.total_text(e.id))
			described += 1
		assert_eq(described, 2)
		assert_string_contains(pause.total_text(haste.id), tr("UI_GAIN_HASTE_DAMAGE") % "3")


func test_late_health_shows_actual_total_after_floor_growth_in_both_languages() -> void:
	var w := _world()
	w.floor_hp_core_cap = 60
	w.floor_hp_bonus = 360
	w.actors.hp[0] = 460
	w.actors.max_hp[0] = 460
	w.loop = 5
	var reader := WorldReader.new(w)
	var code := Offers.stat_code(Stats.Stat.MAX_HP, Stats.Rarity.LEGENDARY)
	var face := PickPanel.card_face(self, reader, code)
	assert_eq(face["gain"]["heal"], 64)
	assert_eq(int(reader.card_info(code)["amount"]), 139)
	Stats.add_card(w, Stats.Stat.MAX_HP, Stats.Rarity.LEGENDARY)
	for language in ["en", "es"]:
		TranslationServer.set_locale(language)
		var total := StatCardRow.total_line(self, reader.stat_cards_taken()[0])
		assert_string_contains(total, "524")


func test_mixed_health_previews_match_both_hp_totals_in_english_and_spanish() -> void:
	for language in ["en", "es"]:
		TranslationServer.set_locale(language)
		var w := _world()
		w.floor_hp_core_cap = 60
		w.floor_hp_bonus = 360
		w.actors.hp[0] = 251
		w.actors.max_hp[0] = 460
		w.loop = 5
		var reader := WorldReader.new(w)
		var hp := Stats.Stat.MAX_HP
		for r in [2, 3, 2, 3, 3, 2, 2, 3, 3, 2]:
			var code := Offers.stat_code(hp, r)
			var face := PickPanel.card_face(self, reader, code)
			var gain: Dictionary = face.gain
			var old := w.actors.max_hp[0]
			var held := w.actors.hp[0]
			var amount := int(reader.card_info(code).amount)
			assert_eq(gain.old, old)
			assert_eq(gain.hp_old, held)
			assert_string_contains(face.sentence, GambleIcons.percent(amount))
			assert_string_contains(face.form_line, str(gain.heal))
			Stats.add_card(w, hp, r)
			assert_eq(gain.new, w.actors.max_hp[0])
			assert_eq(gain.hp_new, w.actors.hp[0])
			assert_eq(gain.heal, w.actors.hp[0] - held)
			assert_eq(amount, ((w.actors.max_hp[0] - old) * 1000 + old / 2) / old)
			var summary := StatCardRow.total_line(self, reader.stat_cards_taken()[0])
			assert_string_contains(summary, str(w.actors.max_hp[0]))
		assert_eq(w.actors.max_hp[0], 1054)
		assert_eq(w.actors.hp[0], 845)


func test_vitality_shows_diminishing_percent_before_after_and_current_heal() -> void:
	var w := _world()
	var reader := WorldReader.new(w)
	var hp := Stats.Stat.MAX_HP
	w.actors.hp[0] -= 5
	var code := Offers.stat_code(hp, Stats.Rarity.LEGENDARY)
	for amount in [400, 400, 267, 200, 160]:
		var face := PickPanel.card_face(self, reader, code)
		var gain: Dictionary = face["gain"]
		assert_string_contains(face["sentence"], GambleIcons.percent(amount))
		assert_string_contains(face["form_line"], str(gain["heal"]))
		assert_eq(gain["hp_old"], w.actors.hp[0])
		Stats.add_card(w, hp, Stats.Rarity.LEGENDARY)
		assert_eq(gain["new"], Stats.max_hp(w))
		assert_eq(gain["hp_new"], w.actors.hp[0])
	assert_eq(int(reader.stat_cards_taken()[0]["amount"]), 1427)
