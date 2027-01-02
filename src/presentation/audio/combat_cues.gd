extends RefCounted
## Sound uses the actual enemy kind, even when two creatures share animation.
const DEATHS := {
	WorldReader.KIND_VOID_RAY: &"enemy_death_void_ray",
	WorldReader.KIND_VOID_BLOOM: &"enemy_death_void_bloom",
	WorldReader.KIND_VOID_WEAVER: &"enemy_death_void_weaver",
	WorldReader.KIND_VOID_STALKER: &"enemy_death_void_stalker",
	WorldReader.KIND_VOID_SENTRY: &"enemy_death_void_sentry",
	WorldReader.KIND_VOID_KNIGHT: &"enemy_death_void_knight",
	WorldReader.KIND_FAULT_REGENT: &"enemy_death_fault_regent",
	WorldReader.KIND_VOID_MOTE: &"enemy_death_void_mote",
	WorldReader.KIND_ROOTBINDER: &"enemy_death_rootbinder",
	WorldReader.KIND_THORNBACK: &"enemy_death_thornback",
	WorldReader.KIND_BRIAR_CHARGER: &"enemy_death_briar_charger",
	WorldReader.KIND_ACORN_BEETLE: &"enemy_death_acorn_beetle",
	WorldReader.KIND_BELL_KEEPER: &"enemy_death_bell_keeper",
	WorldReader.KIND_CHAIN_WRAITH: &"enemy_death_chain_wraith",
	WorldReader.KIND_ECHO_WARDEN: &"enemy_death_echo_warden",
	WorldReader.KIND_BRASS_TICK: &"enemy_death_brass_tick",
	WorldReader.KIND_CARPET_RIDER: &"enemy_death_carpet_rider",
	WorldReader.KIND_GLASSBLOWER: &"enemy_death_glassblower",
	WorldReader.KIND_SLING_NEEDLE: &"enemy_death_sling_needle",
	WorldReader.KIND_CLAY_SCARAB: &"enemy_death_clay_scarab",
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
	WorldReader.KIND_IRON_DUELIST: &"enemy_death_iron_duelist",
	WorldReader.KIND_RAMPART: &"enemy_death_rampart",
	WorldReader.KIND_STANDARD_BEARER: &"enemy_death_standard_bearer",
	WorldReader.KIND_HARPOONER: &"enemy_death_harpooner",
	WorldReader.KIND_RIFT_HUNTER: &"enemy_death_rift_hunter",
	WorldReader.KIND_CONDUIT: &"enemy_death_conduit",
	WorldReader.KIND_DIM_NEEDLE: &"enemy_death_dim_needle",
	WorldReader.KIND_EMBER_CHARGER: &"enemy_death_ember_charger",
	WorldReader.KIND_FROST_CHARGER: &"enemy_death_frost_charger",
	WorldReader.KIND_SPLIT_SNIPER: &"enemy_death_split_sniper",
	WorldReader.KIND_WIRE_POST: &"enemy_death_wire_post",
}

const CONTACT := {
	WorldReader.KIND_VOID_RAY: &"armor_hit",
	WorldReader.KIND_VOID_BLOOM: &"ice_hit",
	WorldReader.KIND_VOID_WEAVER: &"rock_hit",
	WorldReader.KIND_HEART_OF_THE_ABYSS: &"rock_hit",
	WorldReader.KIND_VOID_STALKER: &"rock_hit",
	WorldReader.KIND_VOID_KNIGHT: &"armor_hit",
	WorldReader.KIND_FAULT_REGENT: &"armor_hit",
	WorldReader.KIND_VOID_SENTRY: &"ice_hit",
	WorldReader.KIND_VOID_MOTE: &"ice_hit",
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
	WorldReader.KIND_RAMPART: &"armor_hit",
	WorldReader.KIND_IRON_DUELIST: &"armor_hit",
	WorldReader.KIND_LENS_DRONE: &"armor_hit",
	WorldReader.KIND_BOMB_DRONE: &"armor_hit",
}

