# v0.15.0 · Campaign endurance

## Revised enemy counters

The new seed 42 campaign reached **102:42.98** of active play. Two independent 4.8 headless launches with the same four input scripts and earned Loop profile agreed on every one of 400,616 input frames, 846 sampled states, 21 exit hashes and 4,714 recorded events excluding process measurements. The run lasted 369,779 active ticks. The time under threat was 313,677 ticks, or **87:07.95**. No safety floor, extra cards, forced rewards or invulnerability were used.

The first three floors had identical controls and exits to the previous campaign. After the Ray and Bloom changed matchups, the first divergent state sample on the Void floor was at frame 62,882, with four more damage dealt. The next 18 controls files and exit hashes differ from the earlier rehearsal. Preserve those earlier files for compatibility. Use the independent runs `HeartRun5` and `HeartRun6` for current Windows validation.

| Check | Result |
|---|---|
| Route | Gun, 20 floor clears, one Void, three Loop portals, defeat in the Loop 4 Hollow Arena to Prism Lance, 1,088 maximum HP and 6,874 shards. |
| Heart | 36 recorded state transitions, both crystal events. At local tick 14,944 the Heart died and unlocked the Void attack. The scene cleared at 15,124. |
| Decisions | 2,003 normalized events including 247 interactions, 262 actions, 222 pickups and one Calving Tide fusion. |
| Shop | 24 purchases totaling 3,916 listed shards, nine rerolls for 180 shards and one heal. |
| Rewards | 159 of 161 multi-card panels and 38 of 52 one-card panels accepted. Nine passes protected a fusion, three rejected a swap, two had mixed reasons and two were Glass Cannon. These are controller choices, not a balance verdict. |
| Combat | 5,415 kills, 12,176 gun cooldown increases, 85,980 player-owned projectile spawns, zero missed launches and zero projectile-cap frames. |
| End delay | The final 44 ticks added zero live time, zero kills and zero damage. Damage dealt stayed at 27,265,826 and damage taken at 5,251. |

The recorded baseline fixes the 655 regularly spaced comparisons, all 21 exits and one busy 600-tick window per visit. Each window uses the first highest nearby hostile count among the 600-simulation-tick observations and stays inside the visit with 60 ticks to spare. Reapplying that rule to the earlier witness reproduced all 21 original intervals.

## Current full-scene rehearsal

The headless `PilotScene5` run went from the real title screen, Hall and Gun selection through the 102-minute campaign to the defeat screen and back to the Hall. Its 655 periodic states, 21 exits, 36 Heart transitions and 2,003 decisions agreed with the two recorded witnesses. The interface driver used the regular player's input path with no development invulnerability, intervention, forced cards or staged damage. Godot completed the rehearsal in 70 min 22 s of wall time. Graphics and audio were disabled.

The returned build had 63 entries across eight rows. It contained 10 weapon and ability entries, four spells, 31 passives, ten Astral entries and eight pairs. The 31st passive requires a fourth passive row. A previous checker expected seven rows for a different build. The replacement calculates the rows from each group and the ten-column grid. All eight first cards, their displayed detail lines, 90 English and Spanish keys and 70 unique art references were checked. The expanded headless square had room for all eight rows. The 16:9 player must also demonstrate focus scrolling. The updated checker has 18 tests including the 30, 31, 40 and 41 passive boundaries.

The QA records are in `progression/endurance/rendered/PilotScene5` under the D: verification folder. See `evidence.md`, `heart_trace.json`, `input_receipts.json`, `route_compare.json` and `recap_review.json`. The two independent headless reference logs are unchanged.

## Earlier campaign before the matchup correction

**The enlarged Heart campaign reached 109:35.87 of live play.** The Gun entered the Void, earned the first-clear reward, took three Loop portals and returned to the Hollow Arena after Loop 4. The player killed the Colossus and died to the Prism’s turning Cross (`CAUSE_PRISM_BEAM`) with 0/778 HP and 5,206 shards. The separate estimate for time under threat reached **93:42.93**.

