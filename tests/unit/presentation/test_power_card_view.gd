extends GutTest

const W := preload("res://tests/support/mx4_world.gd")


func _world() -> World:
	var w := W.world(&"gun")
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.loop = 2
	return w


func test_all_passive_card_faces_describe_current_and_next_counts_in_both_languages() -> void:
	var locale := TranslationServer.get_locale()
	for language in ["en", "es"]:
		TranslationServer.set_locale(language)
		var w := _world()
		var reader := WorldReader.new(w)
		for k in RunPowers.IDS.size():
			var code := Offers.power_code(k)
			var info := reader.card_info(code)
			var first := PickPanel.card_face(self, reader, code)
			assert_eq(first.id, RunPowers.IDS[k])
			assert_eq(first.type, WorldReader.CARD_POWER)
			assert_eq(first.role, CardRoles.PASSIVE)
			assert_ne(String(first.title), String(info.name_key))
			assert_ne(String(first.sentence), String(info.desc_key))
			assert_eq(first.form_line, tr(info.gain_key) % RunPowers.UNIT[k])
			assert_eq(first.held_level, 0)
			Offers.apply(w, code)
			var second := PickPanel.card_face(self, reader, code)
			assert_eq(second.held_level, 1)
			assert_eq(second.form_line, tr(info.gain_key) % (2 * RunPowers.UNIT[k]))
			assert_eq(second.gain.after_count, 2 * RunPowers.UNIT[k])
			assert_false(String(second.form_line).contains("%d"))
	TranslationServer.set_locale(locale)


func test_neutral_spells_show_rank_specific_text_and_reduced_cooldown_without_imaginary_base_hits(
) -> void:
	var locale := TranslationServer.get_locale()
	for language in ["en", "es"]:
		TranslationServer.set_locale(language)
		var w := _world()
		var reader := WorldReader.new(w)
		Stats.add_card(w, Stats.Stat.FAST_HANDS, Stats.Rarity.EPIC)
		for k in [Spells.RUNE_BEETLE, Spells.FAULT_LINE, Spells.SECOND_HAND]:
			var code := Offers.spell_code(k)
			var t := Spells.table(w, k)
			for rank in 5:
				var face := PickPanel.card_face(self, reader, code)
				assert_eq(face.role, CardRoles.SPELL)
				assert_eq(face.id, t.id)
				assert_ne(String(face.title), String(t.name_key))
				assert_ne(String(face.sentence), String(t.desc_key))
				var line := tr(t.level_keys[rank])
				assert_ne(line, String(t.level_keys[rank]))
				assert_string_contains(face.form_line, line)
				assert_string_contains(
					face.sentence, CardGain.seconds(Spells.cooldown(w, t)) + " s"
				)
				assert_eq(face.held_level, rank)
				if k == Spells.SECOND_HAND:
					assert_eq(face.form_line, line)
				assert_true(SpellLooks.has_icon(t.id))
				Offers.apply(w, code)
	TranslationServer.set_locale(locale)
