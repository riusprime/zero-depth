# The Long Run · Implementation log

[Playtest the ten examples](PLAYTEST.md) · [Inspect the changes and rollback steps](DELIVERY.md)

## December 30 playtest follow-up

[New gameplay and review guide](FOLLOW-UP.md) covers the separate post-playtest preview. It adds four discoveries, a repeating Heart encounter, three Challenges, three power rewards, four robes, 29 achievements, a held inventory view and a chance-based Vampiric Core. The [preserved Windows candidate](QA.md) at `52af4cae8` closed all fourteen automated regression groups with 6,755 passes, eight pending bot tests and zero failures. The owner completed five loops manually and waived automated Windows endurance. Older implementation entries below predate these changes.

## Where we are

The [long-run work](LONG_RUN.md) was approved on 29 December 2026. Development now uses production main `5e927f65`, the Godot 4.8 Boost merge. The earlier Tuned source was verified as tree `57676f49eaf8c889698441d163d45496a0ffb7a0`. Production preserves the six renderer patches and frame pacing while restoring the original player profile.

### Baseline and scope

The isolated development branch is `feature/v0.15.0-long-run`. Its Git base is `5e927f655724122a6b3b4cd076188a1a71443fc4`. The user’s existing checkout and the 4.8 comparison folders remain separate. The migration handoff restores production saves under Zero Depth 090 Boost. All automated checks redirect the profile to D:.

The release includes both the [earlier campaign director](PLAN.md) and the [approved feedback plan](LONG_RUN.md). Treat the numbers in the original proposal as tuning targets. The implementation and measurement records below take precedence for the current build.

