# gdlint: disable=max-file-lines
class_name ContentCompiler
extends RefCounted
## Turns definitions into the sim's plain tables, converting seconds to ticks once (CONTENT_SCHEMA §9).
## A build weapon id (BuildDefinition.WEAPON_IDS) to its PlayerTable weapon bit; any other id (empty) is 0.
const WEAPON_BITS := {&"blade": PlayerTable.WEAPON_BLADE, &"gun": PlayerTable.WEAPON_GUN}
const ENEMY_KINDS := {  # behaviour ids to actor kinds (a test checks the key sets match)
	&"charger": ActorStore.Kind.CHARGER,
	&"warden": ActorStore.Kind.WARDEN,
	&"needle": ActorStore.Kind.NEEDLE,
	&"hatchling": ActorStore.Kind.HATCHLING,
	&"arc_caster": ActorStore.Kind.ARC_CASTER,
	&"bomb_drone": ActorStore.Kind.BOMB_DRONE,
	&"swarmer": ActorStore.Kind.SWARMER,
	&"splitter": ActorStore.Kind.SPLITTER,
	&"splitling": ActorStore.Kind.SPLITLING,
	&"shield_bearer": ActorStore.Kind.SHIELD_BEARER,
	&"mender": ActorStore.Kind.MENDER,
	&"mine_layer": ActorStore.Kind.MINE_LAYER,
	&"sniper": ActorStore.Kind.SNIPER,
	&"lens_drone": ActorStore.Kind.LENS_DRONE,
	&"dust_mite": ActorStore.Kind.DUST_MITE,  # The horde critters (EnemyAi.is_critter)
	&"cave_bat": ActorStore.Kind.CAVE_BAT,
	&"ember_flea": ActorStore.Kind.EMBER_FLEA,
	&"ice_crab": ActorStore.Kind.ICE_CRAB,
	&"star_mote": ActorStore.Kind.STAR_MOTE,
	&"void_ray": ActorStore.Kind.VOID_RAY,
	&"void_bloom": ActorStore.Kind.VOID_BLOOM,
	&"void_weaver": ActorStore.Kind.VOID_WEAVER,
	&"void_stalker": ActorStore.Kind.VOID_STALKER,
	&"void_sentry": ActorStore.Kind.VOID_SENTRY,
	&"void_knight": ActorStore.Kind.VOID_KNIGHT,
	&"void_mote": ActorStore.Kind.VOID_MOTE,
	&"rubble_warden": ActorStore.Kind.RUBBLE_WARDEN,  # The biome variants (VariantCompiler)
	&"dim_needle": ActorStore.Kind.DIM_NEEDLE,
	&"ember_charger": ActorStore.Kind.EMBER_CHARGER,
	&"frost_charger": ActorStore.Kind.FROST_CHARGER,
	&"split_sniper": ActorStore.Kind.SPLIT_SNIPER,
	&"wire_weaver": ActorStore.Kind.WIRE_WEAVER,  # The Ruins and Night Rocks signatures (RuinsRocks)
	&"scrap_hound": ActorStore.Kind.SCRAP_HOUND,
	&"rock_lurker": ActorStore.Kind.ROCK_LURKER,
	&"stone_thrower": ActorStore.Kind.STONE_THROWER,
	&"kiln_beetle": ActorStore.Kind.KILN_BEETLE,  # R5-R8 (CanyonShoreCompiler)
	&"cinder_priest": ActorStore.Kind.CINDER_PRIEST,
	&"frost_spitter": ActorStore.Kind.FROST_SPITTER,
	&"glacier_turtle": ActorStore.Kind.GLACIER_TURTLE,
	&"star_warper": ActorStore.Kind.STAR_WARPER,  # The Starfall signatures (StarfallKinds)
	&"gravity_node": ActorStore.Kind.GRAVITY_NODE,
	&"acorn_beetle": ActorStore.Kind.ACORN_BEETLE,
	&"brass_tick": ActorStore.Kind.BRASS_TICK,
	&"clay_scarab": ActorStore.Kind.CLAY_SCARAB,
	&"briar_charger": ActorStore.Kind.BRIAR_CHARGER,
	&"echo_warden": ActorStore.Kind.ECHO_WARDEN,
	&"sling_needle": ActorStore.Kind.SLING_NEEDLE,
	&"rootbinder": ActorStore.Kind.ROOTBINDER,
	&"thornback": ActorStore.Kind.THORNBACK,
	&"bell_keeper": ActorStore.Kind.BELL_KEEPER,
	&"chain_wraith": ActorStore.Kind.CHAIN_WRAITH,
	&"carpet_rider": ActorStore.Kind.CARPET_RIDER,
	&"glassblower": ActorStore.Kind.GLASSBLOWER,
}
## Bosses: ids to actor kinds, move names to BossAttackTable moves (a test matches BossSchemas' sets).
const BOSS_KINDS := BossKinds.ALL  # The table lives in BossKinds (this file's line limit)
const BOSS_MOVES := {
	&"slam_ring": BossAttackTable.Move.SLAM_RING,
	&"lanes": BossAttackTable.Move.LANES,
	&"sweep": BossAttackTable.Move.SWEEP,
	&"charge": BossAttackTable.Move.CHARGE,
	&"leap": BossAttackTable.Move.LEAP,
	&"burrow": BossAttackTable.Move.BURROW,
	&"brood": BossAttackTable.Move.BROOD,
	&"barrage": BossAttackTable.Move.BARRAGE,
	&"rail": BossAttackTable.Move.RAIL,
	&"bolt_fan": BossAttackTable.Move.BOLT_FAN,
	&"great_javelin": BossAttackTable.Move.GREAT_JAVELIN,  # v0.11.0 F9
	&"deploy": BossAttackTable.Move.DEPLOY,
	&"pull": BossAttackTable.Move.PULL,
	&"flood": BossAttackTable.Move.FLOOD,
	&"pattern": BossAttackTable.Move.PATTERN,  # v0.7.5 BF1
	&"marks": BossAttackTable.Move.MARKS,
	&"row_lanes": BossAttackTable.Move.ROW_LANES,
	&"grid": BossAttackTable.Move.GRID,  # v0.7.5 BF3
	&"row_flood": BossAttackTable.Move.ROW_FLOOD,
	&"gaze": BossAttackTable.Move.GAZE,  # v0.8.0 BS2
	&"melt": BossAttackTable.Move.MELT,  # v0.8.0 BS2
	&"combo": BossAttackTable.Move.COMBO,  # v0.8.0 FB1
	&"spike_chase": BossAttackTable.Move.SPIKE_CHASE,
	&"spike_burst": BossAttackTable.Move.SPIKE_BURST,
	&"cross": BossAttackTable.Move.CROSS,  # v0.8.0 FB2 (the Prism)
	&"mimic_combo": BossAttackTable.Move.MIMIC_COMBO,  # v0.8.0 FB3 (the Nemesis)
	&"shadow_cross": BossAttackTable.Move.SHADOW_CROSS,
	&"shadow_return": BossAttackTable.Move.SHADOW_RETURN,
	&"crown_recall": BossAttackTable.Move.CROWN_RECALL,
	&"abyss_orbs": BossAttackTable.Move.ABYSS_ORBS,
	&"abyss_well": BossAttackTable.Move.ABYSS_WELL,
	&"abyss_ray": BossAttackTable.Move.ABYSS_RAY,
	&"abyss_consumption": BossAttackTable.Move.ABYSS_CONSUMPTION,
	&"mimic_shots": BossAttackTable.Move.MIMIC_SHOTS,
	&"card_cast": BossAttackTable.Move.CARD_CAST,
	&"tide": BossAttackTable.Move.TIDE,  # v0.9.0 NB1 (the Tidecaller)
	&"crossfire": BossAttackTable.Move.CROSSFIRE,  # v0.9.0 NB2 (the Twin Wardens)
	&"chain_sweep": BossAttackTable.Move.CHAIN_SWEEP,
	&"echo": BossAttackTable.Move.ECHO,  # v0.9.0 NB3 (the Clockwork Judge)
	&"verdict": BossAttackTable.Move.VERDICT,
	&"time_wave": BossAttackTable.Move.TIME_WAVE,
	&"sword_combo": BossAttackTable.Move.SWORD_COMBO,  # The Twin Wardens' new moves
	&"mirror_ward": BossAttackTable.Move.MIRROR_WARD,
	&"shadow_swords": BossAttackTable.Move.SHADOW_SWORDS,
	&"wave": BossAttackTable.Move.WAVE,  # v0.9.5 BH4
	&"remembered": BossAttackTable.Move.REMEMBERED,
	&"lances": BossAttackTable.Move.LANCES,  # v0.10.5 O3 (the Prism's last phase)
	&"kneel": BossAttackTable.Move.KNEEL,
}
const ATTACK_WEAPONS := {  # A Nemesis attack's `weapon`
	"any": BossAttackTable.WEAPON_ANY,
	"blade": BossAttackTable.WEAPON_BLADE,
	"gun": BossAttackTable.WEAPON_GUN,
	"own": BossAttackTable.WEAPON_OWN,  # The Fallen's own kit (outside its windows)
}