const WINDUP := {
	WorldReader.KIND_VOID_RAY: &"charge_windup",
	WorldReader.KIND_VOID_BLOOM: &"spell_windup",
	WorldReader.KIND_VOID_WEAVER: &"needle_windup",
	WorldReader.KIND_VOID_STALKER: &"hound_call",
	WorldReader.KIND_VOID_KNIGHT: &"stone_grind",
	WorldReader.KIND_VOID_SENTRY: &"warp_windup",
	WorldReader.KIND_SWARMER: &"insect_windup",
	WorldReader.KIND_HATCHLING: &"insect_windup",
	WorldReader.KIND_MINE_LAYER: &"drone_lock",
	WorldReader.KIND_STAR_WARPER: &"warp_windup",
	WorldReader.KIND_ROOTBINDER: &"growth_windup",
	WorldReader.KIND_THORNBACK: &"growth_windup",
	WorldReader.KIND_BRIAR_CHARGER: &"growth_windup",
	WorldReader.KIND_BELL_KEEPER: &"guard_windup",
	WorldReader.KIND_CHAIN_WRAITH: &"wraith_windup",
	WorldReader.KIND_ECHO_WARDEN: &"guard_windup",
	WorldReader.KIND_CARPET_RIDER: &"charge_windup",
	WorldReader.KIND_GLASSBLOWER: &"ice_charge",
	WorldReader.KIND_SLING_NEEDLE: &"needle_windup",
	WorldReader.KIND_CHARGER: &"charge_windup",
	WorldReader.KIND_EMBER_CHARGER: &"fire_windup",
	WorldReader.KIND_WARDEN: &"guard_windup",
	WorldReader.KIND_SHIELD_BEARER: &"guard_windup",
	WorldReader.KIND_NEEDLE: &"needle_windup",
	WorldReader.KIND_DIM_NEEDLE: &"needle_windup",
	WorldReader.KIND_SNIPER: &"sniper_lock",
	WorldReader.KIND_SPLIT_SNIPER: &"sniper_lock",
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
	WorldReader.KIND_WIRE_WEAVER: &"wire_windup",
	WorldReader.KIND_GRAVITY_NODE: &"warp_windup",
}

# One release per attack, including a whole fan of projectiles. A second
# windup starts on the first beat of the bell and the clapper.
const STRIKES := {
	WorldReader.KIND_VOID_RAY: [&"void_ray_skim", 1.0],
	WorldReader.KIND_VOID_BLOOM: [&"void_bloom_chord", 1.0],
	WorldReader.KIND_VOID_WEAVER: [&"void_weaver_volley", 1.0],
	WorldReader.KIND_VOID_STALKER: [&"enemy_rush", 0.92],
	WorldReader.KIND_VOID_KNIGHT: [&"enemy_crush", 0.68],
	WorldReader.KIND_VOID_SENTRY: [&"arc_bolt", 1.13],
	WorldReader.KIND_CHARGER: [&"enemy_rush", 1.0],
	WorldReader.KIND_FROST_CHARGER: [&"enemy_rush", 1.18],
	WorldReader.KIND_EMBER_CHARGER: [&"enemy_rush", 0.87],
	WorldReader.KIND_HATCHLING: [&"enemy_rush", 1.31],
	WorldReader.KIND_SCRAP_HOUND: [&"enemy_rush", 1.26],
	WorldReader.KIND_WARDEN: [&"enemy_crush", 1.04],
	WorldReader.KIND_RUBBLE_WARDEN: [&"enemy_crush", 0.77],
	WorldReader.KIND_ROCK_LURKER: [&"enemy_crush", 0.88],
	WorldReader.KIND_KILN_BEETLE: [&"enemy_crush", 1.17],
	WorldReader.KIND_GLACIER_TURTLE: [&"ice_crush", 0.82],
	WorldReader.KIND_FROST_SPITTER: [&"enemy_rush", 1.46],
	WorldReader.KIND_SWARMER: [&"enemy_bite", 1.14],
	WorldReader.KIND_SPLITLING: [&"enemy_bite", 1.37],
	WorldReader.KIND_SPLITTER: [&"enemy_bite", 0.7],
	WorldReader.KIND_STAR_WARPER: [&"arc_bolt", 0.68],
	WorldReader.KIND_ROOTBINDER: [&"rune_erupt", 0.81],
	WorldReader.KIND_THORNBACK: [&"thorns", 1.11],
	WorldReader.KIND_BRIAR_CHARGER: [&"enemy_rush", 0.79],
	WorldReader.KIND_BELL_KEEPER: [&"rune_erupt", 1.31],
	WorldReader.KIND_CHAIN_WRAITH: [&"enemy_rush", 0.73],
	WorldReader.KIND_ECHO_WARDEN: [&"shield_bash", 0.74],
	WorldReader.KIND_CARPET_RIDER: [&"enemy_rush", 1.42],
	WorldReader.KIND_GLASSBLOWER: [&"ice_crush", 1.19],
	WorldReader.KIND_SLING_NEEDLE: [&"enemy_fire", 1.24],
}
const FIRST_BEAT := {
	WorldReader.KIND_BELL_KEEPER: [&"rune_erupt", 0.96],
	WorldReader.KIND_ECHO_WARDEN: [&"shield_bash", 1.02],
}

