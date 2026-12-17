extends GutTest
## The card roles (CardRoles, RoleMark): each of the eight roles has its word (en and es) and its own colour, a card
## wears its role as a corner gem and as the word leading its rarity line, and no visible string says "Modifier".


func after_each() -> void:
	TranslationServer.set_locale("en")


func test_every_role_has_a_word_and_a_distinct_colour_in_both_languages() -> void:
	var seen := {}
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		for role in CardRoles.ALL:
			var w := CardRoles.word(self, role)
			assert_ne(w, "", "%s: %s has a word" % [lang, role])
			assert_ne(w, String(CardRoles.WORD_KEYS[role]), "%s: %s is translated" % [lang, role])
			assert_true(w.length() <= 10, "%s: %s fits the rarity line" % [lang, w])
			seen["%s/%s" % [lang, w]] = true
	assert_eq(seen.size(), 16, "eight different words in each language")
	var cols := {}
	for role in CardRoles.ALL:
		var c := CardRoles.color(role)
		assert_eq(c.a, 1.0, "%s has a colour" % role)
		cols[c.to_html()] = true
	assert_eq(cols.size(), CardRoles.ALL.size(), "no two roles share a colour")


func test_the_roles_are_named_as_the_owner_chose() -> void:
	TranslationServer.set_locale("en")
	var en := []
	for role in CardRoles.ALL:
		en.append(CardRoles.word(self, role))
	assert_eq(
		en, ["Form", "Volley", "Trait", "Element", "Passive", "Ability", "Spell", "Boost"], "en"
	)
	TranslationServer.set_locale("es")
	var es := []
	for role in CardRoles.ALL:
		es.append(CardRoles.word(self, role))
	assert_eq(
		es,
		["Forma", "Ráfaga", "Rasgo", "Elemento", "Pasiva", "Habilidad", "Hechizo", "Mejora"],
		"es"
	)


func test_a_card_has_the_role_of_its_type_and_slot_category() -> void:
	var cases := {
		WorldReader.CARD_ABILITY: [-1, CardRoles.ABILITY],
		WorldReader.CARD_STAT: [-1, CardRoles.BOOST],
		WorldReader.CARD_SPELL: [-1, CardRoles.SPELL],
		WorldReader.CARD_STARBOUND: [-1, CardRoles.NONE],
		WorldReader.CARD_CURSE: [-1, CardRoles.NONE],
	}
	for type: int in cases:
		var role := CardRoles.of_info({"type": type, "category": cases[type][0]})
		assert_eq(role, cases[type][1], "type %d" % type)
	var cats := [
		CardRoles.PASSIVE, CardRoles.FORM, CardRoles.VOLLEY, CardRoles.TRAIT, CardRoles.ELEMENT
	]
	for c in cats.size():
		assert_eq(CardRoles.of_info({"type": WorldReader.CARD_MOD, "category": c}), cats[c])
	assert_eq(CardRoles.of_info({"type": WorldReader.CARD_MOD}), CardRoles.NONE, "a relic: none")


func test_an_element_card_wears_its_elements_hue_and_boost_is_not_fire_orange() -> void:
	assert_eq(CardRoles.color(CardRoles.ELEMENT, &"ember_core"), ElementLooks.CORE[&"ember"])
	assert_eq(CardRoles.color(CardRoles.ELEMENT, &"frost_core"), ElementLooks.CORE[&"frost"])
	assert_eq(CardRoles.color(CardRoles.ELEMENT, &"shared_bleed"), ElementLooks.CORE[&"bleed"])
	var boost := CardRoles.color(CardRoles.BOOST)
	var fire: Color = ElementLooks.CORE[&"ember"]
	assert_gt(absf(boost.h - fire.h), 0.08, "Boost and a fire Element card read apart")


func test_the_role_word_leads_the_rarity_line() -> void:
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		var info := {"type": WorldReader.CARD_MOD, "category": 3}
		var face := {"id": &"gun_pierce", "tier_text": tr("RARITY_COMMON")}
		CardRoles.lead(self, info, face)
		assert_eq(face["tier_text"], "%s · %s" % [tr("UI_SLOT_SECONDARY"), tr("RARITY_COMMON")])
		assert_eq(face["role_text"], tr("UI_SLOT_SECONDARY"))
		assert_eq(face["role_color"], CardRoles.COLORS[CardRoles.TRAIT])
		var spell := {"id": &"fireball", "tier_text": tr("UI_CARD_SPELL_LEVEL") % 2}
		CardRoles.lead(self, {"type": WorldReader.CARD_SPELL}, spell)
		assert_eq(spell["tier_text"], tr("UI_CARD_SPELL_LEVEL") % 2, "Spell already leads")
		var none := {"id": &"x", "tier_text": "Starbound"}
		CardRoles.lead(self, {"type": WorldReader.CARD_STARBOUND}, none)
		assert_eq(none["tier_text"], "Starbound", "no role: the line is left alone")
		assert_false(none.has("role"))


func test_a_card_shows_the_gem_and_the_role_word_in_its_colour() -> void:
	var card := StoneCard.new(1.0, true)
	add_child_autofree(card)
	var col := CardRoles.COLORS[CardRoles.TRAIT]
	card.show_face(
		&"gun_pierce", "Pierce", "x", &"projectile", 0, PickSlot.COMMON, "Trait · Common"
	)
	assert_eq(card.role_word(), "", "no role until it is given")
	card.show_role("Trait", col)
	assert_eq(card.role_word(), "Trait")
	assert_eq(card.role_color(), col)
	assert_eq(card.tier_text(), "Trait · Common", "the line's text is unchanged")
	card.show_face(&"", "???", "x", &"projectile", 0, PickSlot.COMMON, "")
	assert_eq(card.role_word(), "", "a new face clears the role")


func test_no_visible_string_says_modifier() -> void:
	var f := FileAccess.open("res://locale/strings.csv", FileAccess.READ)
	assert_not_null(f)
	var rows := 0
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 3:
			continue
		rows += 1
		for text in [row[1], row[2]]:
			var low: String = text.to_lower()
			assert_false(low.contains("modifier"), "%s (en): %s" % [row[0], text])
			assert_false(low.contains("modificador"), "%s (es): %s" % [row[0], text])
			assert_false(
				low.contains(" mod ") or low.begins_with("mod "), "%s: %s" % [row[0], text]
			)
	assert_gt(rows, 1000, "the whole table was read")
