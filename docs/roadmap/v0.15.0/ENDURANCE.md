# v0.15.0 · Campaign endurance

**The simulator and the full headless scene both completed a 92:58.88 campaign.** The player died to the Prism’s turning Cross (`CAUSE_PRISM_BEAM`) in the Loop 3 Hollow Arena. The scene displayed the final build and returned to the Hall. The [release checklist](LONG_RUN.md#8-verification-and-release) also calls for a rendered Windows Boost run. That check remains pending.

| Pass | What ran | Result |
|---|---|---|
| Standalone simulation | Fresh gun campaign, seed 42, normal floor construction and controls | 334,733 official live ticks, 15 campaign floors including the Void, then Hollow Arena |
| Full scene, headless | Boot, menu, Hall, picker, campaign, live UI callbacks, recap and Hall | All 587 periodic states and all 16 exit hashes matched the simulator. No logged warnings or errors |
| Windows Boost player | Isolated release export with the same input policy and a private QA autoload | Pending shader recordings and package verification |

## What the clock means

The run started on Loop 1 Floor 1 with 100 HP, a gun, no upgrades and no floor save. On an earlier attempt with an empty profile the pilot reached the final boss and earned access to the Loop device. A second empty-profile attempt reproduced all six exit hashes and the same profile. The measured campaign used a copy of that earned profile with no purchased account upgrades.

The game recorded **334,733 live ticks** at 60 Hz. The separate proximity counter recorded **286,850 ticks** (79:40.83) near enemies, in sealed encounters or with a boss present. It is an estimate based on periodically refreshed awareness. The remaining live time includes travel and exploration. Of the 357,430 simulation ticks, 18,382 were spent in panels and 4,315 in other holds. The official clock excludes both.

The pilot updated steering and aim at 10 Hz. It allowed at least nine ticks between discrete movement, utility and interaction commands. Card offers, purchases and fusion decisions had a 96-tick reading delay. The pilot used discovered doors, visible telegraphs and a separate path field built from collision geometry. Movement and firing went through the normal input latch. The scene activated visible buttons and panels through app-local callbacks. The run used no OS input injection, forced loot, health floor or simulation edits. The control policy prioritizes repeatability. Human play may differ.

## The route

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

## Did later offers still give a choice?

| Segment | One-card declines / seen | Two-card declines / seen | Three-card declines / seen | Previously picked IDs / pickups | Paid shop cards | Listed card cost | Reroll cost |
|---|---:|---:|---:|---:|---:|---:|---:|
| Loop 1 | 3 / 12 | 0 / 2 | 0 / 32 | 23 / 51 | 7 | 1,031 | 40 |
| Loop 2 | 3 / 11 | 0 / 1 | 1 / 37 | 36 / 50 | 5 | 745 | 40 |
| Loop 3 | 4 / 12 | 0 / 2 | 0 / 41 | 50 / 60 | 9 | 1,271 | 60 |
| **Total** | **10 / 35** | **0 / 5** | **1 / 110** | **109 / 161** | **21** | **3,047** | **140** |

The policy accepted **114 of 115 multi-choice panels** and 25 of 35 single-card panels. It saw 375 options in 150 distinct panels with no repeated reward draws. The 21 shop selections matched the receipts. Chest prices were absent from the card-choice log, so the costs above cover shop cards and seven rerolls only.

Eight skipped panels would have displaced the existing fusion, two required a lower-scored swap and one mixed both reasons. The lone declined three-card panel on Loop 2 Floor 5 offered Void, Seekers and Echo. The pilot preferred to keep Calving Tide and its current modifiers. All four declines on Loop 3 were single-card weapon or modifier alternatives. A recommendation for later playtests is to watch how frequently a one-card drop asks the player to give up a developed fusion.

A previously picked ID means the same ID appeared in an earlier pickup event. The count includes different rarities, replacements and fusion upgrades. By Loop 3, 50 of 60 pickups reused an ID. The high acceptance rate measures compatibility with this policy. It does not show the marginal value of every additional level.

## End screen and profile

The recap listed all 15 campaign floors and 59 build entries. The pilot focused the first entry in each of seven displayed rows and the detail text matched the focused tooltip every time. The final weapon contained Calving Tide 7, Rapid Fire 3, Twin 5, Homing 1, Lightning 5, Fire 5, Stress Mark 3 and Venom 5. The four spell slots contained Static Field 1, Ice Lances 1, Fireball 2 and Second Hand 1. Rising Edge had four copies and Fervour had two.

The final arena began at 870 HP. The recap showed 4,213 kills, 4,438,262 damage dealt, 4,714 taken and 2,358 shards. After returning to the Hall, the private profile had 123 banked fragments and retained the portal unlock.

## How long did Lantern Shade take without lamps?

The pilot never lit a lamp. A separate observer replayed the same controls and sampled the boss damage multiplier immediately before each live tick. All 587 checkpoints and 16 exit hashes matched. The counts include protected frames. Player HP drops are decreases between consecutive ticks. Same-tick healing can hide a hit.

| Visit | Boss HP | Live ticks | Elapsed | Ticks at 40% | Ticks at 100% | Ticks at 150% | Sum of player HP drops |
|---|---:|---:|---:|---:|---:|---:|---:|
| Loop 1 | 9,544 | 15,390 | 4:16.50 | 10,260 | 5,130 | 0 | 0 |
| Loop 2 | 39,815 | 8,977 | 2:29.62 | 5,940 | 3,037 | 0 | 16 |
| Loop 3 | 129,835 | 26,106 | 7:15.10 | 17,786 | 8,320 | 0 | 0 |

On Loop 3 the reduced multiplier was active for **4:56.43**. The room was dark for an additional 34 ticks when the boss still counted as illuminated. The player never ended a tick with less HP than at its start in this fight. Its length raises a pacing concern. A follow-up should compare a lamp-using route at similar damage and check whether players recognize the benefit of lighting the room before changing boss health.

## Timing and memory

The scene rehearsal used Godot 4.8 stable 6b1d9928d on Windows, an Intel Core i7-10700K, 32 GiB of RAM, the native debug extension and Dummy audio. A headless display callback advanced up to four regular simulation steps. The first 53,000 live ticks were also checked at one simulation step per callback, including the first shop, two transitions and the shrine.

| Headless scene checkpoint | Peak actors | Peak projectiles in the 600-tick window around that actor peak | Godot static memory samples |
|---|---:|---:|---:|
| First floor, Red Canyon | 50 | 2 | 2,220 to 2,234 MiB |
| First Starfall, Loop 1 Floor 4 | 60 | 8 | 2,524 to 2,538 MiB |
| Void, Loop 2 Floor 4 | 45 | 8 | 2,878 to 2,888 MiB |
| Late Starfall, Loop 3 Floor 4 | 53 | 17 | 2,888 to 2,888 MiB |
| Last campaign floor, Ruins | 54 | 14 | 2,907 to 2,906 MiB |

Actor totals include the hero. The two Starfall samples use the same biome and similar encounter density. Their windows begin at live ticks 70,929 and 277,059. Projectiles include both teams. Memory was sampled every 300 callbacks. The column shows the first and last samples on each floor. The static monitor rose as new scenes loaded, stayed between 2,864 and 2,907 MiB at the sampled boundaries of the five Loop 3 floors, then reached 3,078 MiB in Hollow Arena. This is an engine allocation monitor. Windows process memory, rendered frames, draw calls, effect load, GPU cost and post-Hall memory still require the player pass.

## Separate diagnostics

The first route omitted the purple dais and ended in the Foundry after 79:20.48. The next reached the Void and died in High Tide after 56:41.98. A draft steering change failed to compile before the first tick. The accepted policy followed the visible unwarned strip, dry circle and Foundry cooling markers. All earlier attempts remain separate from the accepted result.

The first light-state observer stopped after 12 matching exits when its private navigation field could not allocate memory. A fresh process repeated the entire run without that error. Weak references to all 15 prior worlds had cleared at the next floor entry. Godot static memory at the 16 entries in this separate simulator pass ranged from 221.25 to 237.21 MiB. This check covers released simulation worlds only.

## Reproduction and scope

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

A follow-up at 05:22 UTC on 29 December 2026 compared the staged simulation, full scene and development checkout. The comparison filtered by file size and preserved modification timestamp, then hashed changed files in the simulation, application, content, data, native binaries and project settings. It found no changed native DLL or campaign data. Edits since the scene pass included Seekers volley shares and forecasts, modal handling and gate animation timing. The pilot never equipped Seekers. The comparison cannot establish replay equivalence for a later build. The player check will need to compare checkpoints again.

The isolated player must keep the original profile directory name and use a separate D profile. The QA launcher verifies the input and profile digests, records sample availability and missing intervals, and compares each complete checkpoint externally. The QA autoload stays outside the distribution project. The [Loop 5 stress encounter](STRESS.md) covers a separate high-stack workload.
