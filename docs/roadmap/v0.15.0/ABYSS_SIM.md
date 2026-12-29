# Heart of the Abyss simulation

The [encounter brief](ABYSS.md) describes the player experience. These are the rules that the game, Continue and the presentation use. One simulation tick is 1/60 s. Combat clocks pause during modal choices.

## Entry and rewards

The purple gate still requires the dais and still grants one Deep route. The Void definition names `heart_of_the_abyss` as its guardian. A newly generated Void floor always takes that guardian, including Floor 5. All other floors keep their prior selection. Defeating the Heart leaves the usual legendary altar, the exit choice and the separate final arena available.

The stationary actor has 2,120 base HP, a 1.55 m hit radius and one uninterrupted health bar. The encounter uses the center of the boss room. The player can enter from any side and walk into melee range. The 13 m circular limit applies once the hero is inside and lifts after victory. A Summoner lure can influence aim. It cannot seal the room or replace the hero in escape checks.

The first fatal blow records the clear and releases `gun_void` from the run’s locked cards. Existing portal entitlement survives migration. The old unlock flag still grants access even when the profile has not seen the new encounter. Crossing a purple gate alone grants nothing permanent on a new profile. In an untweaked run, Continue can restore a win before the gift and consume its pending notice exactly once. A repeat clear uses the short ending.

| Ending | Collapse starts | Burst | Gift | Exit and altar |
|---|---:|---:|---:|---:|
| First clear | 0 | 108 | 156 | 180 |
| Repeat | 0 | 45 | 65 | 75 |

The zero-HP actor stays visible through the effect. Interact can finish it after tick 15. Skipping still emits any pending burst and gift before cleanup. The Heart has no ordinary stagger or theft window. Core views therefore omit the generic gem. The seeded deck draw remains unchanged.

## Shell and anchors

At 70% and 35%, the common damage writer clamps overkill, enters Consumption synchronously and rejects further impacts on the same tick. This covers projectiles, direct damage, delayed hits, damage sharing, automatic attacks, status ticks and the developer panel’s Kill Boss action. A blocked attack earns no damage, hit proc, crit roll or kill. Nearby shots bend inward. Absorption gives a spatial response up to once per four ticks. Existing enemy fire, pending launches, wells and damaging trails are neutralized before traversal. The hero can only take the deadline hit during Consumption.

- Four crystals lie on the world axes 9 m from center. A swept dash or actual Blink segment releases one distinct crystal on contact with a 1.15 m radius plus the hero radius. A build with no dash can press Dash toward an adjacent crystal within a 0.65 m reach. This interaction gives no movement, invulnerability, dash procs or break from gravity.
- The first event requires any two, the next any three. Contact counts immediately. Detached crystals take 45 ticks to accelerate to the center. The timer stops once the last delivery is committed, including on the last permitted tick. Only the arrival gives an eruption. Central attraction falls from 16% to 6% of walking speed as crystals arrive. A real dash or Blink interrupts attraction for 18 ticks.
- At event start and after each successful contact, reduce outstanding dash cooldown to at most 150 ticks. Keep shorter charges and keep the last refund through rupture. A complete miss pays the normal cooldown.
- The deadline uses the nearest available crystal, a quarter-circle chord between neighbors, radius clearance and 70% of the slower of current and base walking speed. Reserve one full missed cooldown, 60 extra ticks and the dash durations. Walking and recharging can overlap. A retry allows a diameter and room around the body when the remaining anchors may be opposite.
- The first timeout of the encounter costs 18% of max HP. Later failures cost 36%. Each is capped at max HP minus one. A hero at low current HP can still die. A retry preserves prior breaks and flights. Success gives 300 ticks at 150% incoming damage with the next threshold still enforced.

## Scheduling and counterplay

`data/bosses/heart_of_the_abyss.tres` supplies six ordered slots, authored windows, movement values, damage, causes and attack order. `AbyssBattle` owns the timeline. `AbyssAttacks` proposes the exact scheduled trajectories exposed to the renderer. The empty-arena fallback is a 12-tick delay before retrying. No random stream advances when a proposal is rejected.