# Some attacks keep firing after their first release. Follow actual shots
# from that owner, leaving space for the first, louder volley.
const EXTRA_SHOTS := {
	WorldReader.KIND_GRAFTHEART: [&"thorns", 1.14],
	WorldReader.KIND_TOLLMASTER: [&"boss_judge_echo", 1.25],
	WorldReader.KIND_SILK_LEVIATHAN: [&"silk_sweep", 1.13],
	WorldReader.KIND_TWIN_WARDEN: [&"hive_volley", 0.83],
	WorldReader.KIND_TWIN_WARDEN_VIOLET: [&"hive_volley", 1.08],
	WorldReader.KIND_BROOD_MOTHER: [&"brood_spit", 1.09],
	WorldReader.KIND_PRISM: [&"prism_lance", 1.13],
	WorldReader.KIND_NEMESIS: [&"boss_laser", 1.31],
	WorldReader.KIND_ARC_CASTER: [&"arc_bolt", 1.0],
	WorldReader.KIND_CONDUIT: [&"arc_bolt", 0.89],
	WorldReader.KIND_LENS_DRONE: [&"arc_bolt", 1.32],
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

## Hazard releases can resolve long after the owner attacks.
## A new floor gets a fresh observer.
var _projectiles := {}
var _projectiles_spare := {}
var _rune_seen := {}
var _mines := {}
var _pulling := {}
var _landed := {}
var _pulsing := {}
var _erupted := {}
var _cooling := false
var _blobs := {}
var _bursts := {}
var _had_beetle := true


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


## Mines: a beep as one arms, the blast when an armed one goes off the floor.
## A new projectile is a shot: the player's bolts and the enemies' shots, once per tick each.
func scan_projectiles(
	reader: WorldReader, out: Array, kinds: Dictionary, voiced: Dictionary, sources: Dictionary
) -> void:
	var seen := _projectiles_spare
	seen.clear()
	var fired := false
	var nearest := INF
	var boss_release := false
	var origin := Vector2.ZERO
	var hero := reader.player_pos()
	var wisp := Vector2.INF
	var blade_wave := false
	var ids := reader.projectile_ids_column()
	var teams := reader.projectile_team_column()
	for i in ids.size():
		var id := ids[i]
		seen[id] = true
		if _projectiles.has(id):
			continue
		if teams[i] == 0 and reader.projectile_is_wisp(i):
			wisp = reader.projectile_pos(i)
		elif teams[i] == 0:
			fired = fired or not reader.projectile_is_shard(i)
			blade_wave = blade_wave or reader.projectile_spec_key(i) == "finisher_wave"
		else:
			# A cannon salvo has its own sound. Other shooters in the room still get a voice.
			var owner := reader.projectile_owner_id(i)
			if voiced.has(owner):
				continue
			var kind: int = kinds.get(owner, -1)
			var boss := WorldReader.is_boss_kind(kind)
			if EXTRA_SHOTS.has(kind):
				if boss:
					sources[out.size()] = SfxMixer.BOSS
				var shot: Array = EXTRA_SHOTS[kind]
				out.append([shot[0], reader.projectile_pos(i), shot[1], -3.0])
				voiced[owner] = true
				continue
			# Keep the boss audible even if a closer mob uses the same recording.
			var at := reader.projectile_pos(i)
			var d2 := at.distance_squared_to(hero)
			if (boss and not boss_release) or (boss == boss_release and d2 < nearest):
				boss_release = boss
				nearest = d2
				origin = at
	_projectiles_spare = _projectiles
	_projectiles = seen
	if fired and not reader.lance_active():
		out.append([projectile_release(reader, blade_wave), hero, 1.0])
	if wisp != Vector2.INF:
		out.append([&"wisp_fire", wisp, 1.0])
	# Each new rune burst booms once (the burst's own uid, so Twin's later ones sound too).
	var bursts := {}
	var burst_new := false
	for b in reader.rune_bursts():
		bursts[b["uid"]] = true
		burst_new = burst_new or not _rune_seen.has(b["uid"])
	_rune_seen = bursts
	if burst_new:
		out.append([&"rune_eclipse", reader.player_pos(), 1.0])
	if nearest < INF:
		if boss_release:
			sources[out.size()] = SfxMixer.BOSS
		out.append([&"enemy_fire", origin, 1.0])


func scan_mines(reader: WorldReader, out: Array) -> void:
	var seen := {}
	for k in reader.mine_count():
		var id := reader.mine_id(k)
		var fuse := reader.mine_fuse(k)
		seen[id] = true
		if fuse >= 0 and int(_mines.get(id, [-1])[0]) < 0:
			out.append([&"mine_arm", reader.mine_pos(k), 1.0])
		_mines[id] = [fuse, reader.mine_pos(k)]
	for id in _mines.keys():
		if not seen.has(id):
			if int(_mines[id][0]) >= 0:
				out.append([&"mine_blast", _mines[id][1], 1.0])
			_mines.erase(id)


func pull(reader: WorldReader, i: int, id: int, out: Array) -> void:
	var strength := reader.gravity_hero_pull(i)
	if strength <= 0.0:
		_pulling.erase(id)
	elif strength >= 0.07 and not _pulling.has(id):
		out.append([&"warp_windup", reader.actor_pos(i), 0.72, -2.0])
		_pulling[id] = true


func lob(reader: WorldReader, i: int, id: int, voiced: Dictionary, out: Array) -> void:
	var tg := reader.telegraph_cue(i)
	if tg.get("shape") != &"lob" or tg.progress < 1000 or _landed.get(id, -1) == reader.tick():
		return
	_landed[id] = reader.tick()
	out.append([&"drone_blast", tg.to, 1.0])
	voiced[id] = true


func scan_floor(reader: WorldReader, kinds: PackedInt32Array, out: Array) -> void:
	if _cooling or kinds.has(WorldReader.KIND_CINDER_PRIEST):
		var vents := reader.lava_vents()
		_cooling = not vents.is_empty()
		for v: Array in vents:
			var owner: int = v[5]
			var age: int = v[3]
			var pulse: bool = v[2] > 0
			if pulse and not _pulsing.get(owner, false):
				out.append([&"fire_windup", v[0], 0.81])
			_pulsing[owner] = pulse
			# The post-step reader can be one tick ahead of the damage event.
			# A cooling vent can still erupt when a beetle bursts on it.
			if age >= 0 and age <= 1 and _erupted.get(owner, -1) != reader.tick() - age:
				out.append([&"rune_erupt", v[0], 0.77])
				_erupted[owner] = reader.tick() - age
	# Alive on the previous tick is enough. A dying beetle leaves a delayed burst.
	if _had_beetle or not _bursts.is_empty():
		var current := {}
		for row: Array in reader.kiln_bursts():
			current[row[3]] = row[0]
		for key: int in _bursts:
			if not current.has(key):
				out.append([&"mine_blast", _bursts[key], 1.19, -3.0])
		_bursts = current
	_had_beetle = kinds.has(WorldReader.KIND_KILN_BEETLE)
	if kinds.has(WorldReader.KIND_FROST_SPITTER) or not _blobs.is_empty():
		var current := {}
		for row: Array in reader.ice_blobs():
			current[row[4]] = row[1]
		for key: int in _blobs:
			if not current.has(key):
				out.append([&"ice_crush", _blobs[key], 1.46])
		_blobs = current
