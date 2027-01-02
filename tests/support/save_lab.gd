class_name SaveLab
extends RefCounted
## Real run floors for the save tests (v0.4.0 SV), built the way Main._start_floor builds one: the run's floor seed,
## enemy and boss scaling, boss pool and arena, spawning, items, rewards, combos, gamble shrine, abilities, stat cards
## and heat. The same call with the same arguments gives the same world: the base a snapshot is restored into.
## Test-side only.

const RUN_ID := RunSaver.RUN_ID


## v0.9.0 FV: the run's floors (5).
static func floors() -> int:
	return ContentCompiler.compile_run(SharedContent.repo().get_def(&"run", RUN_ID)).floors


## The run of a saved payload, compiled from the definition it names (RunSaver.saved_run_id), as FloorPlan's Continue.
static func run_from(payload: Dictionary) -> RunState:
	var repo := SharedContent.repo()
	var def := repo.get_def(&"run", RunSaver.saved_run_id(payload))
	return RunSaver.run_from(payload, ContentCompiler.compile_run(def))


## `route` (v0.5.0 RT): the route taken into every floor after the first (Routes.Route; DEEP makes them Deep floors).
## `content` (v0.9.0 RG): an already loaded repository, for callers building thousands of floors (null: load it).
static func run_state(
	run_seed: int,
	floor_index: int,
	build: StringName = &"blade",
	route: int = 0,
	content: ContentRepository = null
) -> RunState:
	var repo := content if content != null else SharedContent.repo()
	var run := RunState.start(
		run_seed, ContentCompiler.compile_run(repo.get_def(&"run", RUN_ID)), build
	)
	run.floor_index = floor_index
	for f in range(2, floor_index + 1):
		run.routes.append(route)
	return run


## For a sequential, normal-route room census. Depart as the game does so an
## offered pact or portal counts even when skipped. No combat or pickups.
static func sample_floor(run: RunState, repo: ContentRepository) -> World:
	var w := build_floor(run, &"", repo)
	if run.floor_index < run.table.floors:
		run.finish_floor(w)
	return w


## Floor `floor_index` of the run `run_seed` with build `build`, fresh (tick 0), as Main starts it.
static func floor_world(run_seed: int, floor_index: int, build: StringName = &"blade") -> World:
	return build_floor(run_state(run_seed, floor_index, build))


