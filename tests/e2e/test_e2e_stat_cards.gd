extends GutTest
## The stat cards taken, through the real game: a card taken shows on the HUD's bottom-right row with its new icon,
## and Esc opens the pause menu with the stat-cards panel listing it with its count and total.


func after_each() -> void:
	TranslationServer.set_locale("en")


func test_a_taken_stat_card_shows_on_the_hud_and_in_the_pause_panel() -> void:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	var w := e.world()
	var hud: Hud = main.get_node("UI/Hud")
	assert_false(hud.stat_row.visible, "nothing taken: no row")
	# TEST HELPER (labelled): the pick that grants a stat card is covered elsewhere; this takes two Power cards.
	Stats.add_card(w, Stats.Stat.DAMAGE, 0)
	Stats.add_card(w, Stats.Stat.DAMAGE, 1)
	await e.frames(3)
	assert_true(hud.stat_row.visible, "the row shows")
	assert_eq(hud.stat_row.icon_of(&"damage"), AstralCardArt.icon(&"damage"), "on the new icon")
	assert_eq(hud.stat_row.count_text(&"damage"), "×2", "with its count")
	await e.tap(KEY_ESCAPE)
	var pause := main.get_node_or_null("UI/PauseMenu")
	assert_not_null(pause, "Esc pauses")
	var panel: StatCardsPanel = pause.get_node_or_null("StatCards") if pause != null else null
	assert_not_null(panel, "the pause menu has the stat-cards panel")
	if panel == null:
		return
	assert_not_null(panel.row_of(&"damage"), "its Power row")
	assert_eq(panel.name_text(&"damage"), "Power ×2")
	var amount := (
		w.stat_tables[Stats.Stat.DAMAGE].amounts[0] + w.stat_tables[Stats.Stat.DAMAGE].amounts[1]
	)
	assert_eq(panel.total_text(&"damage"), "+%s%% damage" % GambleIcons.percent(amount))
	assert_eq(get_errors().size(), 0, "no engine or script error")