static func compile_player(def: PlayerDefinition) -> PlayerTable:
	var t := PlayerTable.new()
	t.hp = def.hp
	t.radius_m = def.radius_m
	t.move_speed = def.move_speed_mps / SimTick.TICKS_PER_SECOND
	t.accel_permille = ease_permille(def.accel_seconds)
	t.decel_permille = ease_permille(def.stop_seconds)
	t.dash_distance_m = def.dash.distance_m
	t.dash_ticks = maxi(1, SimTick.seconds_to_ticks(def.dash.duration_seconds))
	t.dash_cooldown_ticks = SimTick.seconds_to_ticks(def.dash.cooldown_seconds)
	t.dash_iframe_ticks = SimTick.seconds_to_ticks(def.dash.iframes_seconds)
	t.hurt_iframe_ticks = SimTick.seconds_to_ticks(def.hurt_iframes_seconds)
	t.hurt_freeze_ticks = SimTick.seconds_to_ticks(def.hurt_hitstop_seconds)
	t.regen_delay_ticks = SimTick.seconds_to_ticks(def.regen_delay_seconds)
	t.regen_permille = def.regen_permille_per_second
	t.crit_chance_permille = int(round(def.crit_chance * 1000.0))  # v0.4.0 BS
	t.crit_mult_permille = int(round(def.crit_damage * 1000.0))
	var p := def.primary
	var combo: Array[SwingStep] = []
	for sd in p.combo:
		combo.append(compile_swing_step(sd))
	t.combo = combo
	t.combo_window_ticks = SimTick.seconds_to_ticks(p.combo_window_seconds)
	t.shot_period_ticks = maxi(1, SimTick.seconds_to_ticks(p.shot_period_seconds))
	t.bolt_damage = p.bolt_damage
	t.bolt_speed = p.bolt_speed_mps / SimTick.TICKS_PER_SECOND
	t.bolt_radius_m = p.bolt_radius_m
	t.bolt_life_ticks = SimTick.seconds_to_ticks(p.bolt_life_seconds)
	t.hit_push_m = p.hit_push_m
	t.finisher_push_m = p.finisher_push_m
	t.finisher_wave_range_m = p.finisher_wave_range_m
	t.finisher_wave_width_m = p.finisher_wave_width_m
	t.finisher_wave_speed = p.finisher_wave_speed_mps / SimTick.TICKS_PER_SECOND
	t.finisher_wave_permille = p.finisher_wave_permille
	t.bolt_push_m = p.bolt_push_m
	t.bolt_crit_push_m = p.bolt_crit_push_m
	return t


## One melee combo step in sim units. The hit comes at least one tick after the swing starts.
static func compile_swing_step(sd: SwingStepDefinition) -> SwingStep:
	return SwingStep.make(
		sd.motion as SwingStep.Motion,
		maxi(1, SimTick.seconds_to_ticks(sd.active_seconds)),
		SimTick.seconds_to_ticks(sd.recovery_seconds),
		mini(degrees_to_units(sd.arc_degrees * 0.5), SimTick.ANGLE_UNITS / 2),
		sd.reach_m,
		sd.damage,
		SimTick.seconds_to_ticks(sd.hitstop_seconds),
		sd.lunge_m,
		maxi(1, SimTick.seconds_to_ticks(sd.sweep_seconds))
	)


## An enemy's numbers in sim units (its behaviour id picks the kind); with `repo`, its patterns too.
static func compile_enemy(def: EnemyDefinition, repo: ContentRepository = null) -> EnemyTable:
	var t := _compile_enemy_numbers(def)
	if repo != null:
		PatternCompiler.compile_enemy_patterns(def, repo, t)
	return t


## An enemy's actor kind, which its behaviour id picks (all a caller needs that doesn't want the whole compile).
static func enemy_kind(def: EnemyDefinition) -> int:
	return ENEMY_KINDS[def.behaviour_id]


static func _compile_enemy_numbers(def: EnemyDefinition) -> EnemyTable:
	var t := EnemyTable.new()
	t.kind = enemy_kind(def)
	t.name_key = def.name_key
	t.hp = def.hp
	t.base_hp = def.hp  # Never scaled (HealOrbs)
	t.radius_m = def.radius_m
	t.speed = def.move_speed_mps / SimTick.TICKS_PER_SECOND
	var bp := def.behaviour_params
	t.shards = def.shards
	t.shards_by_floor = def.shards_by_floor
	t.weak_to = def.weak_to  # The matchup (Matchups)
	t.resists = def.resists
	t.weak_permille = def.weak_permille
	t.resist_permille = def.resist_permille
	if def.attacks.is_empty():  # The Mender has no attack.
		_compile_horde(def, t, {})
		CanyonShoreCompiler.compile(def, t)  # The Cinder Priest has no attack
		return t
	t.attack_range_m = bp["attack_range_m"]
	t.cooldown_ticks = SimTick.seconds_to_ticks(bp["cooldown_seconds"])
	var atk := def.attacks[0]
	var sp := atk.shape_params
	t.windup_ticks = SimTick.seconds_to_ticks(atk.telegraph_seconds)
	t.windup_max_ticks = maxi(t.windup_ticks, SimTick.seconds_to_ticks(atk.telegraph_max_seconds))
	t.active_ticks = maxi(1, SimTick.seconds_to_ticks(atk.active_seconds))
	t.recover_ticks = SimTick.seconds_to_ticks(atk.recovery_seconds)
	t.damage = atk.damage
	match BehaviourSchemas.base_of(def.behaviour_id):  # A variant compiles as its base
		&"charger", &"hatchling", &"swarmer":
			t.charge_speed = float(sp["speed_mps"]) / SimTick.TICKS_PER_SECOND
			t.charge_distance_m = sp["length_m"]
			t.charge_turn = degrees_to_units(
				float(bp["charge_turn_dps"]) / SimTick.TICKS_PER_SECOND
			)
		&"warden":
			t.front_half_arc = degrees_to_units(float(bp["front_arc_degrees"]) * 0.5)
			t.front_mult_permille = int(bp["front_mult_permille"])
			t.rear_half_arc = degrees_to_units(float(bp["rear_arc_degrees"]) * 0.5)
			t.rear_mult_permille = int(bp["rear_mult_permille"])
			t.turn_rate = maxi(
				1, degrees_to_units(float(bp["turn_rate_dps"]) / SimTick.TICKS_PER_SECOND)
			)
			t.slam_radius_m = sp["radius_m"]
		&"lens_drone":  # The Needle's walk; its ring is a pattern (compile_enemy_patterns)
			t.keep_distance_m = bp["keep_distance_m"]
			t.flee_distance_m = bp["flee_distance_m"]
		&"needle", &"thornback", &"glassblower":
			t.keep_distance_m = bp.get("keep_distance_m", bp.get("keep_max_m", 0.0))
			t.keep_min_m = bp.get("keep_min_m", 0.0)
			t.flee_distance_m = bp.get("flee_distance_m", 0.0)
			t.burst_count = int(sp["count"])
			t.burst_gap_ticks = maxi(1, SimTick.seconds_to_ticks(sp.get("gap_seconds", 0.0)))
			t.bolt_speed = float(sp["speed_mps"]) / SimTick.TICKS_PER_SECOND
			t.bolt_radius_m = sp["radius_m"]
			t.bolt_life_ticks = SimTick.seconds_to_ticks(
				float(sp["range_m"]) / float(sp["speed_mps"])
			)
			t.burst_spread = degrees_to_units(float(sp["spread_degrees"]))
		&"arc_caster":
			_compile_arc_caster(def, t)
		&"bomb_drone":  # Its lobbed fireball is a pattern (compile_enemy_patterns)
			t.keep_min_m = bp["keep_min_m"]
			t.keep_distance_m = bp["keep_max_m"]
		_:
			_compile_horde(def, t, sp)
	if def.behaviour_id == &"void_sentry":
		t.flies = true
	VariantCompiler.compile(def, t)  # A biome variant's own numbers
	RuinsRocksCompiler.compile(def, t)  # The Ruins and Night Rocks signatures' own numbers
	CanyonShoreCompiler.compile(def, t)  # R5-R8's own numbers
	return t


