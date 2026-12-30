extends GutTest
## Exercise the same literal paths and the same translation tables used in a
## release. No raw FileAccess reads, so remapped imported resources also pass.
const SOUNDS := [
	&"void",
	&"prox_abyss",
	&"prox_crossing",
	&"enemy_death_void_stalker",
	&"enemy_death_void_knight",
	&"enemy_death_void_sentry",
	&"enemy_death_void_mote",
	&"enemy_death_fault_regent"
]
const TEXT := [
	&"BIOME_VOID",
	&"BIOME_VOID_DESC",
	&"ROUTE_VOID",
	&"ELITE_FAULT_REGENT",
	&"ELITE_FAULT_REGENT_DESC",
	&"CAUSE_ELITE_FAULT_REGENT_FIST",
	&"CAUSE_ELITE_FAULT_REGENT_CRUSH"
]


func test_the_native_ambience_proximities_and_all_defeat_takes_load_as_streams() -> void:
	var paths := {}
	for id: StringName in SOUNDS:
		var cue := ResourceLoader.load("res://data/audio/cues/%s.tres" % id) as AudioCueDefinition
		assert_not_null(cue, id)
		if cue == null:
			continue
		assert_eq(cue.id, id)
		assert_eq(cue.validate().size(), 0)
		for take in range(1, cue.takes + 1):
			var path := cue.default_path() if take == 1 else cue.take_path(take)
			var sound := ResourceLoader.load(path) as AudioStreamWAV
			assert_not_null(sound, path)
			if sound == null:
				continue
			assert_gt(sound.get_length(), 0.1)
			assert_eq(sound.mix_rate, 44100)
			assert_eq(cue.loop, id == &"prox_abyss" or id == &"prox_crossing")
			paths[path] = true
	assert_eq(paths.size(), 18)


func test_both_translation_tables_contain_the_biome_foes_causes_and_guard_cards() -> void:
	var keys: Array[StringName] = []
	keys.assign(TEXT)
	for foe: String in ["STALKER", "SENTRY", "KNIGHT", "MOTE"]:
		keys.append(StringName("ENEMY_VOID_" + foe))
		keys.append(StringName("ENEMY_VOID_" + foe + "_DESC"))
		keys.append(StringName("CAUSE_VOID_" + foe))
	for card: String in ["FIELD_HOSPITAL", "PRESSURE_VALVE", "DRAW_CUT"]:
		for suffix: String in ["", "_DESC", "_GAIN"]:
			keys.append(StringName("POWER_" + card + suffix))
	for locale: String in ["es", "en"]:
		var table := TranslationServer.get_translation_object(locale)
		assert_not_null(table)
		for key in keys:
			var text := String(table.get_message(key))
			assert_ne(text.strip_edges(), "", "%s %s" % [locale, key])
			assert_ne(text, String(key))
			if String(key).ends_with("_GAIN"):
				assert_true(text.contains("%d"))


func test_all_runtime_materials_load_without_the_editor_or_source_assets() -> void:
	for id: String in [
		"fold_abyss",
		"fold_basalt",
		"fold_tide",
		"fold_updraft",
		"portal_crest",
		"portal_refraction",
		"attack_forms/guard_sheet"
	]:
		var path := "res://src/presentation/world_view/%s.gdshader" % id
		assert_true(ResourceLoader.load(path) is Shader, path)
	for id: String in [
		"biomes/void",
		"shop_rooms/void",
		"enemies/void_stalker",
		"enemies/void_sentry",
		"enemies/void_knight",
		"enemies/void_ray",
		"enemies/void_bloom",
		"enemies/void_weaver",
		"enemies/void_mote",
		"elites/fault_regent"
	]:
		var path := "res://data/%s.tres" % id
		var entry := ResourceLoader.load(path)
		assert_not_null(entry, path)
		assert_eq(
			String(entry.get("id")), "shop_void" if id == "shop_rooms/void" else id.get_file()
		)