| Date | Stage | Local change | Evidence | Risk or next check at that stage |
|---|---|---|---|---|
| 29 Dec 2026 | 0 · Handoff | `5e927f65` | Verified the archived tree against the migration session’s final production merge. Its 25 changed files cover profile selection, migration protection, scripts and docs. | Compare the release player with the Tuned player on identical settings. |
| 29 Dec 2026 | 1 · Icon inventory | `6b9af78d` | [Artwork ledger](ART.md) covers 251 painted images and 75 existing atlas entries. | Validate the actual HUD and release pack. |
| 29 Dec 2026 | 2 · Decisions | `b57488e9` | [Interactions](INTERACTIONS.md) covers the four heroes, personalized dash controls, both endings, 500-floor summaries, controller focus and actual damage. [Hall return](../../design/HALL_RETURN.md) records the collectible order. | Watch the deal, Lucky Red and both reveal sequences at game speed. |
| 29 Dec 2026 | 3 · Progression | `3ae6025d` | [Rate and card audit](PROGRESSION.md) includes actual attacks, double crits, HP, overlevel benefits, four builds and matched Loop 1 controls. | Judge feel on a fresh game and a heavily invested build. |
| 29 Dec 2026 | 4 · Integration | `890ff9d9` | [Forge rules](../../design/FUSIONS.md) and [the interactions](INTERACTIONS.md) cover single-use merges, reloading, reserve slots and the ending sequence. | Verify actual packed rigs and the release player's merge animation. |
| 29 Dec 2026 | 5 · Powers | `ae6d2f49` | [12 standalone powers](POWERS.md), [10 combinations](../../design/FUSIONS.md), [new impact effects](../../design/IMPACT_POWERS.md), both languages, passive progress and gain readouts. | Record the crowded-room timing and inspect hazard visibility. |
| 29 Dec 2026 | 6 · World | `71a01d8b` | [The Void](VOID.md), Starfall, both portals, regional rosters, the Regent and Warden. A final door and shop check covered 35/35 tests and 2,978 assertions. | Check the latest animated clasps and shop counter at gameplay zoom. The optional Starfall elite is deferred. |
| 29 Dec 2026 | 5 · Sound | `c7274139` | Rebuilt the complete sound library in an isolated folder and compared the manifest and all 580 recordings. | Recheck levels with the whole attack mix in a crowded room. |
| 29 Dec 2026 | 7 · Release preparation | `5c750807` | Both Windows version pairs, translated patch notes, GPU recording routes for the new scenes, a release-only pose check and private recording tools. | Validate the recorded programs, release export and Boost player. |
| 29 Dec 2026 | 7 · Continue | `5e99eadd` | Fixed two checks that wrote state on inspection. Passed 96 tests with 1,189 assertions, 11 simulated restores and branch choices, and two independent launcher setups per example. | Restore each saved game from the Windows title screen. |
| 29 Dec 2026 | 7 · Regional pass | `450cdf4e`, `af1438ba` | [112 regional bodies and attacks](REGIONS.md), six Void natives, plus restored color on all the shared families. | Compare crowded timings with the same input recordings. |
| 29 Dec 2026 | 7 · Expanded assets | `30732c14`, `f576ae79` | [Four approved Tripo jobs](ASSETS.md) at 50 credits apiece, 53 new sound recordings and three aligned music tracks. | Compare the release pose rows with live motion. |
| 29 Dec 2026 | 7 · The Heart | `8c306102`, `c4e9f19c`, `5a4d7506` | [Arena, first clear, dash, director and Continue](ABYSS_SIM.md). Both thresholds, one HP bar, six curses, repeat timeouts and the first Gun Void grant. | Repeat the seed in the release build. |
| 29 Dec 2026 | 7 · The broken court | `c8a03a82`, `5e8aa04e`, `7178587d` | [One handcrafted arena](ABYSS.md), 18 m combat radius, a larger Heart and a jagged gap from arrival. Measured 64 anchor traversals and a full sweep. | Watch the floor motion in play and keep foreground effects clear. |
| 29 Dec 2026 | 7 · Level limits | `17e8bc34`, `0236e93f`, `ac282f95` | Fortune receipts, HP, crit odds, rate and conversion match the actual build. Reopening a reward or shop preserves usable cards and refreshes exhausted ones. Checked 220 tests with 23,217 assertions. | Verify the new choices during the campaign replay. |
| 29 Dec 2026 | 7 · Presentation | `3e4e95c2`, `a0197191`, `e6faf1ce` | Corrected the final volley, exposed the shaft under the Heart, retained both source materials for lightning bolts and updated both languages. | Recheck the six expensive Rail frames in Windows Boost. |
| 29 Dec 2026 | 7 · Run evidence | `aebcb0c2` | The campaign driver now banks the same relics as the scene. All 21 floor exits and 697 timed samples match. | Measure the real-time Windows player on the same inputs. |
| 29 Dec 2026 | 7 · Release candidate | `fd483f3b` | [Windows evidence](QA.md) covers 17 Vulkan sessions, 829 groups, 61 packed pose tables, 22 combined rigs and both 20-seed batches. | Validate Continue and live testing on this exact PCK. |
| 29 Dec 2026 | 7 · Release-only shader groups | `d94678fe4` | The first paired launch trials uncovered 12 missing programs and two other captures added two new programs. The [expanded inventory](QA.md) covers 887 groups and passed 11 recording checks. The new pack passed both rig and content validation. | Verify the paired cold and warm runs with the updated pack. |
| 29 Dec 2026 | 7 · First floor | `654572d98` | A separate hidden power batch reduced the first-use spike. The [four isolated trials](PACING.md) and 91 focused tests passed. | Confirm against the packed game at both frame limits. |
| 29 Dec 2026 | 7 · Playable cases | `3ea67f63` and the Windows QA follow-up | [All 11 Continue launches](QA.md) and two packed two-Void routes passed. The two test languages agree on all six wall checks and both victory lengths. | Use the complete campaign for uninterrupted play. |
| 29 Dec 2026 | 7 · Packed performance | `654572d98` | All [60 game loads](PACING.md) stayed under 100 ms per update. All six [combat stress cases](STRESS.md) matched the simulation. | First entry costs up to 0.93 s more in the tested group medians. Live Rail still has six expensive volleys. |
| 29 Dec 2026 | 7 · Distribution | `944d19802` | [Personal play](../../boost/PLAYTESTS.md) persists on D: across builds. Private practice commands and the verified 16-file Windows ZIP are separate. | Recheck a blank and pre-existing Windows account in synthetic tests. |

The stage commits split the diff by topic. The gameplay simulation, reader and scene interfaces form a single release. Apply steps 2 through 7 together. Use the complete branch for building and the production base as the fallback. The archived Boost player remains playable independently.
### Verification history