The earlier run covers the regional attack changes, the six ordinary Void natives and the [18 m Heart fight](ABYSS_SIM.md#seed-42-and-continue-evidence). The earlier runs at the end of this page used other builds. All dates and times below use UTC on 29 December 2026.

| Current pass | Scope | Result |
|---|---|---|
| `HeartRun3` | Fresh seed 42 campaign, normal Gun, gameplay simulation | 394,552 live ticks across 20 floors and the Hollow Arena. Recorded 697 periodic states and 21 exit hashes in 627.389 seconds of engine time. |
| `HeartRun4` | Independent simulation with the game’s collectible callback and end-panel delay | 636.555 seconds. Matched all 425,211 controls and 21 HUD exit hashes. No retained prior worlds across 954 observations. Engine static allocation ranged from 522.75 to 551.32 MiB. |
| `atrium3_full` | Boot through Hall, HUD and panels on a headless Godot 4.8 scene | Reached the Hall after 109:35.87. All 697 periodic gameplay samples matched. The two original exit hash differences are described below. |
| Windows Boost | Isolated test export with the same controller | Awaiting the release-candidate build. |

## Timing and controls

The campaign started with 100 HP, an empty build and no floor save. A prior fresh profile had earned access to the Loop device. The pilot used that profile with no purchased account upgrades. The first 77,340 input frames match the separate empty-profile run through the first Heart gift, byte for byte. The pilot forged Calving Tide with Wave and Frost on Loop 1 Floor 3, activated the purple dais and chose the Deep Void route. The Heart died on Floor 4 at local tick 15,478 and the full gift ended at 15,658. HP stayed at 239/239 throughout the fight.

At 60 Hz the pilot supplied 425,211 control frames. The official clock counted 394,552 live ticks and excluded 25,172 panel ticks and 5,487 other holds. Its separate pressure estimate counts live ticks with an active boss, sealed fight or nearby enemy detected during the last steering update. Awareness reaches 13.5 m from the enemy surface and requires line of sight beyond 6 m. Travel and combat can overlap. The first 600-frame sample above 80 live minutes came on Loop 4 Floor 2 at 288,526 live ticks with 524/524 HP. The pressure estimate crossed the mark by Floor 3 at 288,068 ticks with 646/646 HP.

| Loop | Live | Under threat | Rooms entered | Kills | Hits taken | Card panels passed / seen | Purchases | Player spawns |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 28:44.28 | 23:42.63 | 78/79 | 1,364 | 36 | 1/48 | 7 | 7,388 |
| 2 | 22:26.13 | 17:55.00 | 74/77 | 1,588 | 21 | 4/47 | 5 | 10,842 |
| 3 | 24:34.50 | 21:06.47 | 79/82 | 1,337 | 47 | 6/54 | 8 | 29,593 |
| 4 | 32:25.00 | 29:32.88 | 78/80 | 1,284 | 97 | 7/62 | 5 | 63,060 |
| Hollow Arena | 1:25.95 | 1:25.95 | 1/1 | 1 | 15 | 0/0 | 0 | 3,414 |
| Total | **109:35.87** | **93:42.93** | **310/319** | **5,574** | **216** | **18/211** | **25** | **114,297** |

The test controller reads simulated positions and warning states. It updates aim and movement every six ticks, spaces action presses by at least nine and inspects a new card, shop or fusion panel for 96 ticks. Its 31 navigation corrections changed steering only. It sent 89 dash, 166 Blink and 368 vent inputs. The run recorded 6,489 damage taken and 4,547 HP in healing events. Max HP and current HP also changed on upgrades and floor transitions. There were no forced drops, free heals, player HP floors, developer skips, teleports, retries or desktop input.

All 13,148 primary cooldown increases had a recorded launch. The logs show zero blocked launches or ticks over either volley limit. Player spawns count hero-owned spawn events, including secondary effects. They do not measure unique hit targets. The 706 Vampiric Core limit events concern healing. The 954 simulation memory observations ranged from 521.25 to 549.82 MiB of engine static allocation. No former world remained alive at a sample boundary.

## Picks and refusals

The player took **159 of 161 multi-card panels** and **34 of 50 single-card panels**. The two multi-card refusals were triples. The controller protected its fused attack on 12 of 18 refusals, declined a lower-value swap on two, had both reasons on one and passed three others. It spent 3,880 shards on 25 listed shop cards and 180 shards on nine rerolls. These receipts exclude chest costs. Of the 219 pickup events, 161 repeated an earlier ID. An ID can represent different rarities, replacements and fusion ranks.

| New powers and spells | Actual pickups | What this seed demonstrated |
|---|---:|---|
| Crossfire, Passing Sentence, Field Hospital, Treasure Fleet | 3 each | All four gained multiple ranks. Passing Sentence and Field Hospital each included a shop purchase. |
| Pressure Valve, Rune Beetle | 2 each | Each appeared on four free panels. |
| Bellringer, Second Hand | 1 each | Bellringer won the early choice over Fault Line. A later Bellringer scored 55 against the pilot’s shop threshold of 64. |
| Fault Line, Bad Luck Charm | 0 | Fault Line lost two picks to Bellringer and Ember Core. Bad Luck Charm lost three to Arc Jump, Fervour and Damage. |
| Wall of Needles, Draw Cut | 0 | Neither appeared. This campaign supplies no evidence of either card’s power. |

Of the 21 new-power offers the pilot passed, 20 lost to another choice and one fell below the shop threshold. These scores belong to one survival-oriented controller. They cannot establish general card value. On Loop 4 Floor 3 the same triple of `shared_stress_mark`, `split_shot` and Legendary Damage appeared at local ticks 33,541 and 33,663. The pilot received Damage at ticks 33,543 and 33,669. This was a real repeat after a successful pick.

All 245 interaction inputs can be assigned to 211 rewards, 10 shop visits, 20 boss doors, one fusion shrine, one purple dais and two final pylons. There was **no Fortune roll**. The scene recorded the eight Fortune stats on all 21 exits. No eligible weights changed. At the end, movement and dash cooldown were both 100% of base, against a 160% movement cap and a 40% minimum cooldown. Raw attack speed had reached 359.2% of base. This seed checks for unintended changes outside the Fortune system. It did not exercise a capped Fortune payout.

## Long encounters

The pilot never deliberately lit a lantern. A second observer recorded Lantern Shade’s multiplier immediately before each live step and matched the floor hashes. The game applied no boosted damage on any visit.

| Lantern Shade | Total active | At reduced damage | Any lamp lit |
|---|---:|---:|---:|
| Loop 1 Floor 5 | 4:10.18 | 2:49.15 | 0:00 |
| Loop 2 Floor 5 | 0:47.00 | 0:22.80 | 0:00 |
| Loop 3 Floor 5 | 3:01.25 | 1:53.62 | 0:00 |

All 20 sealed arenas were optional Overrun side rooms. They took 111,057 live ticks, or 30:50.95. The slowest three each had five waves. Entry and clear times use the simulation’s event boundaries. Survivor intervals are lower bounds from one-second samples after the whole wave had been admitted.

| Loop 4 floor | Sealed | Spawned | Kills including reinforcements | Damage taken | Longest final survivor |
|---|---:|---:|---:|---:|---|
| 2 · Hanging Market | 4:19.15 | 40 | 92 | 235 | Bomb Drone, 26.87 s |
| 3 · Red Canyon | 4:23.92 | 60 | 93 | 553 | Cinder Priest, 47.00 s |
| 4 · Ruins | 3:57.13 | 60 | 133 | 515 | Rubble Warden, 35.00 s |

In Red Canyon another Priest lasted 44 s at 5.67–5.81 m. Both Priests lost health throughout the fight and had zero invulnerability at every sample. The controller tries to stay 5.5 m from ordinary targets. The base Wave travels 5.4 m. Try closer manual play before changing enemy health. The pilot reached the Hollow Arena at 778/778 HP and died after 1:25.95 and 15 registered hits.

## Headless HUD rehearsal

The full scene ran from the title through the Hall, a fresh Gun campaign, defeat by the Prism, the build recap and a return to the Hall. Its 2,018 decisions matched the original simulation in order. This includes all 245 interactions and 219 pickups. The first 77,340 controls through the Heart gift and the 41 Heart state changes also matched. The first Vent came from the tutorial instead of the autonomous input reader. The scene and simulation agreed on the resulting 368 Vents.

| Observation | Result |
|---|---|
| First title and first floor | 30.767 s and 54.967 s from startup |
| 80 live minutes | Input 311,032 on Loop 4 Floor 2 at engine time 24:30.273 |
| First sample over 80 minutes under threat | Input 366,009 on Loop 4 Floor 3 |
| Death and final return to Hall | 34:44.806 and 34:46.616 of engine time |
| Display callbacks | 188,143 with no gaps, including 99,729 during play |
| Gameplay callback intervals | Median 19.2 ms, p95 27.6 ms, p99 33.2 ms, 64 above 50 ms |
| Engine static memory | 3.20 GiB peak |

These accelerated timings came from a headless 4.8 scene with silent audio. Other development work ran on this machine. They give a baseline for repeating the same diagnostic. The exported player needs its own real-time measurement.

## Recap checks

The direct repeat matched every control frame, all 912 scheduled and damage-triggered observations apart from collectible hashes, and all 21 floor hashes from the HUD scene. The 89 changed direct sample hashes were confined to the two Hazard Lockdowns below. Both profiles also recorded Colossus Tooth at input 423,623.

At the instant of defeat the pilot had dealt 29,016,014 damage. During the 44 remaining steps before the recap, Calving Tide hit twice for 142 each at offsets 30 and 42. The displayed **29,016,298** matches the independently observed events. Neither live clock nor kill count advanced.

The recap showed 20 visited campaign floors and 62 build entries. Prism appeared twice, once for each earned element slot, with Twin Star between them. The 22 HP picks raised the final ceiling to 778 including floor rewards. The 17 attack-speed picks yielded 163.6% effective rate for the equipped attack. Crit chance showed a guaranteed crit and a 22.2% double-crit chance. The final four spell slots contained Rune Beetle 2, Static Field 3, Meteor 1 and Second Hand 1.

The focused tooltips matched all seven rows. The square headless viewport fit all rows without scrolling. The check found 89 populated English and Spanish keys plus 69 distinct earned or displayed card IDs with direct PNGs and imported textures. Rendered visibility and scrolling at 16:9 remain player checks.

## Collectible accounting

The first direct harness tracked Heart and Loop unlocks but omitted the game’s in-run collectible callback. The HUD had banked Violet Eye at input 61,745 and Broken Shackle at 63,129 on the Void floor. Later Hazard Lockdowns correctly omitted Broken Shackle. The original simulator still armed it. The game hashes each floor’s collectible list.

| Affected exit | Input | Original simulator | HUD and repeat with the normal callback |
|---|---:|---|---|
| Loop 2 Floor 3 · Belfry | 157,945 | `f7ea3fb80817` | `16a2d914c801` |
| Loop 3 Floor 5 · Ruins | 294,376 | `466d49d2537d` | `a79def26a24a` |

The table shows hash prefixes. Both original mismatches remain on disk. A second simulator calls `MetaHooks.bank_finds` on each tick with collectible state. The callback also runs before a visual actor exists. Its hero lookup now checks the optional view. Discovery, toasts, fragments, achievement records, the Hall ledger and archive rewards still run. The focused archive checks passed 20 tests and 415 assertions, including a real Blood Coin pickup with a mounted actor and a Violet Eye pickup without one.

## Reproducing the previous pass

The private artifacts stay under `D:/zerodepth/v015-work/progression/endurance/`. The retail project contains no QA autoload. Each player test gets a new directory on D and its own copy of the earned profile. The launcher preserves the game’s custom user-folder name. The test selects visible UI controls, including shrine confirmation and shop availability checks, with ordinary gameplay inputs. Only the accelerated scene uses fixed display callbacks of 15 Hz. Physics remains at 60 Hz. Headless measurements cannot verify rendering, GPU budgets or audible playback.

| Evidence | Private path |
|---|---|
| Reproduction, isolated launch and analysis commands | `heartPilot4/README.md`, `heartUI4/README.md` |
| Repeat and independent evidence | `HeartRun4.jsonl`, `HeartRun4/{comparison,arena_cadence,source,baseline,observed}.json` |
| Simulator trace, source archive hashes, 21 control streams | `HeartRun3.jsonl`, `HeartRun3/{source,baseline,observed}.json`, `HeartRun3/floor_*.bin` |
| Profile, input audit, Heart and offer decisions | `HeartRun3/{initial_profile,input_receipts,heart_trace,policy}.json`, `HeartRun3/policy_decisions.csv`, `HeartRun3/offers.md` |
| Full scene, timing windows and state comparison | `rendered/atrium3_full/`, `heartUI3/fixed_windows.json` |
| Independent empty-profile fight, full sweep and ten isolated starts | `encounters/HeartLargeA/` |

The original simulator fingerprint covered 1,508 files. The repeat matched its own 1,508-file snapshot before and after the test with digest `2c0debfeaf203555240f85f20db135d2d80b524a05134003c21364acdc91e1b2`. The original digest stayed `3c9f159e43fcd7979428c7ce31c130033363c38c2d60f75413ec83b3af9ceff1` through the run. The later headless build had five changes to the recap, snapshot, Fortune code, world and world reader. The test stage differed from that source only by the QA autoload setting and private harness. The four control scripts had the same combined digest `c4df9ec628d49de88721d5820187e695268c68c5a2749244116ffc74815f8662` in both passes. For a new build, compare each checkpoint, floor hash and Heart transition again.

## Earlier Heart runs

The first regional pilot died to Hive Gaze on Loop 2 Floor 2 after 39:46.57. The next control policy steered around that warning, prioritized the first Vent Mend and valued HP more highly at low health. It took Calving Tide, bought 27 cards and crossed 97:00.30 live and 80:38.88 under threat before dying to `CAUSE_FALLEN_SEVERANCE` in the Loop 4 Hollow Arena. That run used the former 13 m court. `HeartRun1.jsonl` and `HeartRun2.jsonl` retain the two traces.

## Historical rehearsal before regional enemies and the Heart

**The initial simulator and full headless scene both completed a 92:58.88 campaign.** Their private controller and results remain as a baseline for earlier versions.

The player died to the Prism’s turning Cross (`CAUSE_PRISM_BEAM`) in the Loop 3 Hollow Arena. The scene displayed the final build and returned to the Hall.

| Pass | What ran | Result |
|---|---|---|
| Standalone simulation | Fresh gun campaign, seed 42, normal floor construction and controls | 334,733 official live ticks, 15 campaign floors including the Void, then Hollow Arena |
| Full scene, headless | Boot, menu, Hall, picker, campaign, live UI callbacks, recap and Hall | All 587 periodic states and all 16 exit hashes matched the simulator. No logged warnings or errors |

### What the clock means

The run started on Loop 1 Floor 1 with 100 HP, a gun, no upgrades and no floor save. On an earlier attempt with an empty profile the pilot reached the final boss and earned access to the Loop device. A second empty-profile attempt reproduced all six exit hashes and the same profile. The measured campaign used a copy of that earned profile with no purchased account upgrades.

The game recorded **334,733 live ticks** at 60 Hz. The separate proximity counter recorded **286,850 ticks** (79:40.83) near enemies, in sealed encounters or with a boss present. It is an estimate based on periodically refreshed awareness. The remaining live time includes travel and exploration. Of the 357,430 simulation ticks, 18,382 were spent in panels and 4,315 in other holds. The official clock excludes both.

The pilot updated steering and aim at 10 Hz. It allowed at least nine ticks between discrete movement, utility and interaction commands. Card offers, purchases and fusion decisions had a 96-tick reading delay. The pilot used discovered doors, visible telegraphs and a separate path field built from collision geometry. Movement and firing went through the normal input latch. The scene activated visible buttons and panels through app-local callbacks. The run used no OS input injection, forced loot, health floor or simulation edits. The control policy prioritizes repeatability. Human play may differ.

### The route

| Segment | Live ticks | Rooms visited | Kills | Hits taken | Player projectiles | Steering corrections |
|---|---:|---:|---:|---:|---:|---:|
| Loop 1 | 126,355 | 78 / 79 | 1,796 | 92 | 9,045 | 43 |
| Loop 2 | 101,353 | 74 / 77 | 1,166 | 50 | 12,751 | 9 |
| Loop 3 | 98,845 | 79 / 82 | 1,250 | 32 | 27,199 | 1 |
| Hollow Arena | 8,180 | 1 / 1 | 1 | 22 | 3,162 | 0 |
| **Total** | **334,733** | **232 / 239** | **4,213** | **196** | **52,157** | **53** |

On Loop 1 Floor 3, the pilot fused Wave and Frost at the shrine to make Calving Tide. On Loop 2 Floor 3, it activated the purple dais in the Silent Belfry and entered the purple gate. The next floor had both the Void biome and Deep rewards enabled. It visited all 17 rooms, beat Tidecaller and left through blue with 88 of 439 HP. The official clock reached 80 minutes on Loop 3 Floor 5. The pilot then chose the final fight.

The navigation policy made 46 changes of direction after detecting little movement and temporarily rerouted seven times. Thirty of the 53 corrections occurred during the first visit to the Wispwood. The count describes the pilot's steering decisions. No room transition needed a teleport or a save reload.

The 27,699 launches include secondary attacks and abilities. None exceeded the launch budget. None of the 9,651 observed gun cooldown increases lacked a launch marker, and no projectile-cap tick was recorded. All 410 limit events involved the healing cap on Vampiric Core. These counters do not identify individual pellets merged by design. See [progression](PROGRESSION.md) for controlled weapon measurements.

### Did later offers still give a choice?

| Segment | One-card declines / seen | Two-card declines / seen | Three-card declines / seen | Previously picked IDs / pickups | Paid shop cards | Listed card cost | Reroll cost |
|---|---:|---:|---:|---:|---:|---:|---:|
| Loop 1 | 3 / 12 | 0 / 2 | 0 / 32 | 23 / 51 | 7 | 1,031 | 40 |
| Loop 2 | 3 / 11 | 0 / 1 | 1 / 37 | 36 / 50 | 5 | 745 | 40 |
| Loop 3 | 4 / 12 | 0 / 2 | 0 / 41 | 50 / 60 | 9 | 1,271 | 60 |
| **Total** | **10 / 35** | **0 / 5** | **1 / 110** | **109 / 161** | **21** | **3,047** | **140** |

The policy accepted **114 of 115 multi-choice panels** and 25 of 35 single-card panels. It saw 375 options in 150 distinct panels with no repeated reward draws. The 21 shop selections matched the receipts. Chest prices were absent from the card-choice log, so the costs above cover shop cards and seven rerolls only.

Eight skipped panels would have displaced the existing fusion, two required a lower-scored swap and one mixed both reasons. The lone declined three-card panel on Loop 2 Floor 5 offered Void, Seekers and Echo. The pilot preferred to keep Calving Tide and its current modifiers. All four declines on Loop 3 were single-card weapon or modifier alternatives. A recommendation for later playtests is to watch how frequently a one-card drop asks the player to give up a developed fusion.

A previously picked ID means the same ID appeared in an earlier pickup event. The count includes different rarities, replacements and fusion upgrades. By Loop 3, 50 of 60 pickups reused an ID. The high acceptance rate measures compatibility with this policy. It does not show the marginal value of every additional level.

### End screen and profile

The recap listed all 15 campaign floors and 59 build entries. The pilot focused the first entry in each of seven displayed rows and the detail text matched the focused tooltip every time. The final weapon contained Calving Tide 7, Rapid Fire 3, Twin 5, Homing 1, Lightning 5, Fire 5, Stress Mark 3 and Venom 5. The four spell slots contained Static Field 1, Ice Lances 1, Fireball 2 and Second Hand 1. Rising Edge had four copies and Fervour had two.

The final arena began at 870 HP. The recap showed 4,213 kills, 4,438,262 damage dealt, 4,714 taken and 2,358 shards. After returning to the Hall, the private profile had 123 banked fragments and retained the portal unlock.

### How long did Lantern Shade take without lamps?

The pilot never lit a lamp. A separate observer replayed the same controls and sampled the boss damage multiplier immediately before each live tick. All 587 checkpoints and 16 exit hashes matched. The counts include protected frames. Player HP drops are decreases between consecutive ticks. Same-tick healing can hide a hit.

| Visit | Boss HP | Live ticks | Elapsed | Ticks at 40% | Ticks at 100% | Ticks at 150% | Sum of player HP drops |
|---|---:|---:|---:|---:|---:|---:|---:|
| Loop 1 | 9,544 | 15,390 | 4:16.50 | 10,260 | 5,130 | 0 | 0 |
| Loop 2 | 39,815 | 8,977 | 2:29.62 | 5,940 | 3,037 | 0 | 16 |
| Loop 3 | 129,835 | 26,106 | 7:15.10 | 17,786 | 8,320 | 0 | 0 |

On Loop 3 the reduced multiplier was active for **4:56.43**. The room was dark for an additional 34 ticks when the boss still counted as illuminated. The player never ended a tick with less HP than at its start in this fight. Its length raises a pacing concern. A follow-up should compare a lamp-using route at similar damage and check whether players recognize the benefit of lighting the room before changing boss health.

### Timing and memory

The scene rehearsal used Godot 4.8 stable 6b1d9928d on Windows, an Intel Core i7-10700K, 32 GiB of RAM, the native debug extension and Dummy audio. A headless display callback advanced up to four regular simulation steps. The first 53,000 live ticks were also checked at one simulation step per callback, including the first shop, two transitions and the shrine.

| Headless scene checkpoint | Peak actors | Peak projectiles in the 600-tick window around that actor peak | Godot static memory samples |
|---|---:|---:|---:|
| First floor, Red Canyon | 50 | 2 | 2,220 to 2,234 MiB |
| First Starfall, Loop 1 Floor 4 | 60 | 8 | 2,524 to 2,538 MiB |
| Void, Loop 2 Floor 4 | 45 | 8 | 2,878 to 2,888 MiB |
| Late Starfall, Loop 3 Floor 4 | 53 | 17 | 2,888 to 2,888 MiB |
| Last campaign floor, Ruins | 54 | 14 | 2,907 to 2,906 MiB |

Actor totals include the hero. The two Starfall samples use the same biome and similar encounter density. Their windows begin at live ticks 70,929 and 277,059. Projectiles include both teams. Memory was sampled every 300 callbacks. The column shows the first and last samples on each floor. The static monitor rose as new scenes loaded, stayed between 2,864 and 2,907 MiB at the sampled boundaries of the five Loop 3 floors, then reached 3,078 MiB in Hollow Arena. This is an engine allocation monitor. Windows process memory, rendered frames, draw calls, effect load, GPU cost and post-Hall memory still require the player pass.

### Separate diagnostics

The first route omitted the purple dais and ended in the Foundry after 79:20.48. The next reached the Void and died in High Tide after 56:41.98. A draft steering change failed to compile before the first tick. The accepted policy followed the visible unwarned strip, dry circle and Foundry cooling markers. All earlier attempts remain separate from the accepted result.

The first light-state observer stopped after 12 matching exits when its private navigation field could not allocate memory. A fresh process repeated the entire run without that error. Weak references to all 15 prior worlds had cleared at the next floor entry. Godot static memory at the 16 entries in this separate simulator pass ranged from 221.25 to 237.21 MiB. This check covers released simulation worlds only.

### Reproduction and scope

The private QA workbench is on D under `zerodepth/v015-work/progression/endurance`. Its `presentation/README.md` lists the invocations. The accepted policy is `stable5`. The control-script digest is `647b082a5cfe696437be5581a792586bd4a848095b403ed29ed41017a4076187`. The isolated profile digest is `abc027063aff0748cbdab7098147b104da2742fabf7bc0ab4083c84a517c4057`.

| Evidence | Private path |
|---|---|
| Earned access and empty-profile repeat | `unlock_replay_2.jsonl`, `earnAgain.jsonl` |
| Simulator trace and totals | `campaign_4.jsonl`, `campaign_4/evidence.json` |
| Scene samples and full exit hashes | `rendered/alpha_full/flight.jsonl`, `rendered/alpha_full/parity.json` |
| Fixed 600-tick windows for actor, projectile and memory comparisons | `rendered/alpha_full/verified_windows.md` |
| Light observer and per-floor offer totals | `shadeClean.jsonl`, `campaign_4/observed.json` |
| Changed inputs as of 05:22 UTC | `source_delta_0522.json` |
| Final build, offers and profile | `rendered/alpha_full/recap.json`, `rendered/alpha_full/offers.md`, `rendered/alpha_full/profile_after.json` |

A follow-up at 05:22 UTC on 29 December 2026 compared the staged simulation, full scene and development checkout. The comparison filtered by file size and preserved modification timestamp, then hashed changed files in the simulation, application, content, data, native binaries and project settings. It found no changed native DLL or campaign data. Edits since the scene pass included Seekers volley shares and forecasts, modal handling and gate animation timing. The pilot never equipped Seekers. The comparison cannot establish replay equivalence for a later build. The release check uses the newer campaign above.

The isolated player must keep the original profile directory name and use a separate D profile. The QA launcher verifies the input and profile digests, records sample availability and missing intervals, and compares each complete checkpoint externally. The QA autoload stays outside the distribution project. The [Loop 5 stress encounter](STRESS.md) covers a separate high-stack workload.
