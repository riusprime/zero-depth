class_name FloorPlan
extends RefCounted
## v0.8.0 N12 (owner O70: "the loading screens still freeze the game … it should be like a surely animation where
## things move and then open it, but never stop moving or freezing"; docs/roadmap/v0.8.0/evidence/LOADS_NO_FREEZE.md):
## one floor's World, built from the run and the content with no node, no file written and nothing a frame reads, so
## Main can run build() on a background thread behind the loading cover (CoverLoads.on_worker) while the cover
## keeps moving. The tools, the tests and the dev panel's Restart floor run it on the main thread (Main._start_floor):
## the same inputs give the same World either way (test_floor_plan: a threaded build hashes as a main-thread one).
## Thread rule: while build() runs on a worker, the main thread runs no sim (the old floor is gone or held, the new
## floor has no driver yet) and builds no World, so the sim's few shared scratch buffers (NavField's) and lazy tables
## are only ever used by one thread at a time. Main sets the dev panel's overrides into the content (DevTuning.apply)
## on the main thread before the build starts.

## FLOOR: the run's current floor (`run` set). NEW_RUN: a new run first (RunState.start from `stage_seed` and
## `build_id`). CONTINUE: the saved run first (RunSaver.run_from `resume`, the save's payload), at its room entry.
enum Mode { FLOOR, NEW_RUN, CONTINUE }

const Roster := preload("character_trial/roster.gd")
const Rewards := preload("challenge_rewards.gd")

## The SecretsDefinition numbers copied into SecretRules (same names).
const RULE_FIELDS: Array[String] = [
	"containers_max",
	"container_drop_permille",
	"container_heal_permille",
	"container_shards_min",
	"container_shards_max",
	"barrel_room_permille",
	"barrels_max",
	"barrel_fuse_ticks",
	"barrel_radius_m",
	"barrel_damage",
	"barrel_hero_damage",
]

var mode := Mode.FLOOR
## The content (null: build() reads it, ContentRepository.load_all).
var repo: ContentRepository
var run_id := RunSaver.RUN_ID
var run: RunState
var run_biomes: Array[StringName] = []
var stage_seed := 0
var build_id := &"blade"
## A NEW_RUN's rune affinity (the Wardrobe's pick; locked into RunState.affinity for the run).
var affinity := &""
var challenge_id: StringName = &""
var locked_challenge_cards: Array[StringName] = []
## A new profile earns Gun Void by defeating the Heart of the Abyss.
var lock_portal_forms := false
## A NEW_RUN's collectibles the profile has found (no floor of the run arms them again).
var collected: Array[StringName] = []
## A NEW_RUN from a profile that learned all ten Runic Stone lines (RunState.heart_room).
var heart_room := false
## A save's payload (CONTINUE, or a FLOOR resumed from a save): its world snapshot is written into the fresh floor.
var resume := {}
## ViewPrefs.reduced_motion, read on the main thread (the portal's way in and the arrival).
var calm := false

## Out: the World (null when `err` says why the save didn't fit), the floor's biome (the final arena's on that floor)
## and the final arena's definition (null elsewhere).
var world: World
var biome: BiomeDefinition
var arena_def: FinalArenaDefinition
var err := ""


## A new run's first floor.
static func new_run(
	p_run_id: StringName,
	seed_value: int,
	p_build: StringName,
	p_calm: bool,
	p_affinity: StringName = &""
) -> FloorPlan:
	var plan := FloorPlan.new()
	plan.mode = Mode.NEW_RUN
	plan.run_id = p_run_id
	plan.stage_seed = seed_value
	plan.build_id = p_build
	plan.calm = p_calm
	plan.affinity = p_affinity
	return plan


## A new run from the profile's loadout: the build last picked and the Wardrobe's rune affinity, which the
## run locks here (RunState.affinity; an id the content lacks plays as None).
static func of_profile(
	p_run_id: StringName, seed_value: int, profile: ProfileStore, p_calm: bool, challenge := &""
) -> FloorPlan:
	var plan := new_run(
		p_run_id, seed_value, Roster.selected(profile), p_calm, Wardrobe.affinity_of(profile)
	)
	plan.challenge_id = challenge
	plan.locked_challenge_cards = Rewards.locked(profile if challenge == &"" else null)
	# Snapshot the worn reward with the other run-start entitlements, never on a trial.
	if challenge == &"" and Wardrobe.robe_of(profile) == &"trinity":
		if profile.section("unlocks").get("robes", []).has("trinity"):
			plan.locked_challenge_cards.append(&"robe_trinity")
	plan.lock_portal_forms = not MetaProgress.portal_travelled(profile)  # v0.9.0 MP
	plan.collected = CollectibleBook.found_ids(profile)  # Found once per profile
	plan.heart_room = RunicStone.knows_final(profile)  # The hidden room under the throne
	return plan