- [Endurance](ENDURANCE.md) records a 92:58.88 headless campaign and a second pass in the complete scene. All 603 state checks matched through death, recap and Hall. [Crowd test](STRESS.md) explains the independent render and visibility checks.
- The initial mixed job stopped during both shader capture and the regression suite. It produced no accepted suite total or archive pair. Subsequent runs keep heavy graphics recording and full tests separate.
- A first read of a carried deck could wrongly claim three or six elemental-pair events. The digest now compiles a detached book until play activates it. Repeated reads preserve snapshot bytes, the event sequence, the first pair cue and a 120-tick comparison with an untouched run. Asking for Loop access no longer adds empty history pages. The strict replay activated only the Loop device when the first body appeared. The seven independent saves contain no profile.
- [The artwork and VAT ledger](ASSETS.md) covers the four completed Tripo jobs. The owner approved this batch. The CLI charged 200 credits total. The three additional ordinary enemies and the [Heart of the Abyss](ABYSS.md) use locally made geometry.
- The owner added three Void natives, the Heart, darker scenery and a [regional attack and model pass](REGIONS.md) after the first endurance run. That run remains historical evidence. The ten updated saves passed twice from private profiles. The export still needs independent validation of its route, shader coverage, pose tables and pacing. Here the Heart replaces the regional boss and the Gun Void unlock moves to victory. Previously earned access is preserved.

- The 18 m court replays the actual fight from three separate saves in 5,838 verified ticks. In a separate take the player allows a full ray sweep. All three entries converge on the same state after 6,693 ticks in total. The player walks 7.89 m with dash on cooldown and keeps 2.25 m of clearance. The physical anchor trials retained at least 148 ticks even after a deliberate miss. The natural headless campaign lasted 109:35.87 of live play through Loop 4, including 93:42.93 at encounter pressure.
- A charged ice status could obscure the broken rim during the first crystal objective. The corrected view clears the aura and gives the badge its own height. Debris leaves the actual rim of the shaft and curves away from each of its 32 hand-cut corners. Thirty-seven presentation tests passed with 2,610 assertions, including the old court scale, normal and reduced motion, hero clearance and the collapse.
- [The full campaign](ENDURANCE.md) replayed all 425,211 controls. The 2,018 decisions, all 697 timed comparisons and all 21 floor exits matched. Two late Calving Tide hits during the death animation account for the difference between the damage at death and the recap. The full scene used accelerated headless time. The Windows endurance test remains separate.
- The 561 changed project scripts loaded in Godot 4.8. The 11 focused test scripts passed all 64 tests with 3,424 assertions. The updated 57.58 s recording covers the two crystal events, ray and first-clear reward at gameplay zoom. An independent ten-second clip shows the broken ledges and continuous idle motion. Both have audio.

- The rebalanced seed 42 campaign uses the revised Hollow Bloom and Rift Ray counters. Both simulation runs replayed 400,616 inputs, 846 state samples and 21 floor exits exactly, reaching 102 min 43 s of active combat and travel. Earlier runs are historical comparisons. [Endurance](ENDURANCE.md) records the first divergence from the earlier seed.
- The first complete regression run exercised 925 scripts and 6,759 tests. It reported 6,712 passes, 39 failures and eight older pending tests. Fixes include the two counter changes, restoration of the pre-forge room for the original native recording, regenerated credits and fresh offer tests. The Dim Needle now has pale blue plates. Wispwood robes retain their enamel through the live and baked tint passes. Starfall keeps the new pink paving with a darker gap under it. A test-only orphan in the fallback boulder scene now has an owner. The last five focused scripts passed 47 tests and 123,911 assertions.

## Goldens changed on purpose

- **Original native recording.** No native hash changed. The 4.8 recording uses Red Canyon with the original gate collider and no fusion shrine. The second collider beside the start had affected enemy travel on tick 49. The test now uses the same optional forge switch as a legacy Continue. Every kernel and the complete 600-tick scene match the preserved 4.8 tree, including the original SHA-256 ending in `78d2c0ce`. New games retain the forge.
- **Presentation and content.** The expected authored Starfall colors now follow the selected pink and violet direction. The dark-background and hero contrast tests remain. Tests for the stationary Heart, the authored Void hazard mesh, the three cold-shell shader paths, all 78 movement records, all 41 spawning records and 15 rigged props now exercise the expanded catalog. Heart tests cover each tick or projectile separately, two recovery windows, six tells and both timeout rules. No other boss lost its damage bounds. The Spanish campaign receipt tests now check total damage and percentage HP instead of legacy flat grants.

