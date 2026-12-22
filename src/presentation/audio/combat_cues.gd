extends RefCounted
## Sound uses the actual enemy kind, even when two creatures share animation.
const DEATHS := {
	WorldReader.KIND_ROOTBINDER: &"enemy_death_cinder_priest",
	WorldReader.KIND_THORNBACK: &"enemy_death_kiln_beetle",
	WorldReader.KIND_BRIAR_CHARGER: &"enemy_death_charger",
	WorldReader.KIND_ACORN_BEETLE: &"enemy_death_dust_mite",
	WorldReader.KIND_BELL_KEEPER: &"enemy_death_shield_bearer",
	WorldReader.KIND_CHAIN_WRAITH: &"enemy_death_star_warper",
	WorldReader.KIND_ECHO_WARDEN: &"enemy_death_warden",
	WorldReader.KIND_BRASS_TICK: &"enemy_death_lens_drone",
	WorldReader.KIND_CARPET_RIDER: &"enemy_death_scrap_hound",
	WorldReader.KIND_GLASSBLOWER: &"enemy_death_frost_spitter",
	WorldReader.KIND_SLING_NEEDLE: &"enemy_death_needle",
	WorldReader.KIND_CLAY_SCARAB: &"enemy_death_ice_crab",
	WorldReader.KIND_CHARGER: &"enemy_death_charger",
	WorldReader.KIND_WARDEN: &"enemy_death_warden",
	WorldReader.KIND_NEEDLE: &"enemy_death_needle",
	WorldReader.KIND_SWARMER: &"enemy_death_swarmer",
	WorldReader.KIND_HATCHLING: &"enemy_death_hatchling",
	WorldReader.KIND_SPLITLING: &"enemy_death_splitling",
	WorldReader.KIND_SPLITTER: &"enemy_death_splitter",
	WorldReader.KIND_SHIELD_BEARER: &"enemy_death_shield_bearer",
	WorldReader.KIND_MINE_LAYER: &"enemy_death_mine_layer",
	WorldReader.KIND_MENDER: &"enemy_death_mender",
	WorldReader.KIND_SNIPER: &"enemy_death_sniper",
	WorldReader.KIND_BOMB_DRONE: &"enemy_death_bomb_drone",
	WorldReader.KIND_LENS_DRONE: &"enemy_death_lens_drone",
	WorldReader.KIND_ARC_CASTER: &"enemy_death_arc_caster",
	WorldReader.KIND_ROCK_LURKER: &"enemy_death_rock_lurker",
	WorldReader.KIND_STONE_THROWER: &"enemy_death_stone_thrower",
	WorldReader.KIND_WIRE_WEAVER: &"enemy_death_wire_weaver",
	WorldReader.KIND_SCRAP_HOUND: &"enemy_death_scrap_hound",
	WorldReader.KIND_STAR_WARPER: &"enemy_death_star_warper",
	WorldReader.KIND_GRAVITY_NODE: &"enemy_death_gravity_node",
	WorldReader.KIND_KILN_BEETLE: &"enemy_death_kiln_beetle",
	WorldReader.KIND_CINDER_PRIEST: &"enemy_death_cinder_priest",
	WorldReader.KIND_FROST_SPITTER: &"enemy_death_frost_spitter",
	WorldReader.KIND_GLACIER_TURTLE: &"enemy_death_glacier_turtle",
	WorldReader.KIND_DUST_MITE: &"enemy_death_dust_mite",
	WorldReader.KIND_CAVE_BAT: &"enemy_death_cave_bat",
	WorldReader.KIND_EMBER_FLEA: &"enemy_death_ember_flea",
	WorldReader.KIND_ICE_CRAB: &"enemy_death_ice_crab",
	WorldReader.KIND_STAR_MOTE: &"enemy_death_star_mote",
	WorldReader.KIND_RUBBLE_WARDEN: &"enemy_death_rubble_warden",
	WorldReader.KIND_BREAKER: &"enemy_death_breaker",
	WorldReader.KIND_RIFT_HUNTER: &"enemy_death_rift_hunter",
	WorldReader.KIND_CONDUIT: &"enemy_death_conduit",
	WorldReader.KIND_DIM_NEEDLE: &"enemy_death_needle",
	WorldReader.KIND_EMBER_CHARGER: &"enemy_death_charger",
	WorldReader.KIND_FROST_CHARGER: &"enemy_death_charger",
	WorldReader.KIND_SPLIT_SNIPER: &"enemy_death_sniper",
	WorldReader.KIND_WIRE_POST: &"enemy_death_wire_weaver",
}

const CONTACT := {
	WorldReader.KIND_THORNBACK: &"armor_hit",
	WorldReader.KIND_BELL_KEEPER: &"armor_hit",
	WorldReader.KIND_ECHO_WARDEN: &"armor_hit",
	WorldReader.KIND_BRASS_TICK: &"armor_hit",
	WorldReader.KIND_GLASSBLOWER: &"ice_hit",
	WorldReader.KIND_CLAY_SCARAB: &"rock_hit",
	WorldReader.KIND_ROCK_LURKER: &"rock_hit",
	WorldReader.KIND_STONE_THROWER: &"rock_hit",
	WorldReader.KIND_RUBBLE_WARDEN: &"rock_hit",
	WorldReader.KIND_COLOSSUS: &"rock_hit",
	WorldReader.KIND_FROST_CHARGER: &"ice_hit",
	WorldReader.KIND_GLACIER_TURTLE: &"ice_hit",
	WorldReader.KIND_ICE_CRAB: &"ice_hit",
	WorldReader.KIND_FROST_SPITTER: &"ice_hit",
	WorldReader.KIND_PRISM: &"ice_hit",
	WorldReader.KIND_SHIELD_BEARER: &"armor_hit",
	WorldReader.KIND_WARDEN: &"armor_hit",
	WorldReader.KIND_SIEGE_ENGINE: &"armor_hit",
	WorldReader.KIND_BREAKER: &"armor_hit",
	WorldReader.KIND_LENS_DRONE: &"armor_hit",
	WorldReader.KIND_BOMB_DRONE: &"armor_hit",
}

