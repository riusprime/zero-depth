class_name AchievementGlyphs
extends RefCounted
## Existing painted inventory art, keyed by subject so mastery rows show the exact
## form. The generic marks are also used by the archive and discovery toasts.

const MARKS := {
	&"floor": &"kinetic_dash",
	&"crown": &"fusion_crownfall",
	&"skull": &"executioner",
	&"compass": &"storm_dial",
	&"globe": &"const_glass_sky",
	&"wand": &"gun_wisps",
	&"star": &"first_light",
	&"chain": &"chain_blast",
	&"blade": &"combo_sword",
	&"shield": &"aegis",
	&"gate": &"spell_glacier_gate",
	&"wave": &"gun_wave",
	&"curse": &"bad_luck_charm",
	&"core": &"ember_core",
	&"shard": &"shard_gain",
	&"book": &"spell_second_hand",
	&"eye": &"hunters_eye",
	&"ascend": &"starfire",
}

const SUBJECTS := {
	&"ascend_5": &"const_twin_star",
	&"black_ribbon": &"blood_price",
	&"borrowed_power": &"starbound_echo_cast",
	&"bosses_all": &"executioner",
	&"card_level_5": &"glass_star",
	&"city_remembers": &"city_heart",
	&"clear_floor_2": &"void_boots",
	&"close_quarters": &"close_quarters",
	&"codex_blade": &"royal_edge",
	&"codex_gun": &"pulse_gun",
	&"codex_triggers": &"chain_cut",
	&"cursed_card": &"glass_heart",
	&"double_edge": &"double_slash",
	&"final_no_hit": &"iron_vow",
	&"firmament": &"const_supernova",
	&"glass_arsenal": &"glass_cannon",
	&"inheritance": &"treasure_fleet",
	&"kills_100": &"blade_orbit",
	&"kills_1000": &"blade_storm",
	&"kings_guard": &"bulwark",
	&"last_breath": &"last_light",
	&"loop_3": &"starbound_rising_edge",
	&"loop_5": &"const_meteor",
	&"master_blade": &"combo_sword",
	&"master_orbs": &"orbit_rounds",
	&"overdrive": &"adrenaline",
	&"reshuffle": &"fusion_orrery",
	&"stillwater": &"spell_frost_nova",
	&"sword_unbound": &"fusion_blade_halo",
	&"three_of_a_kind": &"third_strike",
	&"trigger_kills_100": &"starbound_arc_jump",
	&"untouched": &"ironheart",
	&"wand_full": &"fusion_prism_bloom",
	&"win_blade": &"royal_edge",
	&"win_gun": &"gun_big_shot",
	&"win_5": &"fusion_starcrusher",
}


static func art_id(glyph: StringName, id: StringName) -> StringName:
	if SUBJECTS.has(id):
		return SUBJECTS[id]
	if id.begins_with("master_"):
		var form := String(id).trim_prefix("master_")
		if not form.begins_with("summoner") and not form.begins_with("engineer"):
			form = "gun_" + form
		if AstralCardArt.has_icon(form):
			return StringName(form)
	return MARKS.get(glyph, &"first_light")


static func art(glyph: StringName, entry: Dictionary, unlocked: bool) -> Texture2D:
	# Undiscovered bosses and locations keep a generic emblem.
	if (
		unlocked
		and entry.get("entry_id", &"") != &""
		and entry.get("page") in [&"biomes", &"bosses"]
	):
		var path := CodexIcon.ART % [entry.page, entry.entry_id]
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return AstralCardArt.icon(art_id(glyph, entry.get("id", &"")))