## The saved run `save` (a RunSaver payload) at its room entry.
static func continued(p_run_id: StringName, save: Dictionary, p_calm: bool) -> FloorPlan:
	var plan := FloorPlan.new()
	plan.mode = Mode.CONTINUE
	plan.run_id = p_run_id
	plan.resume = save
	plan.calm = p_calm
	return plan


## The run's current floor (`p_resume`: a save's payload to resume it at, or {}).
static func next_floor(
	p_run: RunState, biomes: Array[StringName], p_resume: Dictionary, p_calm: bool
) -> FloorPlan:
	var plan := FloorPlan.new()
	plan.run = p_run
	plan.run_biomes = biomes
	plan.resume = p_resume
	plan.calm = p_calm
	return plan


func build() -> void:
	if repo == null:
		repo = ContentRepository.load_all()
	if mode == Mode.CONTINUE and repo.get_def(&"run", RunSaver.saved_run_id(resume)) != null:
		run_id = RunSaver.saved_run_id(resume)  # The shape the saved run was started with
	if mode != Mode.FLOOR:
		var run_def: RunDefinition = repo.get_def(&"run", run_id)
		run_biomes = run_def.biomes.duplicate()
		if mode == Mode.NEW_RUN:
			run = RunState.start(stage_seed, ContentCompiler.compile_run(run_def), build_id)
			run.challenge_id = challenge_id
			run.affinity = affinity  # Locked for the run
			if lock_portal_forms:  # The Void form stays locked until a Heart defeat
				run.locked_cards = MetaProgress.portal_cards(repo)
			run.locked_cards.append_array(locked_challenge_cards)
			run.collected = collected.duplicate()  # v0.9.0 CL
			run.heart_room = heart_room  # v0.11.0 O14b
		else:
			stage_seed = int(resume["run"]["stage_seed"])
			run = RunSaver.run_from(resume, ContentCompiler.compile_run(run_def))
		run.fragment_table = MetaProgress.compile_table(repo)  # How the run earns Rune Fragments
	for _layout in PurpleRooms.MAX_LAYOUTS:
		if _build_world():
			return
	err = "The floor could not be built."


