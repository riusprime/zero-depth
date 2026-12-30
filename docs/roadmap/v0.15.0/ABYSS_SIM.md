# Heart of the Abyss simulation

The [encounter brief](ABYSS.md) describes the player experience. These are the rules that the game, Continue and the presentation use. One simulation tick is 1/60 s. Combat clocks pause during modal choices.

## Entry and rewards

The purple gate still requires the dais and still grants one Deep route. The Void definition names `heart_of_the_abyss` as its guardian. A newly generated Void floor always takes that guardian, including Floor 5. All other floors keep their prior selection. Defeating the Heart leaves the usual legendary altar, the exit choice and the separate final arena available.

The stationary actor has 2,120 base HP, a 2.45 m hit radius and one uninterrupted health bar. Its handcrafted 44 m × 44 m court faces the approaching hero. Entry is from the south (negative simulation Y), with the exit to the north. The arena locks at an 18 m radius once the hero is inside and reopens after victory. A Summoner lure can influence aim. It cannot seal the room or replace the hero in escape checks.

The original Gun can shoot the body from an obelisk at 12.5 m. Moving closer is necessary at the outer rim. Blade can land a melee strike at 3.1 m from the center. Automatic spells measure distance to the near surface of this enlarged body. That gives Rune Beetle and Fault Line effective limits of 14.45 and 15.45 m from the center. Second Hand can arm from the entire playable ring. Other enemies and the earlier 13 m Heart still use the original center calculation.

The first fatal blow records the clear and releases `gun_void` from the run’s locked cards. Existing portal entitlement survives migration. The old unlock flag still grants access even when the profile has not seen the new encounter. Crossing a purple gate alone grants nothing permanent on a new profile. In an untweaked run, Continue can restore a win before the gift and consume its pending notice exactly once. A repeat clear uses the short ending.

| Ending | Collapse starts | Burst | Gift | Exit and altar |
|---|---:|---:|---:|---:|
| First clear | 0 | 108 | 156 | 180 |
| Repeat | 0 | 45 | 65 | 75 |

The zero-HP actor stays visible through the effect. Interact can finish it after tick 15. Skipping still emits any pending burst and gift before cleanup. The Heart has no ordinary stagger or theft window. Core views therefore omit the generic gem. The seeded deck draw remains unchanged.

## Shell and anchors

On new visits, only a successful core release opens the Heart. The common damage writer rejects all other impacts, including projectiles, direct damage, delayed hits, damage sharing, automatic attacks, status ticks and the developer panel’s Kill Boss action. A blocked attack earns no damage, hit proc, crit roll or kill. Nearby shots bend inward. Absorption gives a spatial response up to once per four ticks.

1. `AbyssBattle` sequences Pulse, Wells and Ray on the first cycle. Starting on the second it uses Wells, Barrage, Ray and Spiral. The third and subsequent cycles add Pulse after Wells. Hostile projectiles must expire and wells disperse before the next attack. A failed safety check leaves the cursor on the same pattern.
2. `AbyssSiege` marks one pillar and warns for 186 ticks before the first Stalker emerges. A second emerges from the same rift 54 ticks later. Defeating both, losing the pillar or reaching the wave limit of 570 ticks ends that wave. Remaining attackers retire before a fresh warning starts on the adjacent side. No enemies arrive from another direction. A Continue already in the earlier six-slot defense finishes that defense in its original order, then switches on the next cycle. Stalkers move toward an assigned core, respect slow, freeze and stun, and spend 86 ticks charging each strike. Push them away to interrupt. Two hits shatter a core. Reachable enemies use ordinary actor IDs, damage, movement collision, models and VAT. No wave pays a floor reward.
3. Defend at least two cores for the first opening and three for all later openings. When too few remain, the entrance to the singularity swallows the player over 142 ticks. Damage after a 26-tick hold costs their remaining HP. A qualifying extra life can save them. On success, the remaining hunters, hostile shots, queued launches, wells and damaging trails disappear before traversal. The hero can only take the deadline hit during traversal.

