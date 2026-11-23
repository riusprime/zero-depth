extends GutTest
## The stat cards taken: the reader lists them per stat (count and added-up amounts), the bottom-right row and the
## pause panel show them on the owner's card icons (AstralCardArt.icon) with their counts and totals, in both languages.

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func after_each() -> void:
	TranslationServer.set_locale("en")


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