| Pattern | Opening tell | Gameplay |
|---|---:|---|
| Cosmic Pulse | 63 ticks | 14, 16 or 18 orbs at 4.1 m/s with three gaps. Later waves offset and stagger by 39 ticks. |
| Gravitational Wells | 90 ticks | One, then two, then three 12-second wells. A 3.5 m pull zone surrounds a 0.8 m damage core. All pull together stays within 30% of base walk speed. |
| Oblivion Ray | 90 + 48 + 30 ticks | Charge, track, then lock. Two seconds of beam with at least 39 ticks between hits. Intersected well cores collapse. The first beam holds its line, then sweeps about 15° and 30° with another 5° on later loops. Recovery lasts 150 ticks. |
| Orbital Barrage | 75 ticks | Three visible launches per group. Later groups alternate sides and start 42 ticks apart. |
| Accretion Disk | 72 ticks | Starts after the first rupture. Three arms continue in one direction, advancing about 14° per 24 ticks. |

`AbyssSafety` projects walking at 60 Hz with a quantized stick held for six ticks per decision. Paths account for movement acceleration, the player radius, body and rim, walls and props, pull, active wells, scheduled projectiles and the beam’s swept sector. Spiral witnesses can match the wave’s rotation at reduced stick deflection. A failed proposal rolls back provisional wells and launches. A beam is checked again after tracking, against its actual locked direction. No new pattern begins over lingering hostile shots. The beam can cut through wells, while other projectile patterns can only overlap a single well with a verified escape.

## Save and display contracts

Only a floor with this guardian creates `BossFightStore.abyss`. Its snapshot and hash include the attack and escalation order, actual launch rows, well births, lock and sweep, remaining time, first-failure allowance, recharge credit, flight starts, masks, closing age and pending milestone tick. Entering the arena, taking a crystal, receiving it, failing, rupturing, winning and granting the gift all checkpoint progress. Closing the game in the sealed arena or victory saves the precise current tick. The room-entry behavior on other floors remains unchanged.

`WorldReader.abyss()` returns detached state in simulation metres, 60 Hz ticks and 1/4096 turns. It is empty away from this encounter. On approach it supplies geometry even before the actor rises. `anchors` follows +X, +Y, −X, −Y. Bit i in `broken` means crystal i is in flight or consumed. Bit i in `consumed` means it arrived. Individual crystal rows carry actual origin, position, age and duration. `wells`, `ray` and `launches` come directly from the live proposal. `deadline_live` turns off at final contact. `retry_remaining` is a two-second hint after the last miss. `abyss_sound()` supplies the eleven scalar values the audio director needs without reconstructing geometry.

The event stream uses `STATUS_APPLY` and a stable effect ID. The actor is the source. Positions are actual contacts or the center where appropriate.

| IDs | Meaning of amount |
|---|---|
| `abyss_rise`, `abyss_well`, `abyss_absorb` | Spatial cue. Absorption is throttled to one per four ticks. |
| `abyss_charge`, `abyss_lock`, `abyss_fire` | Attack slot in the authored array, counted from zero |
| `abyss_consume`, `abyss_countdown`, `abyss_timeout` | Required crystals, whole seconds, intended HP loss |
| `abyss_anchor`, `abyss_core`, `abyss_rupture` | Anchor index, arriving core index, number of ruptures |
| `abyss_victory`, `abyss_gift`, `abyss_burst` | First-clear flag for victory and gift. Burst has no payload. |

A pre-Heart Void Continue keeps its previous guardian, room and collision geometry for the interrupted floor. A fresh crossing uses the new guardian. Older final arena table indices are rebound by kind so the appended guardian cannot replace any stage. The free debug summon skips the Heart. Kill Boss on the actual encounter still stops at both thresholds. Only the run's actual Void guardian can grant access. The standalone Playground has no campaign profile. It can place a complete arena inside an open room and can remove a Heart without leaving its state active.

## Seed 42 and Continue evidence

The first fresh rehearsal fell at a Foundry floor hazard on Floor 3 after earning the dais. The next pilot recognized the same visible floor warning on its very first encounter. An empty-profile Gun run on Godot 4.8 then followed ordinary legal controls, including purchases, gate selection, both events and victory. The pilot held movement decisions for six ticks and spaced action taps by at least nine. No floor HP guard, forced items, reroll overrides or kill command were used.