## The horde kinds: the numbers each one adds, from its params and its attack's shape params.
static func _compile_horde(def: EnemyDefinition, t: EnemyTable, sp: Dictionary) -> void:
	var bp := def.behaviour_params
	if bp.has("keep_min_m"):
		t.keep_min_m = bp["keep_min_m"]
		t.keep_distance_m = bp["keep_max_m"]
	if BehaviourSchemas.SCHEMAS[def.behaviour_id] == BehaviourSchemas.CRITTER:
		t.damage = int(bp["contact_damage"])
		t.contact_cd_ticks = maxi(1, SimTick.seconds_to_ticks(bp["contact_cd_seconds"]))
		t.flies = bool(bp["flies"])
		return
	match BehaviourSchemas.base_of(def.behaviour_id):  # A variant compiles as its base
		&"splitter", &"splitling":
			t.slam_radius_m = sp["radius_m"]
			t.reach_m = sp["reach_m"]
			t.split_count = int(bp.get("split_count", 0))
		&"shield_bearer":
			t.front_half_arc = degrees_to_units(float(bp["shield_arc_degrees"]) * 0.5)
			t.front_mult_permille = 0
			t.turn_rate = maxi(
				1, degrees_to_units(float(bp["turn_rate_dps"]) / SimTick.TICKS_PER_SECOND)
			)
			t.reach_m = sp["length_m"]
			t.lane_half_m = sp["half_width_m"]
		&"mender":
			t.heal_amount = int(bp["heal_amount"])
			t.heal_period_ticks = maxi(1, SimTick.seconds_to_ticks(bp["heal_period_seconds"]))
			t.heal_range_m = bp["heal_range_m"]
		&"mine_layer":
			t.slam_radius_m = sp["radius_m"]
			t.fuse_ticks = t.windup_ticks
			t.windup_ticks = maxi(1, SimTick.seconds_to_ticks(bp["drop_seconds"]))
			t.windup_max_ticks = t.windup_ticks
			t.max_mines = int(bp["max_mines"])
			t.mine_life_ticks = SimTick.seconds_to_ticks(bp["mine_life_seconds"])
		&"sniper":
			t.reach_m = sp["range_m"]
			t.lane_half_m = sp["half_width_m"]
		&"rootbinder", &"chain_wraith":
			t.reach_m = float(sp["length_m"])
			t.lane_half_m = float(sp["half_width_m"])
			t.root_spread_m = float(sp.get("spread_m", 0.0))
			t.hero_pull = float(bp.get("hero_pull_mps", 0.0)) / SimTick.TICKS_PER_SECOND
		&"bell_keeper":
			t.reach_m = float(sp["reach_m"])
			t.toll_half_arc = degrees_to_units(float(sp["half_arc_degrees"]))
			t.toll_turn = degrees_to_units(float(sp["turn_degrees"]))
		&"void_ray":
			t.flies = true
			t.charge_speed = float(sp["speed_mps"]) / SimTick.TICKS_PER_SECOND
			t.charge_distance_m = float(sp["length_m"])
		&"void_bloom":
			t.flies = true
			t.strike_radius_m = float(sp["radius_m"])
			t.slam_radius_m = float(sp["outer_radius_m"])
		&"void_weaver":
			t.bolt_speed = float(sp["speed_mps"]) / SimTick.TICKS_PER_SECOND
			t.bolt_radius_m = float(sp["radius_m"])
			t.bolt_life_ticks = SimTick.seconds_to_ticks(
				float(sp["range_m"]) / float(sp["speed_mps"])
			)
			t.root_spread_m = float(sp["spread_m"])
		&"void_stalker", &"void_knight":
			t.flies = def.behaviour_id == &"void_knight"
			t.strike_radius_m = float(sp["radius_m"])
			t.root_spread_m = float(sp.get("spread_m", 0.0))
		&"star_warper":  # ENEMIES.md R9: its star, the strike round it and the stun
			t.mark_offset_m = float(bp["mark_offset_m"])
			t.mark_radius_m = float(bp["mark_radius_m"])
			t.stun_ticks = maxi(1, SimTick.seconds_to_ticks(float(bp["stun_seconds"])))
			t.strike_radius_m = float(sp["radius_m"])
		&"gravity_node":  # ENEMIES.md R10: floating (no floor hazard reaches it), its pull
			t.flies = true
			t.pull_radius_m = float(bp["pull_radius_m"])
			t.pull_accel = (
				float(bp["pull_mps2"]) / float(SimTick.TICKS_PER_SECOND * SimTick.TICKS_PER_SECOND)
			)
			t.hero_pull_radius_m = float(bp["hero_pull_radius_m"])
			t.hero_pull = float(bp["hero_pull_mps"]) / SimTick.TICKS_PER_SECOND


## The Arc Caster: its spells in schema order (bolt, spread, rune); bolt and spread are fans.
static func _compile_arc_caster(def: EnemyDefinition, t: EnemyTable) -> void:
	var bp := def.behaviour_params
	t.keep_min_m = bp["keep_min_m"]
	t.keep_distance_m = bp["keep_max_m"]
	t.spell_weights = PackedInt32Array(
		[int(bp["bolt_weight"]), int(bp["spread_weight"]), int(bp["rune_weight"])]
	)
	t.rune_radius_m = def.attacks[2].shape_params["radius_m"]
	t.rune_windup_ticks = SimTick.seconds_to_ticks(def.attacks[2].telegraph_seconds)


## An encounter, its enemy ids resolved to actor kinds through their behaviours.
static func compile_encounter(def: EncounterDefinition, repo: ContentRepository) -> EncounterTable:
	var t := EncounterTable.new()
	t.min_spawn_distance_m = def.min_spawn_distance_m
	for wv in def.waves:
		var kinds: Array[int] = []
		for s in wv.spawns:
			var kind := enemy_kind(repo.get_def(&"enemies", s.enemy_id))
			for n in s.count:
				kinds.append(kind)
		t.waves.append(kinds)
		t.delays.append(SimTick.seconds_to_ticks(wv.delay_seconds))
	return t


## A spawn director in ticks and per mille, its enemy ids resolved to actor kinds through their behaviours.
static func compile_spawning(def: SpawnDirectorDefinition, repo: ContentRepository) -> SpawnTable:
	var t := SpawnTable.new()
	t.tier_ticks = maxi(1, SimTick.seconds_to_ticks(def.tier_seconds))
	t.cap_by_floor = def.cap_by_floor.duplicate()
	t.cap_per_tier = def.cap_per_tier
	t.cap_max = def.cap_max
	t.interval_start_ticks = maxi(1, SimTick.seconds_to_ticks(def.interval_start_seconds))
	t.interval_min_ticks = maxi(1, SimTick.seconds_to_ticks(def.interval_min_seconds))
	t.interval_tier_permille = def.interval_tier_permille.duplicate()
	t.hp_tier_permille = def.hp_tier_permille.duplicate()
	t.damage_tier_permille = def.damage_tier_permille.duplicate()
	t.pack_min_by_floor = def.pack_min_by_floor.duplicate()
	t.pack_max_by_floor = def.pack_max_by_floor.duplicate()
	t.min_distance_m = def.min_distance_m
	t.edge_band_m = def.edge_band_m
	t.calm_antechamber_floor = def.calm_antechamber_floor  # v0.10.5 O14
	for e in def.mix:
		t.kinds.append(enemy_kind(repo.get_def(&"enemies", e.enemy_id)))
		t.weights.append(e.weight)
		t.unlock_tiers.append(e.unlock_tier)
		t.packs.append(e.pack)
	t.biome_only = VariantCompiler.biome_only_rows(def, repo)  # v0.11.0 O13a
	return t


## Floor `floor_index`'s spawning as the run uses it: SC's director (`floor_1`, every floor) with the
## floor's difficulty curve on it (none when the content has no curve for that floor).
static func compile_floor_spawning(repo: ContentRepository, floor_index: int) -> SpawnTable:
	var t := compile_spawning(repo.get_def(&"spawning", &"floor_1"), repo)
	var def := curve_def(repo, floor_index)
	if def != null:
		t.curve = compile_curve(def, t, repo)
	t.intensity = IntensityCompiler.compile(repo.get_def(&"intensity", &"director"))  # v0.8.0 N5
	t.pairings = compile_pairings(repo.get_def(&"pairing", &"pairings"), repo)  # v0.10.5 O15
	t.surge = compile_surge(repo.get_def(&"surge", &"surge"), t)  # v0.11.0 O9
	return t


