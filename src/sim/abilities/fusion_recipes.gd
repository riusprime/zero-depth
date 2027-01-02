class_name FusionRecipes
extends RefCounted
## The order is part of run saves and replayed InputFrame picks. Append, never re-order.
## Each row holds the fusion's permanent id, the item that keeps its slot and the folded item.
## Element items still feed stacks, spells and pairs. A trait becomes the recipe's new behaviour.

enum Recipe {
	LIVE_RAIL,
	HARVEST_MOON,
	EVENT_HORIZON,
	EARTHBREAKER,
	ICE_MILL,
	RETURN_STROKE,
	CALVING_TIDE,
	SEAL_OF_RUIN,
	STORM_ROOST,
	FURNACE_CHOIR,
	SUNWHEEL,
	BRIAR_TIDE,
	THUNDERHEAD,
	GLASS_LANCE,
	IRON_WAKE,
	COUNTERWEIGHT,
	SCISSOR_BLADES,
	BLADE_HALO,
	UNDERTOW,
	OUTER_EDGE,
	HARPOON,
	PISTON,
	BACKSWING,
	FAULT_FAN,
	CROSSCUT,
	BLADE_STITCH,
	ORRERY,
	CROWNFALL,
	STARCRUSHER,
	PRISM_BLOOM,
	AFTERIMAGE,
	RELAY_SIGIL,
	MURMURATION,
	COMET_NEST,
	TWIN_REAP,
	RIPTIDE,
	FAULT_STAR,
	FIREFLIES,
}

const ROWS := [
	[&"fusion_live_rail", &"gun_laser", &"storm_core"],
	[&"fusion_harvest_moon", &"gun_glaive", &"gun_mine"],
	[&"fusion_event_horizon", &"gun_void", &"split_shot"],
	[&"fusion_earthbreaker", &"heavy", &"fissure"],
	[&"fusion_ice_mill", &"blade_storm", &"frost_core"],
	[&"fusion_return_stroke", &"gun_lance", &"gun_echo"],
	[&"fusion_calving_tide", &"gun_wave", &"frost_core"],
	[&"fusion_seal_of_ruin", &"gun_rune_explosion", &"gun_mine"],
	[&"fusion_storm_roost", &"gun_seekers", &"storm_core"],
	[&"fusion_furnace_choir", &"gun_wisps", &"gun_big_shot"],
	[&"fusion_sunwheel", &"gun_glaive", &"ember_core"],
	[&"fusion_briar_tide", &"gun_wave", &"venom_core"],
	[&"fusion_thunderhead", &"whirl", &"storm_core"],
	[&"fusion_glass_lance", &"thrust", &"frost_core"],
	[&"fusion_iron_wake", &"heavy", &"lunge_step"],
	[&"fusion_counterweight", &"heavy", &"counter"],
	[&"fusion_scissor_blades", &"blade_storm", &"chain_cut"],
	[&"fusion_blade_halo", &"blade_storm", &"blade_orbit"],
	[&"fusion_undertow", &"whirl", &"lunge_step"],
	[&"fusion_outer_edge", &"whirl", &"heavy"],
	[&"fusion_harpoon", &"thrust", &"chain_cut"],
	[&"fusion_piston", &"thrust", &"echo_slash"],
	[&"fusion_backswing", &"wide_arc", &"echo_slash"],
	[&"fusion_fault_fan", &"wide_arc", &"fissure"],
	[&"fusion_crosscut", &"double_slash", &"heavy"],
	[&"fusion_blade_stitch", &"double_slash", &"flurry"],
	[&"fusion_orrery", &"gun_ring", &"gun_echo"],
	[&"fusion_crownfall", &"gun_ring", &"gun_big_shot"],
	[&"fusion_starcrusher", &"gun_void", &"gun_big_shot"],
	[&"fusion_prism_bloom", &"gun_laser", &"split_shot"],
	[&"fusion_afterimage", &"gun_laser", &"gun_echo"],
	[&"fusion_relay_sigil", &"gun_rune_explosion", &"gun_echo"],
	[&"fusion_murmuration", &"gun_seekers", &"gun_echo"],
	[&"fusion_comet_nest", &"gun_seekers", &"gun_big_shot"],
	[&"fusion_twin_reap", &"gun_glaive", &"split_shot"],
	[&"fusion_riptide", &"gun_wave", &"gun_echo"],
	[&"fusion_fault_star", &"gun_lance", &"gun_big_shot"],
	[&"fusion_fireflies", &"gun_wisps", &"split_shot"],
]


static func id(recipe: int) -> StringName:
	return ROWS[recipe][0]


static func primary(recipe: int) -> StringName:
	return ROWS[recipe][1]


static func secondary(recipe: int) -> StringName:
	return ROWS[recipe][2]


static func key(recipe: int, suffix := "_NAME") -> StringName:
	return StringName(String(id(recipe)).to_upper() + suffix)


static func gun(recipe: int) -> bool:
	return String(primary(recipe)).begins_with("gun_")


static func code(w: World, item: StringName) -> int:
	for k in w.item_tables.size():
		if w.item_tables[k].id == item:
			return k
	return -1
