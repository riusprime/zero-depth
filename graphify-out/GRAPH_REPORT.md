# Zero Depth · Runtime and design graph

v0.15.1 · Original extraction at `4ab06365b` · [Interactive map](graph.html) · [Standard Graphify view](graphify.html) · [Graph data](graph.json)

This map describes the v0.15.1 investigation. Source line numbers and paths can differ in v0.15.2. See the [integration results](RESOURCE_INVESTIGATION.md#v0152-integration) for the Power Beacon and Hanging Market changes.

S03 refreshed the [StageView](../src/presentation/world_view/stage_view.gd#L676) symbol and evidence locations in the runtime map. The original class relationships, communities and semantic evidence are unchanged. [Measurements](RESOURCE_INVESTIGATION.md#s03-room-memory) are separate from source links.

S17 refreshed the 23 symbols and 34 location entries across 29 source lines for [EventPedestalViews](../src/presentation/world_view/event_pedestal_views.gd#L137). Its state stays inside the existing view. The graph keeps its original edges, including the independent view sync and reward paths. [See the measured results](RESOURCE_INVESTIGATION.md#s17-completed-pedestals).

S04 refreshed the 12 symbols and 127 location entries across 74 source lines for [FloorPlan](../src/app/floor_plan.gd#L147). Only [arena builds](../src/app/floor_plan.gd#L167) now compile the final bodies. The compiler, encounter and save relationships remain. [See the measured results](RESOURCE_INVESTIGATION.md#s04-final-boss-setup).

[S01](RESOURCE_INVESTIGATION.md#s01-market-textures) traced kit warmup through model loading and the solid and faded materials. The three Market props keep separate image dependencies. No runtime relationship changed.

## Corpus Check
- Selected scope covers 2,422 files, including eight updated and three newly indexed files. The initial scan skipped 11 sensitive files.

## Summary
- 2493 nodes · 11003 edges · 58 communities
- Extraction: 94% EXTRACTED · 6% INFERRED · 0% AMBIGUOUS · INFERRED: 656 edges (avg confidence: 0.95)
- Token cost is unavailable for the document agent. Structural extraction used no model tokens.

## How to read the map

Each runtime node represents one file. Search by class, path or method. Start with `project.godot` → `boot.tscn` → `BootSplash` → `main.tscn` → `Main`. For combat, follow `SimDriver` → `World` → `NativeAi` → `zd_ai.cpp`. The last link relies on the native receiver type.

The map covers 1,373 GDScript files, seven scenes, 74 shader files and includes, 876 text resources, two binary resources indexed by path, 52 C++ files, the extension template and project settings. It also covers 26 documents, 71 concepts, three Mac engine patches, two Mac launch commands, the Python Metal compiler, three native build scripts and the SCons build file. The two transition scripts are included because the Mac recorder extends them. Other tests, general tooling, art, media and historical audits are outside this scope.

Graphify parsed C++ and Python symbols. The incremental pass kept the community IDs and updated their cohesion scores. A text pass resolved global GDScript class names, explicit scene and resource paths, relative preloads, shader includes and document citations. Inferred links include code names in documents, resolved native method receivers and conceptual similarities. Dynamic dispatch and constructed paths may be missing. Design documents may describe planned behavior.

Each pair has one undirected link. Read the source file, line and evidence array for reference direction and additional occurrences. Degree measures distinct neighbors across code, data and documentation. No missing endpoints, self-loops or pair loss were found after grouping. The Godot pass and the file-level merge are specific to this build. Graphify's stock update command alone cannot refresh it.

## Mac launch and Metal shaders

Search the [interactive map](graph.html) for MacMetal, MacFloorWarm or compile_libraries.py. Community 57 covers the committed Mac setup and Metal support.

- [Game launch](../project.godot#L65) enables the [patched driver](../docs/macos/godot-metal-cache.patch#L97) and [game preparation](../src/presentation/mac_metal.gd#L8) for Metal on Mac. The editor UI stays outside the game path.
- [Preparation](../scripts/Prepare%20Mac%20Shaders.command#L54) captures the shaders, [compiles libraries](../scripts/macos/compile_libraries.py#L10) and records a matching archive. [Lazy lookup](../docs/macos/godot-metal-cache.patch#L67) can fall back to source.
- [BootSplash](../src/app/boot_splash.gd#L273) restores missing Godot shader files. [BootWarm](../src/app/boot_warm.gd#L25) starts [incremental first-floor preparation](../src/app/mac_floor_warm.gd#L19) during the common model load.
- [The preparation guide](../docs/macos/metal-cache.md#L49) covers recovery files and the opt-out. Reproducing the cold-cache result requires the prepared files. The [local timing report](../build/macos/metal-library-cold-timings.html) is outside the graph.

## Community Hubs (Navigation)
- Audio cue definitions
- World rendering and effects
- Combat and enemy AI
- Movement and collision
- Enemy models and animation
- Sessions and player profiles
- Attacks and player builds
- World state and replay
- Camera and scene objects
- Native simulation and rendering
- Achievement definitions
- Stage assembly and warmup
- Item definitions
- Game design and schemas
- Boss attack validation
- Heads-up display
- Floor and content compilation
- Enemy definitions
- World reader and cues
- Modifier definitions
- Projectile patterns
- Reward and shop panels
- Player avatar and skills
- Boss animation
- Room layouts
- Menus and build selection
- Element and attack visuals
- Content validation
- Run generation
- Actor state and heat
- Power effects
- Stat cards
- Effect packs
- Shop and build progression
- Runes and collectibles
- Hub scenery
- Workshop and drones
- Events and curses
- Spell definitions
- Biome lighting
- Patch notes
- Robe definitions
- Final arena scenery
- Special rooms
- Impact power design
- Room purposes
- Elite enemy rules
- Character kit design
- Difficulty curves
- Audio playback
- Fusion shrine design
- Gambling interface
- Boss fight design
- Arrival and tutorial
- Boot and art preview
- Trial relic altars
- Mac launch and Metal shaders

## God Nodes

- `WorldReader` (508), `World` (362), `AudioCueDefinition` (331), `Simulation contracts` (323), `ViewPrefs` (238)
- `Content schema` (224), `SimPlane` (223), `Kin` (215), `SimEvent` (188), `Presentation contracts` (168)

## Surprising Connections

- `EnemyBatch` and `EnemyShadows` both reference the native `ZdCrowd` class. The presentation contract also names its header.
- Graphify inferred two more links from names in the architecture docs, one to `ZdCrowd` and one from the simulation contract to `ZdWorld`.

## Native reference locations

- ZdCrowd · zd_crowd.h ↔ Architecture · `docs/architecture/ARCHITECTURE.md:L49` · INFERRED
- ZdCrowd · zd_crowd.h ↔ Presentation contracts · `docs/architecture/PRESENTATION_CONTRACTS.md:L578` · EXTRACTED
- ZdCrowd · zd_crowd.h ↔ EnemyBatch · `src/presentation/world_view/enemy_batch.gd:L76` · EXTRACTED
- ZdCrowd · zd_crowd.h ↔ EnemyShadows · `src/presentation/world_view/enemy_shadows.gd:L211` · EXTRACTED
- ZdWorld · zd_world.h ↔ Simulation contracts · `docs/architecture/SIM_CONTRACTS.md:L69` · INFERRED

## Hyperedges (group relationships)
- **Replay verification** — docs_architecture_locked_decisions_inputframe, docs_architecture_sim_contracts_replay_state_hashes, docs_architecture_test_matrix_replay_goldens [INFERRED 0.95]
- **Impact power rendering** — docs_design_impact_powers_worldreader_power_effects, docs_design_impact_powers_bellringer, docs_design_impact_powers_wall_of_needles, docs_design_impact_powers_passing_sentence, docs_design_impact_powers_fault_line [EXTRACTED 1.00]
- **Persistent fusion choices** — docs_design_fusions_fusion_confirmation, docs_design_fusions_world_fusions, docs_design_fusions_fusionrecipes [EXTRACTED 1.00]

## Communities (58 total)

### Community 0 - "Audio cue definitions"
Cohesion: 0.0062
Nodes (325): audio / cues / abyss_absorb, audio / cues / abyss_anchor, audio / cues / abyss_barrage, audio / cues / abyss_burst, audio / cues / abyss_collapse, audio / cues / abyss_columns, audio / cues / abyss_consume, audio / cues / abyss_core (+317 more)

### Community 1 - "World rendering and effects"
Cohesion: 0.0773
Nodes (109): Presentation contracts, Physics interpolation, EffectStage, Occlusion, BossBarTones, ScaldHud, ArenaViews, AstralSenseView (+101 more)

### Community 2 - "Combat and enemy AI"
Cohesion: 0.1477
Nodes (98): Simulation contracts, EffectQueue, RngStream, AbyssAnchors, AbyssAttacks, AbyssBattle, AbyssGuard, AbyssSafety (+90 more)

### Community 3 - "Movement and collision"
Cohesion: 0.0917
Nodes (97): HeroTactics, FinalArenaScenario, FloorScenario, RunRecap, DebugApi, RunSaver, DevPanel, Offers (+89 more)

### Community 4 - "Enemy models and animation"
Cohesion: 0.1036
Nodes (90): PerfMarks, ThemePalette, ActorParts, ActorViews, ArcCasterAvatar, AvatarBase, BarChunks, BatchArcCaster (+82 more)

### Community 5 - "Sessions and player profiles"
Cohesion: 0.0763
Nodes (80): credits / licences, Architecture, Room entry snapshot, Runtime layers, BootSplash, BootWarm, ChallengeBook, ChallengeRewards (+72 more)

### Community 6 - "Attacks and player builds"
Cohesion: 0.1649
Nodes (79): Modifier engine, The Long Run design, Loop 5 build diversity, The Void, Abilities, AbilityMods, Aegis, AttackRate (+71 more)

### Community 7 - "World state and replay"
Cohesion: 0.0894
Nodes (73): Item interactions, Named item combos, ProcLedger, AbilityState, PowerCombat, PowerGuard, PowerMagic, PowerSalvos (+65 more)

### Community 8 - "Camera and scene objects"
Cohesion: 0.0646
Nodes (72): IsoRig, LoadingCover, ViewPrefs, AltarStage, AscensionPortal, SpellShapes, BossDoorModels, BossDoorView (+64 more)

### Community 9 - "Native simulation and rendering"
Cohesion: 0.0523
Nodes (71): SimDriver, 60 Hz gameplay clock, InputFrame, Cross-platform determinism, Native core, ZdWorld, Replay state hashes, World.step phase order (+63 more)

### Community 10 - "Achievement definitions"
Cohesion: 0.0303
Nodes (66): achievements / ascend_1, achievements / ascend_5, achievements / biome, achievements / biomes_all, achievements / boss, achievements / bosses_all, achievements / card_level_5, achievements / city_remembers (+58 more)

### Community 11 - "Stage assembly and warmup"
Cohesion: 0.0825
Nodes (66): CoverLoads, ArtLayers, BiomeBackdrop, BiomeEdge, BossPieceModels, CodeProps, ContactShadows, FxTextures (+58 more)

### Community 12 - "Item definitions"
Cohesion: 0.0323
Nodes (62): items / blade_orbit, items / blade_storm, items / chain_blast, items / chain_cut, items / cold_snap, items / counter, items / double_slash, items / echo_slash (+54 more)

### Community 13 - "Game design and schemas"
Cohesion: 0.0616
Nodes (60): combos / element_pairs, encounters / combat_lab, event_rules / floor, gamble / shrine, heat / overclock, legendary / boss, map / floor, overrun / overrun (+52 more)

### Community 14 - "Boss attack validation"
Cohesion: 0.1064
Nodes (59): bosses / brood_mother, bosses / clockwork_judge, bosses / foundry, bosses / gatekeeper, bosses / graftheart, bosses / heart_of_the_abyss, bosses / hive_lens, bosses / lantern_shade (+51 more)

### Community 15 - "Heads-up display"
Cohesion: 0.0906
Nodes (59): FloorHud, VentLesson, InputRebind, AbilitySquares, AstralHudParts, AttackSlowHud, BossBar, BossDoorHud (+51 more)

### Community 16 - "Floor and content compilation"
Cohesion: 0.074
Nodes (56): abilities / aegis, abilities / blink, abilities / combo_sword, abilities / pulse_gun, builds / blade, builds / gun, meta / rune_fragments, run / five_floors (+48 more)

### Community 17 - "Enemy definitions"
Cohesion: 0.0721
Nodes (55): enemies / acorn_beetle, enemies / arc_caster, enemies / bell_keeper, enemies / bomb_drone, enemies / brass_tick, enemies / briar_charger, enemies / carpet_rider, enemies / cave_bat (+47 more)

### Community 19 - "World reader and cues"
Cohesion: 0.066
Nodes (53): AudioEvents, FallenCues, ForgeCues, JudgeTimeCues, LensCues, SiegeCues, TideDanceCues, WardenCues (+45 more)

### Community 20 - "Modifier definitions"
Cohesion: 0.0792
Nodes (50): modifiers / blade_orbit, modifiers / blade_storm, modifiers / chain_blast, modifiers / chain_cut, modifiers / counter, modifiers / double_slash, modifiers / echo_slash, modifiers / ember_core (+42 more)

### Community 21 - "Projectile patterns"
Cohesion: 0.0435
Nodes (46): bullet_patterns / arc_caster_plasma_fan, bullet_patterns / arc_caster_plasma_fan_wide, bullet_patterns / bomb_drone_fire_x, bullet_patterns / brood_egg_star_2, bullet_patterns / brood_egg_star, bullet_patterns / brood_eruption_ring_2, bullet_patterns / brood_eruption_ring, bullet_patterns / brood_web_spiral (+38 more)

### Community 22 - "Reward and shop panels"
Cohesion: 0.096
Nodes (45): AbilityIcons, BladeCardIcons, CardBack, CardDeal, CardFrames, CardFx, CardMark, CardPaint (+37 more)

### Community 23 - "Player avatar and skills"
Cohesion: 0.1066
Nodes (39): AbilityVisuals, AffinityRunes, AttackView, BladePack, BladeSwingFx, ClothMesh, DashTrail, DuelistAvatar (+31 more)

### Community 24 - "Boss animation"
Cohesion: 0.1408
Nodes (38): BonePoser, BossAnimator, BossClip, BroodMotherClips, ClockworkJudgeClips, ColossusClips, FoundryClips, GatekeeperClips (+30 more)

### Community 25 - "Room layouts"
Cohesion: 0.1577
Nodes (37): room_layouts / 1x1_1, room_layouts / 1x1_2, room_layouts / 1x1_3, room_layouts / 2x1_1, room_layouts / 2x1_2, room_layouts / 2x1_3, room_layouts / 2x2_1, room_layouts / 2x2_2 (+29 more)

### Community 26 - "Menus and build selection"
Cohesion: 0.1682
Nodes (37): AstralCardArt, AstralChrome, AstralMedallion, FusionPanel, SlotGlyph, SwapPanel, ArchivePage, ArchiveTile (+29 more)

### Community 27 - "Element and attack visuals"
Cohesion: 0.1492
Nodes (36): AttackFormLooks, AttackFormView, BeamLooks, BlastLook, BombView, ElementLooks, FormLook, FormPack (+28 more)

### Community 28 - "Content validation"
Cohesion: 0.0723
Nodes (35): combos / blood_harvest, combos / shatter_dash, combos / slipstream, combos / spiked_phase, credits / main, hub / runic_lines, relics / city_heart, secrets / secrets (+27 more)

### Community 29 - "Run generation"
Cohesion: 0.0839
Nodes (31): arenas / arena, boss_pools / floor_1, boss_pools / floor_2, boss_pools / floor_3, boss_pools / floor_4, boss_pools / floor_5, lockdowns / lockdown, shrines / shrines (+23 more)

### Community 30 - "Actor state and heat"
Cohesion: 0.1502
Nodes (29): BoundSpirit, EngineerRig, SummonerPack, BiomeAttacks, BossRicochet, CanyonShore, CritterAi, NativeKindTable (+21 more)

### Community 31 - "Power effects"
Cohesion: 0.1323
Nodes (28): ScreenCull, AttackFormCanvas, AttackFormMeshes, AttackFormPool, BurstBudget, FormParticles, FormRing, LiveBoltLook (+20 more)

### Community 32 - "Stat cards"
Cohesion: 0.0769
Nodes (26): stat_cards / adrenaline, stat_cards / area, stat_cards / armour, stat_cards / attack_speed, stat_cards / close_quarters, stat_cards / cooldowns, stat_cards / crit_chance, stat_cards / crit_damage (+18 more)

### Community 33 - "Effect packs"
Cohesion: 0.0769
Nodes (26): vfx / pack_fx_aegis, vfx / pack_fx_bh, vfx / pack_fx_bl, vfx / pack_fx_cj, vfx / pack_fx_fo, vfx / pack_fx_hl, vfx / pack_fx_o13a, vfx / pack_fx_o13d (+18 more)

### Community 34 - "Shop and build progression"
Cohesion: 0.2367
Nodes (25): Character combos, PlaygroundApi, PlaygroundPanel, AttackSlots, BuildSlots, CardLevels, Fusions, Starbound (+17 more)

### Community 35 - "Runes and collectibles"
Cohesion: 0.0996
Nodes (22): collectibles / aligned_key, collectibles / blood_coin, collectibles / broken_shackle, collectibles / cold_lantern, collectibles / colossus_tooth, collectibles / dry_chalice, collectibles / frozen_bell, collectibles / keystone (+14 more)

### Community 36 - "Hub scenery"
Cohesion: 0.2
Nodes (21): hub / rune_ring, Rune Archive, Return to the Rune Ring, Hall rune discovery order, Rune Ring reveal, HubLayout, HubDefinition, HubStateDefinition (+13 more)

### Community 37 - "Workshop and drones"
Cohesion: 0.1474
Nodes (20): ZdEffects · zd_effects.h, WorkshopParts (+18 more)

### Community 38 - "Events and curses"
Cohesion: 0.1579
Nodes (19): curses / blood_price, curses / brittle, curses / fevered, curses / glass_heart, curses / heavy_hands, curses / rooted, curses / tunnel_vision, events / blood_price (+11 more)

### Community 39 - "Spell definitions"
Cohesion: 0.1111
Nodes (18): spells / ball_lightning, spells / blizzard, spells / blood_thorns, spells / burning_ground, spells / fault_line, spells / fireball, spells / frost_nova, spells / hemorrhage (+10 more)

### Community 40 - "Biome lighting"
Cohesion: 0.3
Nodes (16): biomes / belfry, biomes / frozen_shore, biomes / hanging_market, biomes / night_rocks, biomes / red_canyon, biomes / ruins, biomes / starfall, biomes / void (+8 more)

### Community 41 - "Patch notes"
Cohesion: 0.125
Nodes (16): patch_notes / v0.0.1, patch_notes / v0.10.0, patch_notes / v0.10.5, patch_notes / v0.11.0, patch_notes / v0.12.0, patch_notes / v0.12.5, patch_notes / v0.13.0, patch_notes / v0.13.5 (+8 more)

### Community 42 - "Robe definitions"
Cohesion: 0.125
Nodes (16): wardrobe / robe_abyssal, wardrobe / robe_ash, wardrobe / robe_canyon, wardrobe / robe_cream, wardrobe / robe_divine, wardrobe / robe_fallen, wardrobe / robe_firmament, wardrobe / robe_frost (+8 more)

### Community 43 - "Final arena scenery"
Cohesion: 0.1429
Nodes (15): FinalArenaStage (+14 more)

### Community 44 - "Special rooms"
Cohesion: 0.1538
Nodes (13): special_rooms / arena, special_rooms / cracked_wall, special_rooms / curse, special_rooms / event, special_rooms / fountain, special_rooms / lockdown, special_rooms / overrun, special_rooms / purple_runes (+5 more)

### Community 45 - "Impact power design"
Cohesion: 0.2273
Nodes (12): WorldReader, Read-only presentation, AttackView, CritterCrowd, Bellringer, Impact powers, Fault Line, Passing Sentence (+4 more)

### Community 46 - "Room purposes"
Cohesion: 0.6667
Nodes (9): rooms / purposes / camp, rooms / purposes / hall, rooms / purposes / quarry, RoomPurposeChoice, RoomPurposeDefinition, RoomPurposeGroup, RoomPurposePalette, RoomPurposePart (+1 more)

### Community 47 - "Elite enemy rules"
Cohesion: 0.2857
Nodes (8): elites / breaker, elites / conduit, elites / fault_regent, elites / rift_hunter, elites / rules, EliteCompiler, EliteDefinition, EliteRulesDefinition

### Community 48 - "Character kit design"
Cohesion: 0.25
Nodes (8): modifiers / gun_threadline, spells / spitter_vine, Moonwheel with Brood and Blood Scent, Rail Saw with Junction and Splitter, Character kits, Engineer, Summoner (+1 more)

### Community 49 - "Difficulty curves"
Cohesion: 0.5238
Nodes (7): curves / floor_1, curves / floor_2, curves / floor_3, curves / floor_4, curves / floor_5, DifficultyCurveDefinition, DifficultyPhase

### Community 50 - "Audio playback"
Cohesion: 0.381
Nodes (7): AbyssCues, AudioDirector, AudioStreamBank, AudioVoicePool, ProximityLoops, SfxMixer (+1 more)

### Community 51 - "Fusion shrine design"
Cohesion: 0.4
Nodes (6): Fusion Shrine, Free shrine fusion, Fusion confirmation, FusionRecipes, World.fusions, Fusion shrine design

### Community 52 - "Gambling interface"
Cohesion: 0.8
Nodes (5): GambleHud, GambleIconView, GambleIcons, GambleRoll, GambleStatsPanel

### Community 53 - "Boss fight design"
Cohesion: 0.5
Nodes (4): Attack telegraphs, Boss marker lock, Boss shield windows, Dodge-first boss fights

### Community 54 - "Arrival and tutorial"
Cohesion: 0.5
Nodes (4): Arrival and Rune Archive, GroundControls, Perfect Vent tutorial, Overclock heat

### Community 18 - Abyss scenery
Cohesion: 0.0741
Nodes (55): abyss_art.gd, abyss_encounter.gd, accretion.gdshader, arcades.gd, causeway.gd, chasm.gdshader, cinder.gdshader, dais_base.gdshader, dais_cut.gdshaderinc, dais.gd, deep_sky.gdshader, deflection.gdshader, event_horizon.gdshader, floor_clarity.gdshaderinc, focal_point.gdshader, fracture.gd, gold_glint.gdshader, gravity_well.gdshader, heart_avatar.gd, heart_stone.gd, incursions.gd, keystone.gdshader, meteor.gdshader, obelisk.gd, oblivion.gdshader, paver.gd, photon_sphere.gdshader, ray.gd, recess.gdshader, relic.gd, rift.gdshader, rim.gd, rupture.gdshader, ruptures.gd, salvo.gd, scorch.gdshader, sinkhole.gd, strand.gdshader, tethers.gd, throw_path.gdshader, vault.gd, wells.gd, beetle_rig.gd, clock_rig.gd, die_rig.gd, power_figures.gd, recoil_rig.gd, rocket_rig.gd, salvo_rig.gd, carving.gd, crack_relief.gd, fold_floor.gdshader, forge_relief.gd, portal_refraction.gdshader, prop_vat.gd

### Community 55 - Boot and art preview
Cohesion: 0.5
Nodes (4): project.godot, art_review.gd, art_review.tscn, boot.tscn

### Community 56 - Trial relic altars
Cohesion: 0.5
Nodes (4): relic_altars.gd, relic_metal.gdshader, relic_sculptor.gd, relic_ward.gdshader

### Community 57 - Mac launch and Metal shaders
Cohesion: 0.1815
Nodes (26): Zero Depth setup, Native extension setup, Zero Depth on Apple Silicon, Metal shader libraries and pipeline cache for Zero Depth, godot-metal-cache.patch, godot-particle-key.patch, godot-audio-shutdown.patch, Play Zero Depth.command, Prepare Mac Shaders.command, record_biomes.gd, transition_frames.gd, transition_route.gd, build.sh, ensure.sh, check_release.sh, SConstruct, Mac game feature override metal_archive.macos, Lazy Metal shader library loading, Metal pipeline archive for all biomes, Shader capture and biome archive recording, Precompiled Metal shader libraries, Godot shader cache recovery, Incremental first-floor preparation, MacFloorWarm, MacMetal, compile_libraries.py

## Coverage limits

778 nodes have one neighbor, including 657 data files. A resource often connects only to its definition script. 0 nodes have no links. These are static references. Direction, execution order and runtime frequency require separate checks.

## Suggested Questions

- How does `WorldReader` connect combat to the HUD, enemy shadows and sound?
- Which systems use `AudioCueDefinition` to play a sound?
- How does `World` hand enemy decisions to native code?
- How do the Mac recorder, game flag and lazy library loading interact?
