extends GutTest


func test_damage_records_real_hp_removed_once_and_preserves_partial_saves() -> void:
	var w := World.new(7, PlayerTable.starting_values())
	w.add_dummy(Vector2(5, 0), 0.35, 10)
	Damage.hit(w, 1, 25, 99, 1, 99, 0, Vector2.ZERO, Vector2(5, 0))
	Damage.hit(w, 1, 25, 99, 1, 99, 0, Vector2.ZERO, Vector2(5, 0))
	Damage.hit(w, 0, 10, 5, 2, 5, 0, Vector2(5, 0), Vector2.ZERO)
	Damage.hit(w, 0, 10, 5, 2, 5, 0, Vector2(5, 0), Vector2.ZERO)
	assert_eq([w.damage_dealt, w.damage_taken], [10, 10])
	w.actors.hp[0] -= 2
	var saved := w.to_snapshot()
	var other := World.new(7, PlayerTable.starting_values())
	assert_eq(WorldSnapshot.apply(other, saved), "")
	assert_eq([other.damage_dealt, other.damage_taken], [10, 10])
	var next := World.new(8, PlayerTable.starting_values())
	RunCarry.apply(next, RunCarry.take(other, 0))
	assert_eq([next.damage_dealt, next.damage_taken, next.partial_tally], [10, 10, false])
	for name in [&"damage_dealt", &"damage_taken", &"partial_tally"]:
		saved.world.erase(name)
	var old := World.new(7, PlayerTable.starting_values())
	assert_eq(WorldSnapshot.apply(old, saved), "")
	assert_true(old.partial_tally)
	assert_eq([old.damage_dealt, old.damage_taken], [0, 0])


func test_route_uses_absolute_floor_and_keeps_void_history() -> void:
	var t := RunTable.new()
	t.floors = 5
	t.biome_count = 2
	var run := RunState.start(16, t)
	run.routes = PackedInt32Array([0, 1, 0, 0, 1, 0, 1])
	run.void_from_floor = 3
	run.loop = 2
	run.loop_floors = 5
	run.floor_index = 2
	run._draw_loop_biomes()
	var names: Array[StringName] = [&"starfall", &"ruins"]
	var path := RunRecap.journey(run, names, null)
	assert_eq(path.size(), 7)
	assert_eq(path[1].route, &"ROUTE_DEEP")
	assert_eq(path[4].biome, &"void")
	assert_eq(path[5].biome, names[run.biome_order[5]])
	assert_eq(path[6].route, &"ROUTE_VOID")
	assert_false(path[6].cleared)
	assert_true(path[5].cleared)


func test_long_history_is_paged_and_the_build_is_focusable() -> void:
	var journey: Array[Dictionary] = []
	for n in 498:
		journey.append({"biome": &"ruins", "route": &"ROUTE_NORMAL", "cleared": n < 497})
	var data := {
		"floor": 3,
		"floors": 5,
		"loop": 100,
		"journey": journey,
		"build": [RunRecap._entry(&"gun_twin", &"ITEM_GUN_TWIN", &"UI_RECAP_WAND", 7)],
		"damage_dealt": 8222333444,
		"damage_taken": 120,
	}
	var p := EndPanel.new(false, WorldReader.KIND_CHARGER, &"", data)
	add_child_autofree(p)
	await get_tree().process_frame
	assert_eq(p.details.pages, 25)
	assert_eq(p.details.page, 24)
	assert_eq(p.details._route.get_child_count(), 4)
	assert_true(p.details._route.has_node("Loop100"))
	assert_eq(p.details._route.get_child(3).get_child_count(), 6)
	assert_eq(p.recap_line("Dealt"), tr("UI_RECAP_DEALT") % "8\u202f222\u202f333\u202f444")
	p.details.set_page(0)
	assert_true(p.details._route.has_node("Loop1"))
	assert_eq(p.details._route.get_child_count(), 4)
	p.details._first.grab_focus()
	assert_true(p.details._first.has_focus())
	assert_true(p.details._detail.text.contains("7"))


func test_fortune_wins_retain_their_own_rows_and_terms_across_a_language_change() -> void:
	var repo := ContentRepository.load_all()
	var w := World.new(9, PlayerTable.starting_values())
	w.stat_tables = ContentCompiler.compile_stat_cards(repo)
	w.player.hp = 100
	Stats.add_card(w, Stats.Stat.MAX_HP, 0)
	Gamble.grant(w, GambleTable.Stat.MAX_HP)
	Gamble.grant(w, GambleTable.Stat.MAX_HP)
	Gamble.grant(w, GambleTable.Stat.SHOT)
	var cards := RunRecap.build(WorldReader.new(w))
	var details: RunDetails = add_child_autofree(RunDetails.new({"build": cards}))
	w.gamble_stacks.clear()
	var locale := TranslationServer.get_locale()
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		var found := 0
		for row in cards:
			if not row.has("fortune"):
				continue
			assert_eq(row.group, &"UI_RECAP_FORTUNE")
			assert_true(AstralCardArt.has_icon(row.id))
			var line := details._description(row)
			if row.id == &"max_hp":
				assert_string_contains(line, tr("UI_GAMBLE_HP_RATE") % "8" + " ×2")
			else:
				assert_string_contains(line, tr("UI_GAMBLE_DAMAGE") % "6")
			found += 1
		assert_eq(found, 2)
	TranslationServer.set_locale(locale)


func test_all_spell_and_fortune_icons_resolve_to_painted_images() -> void:
	var squares := SpellSquares.new()
	var fallback := AstralCardArt.icon(&"unknown")
	for id: StringName in [
		&"spell_ball_lightning",
		&"spell_blizzard",
		&"spell_blood_thorns",
		&"spell_burning_ground",
		&"spell_fireball",
		&"spell_frost_nova",
		&"spell_hemorrhage",
		&"spell_ice_lances",
		&"spell_leech",
		&"spell_meteor",
		&"spell_sky_strike",
		&"spell_spitter_vine",
		&"spell_static_field",
		&"spell_toxic_cloud",
		&"spell_venom_orb",
		&"spell_rune_beetle",
		&"spell_fault_line",
		&"spell_second_hand"
	]:
		assert_not_null(squares.slot_art(id), String(id))
		assert_same(squares.slot_art(id), AstralCardArt.icon(id))
		assert_ne(squares.slot_art(id), fallback)
	for id: StringName in GambleIcons.KEYS:
		assert_true(AstralCardArt.has_icon(id), String(id))
		assert_ne(AstralCardArt.icon(id), fallback)
	squares.free()


func test_foil_uses_the_unlit_silhouette_for_all_cards() -> void:
	for i in [1, 2, 3, 4, AstralCardArt.STARBOUND, AstralCardArt.CONSTELLATION]:
		var fx := CardFx.new(Control.new())
		fx.back.variant = i
		fx.lay_out(Vector2(275, 512))
		fx.paint(4, Color.WHITE, true, true)
		var m := fx.shine.material as ShaderMaterial
		assert_same(m.get_shader_parameter("silhouette"), AstralCardArt.frame(i, false))
		assert_eq(m.get_shader_parameter("card_size"), fx.card_size)
		fx.set_burn(0.5)
		assert_eq(fx.shine.modulate.a, 0.0)
		fx.set_burn(0.0)
		assert_eq(fx.shine.modulate.a, 1.0)
		fx.free()