## Return false to request another room layout before installing any saved
## devices. A Continue uses the exact variant it saved, including variant 0.
func _build_world() -> bool:
	var def: PlayerDefinition = repo.get_def(&"player", &"runner")
	biome = repo.get_def(&"biomes", run.biome_id(run_biomes))
	arena_def = null  # The final arena (P2: the Ascension portal), its own biome
	if run.final_fight:
		arena_def = repo.get_def(&"final_arena", run.table.final_arena)
		if arena_def != null:
			biome = arena_def
	var table := ContentCompiler.compile_player(def)  # No utility at the start
	ContentCompiler.apply_build(table, repo.get_def(&"build", Roster.weapon(run.build_id)))  # The run's build.
	var aff_def := affinity_def(repo, run)  # A2 Storm's slower dash is the hero's own table
	if aff_def != null and not aff_def.is_none():
		table.dash_cooldown_ticks += SimTick.seconds_to_ticks(aff_def.dash_cooldown_add_seconds)
	var enemies := ContentCompiler.compile_enemies(repo)
	run.scale_enemies(enemies)
	# The floor's boss: drawn from its floor's pool, scaled like the enemies; its arena sizes the room.
	var bosses := ContentCompiler.compile_bosses(repo)
	run.scale_bosses(bosses)
	var final_count := 0
	var w: World
	if arena_def != null:  # FB1; P2: the Ascension portal brought the hero here
		var finals := ContentCompiler.compile_final_bosses(repo, run.table)
		run.scale_bosses(finals)
		final_count = finals.size()
		w = FinalArenaScenario.build(
			run,
			arena_def,
			table,
			enemies,
			Roster.items(repo, run.build_id),
			ContentCompiler.compile_combos(repo),
			bosses,
			finals,
			approach_of(resume),  # The final approach first
			run.heart_room,  # With the hidden room under the throne
			Roster.make_world(run.build_id)
		)
	else:
		w = _floor_world(table, enemies, bosses, biome.id)
		if (
			w.floor_layout.forgotten_floor
			and w.floor_layout.forgotten_room < 0
			and resume.is_empty()
		):
			if run.layout_variant + 1 < PurpleRooms.MAX_LAYOUTS:
				run.layout_variant += 1
				return false
			if OS.is_debug_build():
				push_warning(
					"No safe Forgotten room for seed %d, floor %d" % [run.run_seed, run.run_floor()]
				)
		IcePatches.place(w, BiomeCompiler.compile_surface(biome))  # v0.7.5 NB1/NB2: ice or starglow
		w.critter_kind = critter_kind_of(repo, biome)  # Its surges' critter
		w.roster_kinds = VariantCompiler.roster_kinds(repo, biome)  # Its own kinds
		w.set_boss_tables(bosses)  # Bosses, scaled for the floor like the enemies.
	w.locked_items = MetaProgress.locked_items(run.locked_cards, w.item_tables)  # Before any draw
	w.reward_powers = Rewards.available(run.locked_cards)
	w.trinity_robe = run.challenge_id == &"" and run.locked_cards.has(&"robe_trinity")
	w.wand_table = WandCompiler.for_run(repo, run.table)  # 4 → 8 over five floors
	w.blade_table = BladeCompiler.from_repo(repo)  # The Blade pool's runner numbers
	w.slot_table = WandCompiler.slots(repo, w.item_tables)  # Slot limits, caps, compatibility
	w.pair_table = WandCompiler.pairs(repo)  # The element pairs' numbers
	w.ability_tables = ContentCompiler.compile_abilities(repo)  # The four slots,
	w.stat_tables = ContentCompiler.compile_stat_cards(repo)  # the stat cards,
	w.starbound_tables = ContentCompiler.compile_starbound(repo)  # The Starbound cards (loop 2+),
	w.spell_tables = SpellCompiler.compile(repo, w.item_tables)  # Elemental and neutral campaign spells
	w.spell_rules = SpellCompiler.compile_rules(repo)
	w.relic_tables = ContentCompiler.compile_relics(repo)  # The relics (a carried one works anywhere)
	if w.floor_layout != null and w.floor_layout.heart_room >= 0:  # Its cracked wall, pedestal, door
		HeartRoom.setup(w)
	w.overrun_table = ContentCompiler.compile_overrun(repo.get_def(&"overrun", &"overrun"))  # v0.4.0 AB
	w.legendary_table = RunContentCompiler.compile_legendary(
		repo.get_def(&"legendary", &"boss"), w.stat_tables, w.item_tables
	)
	# Floor-paced loot (LootPacing)
	w.loot_pacing = RunContentCompiler.compile_loot_pacing(repo.get_def(&"loot_pacing", &"pacing"))
	# The run's rune affinity, its ward full again on every floor (None: no state)
	Affinities.setup(w, RunContentCompiler.compile_affinity(aff_def, w.item_tables))
	if w is Roster.Hero:
		Roster.install(w, run.build_id)
	Abilities.grant_start(w)  # slot 1 = the build's weapon (floor 1; later floors carry it)
	Abilities.start_floor(w)
	if w is Roster.Hero:
		w.refresh_forms(true)
	Heat.enable(w, ContentCompiler.compile_heat(repo.get_def(&"heat", &"overclock")))  # v0.3.0 L18
	EventCompiler.setup(w, repo, run)  # Event rooms and curses, after the carry and the heat
	if resume.is_empty() and not run.final_fight and run.carry.has(RunCarry.HP):
		BoundSoul.recover(w)
	if w.challenge_id != &"" and resume.is_empty():
		ChallengeRules.enter(w, run.final_fight)
		if w.challenge_id in [&"glass_arsenal", &"reshuffle", &"overdrive"]:
			Abilities.start_floor(w)
			if w is Roster.Hero:
				w.refresh_forms(true)
	if arena_def == null:
		# A pre-shrine snapshot must regenerate its original collision and navigation.
		var forge: Dictionary = resume.get("world", {}).get("world", {}).get(&"forge", {})
		var has_forge := resume.is_empty() or int(forge.get(&"entry", -1)) >= 0
		if not add_secrets(w, repo, run, table.move_speed, has_forge, resume.is_empty()):
			return false
	# The hidden catch-up, read from the whole build once everything above is set up.
	w.catch_up_table = ContentCompiler.compile_catch_up(repo.get_def(&"scaling", &"catch_up"))
	CatchUp.start_floor(w)
	w.tuning = RunContentCompiler.compile_sim_tuning(repo.get_def(&"tuning", &"sim"))  # dev panel Step 6
	if w.boss_flow != null:  # The portal's way in; every floor's arrival (data)
		w.boss_flow.set_transit(
			calm, true, BossFlow.arrival_length(w.tuning, calm, run.run_floor() == 1)  # AP: run_floor() counts across loops
		)
	if arena_def != null and w.approach == null:  # The first body rises (after the loadout: its hidden
		FinalArenaScenario.begin(w, run, final_count)  # catch-up counts); the approach begins it later
	# The collectibles this floor can hold (the run's not yet collected), after every source is set up
	CollectibleBook.arm(w, run, CollectibleBook.defs(repo), biome.id if arena_def == null else &"")
	# The flow fields, once, from the walls the floor ended with (before a save is written into it)
	if arena_def == null:
		RoomDevices.setup(w, biome.id)
	w.build_nav()
	if not resume.is_empty():  # Back to the saved room entry
		if w is Roster.Hero:
			Roster.upgrade_snapshot(w, resume["world"])
		err = WorldSnapshot.apply(w, resume["world"])
		if err != "":
			return true
		# Older saves can contain an awakened dais inside the Void.
		if run.is_void() and w.boss_flow != null:
			w.boss_flow.routes = false
			if w.purple != null:
				if w.purple.entry >= 0 and w.purple.entry < w.interactables.enabled.size():
					w.interactables.enabled[w.purple.entry] = 0
				w.purple = null
		if w.challenge_id == &"overdrive":
			ChallengeLoadout.basic_only(w)
			if w is Roster.Hero:
				w.refresh_forms()
	world = w
	return true