- Four crystals lie on the world axes 12.5 m from center. A swept dash or actual Blink segment releases one distinct crystal on contact with a 1.35 m radius plus the hero radius. A build with no dash can press Dash toward an adjacent crystal within a 0.65 m reach. This interaction gives no movement, invulnerability, dash procs or break from gravity.
- The first event requires any two, the next any three. Contact counts immediately. Detached crystals take 45 ticks to accelerate to the center. The timer stops once the last delivery is committed, including on the last permitted tick. Only the arrival gives an eruption. Central attraction falls from 16% to 6% of walking speed as crystals arrive. A real dash or Blink interrupts attraction for 18 ticks.
- At event start and after each successful contact, reduce outstanding dash cooldown to at most 150 ticks. Keep shorter charges and keep the last refund through rupture. A complete miss pays the normal cooldown.
- The deadline uses the nearest available crystal, a quarter-circle chord between neighbors, radius clearance and 70% of the slower of current and base walking speed. Reserve one full missed cooldown, 60 extra ticks and the dash durations. Walking and recharging can overlap. A retry or a shattered core allows a diameter and room around the body when the remaining anchors may be opposite.
- The first timeout of the encounter costs 18% of max HP. Later failures cost 36%. Each is capped at max HP minus one. A hero at low current HP can still die. A retry preserves prior breaks and flights. Success gives 540 ticks at 150% incoming damage with no residual attacks or gravity. The 35% floor ends only the first opening, even on a large delayed hit. On expiry the Heart reassembles for the next cycle with all cores rebuilt and no HP refill.

## Scheduling and counterplay

`data/bosses/heart_of_the_abyss.tres` supplies six ordered slots, authored windows, movement values, damage, causes and the legacy attack order. Pulse and Disk rounds launch at 3 m and travel 15.5 m. Barrage launches at 3.4 to 4.2 m and travels up to 22.5 m. The Ray reaches 18 m. A round never materializes on top of a hero already beside its muzzle. `AbyssBattle` owns the timeline. `AbyssAttacks` proposes the exact scheduled trajectories exposed to the renderer. The empty-arena fallback is a 12-tick delay before retrying. No random stream advances when a proposal is rejected.

| Pattern | Opening tell | Gameplay |
|---|---:|---|
| Cosmic Pulse | 63 ticks | 14, 16 or 18 orbs at 4.1 m/s with three gaps. Later waves offset and stagger by 39 ticks. |
| Gravitational Wells | 90 ticks | One, then two, then three wells. Fresh visits disperse them after 150 active ticks. A 3.5 m pull zone surrounds a 0.8 m damage core. All pull together stays within 30% of base walk speed. |
| Oblivion Ray | 90 + 48 + 30 ticks | Charge, track, then lock. Two seconds of beam with at least 39 ticks between hits. Intersected well cores collapse. The first beam holds its line, then sweeps about 15° and 30° with another 5° on later loops. Recovery lasts 150 ticks. |
| Orbital Barrage | 75 ticks | Three visible launches per group. Later groups alternate sides and start 42 ticks apart. |
| Accretion Disk | 72 ticks | Starts after the first rupture. Three arms continue in one direction, advancing about 14° per 24 ticks. |

`AbyssSafety` projects walking at 60 Hz with a quantized stick held for six ticks per decision. Paths account for movement acceleration, the player radius, body and rim, walls and props, pull, active wells, scheduled projectiles and the beam’s swept sector. Spiral witnesses can match the wave’s rotation at reduced stick deflection. A failed proposal rolls back provisional wells and launches. A beam is checked again after tracking, against its actual locked direction. No new pattern begins over lingering hostile shots. The earlier director allows the beam to cut through wells. Fresh visits separate every pattern.

## Save and display contracts

