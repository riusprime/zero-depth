extends SceneTree
## Render the real recap and card controls with synthetic short and very long histories.
## godot --path . --resolution 1600x900 -s scripts/shots/long_run_review.gd -- res://build/shots/

var _out := "res://build/shots/long_run/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0].trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _run() -> void:
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		for loops: int in [1, 5, 25, 100]:
			var p := EndPanel.new(false, WorldReader.KIND_VOID_STALKER, &"", _recap(loops))
			root.add_child(p)
			p.focus_first()
			await process_frame
			if loops > 1:
				if loops == 100:
					p.details.set_page(0)
				elif loops == 25:
					p.details._first.grab_focus()
			await _shoot("route-%s-%d" % [lang, loops])
			if loops == 100:
				p.details.set_page(p.details.pages - 1)
				p.details._first.grab_focus()
				await _shoot("build-%s" % lang)
			p.queue_free()
			await process_frame
		await _cards(lang)
		await _powers(lang)
	quit()


func _recap(loops: int) -> Dictionary:
	var journey: Array[Dictionary] = []
	var biomes := [
		&"wispwood",
		&"hanging_market",
		&"belfry",
		&"frozen_shore",
		&"red_canyon",
		&"night_rocks",
		&"ruins",
		&"starfall",
		&"void",
	]
	var length := (loops - 1) * 5 + (1 if loops == 1 else 3)
	for i in length:
		var id: StringName = biomes[i % biomes.size()]
		journey.append(
			{
				"biome": id,
				"route": &"ROUTE_VOID" if id == &"void" else &"ROUTE_NORMAL",
				"cleared": i < length - 1
			}
		)
	var data := {
		"floor": 1 if loops == 1 else 3,
		"floors": 5,
		"loop": loops,
		"journey": journey,
		"loops_cleared": loops - 1,
		"seconds": 4885 if loops > 1 else 58,
		"damage_dealt": 8222333444 if loops > 1 else 258,
		"damage_taken": 78982,
		"shards": 134,
		"kills": 22048,
		"threat": 17,
		"threat_peak": 34,
		"fragments": 48,
		"fragments_total": 536,
		"record_loop": loops > 1,
		"loop_bonus_permille": 1400 if loops > 1 else 1000,
		"partial_tally": loops == 25,
		"build": [],
	}
	if loops == 1:
		return data
	data["rules"] = PackedStringArray(
		["LOOP_RULE_SWIFT_NAME", "LOOP_RULE_ELITE_HUNT_NAME", "LOOP_RULE_LEAN_MENDING_NAME"]
	)
	var fusion := RunRecap._entry(
		&"fusion_live_rail", &"FUSION_LIVE_RAIL_NAME", &"UI_RECAP_WAND", 4
	)
	fusion["fusion"] = {
		"primary": &"gun_laser",
		"secondary": &"storm_core",
		"primary_key": &"ITEM_GUN_LASER",
		"secondary_key": &"ITEM_STORM_CORE",
		"primary_level": 4,
		"secondary_level": 3,
	}
	data.build.append(fusion)
	for id: String in ["gun_twin", "gun_homing", "gun_wave", "gun_ricochet", "gun_echo"]:
		data.build.append(
			RunRecap._entry(
				id, "ITEM_" + id.to_upper(), &"UI_RECAP_WAND", 7 if id == "gun_twin" else 1
			)
		)
	for id: String in ["spell_ice_lances", "spell_blizzard", "spell_meteor", "spell_leech"]:
		data.build.append(RunRecap._entry(id, id.to_upper(), &"UI_RECAP_SPELLS", 4))
	for id: String in [
		"max_hp",
		"damage",
		"attack_speed",
		"crit_chance",
		"crit_damage",
		"armour",
		"move_speed",
		"regen",
		"pickup_range",
		"area",
		"shard_gain",
		"cooldowns"
	]:
		data.build.append(
			RunRecap._entry(id, "STAT_" + id.to_upper(), &"UI_RECAP_PASSIVES", 12, true)
		)
	for id: StringName in RunPowers.IDS:
		var entry := RunRecap._entry(
			id, "POWER_" + String(id).to_upper(), &"UI_RECAP_PASSIVES", 2, true
		)
		entry["gain"] = WorldReader.power_gain(id, 2)
		data.build.append(entry)
	for id: String in ["starbound_fervour", "starbound_rising_edge", "starbound_arc_jump"]:
		data.build.append(RunRecap._entry(id, id.to_upper(), &"UI_RECAP_ASTRAL", 2, true))
	data.build.append(
		RunRecap._entry(&"pair_cold_circuit", &"PAIR_COLD_CIRCUIT", &"UI_RECAP_PAIRS", 3)
	)
	return data