| Record | Result |
|---|---|
| Regular route | Red Canyon to Wispwood to Ruins, then purple at input tick 61,682 |
| Void arrival | Floor 4, world seed 606110826, HP 203/203, Gun Void locked |
| Approach | 17 of 18 rooms entered, hero 239/239, boss 10,862 HP |
| First Consumption | 7,603 HP. 952 ticks offered. Contacts at floor ticks 13,175 and 13,327. Rupture at 13,372. |
| Second Consumption | 3,801 HP. 1,211 ticks offered. Contacts at 14,467, 14,623 and 14,779. Rupture at 14,824. |
| End | Defeat at 15,481, burst at 15,589, gift at 15,637, altar and exits at 15,661. No failed deadlines or HP loss in the fight. |
| Entire campaign to that point | 77,343 input ticks, 72,029 live ticks or 20:00.48, one first-clear unlock |
| Three blank-profile Continue starts | 08 approach, 09 first Consumption and 10 exposed disk at ticks 12,164, 13,143 and 15,124. All 6,552 replayed frames together ended at the same original hash, 239 HP, one toast and one legendary altar. |

The initial beam fired for 11 ticks before the first threshold. The next attempt reached targeting. The last beam fired for 26 ticks before defeat.

A second control recording held fire from tick 15,287. After aim locked the pilot walked against the direction of rotation. The full 120-tick sweep ran from 15,455 through 15,574. During emission the hero walked 8.75 m without any ability input, dash or invulnerability. The shortest measured edge clearance was 2.26 m, including the hero radius and beam width. At least 399 dash cooldown ticks remained. Fire resumed at 15,575, defeat followed at 15,765 and the altar opened at 15,945. Three independent Continue runs from 08, 09 and 10 reproduced the same 239 HP ending and a single unlock across 7,404 replayed frames. The unedited and alternate streams are both retained.

The earlier 02 checkpoint still offers both gates. The 117-tick blue choice enters Starfall. The 113-tick purple choice now creates the replacement 03 at tick zero of Loop 2 Floor 4. Both arrive at 439 HP without prematurely opening the form. In the new 03, all six native enemies are eligible over the floor curve. Stalker and Ray appeared in the first 540 recorded ticks. A separately reconstructed Continue matched every sampled second and the terminal state. The original internal 03 loaded with its Tidecaller intact. Its post-replay hash changed when the expanded native pool supplied Ray instead of Sentry. Two cold restorations agreed, and restoring only the older three-kind pool in a disposable diagnostic reproduced the old endpoint exactly. No exception was added to the game.

All 12 older 0.14.1 archives from delivered and rebuilt Godot 4.7 and 4.8 runs preserved HP, loadout, stats and spells at tick 240. A synthetic migration test then added six passive powers and three spells. A fresh save, reload and independent simulation matched through tick 660.

Private controls, original compressed checkpoints, replay evidence and SHA-256 values live in `D:/zerodepth/v015-work/progression/endurance/encounters/Heart42B`. Only the independent `run.save` files belong in sample launches. Separate blank profiles protect the user's own progress. These checks cover gameplay and Continue. The rendered player, language, clarity and sound checks are separate.

## Regression coverage

- The path search found a legal walk for all 336 authored proposals over Loops 1 and 5, all three attack orders, four angles and distances of 1.92, 6.0 and 12.55 m. The Loop 5 controller then walked all 28 real casts at 1.92 and 6.5 m. No damage or dash was required. A double-speed build also followed reduced-stick paths through Pulse, Disk and Ray.
- Gun, Blade, Summoner and Engineer started with a spent dash, waited for the credit and deliberately missed one full dash. Its cooldown remained above the 150-tick credit cap. Each made the last first-event contact with 103 ticks left and ruptured at 958 ticks. They made the second with 746 ticks left and ruptured at 466 ticks. A Rooted Blade used five adjacent presses, spending no dash and gaining no invulnerability. A temporary Brittle stun adds only its outstanding ticks to the deadline.
- A separate Loop 5 test gave all four heroes the longest 618-tick recharge from Storm affinity and all six current curses that permit dashing. It started with 12 ticks of stun and 72 of heat stall. Each complete missed dash still left 115 ticks at the second contact, with rupture after 976 ticks. Adding Rooted as the seventh curse produced a three-contact traversal with 893 ticks left and rupture at 394 ticks. No hero lost HP. The first and last effects-gallery previews also begin in the correct shell and attack state.
- Automated checks also cover the lure, Blink, the final crystal in flight, both timeout penalties, lethal retries, direct hits, status ticks, spell and summon contacts, a mid-flight close, a saved victory before and after the gift, repeat grants, the Floor 5 decision and the separate final arena.