- **Counters and consumption.** `test_matchups.gd` counts all 53 enemy records and still requires five or six targets and five or six resistances per attack type. The Ray and Bloom now have distinct combinations. Both `test_loop_deep_ease.gd` and `test_routes.gd` verify Consumption as a fixed first penalty of 18% max HP. Attacks with absolute damage retain the full floor and loop checks.

- **Saved boss order and enemy flags.** The original thirteen boss IDs remain at indices 0 through 12. `test_final_boss.gd` now requires the Heart at index 13, after Silk Leviathan. The three bodies in the separate finale still use their own table. `test_enemy_kind_lookups.gd` includes the Rift Ray in the set of charging enemies and reports specific kind IDs if any fast lookup diverges.

- **Hall collision and 300-tick play.** `tests/unit/sim/test_focal_pieces_sim.gd` keeps the historical `FLOORS` and `WISPWOOD` values and adds `OPEN_GATES` and `OPEN_WISPWOOD` for newly generated floors. A new floor no longer includes a solid portal in the room before the boss dies. The old collider could obstruct the player before the gate existed. A restored legacy floor retains its original collision until exit. For each of six combinations of run draw and hall palette, the fixture locates the historical gate at the expected index, checks every other wall in order and runs the same 300 inputs against both versions. All six old hashes and end positions still match. The new hashes include the shorter wall list. See the [interaction checks](INTERACTIONS.md) for entry and reveal behavior.

## Earlier campaign director work

For development on main, use the [current 4.8 engine guide](../../boost/GODOT_4_8.md). The following results describe the earlier gameplay branch based on Boost main `0ba5a804`. That branch implemented the [four steps](PLAN.md) for playtesting without a version bump, release export, art or native changes. Its tests used Godot 4.7.2.stable.official.ed1daf0bf with the matching debug extension, private user data and fixed 60 Hz simulation. See the [combat check](evidence/CAMPAIGN_CHECK.md) for paired results and the [playtest guide](PLAYTEST.md) for specific runs. Scripted combat is a check on difficulty. Final feel and frame rate are for the owner to playtest.

### Settings to play now

| System | Effective values |
| --- | --- |
| Difficulty | Same 750 and 600 thresholds, close gain, damage, HP, cap and floor curve. Slow-kill assistance needs four nearby enemies. Low HP still qualifies independently. |
| Secondary intensity | Up to **30** points per rise from the combined secondary signals. Only an HP drop or an enemy within 3 m restarts the two-second calm clock. |
| Recovery | Above two nearby survivors, the interval factor starts at **560** per mille and reaches **400** within **two seconds**. A clear ends the taper. Strong standing over the full ten-second kill window bypasses it. A crowded active surge still sets a minimum of 480. |
| Composition | Legal rows keep 35–165% of their weight. A non-Mixed regional draw applies to 333 per mille of eligible rolls. See the [weight table in step 4](PLAN.md). |
| Placement | Up to six existing anchors. Retain the 8 m safety radius even for partners. Patterns use 1.25 m basis spacing. The original rings remain available. |

| Step | Local commit | Result |
| --- | --- | --- |
| Plan | 3f1291a8 | Design, exclusions, numerical starting points and checks |
| 1 | 8980e8d8 | Recovery and surge timing implemented |
| 2 | d186af95 | Pressure signals and first tuning pass |
| 3 | 6124766d | Pack choices and formations |
| 4 | c9ac7e8e | Regional tendencies and saved cycle preference |
| Final tuning | a4f516e8 | Protect natural decay, improve fit at room edges, reuse the population count and show the current mix in Tools |

## 1 • Recovery and surges

The first pass below was subsequently tightened in step 2. A Quiet ending with more than two enemies within 8 m starts at a 700 per mille interval. It returns linearly to 400 over at most six seconds of Build-up. Otherwise the original first and sustained pace remains. A running surge and local crowd together set a 550 per mille lower bound on the Build-up interval. A due surge waits through Pull back, Quiet or a busy Peak. Both a delayed start and time held in a room shift subsequent windows to keep the rolled gaps. A started surge still runs through Quiet. Continuing a pre-change snapshot starts with zero refill ticks.