func _cards(lang: String) -> void:
	var row := Control.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(row)
	var cover := MenuBackdrop.new()
	cover.astral = true
	row.add_child(cover)
	var ids := ["gun_twin", "spell_blizzard", "starbound_fervour"]
	var keys := ["ITEM_GUN_TWIN", "SPELL_BLIZZARD", "STARBOUND_FERVOUR"]
	await process_frame
	for i in ids.size():
		var card := StoneCard.new(1.0, true)
		row.add_child(card)
		card.show_face(
			ids[i],
			card.tr(keys[i]),
			card.tr(keys[i] + ("_LV1" if i == 1 else "_DESC")),
			&"projectile",
			CardFrames.LEGENDARY_TIER,
			CardFrames.LEGENDARY_TINT,
			card.tr("RARITY_LEGENDARY"),
			card.tr("UI_WAND_LEVEL") % 2
		)
		card.position = row.size * 0.5 + Vector2(388 * (i - 1), -78) - card.size * 0.5
		card.set_focused(i == 1)
		card.fx.set_side(true)
	for i in 4:
		var tile := GambleIconView.new(&"shot_damage", 68)
		row.add_child(tile)
		tile.size = tile.custom_minimum_size
		tile.position = row.size * 0.5 + Vector2((i - 2) * 250 + 91, 275)
		if i == 0:
			tile.reel(&"melee_damage", &"max_hp", 0.56)
		elif i == 1:
			tile.land(GambleIcons.line(tile, &"shot_damage", 50))
		elif i == 2:
			tile.set_broken(true)
			tile.land(tile.tr("UI_GAMBLE_MISS"))
		else:
			tile.set_broken(true)
			tile.land(tile.tr("UI_CHARM_DICE") % 3, 3)
	for i in 34:
		await process_frame
	await _shoot("cards-%s" % lang)
	row.queue_free()
	await process_frame


func _powers(lang: String) -> void:
	var repo := ContentRepository.load_all()
	var w := RunLab.new(repo, 7, &"gun").floor_world()
	w.spell_tables = SpellCompiler.compile(repo, w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(repo)
	w.gamble_stacks.resize(GambleTable.STAT_COUNT)
	w.gamble_stacks.fill(2)
	w.threat_peak = 7
	for id: StringName in [&"gun_laser", &"gun_twin", &"gun_homing", &"storm_core", &"frost_core"]:
		var idx := AttackScenario.item_index(w.item_tables, id)
		if idx >= 0:
			w.add_item(idx)
	for n in 12:
		Stats.add_card(w, n, 1)
	for k in [Spells.RUNE_BEETLE, Spells.FAULT_LINE, Spells.SECOND_HAND, Spells.BLIZZARD]:
		Offers.apply(w, Offers.spell_code(k))
	for k in RunPowers.IDS.size():
		for n in 10 if k == RunPowers.Kind.FLEET else 2:
			RunPowers.take(w, k)
	RunPowers.deposit(w, RunPowers.ROCKET_BANK, 30)
	RunPowers.deposit(w, RunPowers.DIE_BANK, 4)
	w.powers.draw_id = 88
	w.powers.draw_until = 30
	w.powers.links = PackedInt32Array([1, 2])
	w.powers.link_until = 86
	w.powers.sequence = 6
	w.heat.milli = w.heat.table.perfect_vent_milli
	var r := WorldReader.new(w)
	var cover := MenuBackdrop.new()
	cover.astral = true
	root.add_child(cover)
	var hud := Hud.new()
	root.add_child(hud)
	hud.sync(r)
	await process_frame
	hud.sync(r)
	await _shoot("powers-%s" % lang)
	hud.queue_free()
	await process_frame
	var pause := PauseMenu.new()
	root.add_child(pause)
	pause.show_run(4, 4444, 7184, 175, 5)
	pause.focus_first()
	PausePanels.add_to(pause, r)
	await _shoot("passives-%s" % lang)
	pause.queue_free()
	cover.queue_free()
	await process_frame
	var catalog := CodexCatalog.build(repo)
	var store := CodexStore.new(ProfileStore.new(""))
	for e: Dictionary in catalog.entries(&"cards"):
		store.add(&"cards", e.id, &"taken", 2)
		store.raise_to(&"cards", e.id, &"level", 2)
	var book := CodexView.new(catalog, store)
	root.add_child(book)
	await process_frame
	for id: StringName in [&"treasure_fleet", &"spell_second_hand", &"fusion_live_rail"]:
		book.tile(id).grab_focus()
		await _shoot("codex-%s-%s" % [id, lang])
	book.queue_free()
	await process_frame


func _shoot(id: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var result := img.save_png(_out + id + ".png")
	print("Review ", id, " ", img.get_size(), " ", error_string(result))