## The horde surges in ticks (null without the definition); the alive cap never above the
## spawner's hard cap (`spawning.cap_max`).
static func compile_surge(def: SurgeDefinition, spawning: SpawnTable) -> SurgeTable:
	if def == null:
		return null
	var t := SurgeTable.new()
	t.surges_min = def.surges_min
	t.surges_max = def.surges_max
	t.first_min_ticks = SimTick.seconds_to_ticks(def.first_seconds_min)
	t.first_max_ticks = SimTick.seconds_to_ticks(def.first_seconds_max)
	t.gap_min_ticks = SimTick.seconds_to_ticks(def.gap_seconds_min)
	t.gap_max_ticks = SimTick.seconds_to_ticks(def.gap_seconds_max)
	t.size_min = def.size_min
	t.size_max = def.size_max
	t.duration_ticks = maxi(1, SimTick.seconds_to_ticks(def.duration_seconds))
	t.alive_cap = mini(def.alive_cap, spawning.cap_max)
	return t


## The difficulty curve for floor `floor_index` (null when none).
static func curve_def(repo: ContentRepository, floor_index: int) -> DifficultyCurveDefinition:
	for d: DifficultyCurveDefinition in repo.all_of(&"curve"):
		if d.floor_index == floor_index:
			return d
	return null


## A curve compiled against the spawn table `spawn` (its mix rows get their phases) in ticks and per mille. A kind
## is new to the run when no curve of an earlier floor names it.
static func compile_curve(
	def: DifficultyCurveDefinition, spawn: SpawnTable, repo: ContentRepository
) -> CurveTable:
	var c := CurveTable.new()
	c.starts = PackedInt32Array()
	c.tier_permille = PackedInt32Array()
	c.cap_permille = PackedInt32Array()
	c.interval_permille = PackedInt32Array()
	c.hp_permille = PackedInt32Array()
	c.damage_permille = PackedInt32Array()
	c.pack_cap = PackedInt32Array()
	c.holds = PackedByteArray()
	c.name_keys = []
	var phase_of := {}
	for k in def.phases.size():
		var p := def.phases[k]
		c.starts.append(SimTick.seconds_to_ticks(p.start_seconds))
		c.tier_permille.append(p.tier_permille)
		c.cap_permille.append(p.cap_permille)
		c.interval_permille.append(p.interval_permille)
		c.hp_permille.append(p.hp_permille)
		c.damage_permille.append(p.damage_permille)
		c.pack_cap.append(p.pack_cap)
		c.holds.append(1 if p.hold else 0)
		c.name_keys.append(p.name_key)
		for id in p.kinds:
			var e: EnemyDefinition = repo.get_def(&"enemies", id)
			if e != null:
				phase_of[enemy_kind(e)] = k
	for sec in def.overtime_seconds:  # v0.9.5 DC
		c.overtime_starts.append(SimTick.seconds_to_ticks(float(sec)))
	c.overtime_step = SimTick.seconds_to_ticks(float(def.overtime_step_seconds))
	c.overtime_max_tier = def.overtime_max_tier
	c.cap_per_tier_permille = def.cap_per_tier_permille
	c.cap_bonus_max_permille = def.cap_bonus_max_permille
	c.interval_per_tier_permille = def.interval_per_tier_permille
	c.interval_min_ticks = SimTick.seconds_to_ticks(def.interval_min_seconds)
	c.pack_cap_bumps = def.pack_cap_bumps.duplicate()
	VariantCompiler.inherit_phases(repo, phase_of)  # A variant opens with its base
	CanyonShoreCompiler.inherit_phases(repo, phase_of)  # Regional leads open with the Charger
	c.kind_phase = PackedInt32Array()
	for kind in spawn.kinds:
		c.kind_phase.append(phase_of.get(kind, -1))
	var earlier := {}
	for d: DifficultyCurveDefinition in repo.all_of(&"curve"):
		if d.floor_index < def.floor_index:
			for id in d.enemy_ids():
				earlier[id] = true
	for id in def.enemy_ids():
		var e: EnemyDefinition = repo.get_def(&"enemies", id)
		if e != null and not earlier.has(id):
			c.new_kinds.append(enemy_kind(e))
	return c


## Every enemy in a repository, compiled; then the elite archetypes (ELITES.md).
static func compile_enemies(repo: ContentRepository) -> Array[EnemyTable]:
	var out: Array[EnemyTable] = []
	for def: EnemyDefinition in repo.all_of(&"enemies"):
		out.append(compile_enemy(def, repo))
	out.append_array(EliteCompiler.compile_elites(repo))
	out.append_array(RuinsRocksCompiler.extra_tables(out))  # The Wire Weaver's post
	return out


## The chosen utility, applied to a compiled player table (PD-01: one, chosen before the run).
static func apply_utility(t: PlayerTable, def: UtilityDefinition) -> PlayerTable:
	if def == null:
		t.utility = PlayerTable.Utility.NONE
		return t
	match def.kind:
		UtilityDefinition.Kind.BUBBLE:
			t.utility = PlayerTable.Utility.BUBBLE
			t.bubble_absorb = def.bubble_absorb
			t.bubble_ticks = maxi(1, SimTick.seconds_to_ticks(def.bubble_seconds))
			t.bubble_cooldown_ticks = SimTick.seconds_to_ticks(def.bubble_cooldown_seconds)
			t.bubble_pulse_damage = def.bubble_pulse_damage
			t.bubble_pulse_radius_m = def.bubble_pulse_radius_m
			t.bubble_push_m = def.bubble_push_m
		UtilityDefinition.Kind.BLINK:
			t.utility = PlayerTable.Utility.BLINK
			t.blink_range_m = def.blink_range_m
			t.blink_cooldown_ticks = SimTick.seconds_to_ticks(def.blink_cooldown_seconds)
			t.blink_iframe_ticks = SimTick.seconds_to_ticks(def.blink_iframes_seconds)
	return t


## The chosen build, applied to a compiled player table: only its weapon is enabled, and that
## weapon's damage takes the build's per mille. null keeps both weapons at full damage (the pre-build default).
static func apply_build(t: PlayerTable, def: BuildDefinition) -> PlayerTable:
	if def == null:
		return t
	match def.weapon:
		BuildDefinition.Weapon.BLADE:
			t.weapons = PlayerTable.WEAPON_BLADE
			t.melee_damage_permille = def.damage_permille
		BuildDefinition.Weapon.GUN:
			t.weapons = PlayerTable.WEAPON_GUN
			t.bolt_damage_permille = def.damage_permille
	t.skill = compile_skill(def.skill)  # The build's second ability.
	t.damage_taken_permille = def.damage_taken_permille  # The Blade takes 25 % less
	return t


## A build's skill in sim units; null stays null (no Skill button).
static func compile_skill(def: SkillDefinition) -> SkillTable:
	if def == null:
		return null
	var t := SkillTable.new()
	t.kind = def.kind as SkillTable.Kind
	t.cooldown_ticks = SimTick.seconds_to_ticks(def.cooldown_seconds)
	t.damage = def.damage
	t.heat_gain = int(round(def.heat * HeatTable.MILLI))
	t.lunge_m = def.lunge_m
	t.lunge_ticks = maxi(1, SimTick.seconds_to_ticks(def.lunge_seconds))
	t.half_arc = degrees_to_units(def.arc_degrees * 0.5)
	t.reach_m = def.reach_m
	t.hitstop_ticks = SimTick.seconds_to_ticks(def.hitstop_seconds)
	t.pellets = def.pellets
	t.half_cone = degrees_to_units(def.cone_degrees * 0.5)
	t.range_m = def.range_m
	t.pellet_radius_m = def.pellet_radius_m
	t.knockback_m = def.knockback_m
	t.knockback_ticks = SimTick.seconds_to_ticks(def.knockback_seconds)
	t.recoil_m = def.recoil_m
	t.recoil_ticks = maxi(1, SimTick.seconds_to_ticks(def.recoil_seconds))
	return t


## The per-tick share of the gap that closes 90% of it in `seconds` (exponential easing), in per mille.
static func ease_permille(seconds: float) -> int:
	var ticks := maxi(1, SimTick.seconds_to_ticks(seconds))
	return int(round((1.0 - pow(0.1, 1.0 / ticks)) * 1000.0))


## Degrees to 1/4096 turns, rounded.
static func degrees_to_units(deg: float) -> int:
	return int(round(deg * SimTick.ANGLE_UNITS / 360.0))