## The run's rune affinity's definition (null for None or an id the content no longer has).
static func affinity_def(repo: ContentRepository, run: RunState) -> AffinityDefinition:
	if not Wardrobe.has_affinity(run.affinity):
		return null
	return repo.get_def(&"affinity", run.affinity) as AffinityDefinition


## A floor's secrets, after every room kind (the save lab builds floors with it too). First the floor's shrine kind
## (on the gamble shrine's site) and its healing fountain, which the secrets and Lockdowns then keep out of; then the
## timed door, the rune puzzle after it and the destructibles after both (never their rooms); the purple-rune room
## last (never a secret's, a shrine's or the fountain's room). The Lockdowns' rooms were marked in FloorScenario.build,
## right after the arenas and the Overrun room (every kind here keeps out of them): here they only begin
## (Lockdowns.begin). The elite rooms come after the Lockdowns (never one, never next to an Elite Lockdown).
static func add_secrets(
	w: World,
	repo: ContentRepository,
	run: RunState,
	move_speed: float,
	forge := true,
	fresh := false
) -> bool:
	var shrines := RunContentCompiler.compile_shrines(repo.get_def(&"shrines", &"shrines"))
	var map := RunContentCompiler.compile_map(repo.get_def(&"map", &"floor"))
	Shrines.setup(w, shrines, run.floor_index, map)
	var legacy := run.run_floor() < run.exploration_from
	if legacy and forge:
		FusionShrine.legacy(w, map.nav_clearance)
	TimedDoor.setup(
		w,
		map.timed_door_permille,
		map.timed_door_ticks,
		move_speed,
		map.timed_switch_steps_max,
		map.timed_lever_ticks
	)
	var secrets: SecretsDefinition = repo.get_def(&"secrets", &"secrets")
	RuneAlignment.setup(w, secrets.rune_permille if secrets != null else 0)
	Breakables.setup(w, secret_rules(secrets, run.floor_index))
	var chances := secrets.purple_floor_permille if secrets != null else PackedInt32Array()
	if legacy:
		chances = PackedInt32Array([0, 500, 1000, 0, 0])
	var room := PurpleRunes.setup(w, PurpleRunes.chance(run, chances), Shrines.site_rooms(w))
	# The purple draw belongs to the floor seed, so a different map cannot
	# turn a miss into a hit. Keep the final playable layout for custom maps
	# that cannot host a side room even after exhausting the alternatives.
	if fresh and not legacy and room == PurpleRooms.NO_SPACE:
		if run.layout_variant + 1 < PurpleRooms.MAX_LAYOUTS:
			run.layout_variant += 1
			return false
	if not legacy and forge:
		FusionShrine.setup(w, run, map.nav_clearance)
	Lockdowns.begin(w, RunSaver.lockdown_table(repo))
	# The rules are set on every floor (an elite's 30 % core drop)
	var elite_rules := EliteCompiler.compile_rules(repo.get_def(&"elite_rules", &"rules"))
	Elites.setup(w, elite_rules, LoopRules.elite_floor(run))  # ELITE_HUNT
	return true