The cycle number, substate, cracked and shattered masks, stable invader IDs and starting point of the final pull are serialized and hashed. The reader exposes the two extra states as `defense` and `collapse`. Checkpoints include defense entry, arrivals, strikes, collapse and pillar rebuilding. Older snapshots lacking `cycle` resume the previous 70% and 35% threshold encounter with their original hashes and 300-tick openings.

Only a floor with this guardian creates `BossFightStore.abyss`. Its snapshot and hash include the attack and escalation order, actual launch rows, well births, lock and sweep, remaining time, first-failure allowance, recharge credit, flight starts, masks, closing age and pending milestone tick. Entering the arena, taking a crystal, receiving it, failing, rupturing, winning and granting the gift all checkpoint progress. Closing the game in the sealed arena or victory saves the precise current tick. The room-entry behavior on other floors remains unchanged.

`WorldReader.abyss()` returns detached state in simulation metres, 60 Hz ticks and 1/4096 turns. It is empty away from this encounter. On approach it supplies geometry even before the actor rises. `anchors` follows +X, +Y, −X, −Y. Bit i in `broken` means crystal i is in flight or consumed. Bit i in `consumed` means it arrived. Individual crystal rows carry actual origin, position, age and duration. `wells`, `ray` and `launches` come directly from the live proposal. `deadline_live` turns off at final contact. `retry_remaining` is a two-second hint after the last miss. `abyss_sound()` supplies the twelve scalar values the audio director needs without reconstructing geometry.

The event stream uses `STATUS_APPLY` and a stable effect ID. The actor is the source. Positions are actual contacts or the center where appropriate.

| IDs | Meaning of amount |
|---|---|
| `abyss_rise`, `abyss_well`, `abyss_absorb` | Spatial cue. Absorption is throttled to one per four ticks. |
| `abyss_charge`, `abyss_lock`, `abyss_fire` | Attack slot in the authored array, counted from zero |
| `abyss_consume`, `abyss_countdown`, `abyss_timeout` | Required crystals, whole seconds, intended HP loss |
| `abyss_anchor`, `abyss_core`, `abyss_rupture` | Anchor index, arriving core index, number of ruptures |
| `abyss_rift`, `abyss_threat`, `abyss_crack`, `abyss_shatter` | Arrival warning, attack warning and core damage |
| `abyss_doom`, `abyss_swallow`, `abyss_reform` | Collapse starts, hero crosses the horizon, next cycle starts |
| `abyss_victory`, `abyss_gift`, `abyss_burst` | First-clear flag for victory and gift. Burst has no payload. |

A pre-Heart Void Continue keeps its previous guardian, room and collision geometry for the interrupted floor. The earlier Heart prototype saves a 13 m arena radius even before the guardian rises. Continue checks that radius before building the floor. It reconstructs the original room generator, 1.55 m body, 9 m anchor ring, 1.15 m contact and shorter projectile paths on that world's private compiled tables. No shared definition or next floor is resized. A fresh crossing uses the 18 m arena. Older final arena table indices are rebound by kind so the appended guardian cannot replace any stage. The free debug summon skips the Heart. Kill Boss cannot bypass a sealed shell. Only the run's actual Void guardian can grant access. The standalone Playground has no campaign profile. It can place a complete arena inside an open room and can remove a Heart without leaving its state active.

## Core defense validation

Use `tests/unit/sim/test_abyss_siege.gd` for sim coverage and `scripts/shots/heart_cycle.gd` for gameplay-camera rehearsal. The driver accepts `-- void <output-folder> normal --boost-graphics`. Substitute `low` or `calm` for the effects presets. Add `--loss` for the collapse, `--movie` for continuous frames and `--es` for Spanish. Keep the output and isolated test profiles on D:. The driver stages damage and dash positions and skips directly to defense. Results from the prior encounter below only cover legacy behavior.

## Seed 42 and Continue evidence from the original encounter

This section records the December 29 threshold fight preserved for Continue. It does not measure the repeating defense encounter.