const WINDUP := {
	WorldReader.KIND_ROOTBINDER: &"spell_windup",
	WorldReader.KIND_THORNBACK: &"shell_rattle",
	WorldReader.KIND_BRIAR_CHARGER: &"charge_windup",
	WorldReader.KIND_BELL_KEEPER: &"guard_windup",
	WorldReader.KIND_CHAIN_WRAITH: &"boss_twin_chain",
	WorldReader.KIND_ECHO_WARDEN: &"guard_windup",
	WorldReader.KIND_CARPET_RIDER: &"charge_windup",
	WorldReader.KIND_GLASSBLOWER: &"ice_charge",
	WorldReader.KIND_SLING_NEEDLE: &"needle_windup",
	WorldReader.KIND_CHARGER: &"charge_windup",
	WorldReader.KIND_EMBER_CHARGER: &"charge_windup",
	WorldReader.KIND_WARDEN: &"guard_windup",
	WorldReader.KIND_SHIELD_BEARER: &"guard_windup",
	WorldReader.KIND_NEEDLE: &"needle_windup",
	WorldReader.KIND_DIM_NEEDLE: &"needle_windup",
	WorldReader.KIND_SNIPER: &"needle_windup",
	WorldReader.KIND_SPLIT_SNIPER: &"needle_windup",
	WorldReader.KIND_ARC_CASTER: &"spell_windup",
	WorldReader.KIND_MENDER: &"spell_windup",
	WorldReader.KIND_BOMB_DRONE: &"bomb_lob",
	WorldReader.KIND_SCRAP_HOUND: &"hound_call",
	WorldReader.KIND_ROCK_LURKER: &"stone_grind",
	WorldReader.KIND_STONE_THROWER: &"stone_grind",
	WorldReader.KIND_RUBBLE_WARDEN: &"stone_grind",
	WorldReader.KIND_FROST_CHARGER: &"ice_charge",
	WorldReader.KIND_GLACIER_TURTLE: &"ice_charge",
	WorldReader.KIND_FROST_SPITTER: &"ice_charge",
	WorldReader.KIND_KILN_BEETLE: &"shell_rattle",
	WorldReader.KIND_SPLITTER: &"shell_rattle",
	WorldReader.KIND_LENS_DRONE: &"drone_lock",
	WorldReader.KIND_WIRE_WEAVER: &"drone_lock",
	WorldReader.KIND_GRAVITY_NODE: &"drone_lock",
}

# One release per attack, including a whole fan of projectiles. A second
# windup starts on the first beat of the bell and the clapper.
const STRIKES := {
	WorldReader.KIND_ROOTBINDER: [&"rune_erupt", 0.81],
	WorldReader.KIND_THORNBACK: [&"glaive_throw", 1.24],
	WorldReader.KIND_BRIAR_CHARGER: [&"blade_thrust", 0.79],
	WorldReader.KIND_BELL_KEEPER: [&"boss_judge_echo", 1.31],
	WorldReader.KIND_CHAIN_WRAITH: [&"glaive_throw", 0.72],
	WorldReader.KIND_ECHO_WARDEN: [&"shield_bash", 0.74],
	WorldReader.KIND_CARPET_RIDER: [&"wave_fire", 1.15],
	WorldReader.KIND_GLASSBLOWER: [&"ice_hit", 1.42],
	WorldReader.KIND_SLING_NEEDLE: [&"glaive_throw", 1.41],
}
const FIRST_BEAT := {
	WorldReader.KIND_BELL_KEEPER: [&"boss_judge_echo", 0.96],
	WorldReader.KIND_ECHO_WARDEN: [&"shield_bash", 1.02],
}

# Form sounds take the place of the generic bolt. Material cues still win,
# and all contacts use the same two voices even when a beam hits a crowd.
const FORM_HITS := {
	&"blade": &"blade_hit",
	&"laser": &"laser_hit",
	&"void": &"void_hit",
	&"lance": &"lance_hit",
	&"rune_explosion": &"rune_hit",
	&"glaive": &"glaive_hit",
	&"seekers": &"seekers_hit",
	&"wave": &"wave_hit",
	&"wisps": &"wisp_hit"
}


static func projectile_release(reader: WorldReader, blade_wave: bool) -> StringName:
	if blade_wave:
		return &"blade_wave"
	if reader.bomb_active():
		return &"bomb_throw"
	if reader.void_active():
		return &"void_hum"
	if reader.wave_active():
		return &"wave_fire"
	if reader.scatter_active():
		return &"scatter_fire"
	if reader.glaive_active():
		return &"glaive_throw"
	if reader.seekers_active():
		return &"seekers_fire"
	return &"wisp_cast" if reader.attack_form_id() == &"wisps" else &"bolt_fire"


static func impact(kind: int, projectile: bool, form: StringName = &"") -> StringName:
	var ordinary: StringName = FORM_HITS.get(form, &"bolt_hit" if projectile else &"enemy_hit")
	return CONTACT.get(kind, ordinary)


static func windup(kind: int) -> StringName:
	return WINDUP.get(kind, &"enemy_windup")