## One item's numbers in sim units. The definition's kind is the sim kind (same names, same numbers).
## With `repo`, the item's modifiers are compiled too (ItemTable.modifiers; an unknown id is a validation
## error and is left out here); without it the item has none (offer and pool tests that never fight).
static func compile_item(def: ItemDefinition, repo: ContentRepository = null) -> ItemTable:
	var t := ItemTable.new()
	t.id = def.id
	t.kind = def.kind as ItemTable.Kind  # the two enums match name for name (test_item_validation asserts it)
	t.name_key = def.name_key
	t.desc_key = def.desc_key
	t.rarity = def.rarity
	var needs := {&"bubble": PlayerTable.Utility.BUBBLE, &"blink": PlayerTable.Utility.BLINK}
	t.requires_utility = needs.get(def.requires_utility, -1)
	t.requires_weapon = WEAPON_BITS.get(def.requires_weapon, 0)
	t.requires_ability = ItemDefinition.ability_kind(def.requires_ability)  # v0.5.0 CP
	if repo != null:
		for id in def.modifiers:
			var md: ModifierDefinition = repo.get_def(&"modifiers", id)
			if md != null:
				t.modifiers.append(ModifierCompiler.compile_modifier(md))
	t.burn_damage = def.burn_damage
	t.burn_period_ticks = maxi(1, SimTick.seconds_to_ticks(def.burn_period_seconds))
	t.burn_duration_ticks = SimTick.seconds_to_ticks(def.burn_duration_seconds)
	t.burn_max_stacks = def.burn_max_stacks
	t.dash_hit_damage = def.dash_hit_damage
	_compile_item_v2(def, t)
	return t


## The second eight items.
static func _compile_item_v2(def: ItemDefinition, t: ItemTable) -> void:
	t.heal_per_kill = def.heal_per_kill
	t.heal_cap = def.heal_cap
	t.heal_window_ticks = SimTick.seconds_to_ticks(def.heal_window_seconds)
	t.momentum_window_ticks = SimTick.seconds_to_ticks(def.momentum_window_seconds)
	t.momentum_bonus_permille = def.momentum_bonus_permille
	t.slow_permille = def.slow_permille if def.slow_permille > 0 else 1000
	t.slow_ticks = SimTick.seconds_to_ticks(def.slow_seconds)
	t.thorn_bolts = def.thorn_bolts
	t.thorn_damage = def.thorn_damage
	t.execute_threshold_permille = def.execute_threshold_permille
	t.execute_bonus_permille = def.execute_bonus_permille
	t.move_speed_bonus_permille = def.move_speed_bonus_permille
	t.dash_cooldown_cut_permille = def.dash_cooldown_cut_permille
	t.phase_damage = def.phase_damage
	t.phase_radius_m = def.phase_radius_m
	t.phase_guard_window_ticks = SimTick.seconds_to_ticks(def.phase_guard_window_seconds)
	_compile_item_engines(def, t)


## Engines.
static func _compile_item_engines(def: ItemDefinition, t: ItemTable) -> void:
	t.tags = def.tags.duplicate()
	StressMarkCompiler.compile(def, t)  # v0.9.5 CLV level_max, SM the Stress Mark's numbers
	t.stacks_per_hit = def.stacks_per_hit
	t.shock_threshold = def.shock_threshold
	t.shock_ticks = SimTick.seconds_to_ticks(def.shock_seconds)
	t.shock_damage = def.shock_damage
	t.shock_jumps = def.shock_jumps
	t.shock_range_m = def.shock_range_m
	t.bleed_damage = def.bleed_damage
	t.bleed_period_ticks = maxi(1, SimTick.seconds_to_ticks(def.bleed_period_seconds))
	t.bleed_ticks = SimTick.seconds_to_ticks(def.bleed_seconds)
	t.bleed_max_stacks = def.bleed_max_stacks
	t.bleed_burst_per_stack = def.bleed_burst_per_stack
	t.frost_threshold = def.frost_threshold
	t.frost_ticks = SimTick.seconds_to_ticks(def.frost_seconds)
	t.freeze_ticks = SimTick.seconds_to_ticks(def.freeze_seconds)
	t.spread_radius_m = def.spread_radius_m
	t.chill_bonus_permille = def.chill_bonus_permille
	t.frozen_bonus_permille = def.frozen_bonus_permille
	# Overclock heat.
	t.requires_heat = (
		def.kind
		in [
			ItemDefinition.Kind.HEAT_SINK,
			ItemDefinition.Kind.THERMAL_EDGE,
			ItemDefinition.Kind.MELTDOWN,
			ItemDefinition.Kind.OVERCLOCKED_DRONE,
		]
	)
	t.vent_damage_bonus_permille = def.vent_damage_bonus_permille
	t.vent_radius_bonus_permille = def.vent_radius_bonus_permille
	t.heat_hot_threshold = def.heat_hot_threshold
	t.meltdown_damage_permille = def.meltdown_damage_permille
	ModifierCompiler.compile_item_extras(def, t)  # Venom Core's poison, a heat card


## Every item in a repository, compiled, in the order of item indices (ModifierCompiler.item_defs: the v0.5 items in
## id order, then the v0.6.0 MX4 modifier cards in id order, so a save's item indices keep naming the same items).
## Give it to the world with World.set_item_tables.
static func compile_items(repo: ContentRepository) -> Array[ItemTable]:
	var out: Array[ItemTable] = []
	for slot in CardOrder.item_slots(repo):  # The frozen order, a deleted card's stub in its place
		out.append(CardOrder.item_stub(slot) if slot is StringName else compile_item(slot, repo))
	return WandCompiler.retire_items(repo, out)  # The old cards leave the offers


# --- Bosses --------------------------------------------------------------------------------------
## Every boss in a repository, compiled in BossOrder (boss indices: World.spawn_boss; World.set_boss_tables).
static func compile_bosses(repo: ContentRepository) -> Array[BossTable]:
	var out: Array[BossTable] = []
	for def: BossDefinition in BossOrder.defs(repo):  # Saved indices stay
		out.append(compile_boss(def, repo))
	return out


## The final boss's bodies (FinalBossDefinition) in the run's order (RunTable.final_bosses), compiled; a
## missing id is left out. A world holding the fight appends them after compile_bosses, so the floors' indices stay.
static func compile_final_bosses(repo: ContentRepository, run: RunTable) -> Array[BossTable]:
	var out: Array[BossTable] = []
	if run == null:
		return out
	for id: StringName in run.final_bosses:
		var def: BossDefinition = repo.get_def(&"final_bosses", id)
		if def != null:
			out.append(compile_boss(def, repo))
	return out


## A floor's boss pool as indices into compile_bosses (empty if the floor has no pool).
static func compile_boss_pool(repo: ContentRepository, floor_index: int) -> PackedInt32Array:
	var ids: Array = BossOrder.defs(repo).map(func(d: BossDefinition) -> StringName: return d.id)
	var out := PackedInt32Array()
	for pool: BossPoolDefinition in repo.all_of(&"boss_pools"):
		for bid in pool.boss_ids if pool.floor_index == floor_index else PackedStringArray():
			if ids.has(StringName(bid)):
				out.append(ids.find(StringName(bid)))
	return out


static func compile_boss(def: BossDefinition, repo: ContentRepository) -> BossTable:
	var t := BossTable.new()
	t.id = def.id
	t.name_key = def.name_key
	t.kind = BOSS_KINDS[def.id]
	t.hp = def.hp
	t.radius_m = def.radius_m
	t.speed = def.move_speed_mps / SimTick.TICKS_PER_SECOND
	t.turn_rate = (
		0
		if def.turn_rate_dps <= 0.0
		else maxi(1, degrees_to_units(def.turn_rate_dps / SimTick.TICKS_PER_SECOND))
	)
	t.keep_distance_m = def.keep_distance_m
	t.front_half_arc = degrees_to_units(def.front_arc_degrees * 0.5)
	t.front_mult_permille = def.front_mult_permille
	t.rear_half_arc = degrees_to_units(def.rear_arc_degrees * 0.5)
	t.rear_mult_permille = def.rear_mult_permille
	t.stagger_size_milli = def.stagger_size * 1000
	t.stagger_ticks = maxi(1, SimTick.seconds_to_ticks(def.stagger_seconds))
	for a in def.attacks:
		t.attacks.append(compile_boss_attack(a, repo))
	for ph in def.phases:
		t.phase_threshold.append(ph.hp_threshold_permille)
		var ks := PackedInt32Array()
		for aid in ph.attack_ids:
			ks.append(t.attack_index(StringName(aid)))
		t.phase_attacks.append(ks)
		t.phase_entry.append(
			t.attack_index(ph.entry_attack) if not String(ph.entry_attack).is_empty() else -1
		)
		t.phase_speed_permille.append(ph.speed_permille)
		t.phase_cd_permille.append(ph.cooldown_permille)
		HardCompiler.compile_phase(ph, t)  # The ring stream and the waves
	t.arena_cells = def.arena_cells
	t.arena_template = def.arena_template
	_compile_boss_challenge(def, t)
	if def is FinalBossDefinition:
		FinalBodyCompiler.compile_into(def, t)  # v0.8.0 FB2
	return t


