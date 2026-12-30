class_name CardRoles
extends RefCounted
## What each card is to the build: its role. Eight roles name it on the card: Form, Volley, Trait, Element (the wand's
## slot categories), Passive (a wand card with no slot category), Ability, Spell and Boost (a stat card). The role
## shows as a gem in its colour on the card's top-left corner and as its word, in that colour, leading the rarity line
## ("Trait · Common"); the theme colour (CardFrames) stays on the title and the inlay. A Starbound, curse or
## constellation card has no role. An Element card wears its element's own hue.
## Presentation only (EI-07): the sim says which category a card is in (info["category"]); nothing here decides play.

const NONE := &""
const FORM := &"form"
const VOLLEY := &"volley"
const TRAIT := &"trait"
const ELEMENT := &"element"
const PASSIVE := &"passive"
const ABILITY := &"ability"
const SPELL := &"spell"
const BOOST := &"boost"
## Every role, in the order the cards list them.
const ALL: Array[StringName] = [FORM, VOLLEY, TRAIT, ELEMENT, PASSIVE, ABILITY, SPELL, BOOST]

## The translation key of each role's word (the slot categories share theirs with the wand's slot tags).
const WORD_KEYS := {
	FORM: &"UI_SLOT_FORM",
	VOLLEY: &"UI_SLOT_PATTERN",
	TRAIT: &"UI_SLOT_SECONDARY",
	ELEMENT: &"UI_SLOT_ELEMENT",
	PASSIVE: &"UI_ROLE_PASSIVE",
	ABILITY: &"UI_ROLE_ABILITY",
	SPELL: &"UI_ROLE_SPELL",
	BOOST: &"UI_ROLE_BOOST",
}
## The role colours. Boost is rose so a fire Element card (orange) and a Boost never read alike.
const COLORS := {
	FORM: Color("#F4E2A6"),
	VOLLEY: Color("#5AA9FF"),
	TRAIT: Color("#62D98A"),
	ELEMENT: Color("#FF8A3D"),
	PASSIVE: Color("#A9A398"),
	ABILITY: Color("#B784FF"),
	SPELL: Color("#3FD8C6"),
	BOOST: Color("#E07AA0"),
}
## The role of each slot category (AttackSlots' order: free, form, pattern, secondary, element).
const OF_CATEGORY: Array[StringName] = [PASSIVE, FORM, VOLLEY, TRAIT, ELEMENT]


## The role of a card from its info (Offers.info, a Codex entry, a wand card): its type, and for a wand card its slot
## category. A card without a "category" (a relic, a Starbound card) has none.
static func of_info(info: Dictionary) -> StringName:
	match int(info.get("type", -1)):
		WorldReader.CARD_ABILITY:
			return ABILITY
		WorldReader.CARD_STAT:
			return BOOST
		WorldReader.CARD_POWER:
			return PASSIVE
		WorldReader.CARD_SPELL:
			return SPELL
		WorldReader.CARD_MOD:
			var cat := int(info.get("category", -1))
			if cat >= 0 and cat < OF_CATEGORY.size():
				return OF_CATEGORY[cat]
	return NONE


## The role's word, translated through `ci` ("" for none).
static func word(ci: Object, role: StringName) -> String:
	return ci.tr(WORD_KEYS[role]) if WORD_KEYS.has(role) else ""


## The role's colour; an Element card (`id`: ember_core, shared_bleed...) wears its element's core colour.
static func color(role: StringName, id: StringName = &"") -> Color:
	if role == ELEMENT:
		var el := StringName(String(id).trim_suffix("_core").trim_prefix("shared_"))
		if ElementLooks.CORE.has(el):
			return ElementLooks.CORE[el]
	return COLORS.get(role, Color(0, 0, 0, 0))


## Puts the role in `face` (a PickPanel.card_face dictionary): "role", "role_text" and "role_color", and its word
## ahead of the rarity line unless the line already starts with it ("Spell · Lv 2"). A card with no role is left alone.
static func lead(ci: Object, info: Dictionary, face: Dictionary) -> void:
	var role := of_info(info)
	if role == NONE:
		return
	var text := word(ci, role)
	face["role"] = role
	face["role_text"] = text
	face["role_color"] = color(role, face["id"])
	var line: String = face.get("tier_text", "")
	if not line.begins_with(text):
		face["tier_text"] = "%s · %s" % [text, line] if line != "" else text