The first fresh rehearsal fell at a Foundry floor hazard on Floor 3 after earning the dais. The next pilot recognized the same visible floor warning on its very first encounter. An empty-profile Gun campaign on Godot 4.8 then used standard controls, purchases, gate selection, both anchor events and victory. The pilot held movement decisions for six ticks and spaced action taps by at least nine. No floor HP guard, forced items, reroll overrides or kill command were used.

The following evidence comes from the fixed 44 m court with an 18 m combat radius. All times in the fight are simulation ticks on Floor 4. The primary and alternate recordings begin with identical gameplay.

| Record | Result |
|---|---|
| Route | Red Canyon to Wispwood to Ruins, then purple at input tick 61,682 |
| Void arrival | Floor 4, world seed 606110826, HP 203/203, Gun Void locked |
| Approach | 17 of 18 rooms entered, hero 239/239, boss 10,027 HP |
| First Consumption | 7,018 HP. 1,086 ticks offered. Contacts at 13,531 and 13,708. Rupture at 13,753. |
| Second Consumption | 3,509 HP. 1,338 ticks offered. Contacts at 14,465, 14,626 and 14,782. Rupture at 14,827. |
| End | Defeat at 15,478, burst at 15,586, gift at 15,634, altar and exits at 15,658. No failed deadlines or HP loss in the fight. |
| Entire campaign to that point | 77,340 input ticks, 72,026 live ticks or 20:00.43, one first-clear unlock |
| Three blank-profile Continue starts | 08 approach, 09 first Consumption and 10 exposed disk at ticks 12,632, 13,377 and 15,127. All 5,838 replayed frames together ended at the same original hash, 239 HP, one toast and one legendary altar. |

The primary beam emitted for 20 ticks before the fatal shot. A second control recording ceased fire at 15,290. After aim locked the pilot walked against the direction of rotation. The full 120-tick sweep ran from 15,458 through 15,577. During emission the hero walked 7.89 m without ability input, dash or invulnerability. The shortest measured edge clearance was 2.25 m, including the hero radius and beam width. At least 402 dash cooldown ticks remained. Fire resumed at 15,578, defeat followed at 15,763 and the altar opened at 15,943. Three independent Continue runs from 08, 09 and 10 reproduced the same 239 HP ending and a single unlock across 6,693 replayed frames.

The earlier 02 checkpoint still offers both gates. The 117-tick blue choice enters Starfall. The 113-tick purple choice creates 03 at tick zero of Loop 2 Floor 4. Both arrive at 439 HP without prematurely opening the form. In the replacement 03 all six native enemies are eligible over the floor curve. Stalker and Ray appeared in the first 540 recorded ticks. A separately reconstructed Continue matched every sampled second and the terminal state. The original internal 03 loaded with its Tidecaller intact. Its post-replay hash changed when the expanded native pool supplied Ray instead of Sentry. Two cold restorations agreed, and restoring only the older three-kind pool in a disposable diagnostic reproduced the old endpoint exactly. No exception was added to the game.

All 11 earlier launch scenarios passed, including leaving the forge unused, both gate choices and first-final Loop entitlement on a blank profile. The 12 older 0.14.1 archives from delivered and rebuilt Godot 4.7 and 4.8 runs preserved HP, loadout, stats and spells at tick 240. A synthetic migration test then added six passive powers and three spells. A fresh save, reload and independent simulation matched through tick 660.

The prior 13 m prototype is separate under `Heart42B`. Its standard recording defeated the Heart at 15,481 and opened the exit at 15,661. The older 120-tick beam control opened it at 15,945. After the enlargement all three former standard checkpoints still reproduced their original gameplay hash over 6,552 replayed frames with the 13 m court. Parallel table tests also ensure restoring that court cannot mutate the 18 m defaults in the same process.