- Formatting and lint clean. Focused GUT on intensity_director, intensity_fairness, horde_surges and campaign_pressure passed 42/42 tests (753 assertions), including old saves, room holds, full cap and a delayed second cue.
- The floor-1 Blade probe in `scripts/checks/director_fairness.gd` runs each profile for 300 s with 5 m leash and full heals below 15% HP. The Boost baseline for seeds 11–15 averaged 17.8 / 24.3 / 30.0 kills per minute and 7.6 / 7.2 / 6.6 refills of HP for weak / expected / strong. One new seed-11 run fell from 337 to 283 total kills. Check all seeds and keep this sample visible when judging the final tune.

## 2 • Read local danger

The standing calculation now requires at least four living enemies within 8 m before a slow kill rate can grant assistance. Low HP still works independently. A single actor pass counts the 3 m and 8 m bands and checks attack state. A rotating sample of up to 32 projectiles every six ticks examines the next 24 ticks for a near pass. One committed attack and one plausible projectile can each make a wall query per sample. No new damage or invulnerability rules.

| Signal | Step 2 tuning during Build-up, before the final pass |
| --- | --- |
| First close enemy, hit and close kill | Same gains as Boost |
| Extra bodies in 3 m | Up to an extra sixth of the base close rate with four or more |
| Approaching hostile shot or committed attack | +4 once per 30 ticks shared between them |
| Actual hostile hit avoided by dash immunity | +10 once per 45 ticks |
| Kill outside 3 m through 16 m while already threatened | +2 once per 30 ticks. This cannot extend combat by itself |
| All secondary signals | 45 points total until the next Quiet ends. Included in saves and hashes |

The first full five-seed pass after step 1 gave 16.0 / 21.2 / 28.6 kills per minute. A 75-point limit and shorter 600-to-400 return over three seconds gave 14.6 / 22.4 / 26.6. Both reduced throughput. Reduce the extra signals, ease from 560 to 400 over at most **two** seconds, cancel the taper on a clear and keep 480 as the floor only for a crowded live surge. Keep the original curve and thresholds.

The default scripted check uses SaveLab, which omits the regional critter. Added an opt-in `campaign=1` path using FloorPlan, plus observed HP loss, death, surge count and five-second return counts. Test the identical script on a clean export of the base commit and the candidate. A 100-second smoke test observed a surge in the actual floor builder.

- The six focused GUT scripts including damage and world snapshots passed 71/71 (7,589 assertions). An initial migration fixture had tried to apply an old save to a stepped world containing dynamic doors. Rebuilt the same floor as Continue does and retained the strict geometry check. After retuning, the five pacing and damage scripts passed 55/55 (834 assertions).
- Formatting and lint clean for the simulation, tests and probe before numerical retuning. Recheck all touched scripts at handoff.

The retuned ordinary-pack check across all five seeds measured 16.8 / 22.0 / 28.2 kills per minute with 7.2 / 6.8 / 6.2 emergency heals. Each profile was within 10% of its baseline for kills per minute. A separate campaign baseline using the same game sources as main and the instrumented check observed 24 surges across its 15 runs.

## 3 • Local composition and geometry

When a pack is due on a floor with both curve and intensity, gather living enemies in the current room within 12 m. A doorway uses the radius alone. Favor complementary roles, including Needle beside Stone Thrower and Swarmer beside Kiln Beetle. Suppress excessive control, support or repeated firing lanes without banning any row. Apply the saturation multiplier to existing partner chances. The floor still decides unlocks, fixed and rolled sizes, ramp, scaling, elite escorts and cap slack.

- Choose from up to six legal anchors starting at the original map draw. Keep the centre of the widest gap when there are at least four occupied directions and another sampled option. Moving players can face an occasional interception in Build-up. At Peak the preference leans toward reinforcing a live group. A separate stream named for the floor tick leaves the shared streams alone.
- Attempt one oriented line, wedge, file or loose shape. A blocked pattern falls back to the original rings. If the selected point still fits fewer members, retain the original point when it fits more. No steering changes. Partners use the full safe distance and check occupied slots. The far-side placement tests at most two final positions for clearance.
- Formatting and lint clean. 93/93 pack, pairing, spawning, curve, biome, enemy and surge tests passed. The first wraparound fixture had two equally central directions. The three-sector version checks a unique centre. Elite and broader integration checks follow below.

