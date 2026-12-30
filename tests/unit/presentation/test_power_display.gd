extends GutTest

const W := preload("res://tests/support/mx4_world.gd")
const K := RunPowers.Kind


func _world() -> World:
	var w := W.world(&"gun", [], [[Vector2(3, 0), 90000]], [], true, 12)
	w.reward_table = ContentCompiler.compile_rewards(W.repo().get_def(&"rewards", &"floor"))
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	w.gamble_table = ContentCompiler.compile_gamble(W.repo().get_def(&"gamble", &"shrine"))
	w.floor_layout = FloorGenerator.one_room(
		9,
		PlaygroundScenario.CELLS,
		RunContentCompiler.compile_map(W.repo().get_def(&"map", &"floor"))
	)
	return w


func test_real_counters_change_without_rebuilding_the_whole_corner() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var powers: PowerRow = add_child_autofree(PowerRow.new())
	powers.sync(r)
	assert_false(powers.visible)
	for k in RunPowers.IDS.size():
		RunPowers.take(w, k)
	Offers.apply(w, Offers.spell_code(Spells.SECOND_HAND))
	assert_eq(r.power_loadout().size(), RunPowers.IDS.size() + 1)
	powers.sync(r)
	assert_eq(powers.get_child_count(), RunPowers.IDS.size())
	assert_null(powers.tile(&"spell_second_hand"), "neutral spells have dedicated clocks")
	var fleet := powers.tile(&"treasure_fleet") as PowerRow.Counter
	var valve := powers.tile(&"pressure_valve") as PowerRow.Counter
	var cut := powers.tile(&"draw_cut") as PowerRow.Counter
	assert_false(fleet.lit)
	assert_false(valve.lit)
	assert_false(cut.lit)
	w.powers.draw_id = w.actors.ids[1]
	w.powers.draw_until = w.powers.clock + 30
	w.heat.milli = w.heat.table.perfect_vent_milli
	RunPowers.deposit(w, RunPowers.ROCKET_BANK, 30)
	powers.sync(r)
	assert_same(fleet, powers.tile(&"treasure_fleet"))
	assert_eq(fleet.number, "30")
	assert_true(fleet.lit)
	assert_true(valve.lit)
	assert_eq(valve.number, "!")
	assert_true(cut.lit)
	assert_eq(cut.fraction, 16)
	powers.sync(WorldReader.new(_world()))
	assert_false(powers.visible)
	assert_eq(powers.get_child_count(), 0)
	await wait_process_frames(1)


func test_hidden_power_and_stat_pickups_land_on_the_hp_plate() -> void:
	var host: Control = add_child_autofree(Control.new())
	host.size = Vector2(1920, 1080)
	var hud := Hud.new()
	host.add_child(hud)
	var w := _world()
	var r := WorldReader.new(w)
	RunPowers.take(w, K.NEEDLES)
	Stats.add_card(w, Stats.Stat.DAMAGE, 0)
	hud.sync(r)
	await wait_process_frames(3)
	for code: int in [Offers.power_code(K.NEEDLES), w.stat_cards[0]]:
		var target := hud.flights.slot_rect_for(r, code)
		var data := r.card_info(code)
		var tile := (
			hud.power_row.tile(data.id) if data.type == Offers.POWER else hud.stat_row.tile(data.id)
		)
		assert_not_null(tile)
		assert_false(tile.is_visible_in_tree())
		assert_eq(target, hud.flights.plate.get_global_rect())
		assert_gt(target.size.x, 0.0)


func test_pause_and_recap_use_owned_effects_even_at_the_cap_in_both_languages() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	for k in RunPowers.IDS.size():
		for n in RunPowers.CAP[k]:
			RunPowers.take(w, k)
	RunPowers.deposit(w, RunPowers.ROCKET_BANK, 30)
	Stats.add_card(w, Stats.Stat.DAMAGE, 1)
	var host: Control = add_child_autofree(Control.new())
	host.size = Vector2(1920, 1080)
	PausePanels.add_to(host, r)
	var panel := host.get_node("PowerPanel") as PowerPanel
	var cards := RunRecap.build(r)
	var data := {
		"floor": 1,
		"floors": 5,
		"loop": 1,
		"build": cards,
		"journey": [{"biome": &"ruins", "route": &"ROUTE_NORMAL", "cleared": false}],
	}
	var end := EndPanel.new(false, WorldReader.KIND_CHARGER, &"", data)
	host.add_child(end)
	var old := TranslationServer.get_locale()
	for locale in ["en", "es"]:
		TranslationServer.set_locale(locale)
		await wait_process_frames(3)
		assert_eq(panel._column.get_child_count(), RunPowers.IDS.size() + 1)
		assert_true(Rect2(Vector2.ZERO, host.size).encloses(panel.get_global_rect()))
		var fleet := panel.find_child("Power_treasure_fleet", true, false)
		assert_eq(fleet.get_child(2).text, tr("POWER_BANK") % 30)
		var checked := 0
		for e in cards:
			if e.has("gain"):
				var k := RunPowers.IDS.find(e.id)
				var amount := int(RunPowers.CAP[k]) * int(RunPowers.UNIT[k])
				assert_eq(e.gain, amount)
				assert_true(
					end.details._description(e).contains(tr(String(e.name_key) + "_GAIN") % amount)
				)
				checked += 1
			if e.has("stat"):
				assert_true(
					end.details._description(e).contains(StatCardRow.total_line(self, e.stat))
				)
				checked += 1
		assert_eq(checked, RunPowers.IDS.size() + 1)
	TranslationServer.set_locale(old)


func test_pause_keeps_four_full_panels_clear_of_the_menu_across_resize_and_language() -> void:
	var w := _world()
	for k in RunPowers.IDS.size():
		for n in RunPowers.CAP[k]:
			RunPowers.take(w, k)
	RunPowers.deposit(w, RunPowers.ROCKET_BANK, 150)
	RunPowers.deposit(w, RunPowers.DIE_BANK, 24)
	w.gamble_stacks.resize(GambleTable.STAT_COUNT)
	w.gamble_stacks.fill(2)
	w.threat_peak = 7
	for k in 12:
		Stats.add_card(w, k, 1)
	var host: Control = add_child_autofree(Control.new())
	host.size = Vector2(1920, 1080)
	var pause := PauseMenu.new()
	host.add_child(pause)
	pause.show_run(5, 6000, 72341, 954, 12)
	PausePanels.add_to(pause, WorldReader.new(w))
	var old := TranslationServer.get_locale()
	# Canvas expansion keeps the 1920x1080 design size on the shorter axis.
	for size in [Vector2(1920, 1440), Vector2(2560, 1080), Vector2(1920, 1080)]:
		host.size = size
		for locale in ["en", "es"]:
			TranslationServer.set_locale(locale)
			await wait_process_frames(5)
			var occupied := [pause.slab.get_global_rect()]
			var screen := Rect2(Vector2.ZERO, host.size)
			for key in ["PowerPanel", "StatCards", "GambleStats", "Threat"]:
				var panel := pause.get_node(key) as PanelContainer
				var rect := panel.get_global_rect()
				assert_true(panel.visible, key)
				assert_true(screen.encloses(rect), "%s %s %s" % [key, locale, size])
				assert_gt(rect.get_area(), 0.0, key)
				for taken in occupied:
					assert_false(taken.intersects(rect), "%s %s %s" % [key, locale, size])
				occupied.append(rect)
	TranslationServer.set_locale(old)