## Boss challenge: ranged armour, punish, weak point, closing arena, harder AI.
static func _compile_boss_challenge(def: BossDefinition, t: BossTable) -> void:
	t.ranged_full_m = def.ranged_full_m
	t.ranged_far_m = def.ranged_far_m
	t.ranged_far_permille = def.ranged_far_permille
	t.punish_distance_m = def.punish_distance_m
	t.punish_ticks = SimTick.seconds_to_ticks(def.punish_seconds)
	t.punish_attack = (
		t.attack_index(def.punish_attack) if not String(def.punish_attack).is_empty() else -1
	)
	t.weak_ticks = SimTick.seconds_to_ticks(def.weak_point_seconds)
	t.weak_range_m = def.weak_point_range_m
	t.weak_mult_permille = def.weak_point_mult_permille
	t.weak_stagger_permille = def.weak_point_stagger_permille
	t.weak_drops_armour = def.weak_point_drops_armour
	t.close_phase = def.arena_close_phase
	t.close_after_ticks = SimTick.seconds_to_ticks(def.arena_close_after_seconds)
	t.close_step_ticks = maxi(1, SimTick.seconds_to_ticks(def.arena_close_step_seconds))
	t.close_step_m = def.arena_close_step_m
	t.close_warn_ticks = SimTick.seconds_to_ticks(def.arena_close_warn_seconds)
	t.safe_half_m = def.arena_safe_half_m
	t.hazard_damage = def.arena_hazard_damage
	t.hazard_ticks = maxi(1, SimTick.seconds_to_ticks(def.arena_hazard_seconds))
	t.lead_ticks = SimTick.seconds_to_ticks(def.lead_seconds)
	t.commit_ticks = SimTick.seconds_to_ticks(def.track_commit_seconds)
	t.dash_read_ticks = SimTick.seconds_to_ticks(def.dash_read_seconds)
	t.gap_distance_m = def.gap_close_distance_m
	t.gap_ticks = SimTick.seconds_to_ticks(def.gap_close_seconds)
	t.gap_attack = (
		t.attack_index(def.gap_close_attack) if not String(def.gap_close_attack).is_empty() else -1
	)
	t.lines_clear_shots = def.lines_clear_shots  # v0.10.5 W3-O2
	PatternCompiler.compile_cadence(def, t)  # The Tidecaller's Pull
	for k in def.attacks.size():
		var a := def.attacks[k]
		var at := t.attacks[k]
		at.recover_ticks = at.recover_ticks * def.recovery_permille / 1000
		at.opens_weak = a.opens_weak_point
		at.follow_up = t.attack_index(a.follow_up) if not String(a.follow_up).is_empty() else -1
		at.follow_up_permille = a.follow_up_permille


static func compile_boss_attack(
	def: BossAttackDefinition, repo: ContentRepository
) -> BossAttackTable:
	var t := BossAttackTable.new()
	var sp := def.shape_params
	t.id = def.id
	t.move = BOSS_MOVES[def.move]
	t.cause_key = def.cause_key
	t.windup_ticks = SimTick.seconds_to_ticks(def.telegraph_seconds)
	t.active_ticks = maxi(1, SimTick.seconds_to_ticks(def.active_seconds))
	t.recover_ticks = SimTick.seconds_to_ticks(def.recovery_seconds)
	t.cooldown_ticks = SimTick.seconds_to_ticks(def.cooldown_seconds)
	t.damage = def.damage
	t.orb_damage = def.orb_damage  # v0.8.0 BP
	t.min_range_m = def.min_range_m
	t.max_range_m = def.max_range_m
	t.weight = def.weight
	t.count = int(sp.get("shot_count", sp.get("count", 1)))
	t.chain = int(sp.get("chain", 1))
	t.volleys = int(sp.get("volleys", 1))
	t.gap_ticks = maxi(1, SimTick.seconds_to_ticks(float(sp.get("gap_seconds", 0.0))))
	t.radius_m = float(sp.get("radius_m", 0.0))
	t.inner_radius_m = float(sp.get("inner_radius_m", 0.0))
	t.distance_m = float(sp.get("distance_m", 0.0))
	t.spread_m = float(sp.get("spread_m", 0.0))
	t.spread = degrees_to_units(float(sp.get("spread_degrees", 0.0)))
	t.half_arc = degrees_to_units(float(sp.get("arc_degrees", 0.0)) * 0.5)
	t.length_m = float(sp.get("length_m", sp.get("range_m", 0.0)))
	t.reach_m = float(sp.get("reach_m", 0.0))
	t.half_width_m = float(sp.get("width_m", 0.0)) * 0.5
	t.speed = float(sp.get("speed_mps", 0.0)) / SimTick.TICKS_PER_SECOND
	if t.move == BossAttackTable.Move.BOLT_FAN and t.speed > 0.0:
		t.bolt_life_ticks = maxi(
			1, SimTick.seconds_to_ticks(float(sp["range_m"]) / float(sp["speed_mps"]))
		)
	t.track_ticks = SimTick.seconds_to_ticks(float(sp.get("track_seconds", 0.0)))
	t.erupt_ticks = SimTick.seconds_to_ticks(float(sp.get("erupt_seconds", 0.0)))
	if sp.has("enemy_id"):
		var e: EnemyDefinition = repo.get_def(&"enemies", StringName(sp["enemy_id"]))
		if e != null:
			t.enemy_kind = enemy_kind(e)
	t.max_alive = int(sp.get("max_alive", 99))
	t.pull = float(sp.get("pull_mps", 0.0)) / SimTick.TICKS_PER_SECOND
	t.pull_range_m = float(sp.get("pull_range_m", 0.0))
	t.gap_m = float(sp.get("gap_m", 0.0))  # A flood's lanes
	t.burn_ticks = maxi(1, SimTick.seconds_to_ticks(float(sp.get("burn_seconds", 0.0))))
	t.cell_m = float(sp.get("cell_m", 0.0))  # A grid's cells
	PatternCompiler.compile_boss_attack(def, repo, t)  # v0.7.5 BF1
	FinalBodyCompiler.compile_attack(sp, t)  # The Prism's Facet Lances and Shattered Kneel
	return t


## The floor's reward rules: counts, chest prices, rarity weight, the shard tier bonus, in per mille.
static func compile_rewards(def: RewardsDefinition) -> RewardTable:
	var t := RewardTable.new()
	if def == null:
		return t
	t.altars_min = def.altars_min
	t.altars_max = def.altars_max
	t.chests_min = def.chests_min
	t.chests_max = def.chests_max
	t.altars_cap = def.altars_cap  # v0.5.5 EC
	t.chest_prices = def.chest_prices.duplicate()
	t.floor_price_step_permille = int(round(def.floor_price_step * 1000.0))
	t.rare_weight_chest = def.rare_weight_chest
	t.rare_weight_altar = def.rare_weight_altar
	t.epic_permille_chest = int(round(def.epic_weight_chest * 1000.0))  # v0.8.0 RR
	t.epic_permille_altar = int(round(def.epic_weight_altar * 1000.0))
	t.legendary_permille_chest = int(round(def.legendary_weight_chest * 1000.0))
	t.legendary_permille_altar = int(round(def.legendary_weight_altar * 1000.0))
	t.own_weapon_card_permille = def.own_weapon_card_permille  # v0.8.0 BL
	t.offer_size = def.offer_size
	t.starbound_permille = def.starbound_permille.duplicate()  # v0.10.5 W3-P10b
	t.interact_radius_m = def.interact_radius_m
	t.shard_tier_bonus_permille = int(round(def.shard_tier_bonus * 1000.0))
	t.shard_tier_caps_at_peak = def.shard_tier_caps_at_peak  # O7a
	t.shard_cap_min_ticks = SimTick.seconds_to_ticks(def.shard_cap_min_seconds)
	t.shard_permille = int(round(def.shard_scale * 1000.0))  # v0.5.5 EC
	t.boss_shards = def.boss_shards
	t.altar_card_weights = def.altar_card_weights.duplicate()  # v0.4.0 BS
	t.chest_card_weights = def.chest_card_weights.duplicate()
	t.altar_rarity_weights = def.altar_rarity_weights.duplicate()
	t.chest_rarity_weights = def.chest_rarity_weights.duplicate()
	t.heal_orb_heal_permille = int(round(def.heal_orb_heal * 1000.0))  # v0.4.0 TU
	t.heal_orb_reach_m = def.heal_orb_reach_m
	t.heal_orb_cooldown_ticks = SimTick.seconds_to_ticks(def.heal_orb_cooldown_seconds)  # v0.11.0 F3
	t.heal_orb_meter = def.heal_orb_meter
	t.heal_orb_points_per_hp_permille = int(round(def.heal_orb_points_per_hp * 1000.0))
	t.heal_orb_points_min = def.heal_orb_points_min
	t.heal_orb_points_max = def.heal_orb_points_max
	return RunContentCompiler.add_reward_bands(t, def)  # Counts by the floor's rooms