## The destructibles' numbers from the data (SecretRules' defaults without it).
static func secret_rules(def: SecretsDefinition, floor_index := 1) -> SecretRules:
	var r := SecretRules.new()
	if def == null:
		return r
	for f in RULE_FIELDS:
		r.set(f, def.get(f))
	r.crack_permille = CrackedRooms.chance(def.crack_floor_permille, floor_index)  # v0.10.5 S15d
	return r


## Whether the final arena opens on the final approach: a fresh arrival, or a save made on the approach or
## in its fight (its world holds `approach`). A save made in the final arena before FA holds none: its ring arena and
## its fight are rebuilt bare, as they were.
static func approach_of(save: Dictionary) -> bool:
	if save.is_empty():
		return true
	var world: Variant = (save.get("world", {}) as Dictionary).get("world", {})
	if not world is Dictionary:
		return true
	var d := world as Dictionary
	return d.get(&"approach", d.get("approach")) != null


## A floor of the run (FloorScenario): its boss drawn from the floor's pool, its room, the floor's tables and its shop.
func _floor_world(
	table: PlayerTable, enemies: Array[EnemyTable], bosses: Array[BossTable], biome_id: StringName
) -> World:
	# Floors 4-5 draw a boss not yet met
	var pools := RunContentCompiler.compile_boss_pools(repo, run.table.floors)
	var boss := RunContentCompiler.floor_boss(run, biome, bosses, pools)
	var legacy_heart := false
	if biome_id == &"void" and not resume.is_empty():
		# A Void visit saved before the Heart keeps its original boss room and live encounter.
		var saved: Dictionary = resume.get("world", {}).get("world", {}).get(&"boss_fight", {})
		if saved.get(&"abyss") == null:
			boss = FloorShape.boss(run, pools, run.floor_index)
		elif boss >= 0:
			legacy_heart = AbyssState.restore_geometry(bosses[boss], saved[&"abyss"])
	var arena := RunSaver.boss_arena(bosses, boss, legacy_heart)
	# A resumed floor must use the same blockers the saved spawn and item positions used.
	var old := not resume.is_empty() and int(resume.get("room_revision", 0)) == 0
	# A Continue must keep existing charges, aim locks, mine fuses and pending attack clocks.
	if resume.is_empty() or int(resume.get("attack_revision", 0)) == RegionalAttacks.REVISION:
		RegionalAttacks.install(enemies, biome_id, biome.ordinary_motion)
	var rules := RunSaver.floor_tables(run, repo, &"" if old else biome_id)
	var w := FloorScenario.build(
		run.floor_seed(),
		table,
		enemies,
		BiomeCompiler.floor_spawning(repo, run, biome),  # With the floor's curve
		Roster.items(repo, run.build_id),
		ContentCompiler.compile_rewards(repo.get_def(&"rewards", &"floor")),  # Altars, chests, shards.
		run.floor_index,
		arena,
		run,
		ContentCompiler.compile_combos(repo),  # Named combos.
		ContentCompiler.compile_gamble(repo.get_def(&"gamble", &"shrine")),  # The gamble shrine.
		rules[&"arena"],  # The sealed arenas
		rules[&"map"],  # Rooms, footprints
		rules[&"overrun"],  # The Overrun room's least cells
		rules[&"lockdown_first"],  # The Lockdowns' rooms first
		true,  # The flow fields once, when the floor is laid out
		Roster.make_world(run.build_id)
	)
	# Every two floors; in the biome's shop room
	FloorScenario.add_shop(w, rules[&"shop"], biome_id, rules[&"map"])
	FloorScenario.add_purposes(w, rules[&"purposes"], biome_id, rules[&"map"])  # v0.11.0 O15
	return w


## The actor kind of `biome`'s horde critter (BiomeDefinition.critter_id), or -1 (none).
static func critter_kind_of(repo: ContentRepository, biome: BiomeDefinition) -> int:
	if biome == null or biome.critter_id == &"":
		return -1
	var def: EnemyDefinition = repo.get_def(&"enemies", biome.critter_id)
	return ContentCompiler.ENEMY_KINDS.get(def.behaviour_id, -1) if def != null else -1