## `biome` (v0.8.0 SR, shots only): the shop room's biome when not the run's own (&"": the run's, as Main).
## `content` (v0.9.0 RG): as run_state's.
## The flow fields are built once, at the end, as FloorPlan builds them (World.defer_nav, build_nav); `eager_nav`
## builds them at every wall change instead, the reference the deferred build is checked against.
static func build_floor(
	run: RunState,
	biome_id: StringName = &"",
	content: ContentRepository = null,
	eager_nav: bool = false,
	legacy_rooms: bool = false,
	has_forge: bool = true
) -> World:
	var repo := content if content != null else SharedContent.repo()
	var table := ContentCompiler.compile_player(repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(table, repo.get_def(&"build", run.build_id))
	var enemies := ContentCompiler.compile_enemies(repo)
	run.scale_enemies(enemies)
	var bosses := ContentCompiler.compile_bosses(repo)
	run.scale_bosses(bosses)
	var biome: BiomeDefinition = repo.get_def(
		&"biomes", run.biome_id((repo.get_def(&"run", run.table.id) as RunDefinition).biomes)
	)
	var boss := RunContentCompiler.floor_boss(
		run, biome, bosses, _boss_pools(repo, run.table.floors)
	)
	var arena := RunSaver.boss_arena(bosses, boss)
	var rules := RunSaver.floor_tables(run, repo, &"" if legacy_rooms else biome.id)
	var w := FloorScenario.build(
		run.floor_seed(),
		table,
		enemies,
		BiomeCompiler.floor_spawning(repo, run, biome),  # as Main (v0.4.0 TU curve)
		ContentCompiler.compile_items(repo),
		ContentCompiler.compile_rewards(repo.get_def(&"rewards", &"floor")),
		run.floor_index,
		arena,
		run,
		ContentCompiler.compile_combos(repo),
		ContentCompiler.compile_gamble(repo.get_def(&"gamble", &"shrine")),
		rules[&"arena"],  # v0.5.5 AR, as Main
		rules[&"map"],  # v0.7.5 MG, as Main
		rules[&"overrun"],  # v0.9.0 CF, as Main
		rules[&"lockdown_first"],  # v0.9.0 CF2, as Main
		not eager_nav
	)
	var shop_biome := biome.id if biome_id == &"" else biome_id
	FloorScenario.add_shop(w, rules[&"shop"], shop_biome, rules[&"map"])  # v0.5.0 SH, v0.8.0 SR, as Main
	FloorScenario.add_purposes(w, rules[&"purposes"], shop_biome, rules[&"map"])  # v0.11.0 O15, as Main
	IcePatches.place(w, BiomeCompiler.compile_surface(biome))  # v0.7.5 NB1/NB2, as Main: ice or starglow
	w.roster_kinds = VariantCompiler.roster_kinds(repo, biome)  # v0.11.0 O13a, as FloorPlan
	w.set_boss_tables(bosses)
	w.locked_items = MetaProgress.locked_items(run.locked_cards, w.item_tables)  # v0.9.0 MP, as Main
	w.wand_table = WandCompiler.for_run(repo, run.table)  # v0.6.5 WN1, v0.9.0 FV, as Main
	w.blade_table = BladeCompiler.from_repo(repo)  # v0.6.5 WN4, as Main
	w.slot_table = WandCompiler.slots(repo, w.item_tables)  # v0.9.0 AS, as Main
	w.pair_table = WandCompiler.pairs(repo)  # v0.9.5 EE3, as Main (FloorPlan)
	w.ability_tables = ContentCompiler.compile_abilities(repo)
	w.stat_tables = ContentCompiler.compile_stat_cards(repo)
	w.starbound_tables = ContentCompiler.compile_starbound(repo)  # v0.10.5 W3-P10b, as FloorPlan
	w.spell_tables = SpellCompiler.compile(repo, w.item_tables)  # v0.11.0 O10, as FloorPlan
	w.spell_rules = SpellCompiler.compile_rules(repo)
	w.relic_tables = ContentCompiler.compile_relics(repo)  # v0.11.0 O14b, as FloorPlan
	w.overrun_table = ContentCompiler.compile_overrun(repo.get_def(&"overrun", &"overrun"))  # v0.4.0 AB, as Main
	w.legendary_table = RunContentCompiler.compile_legendary(
		repo.get_def(&"legendary", &"boss"), w.stat_tables, w.item_tables  # v0.5.5 AR (X1b), as Main
	)
	w.loot_pacing = RunContentCompiler.compile_loot_pacing(repo.get_def(&"loot_pacing", &"pacing"))  # v0.8.0 FL
	Abilities.grant_start(w)
	Abilities.start_floor(w)
	if w.boss_flow != null:  # v0.8.0 N11: floor 1's arrival left out here (Main lands on it; test_arrival covers it)
		w.boss_flow.set_transit(false, run.floor_index > 1)
	Heat.enable(w, ContentCompiler.compile_heat(repo.get_def(&"heat", &"overclock")))
	EventCompiler.setup(w, repo, run)  # As Main: event rooms and curses after the heat
	if not FloorPlan.add_secrets(w, repo, run, table.move_speed, has_forge, not legacy_rooms):
		return build_floor(run, biome_id, repo, eager_nav, legacy_rooms, has_forge)
	CollectibleBook.arm(w, run, CollectibleBook.defs(repo), biome.id)  # v0.9.0 CL, as Main
	w.catch_up_table = ContentCompiler.compile_catch_up(repo.get_def(&"scaling", &"catch_up"))  # v0.5.5 DS
	CatchUp.start_floor(w)
	RoomDevices.setup(w, biome.id)
	w.build_nav()
	return w


## The run's boss pools: the shared ones (SharedContent) for the shared repository, else compiled from `repo`.
static func _boss_pools(repo: ContentRepository, floors: int) -> Array[PackedInt32Array]:
	if repo == SharedContent.repo():
		return SharedContent.boss_pools(floors)
	return RunContentCompiler.compile_boss_pools(repo, floors)


## Grants the ability of each kind in `kinds` (AbilityTable.Kind), levelled to `level`.
static func grant_abilities(w: World, kinds: Array, level: int = 1) -> void:
	for kind: int in kinds:
		var idx := Abilities.index_of_kind(w, kind)
		if idx < 0:
			for k in w.ability_tables.size():
				if w.ability_tables[k].kind == kind:
					idx = k
		if idx >= 0:
			for i in level:
				Abilities.grant(w, idx)


## One card of each stat in `stats` (Stats.Stat) at `rarity`.
static func add_stats(w: World, stats: Array, rarity: int = 1) -> void:
	for s: int in stats:
		Stats.add_card(w, s, rarity)


## FightBot's input for `w`, plus the kit's buttons now and then (Skill every 150 ticks, Vent every 240), so the kit
## and heat state move too.
static func frame(w: World, bot: FightBot) -> InputFrame:
	var f := bot.frame(w)
	if w.tick % 150 == 75:
		f.pressed |= InputFrame.SKILL
	if w.tick % 240 == 120:
		f.pressed |= InputFrame.VENT
	return f


## Steps `w` `n` ticks with `bot` (frame above); the bot takes the world's input only from its own stream.
static func run(w: World, bot: FightBot, n: int) -> void:
	for i in n:
		w.step(frame(w, bot))