## The gamble shrine: prices in per mille, each stat's amount (HP for max_hp, per mille of the data's
## percent otherwise), weight and cap in GambleTable.Stat order. A stat the data leaves out gets weight 0.
static func compile_gamble(def: GambleDefinition) -> GambleTable:
	var t := GambleTable.new()
	if def == null:
		return t
	t.base_price = def.base_price
	t.price_step_permille = int(round(def.price_step * 1000.0))
	t.floor_price_step_permille = int(round(def.floor_price_step * 1000.0))
	t.interact_radius_m = def.interact_radius_m
	t.spot_distance_m = def.spot_distance_m
	t.clear_radius_m = def.clear_radius_m
	t.floor_chance_permille = def.floor_chance_permille  # v0.8.0 N14
	t.max_wins = def.max_wins
	t.fail_permille = def.fail_permille
	for f: StringName in [&"amount", &"weight", &"cap", &"requires_weapon"]:
		var zeros := PackedInt32Array()
		zeros.resize(GambleTable.STAT_COUNT)
		zeros.fill(0)
		t.set(f, zeros)
	for e in def.stats:
		var s := GambleTable.STAT_IDS.find(e.stat) if e != null else -1
		if s < 0:
			continue
		var scale := 1.0 if s == GambleTable.Stat.MAX_HP else 10.0
		t.amount[s] = int(round(e.amount * scale))
		t.weight[s] = e.weight
		t.cap[s] = e.max_stacks
		t.requires_weapon[s] = WEAPON_BITS.get(e.requires_weapon, 0)
	return t


## The shop: shares in per mille; prices as the data gives them. Null without a definition.
static func compile_shop(def: ShopDefinition) -> ShopTable:
	if def == null:
		return null
	var t := ShopTable.new()
	t.offer_size = def.offer_size
	t.rarity_prices = def.rarity_prices.duplicate()
	t.floor_price_step_permille = int(round(def.floor_price_step * 1000.0))
	t.late_floor_permille = int(round(def.late_floor_price * 1000.0))  # v0.5.5 EC
	t.max_buys = def.max_buys  # v0.5.5 EC
	t.heal_permille = int(round(def.heal_share * 1000.0))
	t.heal_price = def.heal_price
	t.reroll_price = def.reroll_price
	t.reroll_step_permille = int(round(def.reroll_step * 1000.0))
	t.interact_radius_m = def.interact_radius_m
	t.first_floor = def.first_floor  # v0.7.5 MG
	t.every_floors = def.every_floors
	return t


## The named combos, their item ids resolved to item indices (the order compile_items gives), in the frozen
## combo order (CardOrder.COMBOS: a deleted combo is a retired stub). Combos naming an unknown item are left out (the
## validator reports them).
static func compile_combos(repo: ContentRepository) -> Array[ComboTable]:
	var index := {}
	var items := CardOrder.item_ids(repo)  # The item index order (compile_items)
	for k in items.size():
		index[items[k]] = k
	var out: Array[ComboTable] = []
	for slot in CardOrder.combo_slots(repo):  # A deleted combo's stub keeps its index
		if slot is StringName:
			out.append(CardOrder.combo_stub(slot))
			continue
		var def: ComboDefinition = slot
		var t := ComboTable.new()
		if not index.has(def.item_a) or not index.has(def.item_b):
			continue
		t.item_a = index[def.item_a]
		t.item_b = index[def.item_b]
		t.id = def.id
		t.effect = int(def.effect)
		t.name_key = def.name_key
		t.desc_key = def.desc_key
		t.damage = def.damage
		t.radius_m = def.radius_m
		t.stacks = def.stacks
		t.count = def.count
		t.spread = degrees_to_units(def.spread_degrees)
		t.share_permille = def.share_permille
		t.heal = def.heal
		t.window_ticks = SimTick.seconds_to_ticks(def.window_seconds)
		out.append(t)
	return out


## The abilities in id order (the order World.ability_owned refers to): seconds to ticks, multipliers
## to per mille, the start weapon to its PlayerTable.WEAPON_* bit.
static func compile_abilities(repo: ContentRepository) -> Array[AbilityTable]:
	var out: Array[AbilityTable] = []
	for slot in CardOrder.ability_slots(repo):  # The six deleted abilities' stubs keep their indices
		out.append(
			CardOrder.ability_stub(slot) if slot is StringName else compile_ability(slot, repo)
		)
	return WandCompiler.retire_abilities(repo, out)  # The six old abilities too


## With `repo`, the ability's engine_item is compiled too (AbilityTable.engine).
static func compile_ability(def: AbilityDefinition, repo: ContentRepository = null) -> AbilityTable:
	var t := AbilityTable.new()
	t.id = def.id
	t.kind = def.kind as AbilityTable.Kind
	t.auto = def.activation == AbilityDefinition.Activation.AUTO
	t.button = def.button as AbilityTable.Binding
	t.rare = def.rarity == AbilityDefinition.Rarity.RARE
	t.name_key = def.name_key
	t.desc_key = def.desc_key
	t.start_weapon = WEAPON_BITS.get(def.start_weapon, 0)
	t.offered = def.offered  # v0.9.5 CLV
	t.tags = PackedStringArray()
	for tag in def.tags:
		t.tags.append(String(tag))
	t.cooldown_ticks = SimTick.seconds_to_ticks(def.cooldown_seconds)
	t.damage = def.damage
	t.range_m = def.range_m
	t.radius_m = def.radius_m
	t.speed = def.speed_mps / SimTick.TICKS_PER_SECOND
	t.period_ticks = maxi(1, SimTick.seconds_to_ticks(def.period_seconds))
	t.duration_ticks = SimTick.seconds_to_ticks(def.duration_seconds)
	t.hit_ticks = SimTick.seconds_to_ticks(def.hit_seconds)
	t.level_damage = PackedInt32Array()
	t.level_radius = PackedInt32Array()
	t.level_rate = PackedInt32Array()
	t.level_cooldown = PackedInt32Array()
	for k in AbilityTable.MAX_LEVEL:
		t.level_damage.append(int(round(def.level_damage[k] * 1000.0)))
		t.level_radius.append(int(round(def.level_radius[k] * 1000.0)))
		t.level_rate.append(int(round(def.level_rate[k] * 1000.0)))
		t.level_cooldown.append(SimTick.seconds_to_ticks(def.level_cooldown[k]))
	t.level_count = def.level_count.duplicate()
	t.level_extra = def.level_extra.duplicate()
	if repo != null and not String(def.engine_item).is_empty():
		var item: ItemDefinition = repo.get_def(&"items", def.engine_item)
		if item != null:
			t.engine = compile_item(item)
	ModifierCompiler.compile_ability_extras(t, def, repo)  # v0.6.0 MX2
	return t


## The stat cards, indexed by Stats.Stat (null for a stat without data). Amounts: percent (points for
## crit) to per mille (x 10). Caps: the ADD stats (crit chance, crit damage, regen, onrush, overkill, hoarder) in
## percent points (x 10), the others as a multiplier (x 1000). side x 10, limit x 1000.
static func compile_stat_cards(repo: ContentRepository) -> Array[StatTable]:
	var out: Array[StatTable] = []
	out.resize(Stats.COUNT)
	var ld: LegendaryDefinition = repo.get_def(&"legendary", &"boss")  # v0.5.5 AR
	for def: StatCardDefinition in repo.all_of(&"stat_card"):
		var s := StatCardDefinition.STATS.find(def.stat)
		if s < 0:
			continue
		var t := StatTable.new()
		t.id = def.id
		t.stat = s
		t.name_key = def.name_key
		t.desc_key = def.desc_key
		t.amounts = PackedInt32Array()
		for k in StatCardDefinition.RARITIES:
			t.amounts.append(int(round(def.amounts[k] * 10.0)))
		var points := Stats.MODE[s] == Stats.ADD  # crit, regen and the v0.5.0 CP added cards
		t.cap = int(round(def.cap * (10.0 if points else 1000.0)))
		t.weight = def.weight
		t.additive = def.additive  # v0.8.0 SG
		if def.side.size() == StatCardDefinition.RARITIES:  # The rule cards
			for k in StatCardDefinition.RARITIES:
				t.side[k] = int(round(def.side[k] * 10.0))
		t.limit_permille = int(round(def.limit * 1000.0))
		# Legendary = epic x the tier's stat multiplier (or the card's own, Power/Haste)
		var legend := int(round(ld.multiplier_of(def.id) * 1000.0)) if ld != null else 1600
		t.amounts.append((t.amounts[Stats.Rarity.EPIC] * legend + 500) / 1000)
		t.side.append((t.side[Stats.Rarity.EPIC] * legend + 500) / 1000)
		out[s] = t
	return out