Private controls, compressed checkpoints, replay evidence and SHA-256 values live in `D:/zerodepth/v015-work/progression/endurance/encounters/HeartLargeA`. Only the ten independent `verified/Starts/01` to `10` run saves belong in sample launches. Separate blank profiles protect the user's own progress. These checks cover gameplay and Continue. The rendered player, language, clarity and sound checks are separate.

## Regression coverage

On 29 December 2026 the private Godot 4.8 headless run passed **96 tests with 34,243 assertions** across ten scripts in 95.845 s. The log is `D:/zerodepth/v015-work/logs/region-heart-large-clean-gut.log`. The [seed 42 endurance run](ENDURANCE.md) used the same 18 m fight and continued through Loop 4. The independent replay and the HUD scene matched all 41 Heart state changes. The first 77,340 controls through the unskipped first-clear reward matched the empty-profile campaign. The hero finished the encounter at 239/239 HP. The full scene reached the Hall following defeat in the separate Hollow Arena.

- Each of Pulse, Disk, Barrage and Ray hit an idle player in its advertised lane at 17.55 m. The player took zero damage before the tell ended. A player already standing on the first launch point of each orb pattern received a gap at release. The other orbs still launched.
- The path search found a legal walk for all 336 authored proposals over Loops 1 and 5, all three attack orders, four angles and distances of 2.82, 8.5 and 17.55 m. The Loop 5 controller then walked all 42 real casts at those three distances without damage or a dash. A double-speed build also followed reduced-stick paths through Pulse, Disk and Ray.
- Gun, Blade, Summoner and Engineer started with a spent dash, waited for the credit and deliberately missed one full dash. Its cooldown remained above the 150-tick credit cap. Each made the last first-event contact with 148 ticks left and ruptured at 984 ticks. They made the second with 850 ticks left and ruptured at 504 ticks. A Rooted Blade used five adjacent presses, spending no dash and gaining no invulnerability. A temporary Brittle stun adds only its outstanding ticks to the deadline.
- Real Gun and Blade contacts landed from an anchor and beside the body. Automatic spell tests at 3 cm inside and outside nominal surface reach checked target selection, actual cast delivery, a replayed Second Hand mark and the original center limits. Incoming hits from all four kits, automatic spells and delayed marks were absorbed during Consumption.
- Other checks cover the lure, Blink, the final crystal in flight, both timeout penalties, lethal retries, direct hits, status ticks, a mid-flight close, a saved victory before and after the gift, repeat grants, the Floor 5 decision and the separate final arena. The first and last effects-gallery previews begin in the correct shell and attack state.

### Longest recharge and acquired curses

A separate 32-world movement diagnostic used Storm affinity's 618-tick recharge and 72 ticks of heat stall. Every phase started six metres east of center, approximately so for the second after walking back during rupture. The pilot deliberately missed a full dash after each initial refund unless Rooted prohibited dashing. All 64 traversals completed without a timeout or HP loss. The 54 actual misses retained the full cooldown. The remaining 10 traversals used only movement and adjacent presses.

| Setup | Heroes and loops | Two anchors, ticks left / rupture | Three anchors, ticks left / rupture |
|---|---|---:|---:|
| Uncursed, Blood Price, Fevered, Glass Heart, Heavy Hands or Tunnel Vision individually | Gun, 5 | 148 / 1,002 | 253 / 1,164 |
| Brittle individually, including 12 ticks of stun | Gun, 5 | 185 / 977 | 297 / 1,132 |
| Rooted individually | Gun, 5 | 792 / 358 | 885 / 532 |
| All six curses that permit dashing | Four heroes, 2, 3, 5, 10 and 16 | 185 / 977 | 297 / 1,132 |
| All seven curses including Rooted | Four heroes, 5 | 828 / 334 | 957 / 472 |

The first number is the time left when the last crystal broke. The second is elapsed time until it arrived and exposed the body. The private probe and raw record are in `endurance/heartPilot1/late_travel.gd` and `endurance/LargeMatrixA.jsonl`.