The expanded set with elite rooms and elite encounters passed 120/120 tests (26,863 assertions), including placement on 200 seeds per floor. The stage 3 campaign retained all 24 surges. The scripted heroes averaged 33.49 kills per minute against 34.49 on Boost, and about 8% less HP loss.

## 4 • Regional tendencies

Each biome owns six positive weights totaling 100. Mixed gets 30 in all eight regions. The first eligible pack draws the initial preference. At each Quiet exit a new weighted draw cuts the previous non-Mixed weight to one third, with a minimum of one. A pack has a 333 per mille chance of using a non-Mixed preference. The direction bonus only follows a compatible enemy. A higher regional weight never unlocks a row or overrules crowd saturation. The preference is part of the save and hash. Earlier runs begin with no preference and draw on their first legal pack.

- All 79 regional, content and pacing tests passed (2,145 assertions). The matrix cycles through the eight actual regions, the five campaign depths and Blade, Gun, Summoner and Engineer. It verifies phase-gated rosters and cap slack in game-built worlds, and checks draws with different boss IDs. The scripted combat comparisons use Blade only.
- 13/13 architecture and golden replay tests passed (31,619 assertions). 30/30 floor, surge, Lockdown, post-boss, save, older unsupported payload, threaded floor plan and Trials director tests passed (11,874 assertions). The obsolete version-3 payload fixture printed its expected rejection warnings.
- All 26 edited scripts passed formatting and lint. The first complete campaign pass retained 24 surges and 34.17 kills per minute but reduced HP loss from 679.5 to 612.9 per profile on average. Investigate approach timing before handoff.


## Final tuning and compatibility

The first five campaign seeds exposed a difficulty risk. Favoring timely approaches alone brought the count back up, yet HP lost stayed about 8% lower. An incoming attack could protect up to 120 points by restarting the two-second drain delay. Only damage and close enemies now restart it. All secondary signals together are limited to 30 points per rise. The regression places a shot on a player already draining intensity and checks the exact result. Signals from direct contact, a hit or dash immunity skip the incoming-attack bonus on that tick.

The spawner reuses the tick's alive count, including arrivals from a simultaneous surge. A tactical draw favors an approach within 12 m over one beyond 20 m. A line or loose group can extend toward the interior along a wall. Strong standing over a full recent-kill window bypasses the crowded return. A missing custom region leaves regional bias disabled.

The F10 Tools page shows the current optional mix, spent secondary allowance and remaining refill time. It uses the read-only facade and stays off the regular HUD. The probes cover all eight opening biomes, including two Night Rocks starts with different bosses and preferences.


## Handoff on 25 December 2026

- [Commands and output](evidence/CHECKS.md) cover 198/198 simulation, content, architecture and replay cases, 71/71 application, developer panel and end-to-end cases and 57/57 reserved mode and region cases. There are **306 distinct tests** after accounting for the 20 repeated intensity cases. One existing float/integer assertion warning in the editor tests. All 29 edited scripts passed formatting and lint.
- [Paired combat](evidence/CAMPAIGN_CHECK.md) covers 30 campaign and 30 ordinary-only runs on each version. The campaign bot went from 33.78 to 35.57 kills per minute with 3.6% less HP lost and all 42 surge cues. Average population was lower, particularly at the end of Quiet. The ordinary-only 1× case lost 11.7% less HP. Check both the easier and the higher-pressure seed in [the guide](PLAYTEST.md).
- Four fresh 0.14.1 saves taken six members into a surge restored to their original hashes. The 80 subsequent comparison points matched between independent continuations.
- Local source only. The game version, Boost preset, matching native DLLs, launcher, exports and release evidence stay on their existing versions. A new clone needs the usual local Boost extension and Godot import. Full CI, release builds, frame measurements and a human playtest were outside these checks. No change to boss selection, combat stats or AI steering.
- Next decision for the owner is whether the recovery and approach angles feel right in motion. Check continuing a real run, a ranged build and a late crowded floor before accepting the tuning. No balance value has been claimed as a final release target.