## OWNER_QUESTIONS N1: the relics, indexed by RelicDefinition.RELICS (Relics' order); empty when the
## content misses one (a world without them has no relic to give).
static func compile_relics(repo: ContentRepository) -> Array[RelicTable]:
	var out: Array[RelicTable] = []
	for k in RelicDefinition.RELICS.size():
		var def: RelicDefinition = repo.get_def(&"relic", RelicDefinition.RELICS[k])
		if def == null:
			out.clear()
			return out
		var t := RelicTable.new()
		t.id = def.id
		t.relic = k
		t.name_key = def.name_key
		t.desc_key = def.desc_key
		t.uses = def.uses
		t.saved_hp = def.saved_hp
		t.ring_radius_m = def.ring_radius_m
		t.ring_damage = def.ring_damage
		out.append(t)
	return out


## The Starbound cards, indexed by StarboundDefinition.CARDS (Starbound's order); empty when
## the content has none, or misses one (a world without them never offers one). Percent to per mille (x 10); Arc Jump's
## jumps and Echo Cast's most repeats as they are.
static func compile_starbound(repo: ContentRepository) -> Array[StarboundTable]:
	var out: Array[StarboundTable] = []
	for k in StarboundDefinition.CARDS.size():
		var def: StarboundDefinition = repo.get_def(&"starbound", StarboundDefinition.CARDS[k])
		if def == null:
			out.clear()
			return out
		var t := StarboundTable.new()
		t.id = def.id
		t.card = k
		t.name_key = def.name_key
		t.desc_key = def.desc_key
		t.weight = def.weight
		var counted := k == Starbound.ARC_JUMP
		t.amount = int(round(def.amount)) if counted else int(round(def.amount * 10.0))
		t.cap = int(round(def.cap)) if k == Starbound.ECHO_CAST else int(round(def.cap * 10.0))
		t.reach_m = def.reach_m
		t.share_permille = int(round(def.share * 10.0))
		out.append(t)
	return out


## A run's floors, biome count and scaling in per mille.
static func compile_run(def: RunDefinition) -> RunTable:
	var t := RunTable.new()
	t.floors = def.floors
	t.biome_count = def.biomes.size()
	t.enemy_hp_floor_permille = def.enemy_hp_floor_permille.duplicate()
	t.enemy_damage_floor_permille = def.enemy_damage_floor_permille.duplicate()
	t.boss_hp_per_floor_permille = int(round(def.boss_hp_per_floor * 1000.0))
	t.boss_damage_per_floor_permille = int(round(def.boss_damage_per_floor * 1000.0))
	t.heal_permille = int(round(def.heal_between_floors * 1000.0))
	t.shard_carry_permille = int(round(def.shard_carry * 1000.0))  # v0.5.5 EC (Q-S4)
	t.deep_scale_permille = int(round(def.deep_scale * 1000.0))  # v0.5.0 RT
	t.deep_extra_chests = def.deep_extra_chests
	t.boss_ease_floor_permille = def.boss_ease_floor_permille.duplicate()  # v0.4.0 TU
	t.boss_room_heal_floor_permille = def.boss_room_heal_floor_permille.duplicate()
	t.loop_enemy_hp_permille = def.loop_enemy_hp_permille  # The Ascension loop
	t.loop_enemy_damage_permille = def.loop_enemy_damage_permille
	t.loop_boss_hp_permille = def.loop_boss_hp_permille
	t.loop_boss_damage_permille = def.loop_boss_damage_permille
	t.loop_scale_cap_permille = def.loop_scale_cap_permille
	t.loop_threat = def.loop_threat
	t.loop_catch_up_cap_permille = def.loop_catch_up_cap_permille
	t.loop_deep_ease_permille = def.loop_deep_ease_permille  # v0.8.0 P3
	t.final_bosses = def.final_bosses.duplicate()  # The final boss
	t.final_name_key = def.final_name_key
	t.final_arena = def.final_arena
	t.final_shatter_ticks = maxi(1, SimTick.seconds_to_ticks(def.final_shatter_seconds))
	return RunContentCompiler.add_run_shape(t, def)  # Its id, floor sizes and wand slots


## The Overrun branch's numbers (null without a definition: no Overrun).
static func compile_overrun(def: OverrunDefinition) -> OverrunTable:
	if def == null:
		return null
	var t := OverrunTable.new()
	t.hp_permille = int(round(def.hp_multiplier * 1000.0))
	t.damage_permille = int(round(def.damage_multiplier * 1000.0))
	t.shard_permille = int(round(def.shard_multiplier * 1000.0))
	t.waves_min = def.waves_min  # v0.5.5 AR
	t.waves_max = def.waves_max
	t.wave_sizes = def.wave_sizes.duplicate()
	t.min_cells = def.min_cells  # v0.9.0 CF
	t.area_per_enemy_m2 = def.area_per_enemy_m2
	return t


## The hidden catch-up's numbers (CatchUpDefinition), or null without one.
static func compile_catch_up(def: CatchUpDefinition) -> CatchUpTable:
	if def == null:
		return null
	var t := CatchUpTable.new()
	t.expected_permille = def.expected_power_permille.duplicate()
	t.cap_permille = def.cap_permille.duplicate()
	t.boss_expected_permille = def.boss_expected_power_permille.duplicate()
	t.boss_cap_permille = def.boss_cap_permille.duplicate()
	t.boss_spread_permille = def.boss_spread_permille
	t.boss_pace_permille = def.boss_pace_permille.duplicate()  # v0.10.5 O2b (owner D38 (a))
	t.boss_pace_cap_permille = def.boss_pace_cap_permille
	t.boss_pace_min_permille = def.boss_pace_min_permille
	t.threat_cap_permille = def.threat_cap_bonus_permille
	t.ability_level_permille = def.ability_level_permille
	t.item_permille = def.item_permille
	t.combo_permille = def.combo_permille
	return t


static func compile_heat(def: HeatDefinition) -> HeatTable:
	if def == null:
		return null
	var t := HeatTable.new()
	t.max_heat = def.max_heat
	t.gain_swing = int(round(def.gain_swing * HeatTable.MILLI))
	t.gain_finisher = int(round(def.gain_finisher * HeatTable.MILLI))
	t.gain_bolt = int(round(def.gain_bolt * HeatTable.MILLI))
	t.gun_fill_ticks = maxi(1, SimTick.seconds_to_ticks(def.gun_fill_seconds))
	t.cool_delay_ticks = SimTick.seconds_to_ticks(def.cool_delay_seconds)
	t.cool_per_tick = int(round(def.cool_per_second * HeatTable.MILLI / SimTick.TICKS_PER_SECOND))
	t.hot_threshold = def.hot_threshold
	t.hot_reach_permille = int(round(def.hot_reach_bonus * 1000.0))
	t.overclock_threshold = def.overclock_threshold
	t.overclock_damage_permille = int(round(def.overclock_damage_bonus * 1000.0))
	t.overclock_burn_stacks = def.overclock_burn_stacks
	t.stall_ticks = maxi(1, SimTick.seconds_to_ticks(def.overheat_seconds))
	t.stall_move_permille = int(round(def.overheat_move_multiplier * 1000.0))
	t.vent_radius_m = def.vent_radius_m
	t.vent_damage_permille = int(round(def.vent_damage_per_heat * 1000.0))
	t.vent_min_milli = int(round(def.vent_min_heat * HeatTable.MILLI))
	t.vent_cooldown_ticks = SimTick.seconds_to_ticks(def.vent_cooldown_seconds)
	t.perfect_vent_milli = def.perfect_vent_from * HeatTable.MILLI
	return t


## The enemy pairings with their enemy ids resolved to actor kinds (null def: none).
static func compile_pairings(def: PairingSetDefinition, repo: ContentRepository) -> PairingTable:
	if def == null:
		return null
	var t := PairingTable.new()
	for r in def.rows:
		t.lead.append(enemy_kind(repo.get_def(&"enemies", r.lead_id)))
		t.partner.append(enemy_kind(repo.get_def(&"enemies", r.partner_id)))
		t.from_floor.append(r.from_floor)
		t.chance.append(r.chance_permille)
		t.count.append(r.partners)
		t.placement.append(r.placement)
		t.name_keys.append(r.name_key)
	return t
