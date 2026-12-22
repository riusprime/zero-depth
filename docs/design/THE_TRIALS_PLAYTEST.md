# The Trials · Playtest notes

22 December 2026 · [How to play](THE_TRIALS.md#how-to-play) · [Design decisions](THE_TRIALS_PHASE_30.md) · [Local launcher](../../Play-The-Trials.cmd)

**The fifth spell locks the loadout for this run.** The starting relic fills slot one. At 4/5, the hand warns you that the next spell completes the set. At 5/5, the school icons disappear. Card three cycles through levels for all five equipped spells. Luck and the Crown shop respect that choice too. Your weapon and Scatter Blast stay available.

## Things to try

1. Walk up to Pilgrim’s Thread. Dash across a Fireball before it lands. Look for three separate blasts. Add Afterburn and lead the next formation down the trails.
2. Select card three. Press Up or Down to preview Ice and Venom. Take or pass on the spell. On a later hand, check that an attribute shows the amount you will get and Luck shows only points.
3. At five spells, take a level and open the pause screen. The upgraded spell should be in the same slot with its new level and bonus. Compare the next five free hands.
4. Save Crowns through phase 6 for the 16-Crown offer or spend earlier. Bonus relics appear as physical altars. A marked enemy can hold you past the bell. An early kill still leaves the rest of the clock.
5. From phase 19 onward, watch a veteran aim across your path. Try cutting inside the warning or turning back. In a crowded fight, check whether you can find the Keeper, the nearest threat and an escape route.

## Scope of the checks

These are scripted checks of local changes against base commit `5d3271f6b39a8b601770f4b3e884ce8fc6066bdb` with Godot `4.7.2.stable.official.ed1daf0bf` on Windows. The hall test starts in the actual game with an isolated profile, follows the pedestal path, sends movement, keyboard, mouse and controller events, and returns to the hall. It advances the clocks and sets up objectives to exercise specific transitions. Continuous runs instead play the simulation from the opening altar using inputs and the actual rewards. Staged graphics, movement comparisons and the spell stress test deliberately set up their own builds. No human verdict on feel or release performance is recorded.

## Draft and spell coverage

The [reward simulation](../../scripts/balance/trials_drafts.gd) follows 128 seeded ledgers for 180 phases each. It inserts known curse rewards independently of encounter scheduling. All reached five spells. No new spell appeared in a full hand or shop. Each five-hand rotation covered every equipped spell. Across the complete sample, all 25 spell candidates, 50 mutations and 14 attribute types appeared. The counts below are selected raw output from `build/rewardkit-drafts.log`.

```text
Trials drafts: 128 seeds × 180 phases = 23040 hands
Free cards 89, spell candidates 25, attribute tiers { 0: 6256, 1: 18704, 2: 11378, 4: 1676 }, peak Luck 88
Five spells: 128 runs, 21390 hands, 7212 shops, 6063 third-card rank picks
```

The [spell stress test](../../scripts/balance/trials_loadouts.gd) equips four additional spells with both mutations, extra shots and Frenzy. Its 93 builds per starter cover each pair of additions, plus focused schools. The sample lasts 18 seconds per build across phases 11, 17, 24 and 29. Each starting relic saw all 25 casts and 50 mutation triggers. In six fights a ready spell was still waiting at the cut. For each of these the script then placed a durable target 1.4 metres away, keeping the real cooldowns, other spells and pending echoes. All six fired within 109 ticks (1.82 seconds). The [range test](../../tests/unit/sim/test_trial_spell_expansion.gd) also checks the fifth slot in isolation. Selected raw output from `build/trials5-retry.log` follows.

```text
thorn_guard checked through combination 93, spells 25
Distinct mutations 50, cross-weapon triggers 4/4
pilgrims_thread checked through combination 186, spells 25
Distinct mutations 50, cross-weapon triggers 4/4
storm_quill checked through combination 279, spells 25
Distinct mutations 50, cross-weapon triggers 4/4
Loadouts 279, early defeats 0, all slots cast 273
Peak zones 37, peak balls 14, sampled live effects 23
Ready spells retried { &"blood_thorns": 4, &"burning_ground": 1, &"static_field": 1 }, longest delay in ticks 109
```

The [projectile comparison](../../scripts/balance/trials_projectiles.gd) starts one invulnerable Keeper four metres from a moving phase 30 Gatekeeper. Each 25-second comparison uses a single attack with zero, one or two bonus shots at 55% power. Compare each attack against itself. The gun has four Haste ranks and the spells have no ranks or mutations. The first shot adds single-target damage and the second can reach a separate enemy. The bonus bolts share a hit limit against one body. Raw results from `build/trials5-projectiles.log` follow.

```text
fireball +0    damage 66    hits 8    gun triggers 0
fireball +1    damage 88    hits 10    gun triggers 0
fireball +2    damage 88    hits 10    gun triggers 0
ice_lances +0    damage 30    hits 2    gun triggers 0
ice_lances +1    damage 46    hits 4    gun triggers 0
ice_lances +2    damage 46    hits 4    gun triggers 0
gun +0    damage 1250    hits 235    gun triggers 292
gun +1    damage 1632    hits 470    gun triggers 292
gun +2    damage 1632    hits 470    gun triggers 292
```

**Sky Strike.** Storm Chain now extends the bolt called by each sixth weapon hit as well as a natural cast. The [interaction test](../../tests/unit/sim/test_trial_spells.gd) checks that the two jumps hit distinct targets, leave the pending echo alone and do not charge another bolt. The extra-shot hit limit remains separate from that effect.

## Movement checks

The [checkpoint comparison](../../scripts/balance/trials_pressure.gd) keeps the build and combat seed fixed, changes formation seeds and starts each fight with full HP. The stationary and 8 m circle players still attack and use Scatter Blast. Only the active player dashes and reacts to attacks. The mobility builds trade three defensive picks for movement and dash recovery.

A first pass found that repeating a circle could beat every sampled phase 30. Starting at phase 19, fighters can cut across sustained movement and marksmen commit to a firing lane when their warning begins. Turning after the warning can evade it. The change keeps phase health, boss damage and concurrent attack limits intact. It leaves the opening and major event phases alone.

| Phases 24 and 30 | Stationary clears | Fixed circle clears | Active clears |
| --- | ---: | ---: | ---: |
| Mobility, before | 2/8 | 6/8 | 8/8 |
| Mobility, after | 0/8 | 2/8 | 8/8 |
| High recovery, before | 7/12 | 10/12 | 12/12 |
| High recovery, after | 5/12 | 11/12 | 12/12 |

The strongest recovery builds still won six of six phase 30 circles. Their mean damage taken rose from 201 to 337. The two mobility circles that survived the combined late sample ended with 17 and 21 HP. These are deliberately selected checkpoints. They measure whether a route works with that build.

For the mobility builds, mean damage while circling went from 224 to 318. The active player went from 179 to 185. For high recovery, two pre-change circle attempts hit the measurement time limit. The `PRESSURE_SUMMARY` lines from `build/trials-pressure-angles4.log` and `build/trials-pressure-angles4mobile.log` give the updated counts.

```text
PRESSURE_SUMMARY {"blade/active":{"dead":0,"timeout":0,"win":6},"blade/circle":{"dead":0,"timeout":0,"win":6},"blade/still":{"dead":4,"timeout":0,"win":2},"gun/active":{"dead":0,"timeout":0,"win":6},"gun/circle":{"dead":1,"timeout":0,"win":5},"gun/still":{"dead":3,"timeout":0,"win":3}}
PRESSURE_SUMMARY {"blade/active":{"dead":0,"timeout":0,"win":4},"blade/circle":{"dead":2,"timeout":0,"win":2},"blade/still":{"dead":4,"timeout":0,"win":0},"gun/active":{"dead":0,"timeout":0,"win":4},"gun/circle":{"dead":4,"timeout":0,"win":0},"gun/still":{"dead":4,"timeout":0,"win":0}}
```

A further 60 phase 24 and 30 checks after the pacing change reproduced all six win totals above. See `build/trials5-paced-sustain.log` and `build/trials5-paced-mobile.log`.

## Continuous runs

The [simulated player](../../scripts/balance/trials_playtest.gd) walks to an altar and takes one of the actual offers each time. It holds a weapon, aims at the nearest enemy and uses Scatter Blast and dash when in range or threatened. It has no information about the next formation. This is a repeatable comparison of play styles. It cannot judge the difficulty for a new player or the time needed to read a choice.

- **Spells first** fills the five slots by selecting one school whenever it can. It then favours mutations over attributes.
- **Early defence** uses the same priorities but takes Mending, Vitality up to at least 40 bonus HP and Armour when possible. This can delay the fifth spell and the next legendary purchase.
- **Storm Quill** starts with early defence and spends free picks on Extra Projectile, Haste, critical hits, Strength and Storm Chain ahead of new spells. A fourth route takes Luck whenever available, even before defence.

A first comparison used four seeds per school and four per Quill route. One of the 20 spells-first attempts and six of the 20 early-defence attempts cleared phase 32. The two Quill routes cleared 0/4 and 2/4. The first 40 attempts used `trials5-rush-final` and `trials5-guard-final`, with the two seed 114 Lightning routes replaced by `trials5-zap-rush` and `trials5-zap-guard` after correcting Storm Chain. These were the only school runs to select that mutation. The Quill samples used `trials5-chain-weapon` and `trials5-chain-luck`.

Two outliers warranted a separate replay.

- On phase 21, the seed 114 Ice build killed the elite in 6.6 seconds. Skipping the next support file left the fight empty for 709 ticks, from 17.47 s to 29.28 s. The next warning can now bring one remaining enemy forward after a quick kill. It still gives the full 0.8 s of warning and stays within the phase budget. A lone final reinforcement splits the time between the last clear and the bell. After the change, the longest empty interval for the same seed and school was 240 ticks (4 s) for both the spells-first and early-defence routes.
- On phase 24, the seed 115 defensive Venom build left the Clockwork Judge with 9,281 of 11,178 HP at the 54 s bell. At 60, 70, 75 and 80 seconds it was over eight metres away. The player healed between hits, won at 149.2 s and ended on 200 HP after recovery. The second replay kept all the same inputs through the bell, then closed to about 3 m to bring Scatter Blast into range. The Judge fell at 105.4 s, cutting overtime from 95.2 s to 51.4 s. Both runs ended at full health. Check whether a human player can tell why getting closer helped. The original logs are `build/trials5-breather.log` and `build/trials5-judge.log`. The second duel is in `build/trials5-judge-close.log`.

### After the pacing change

The same four seeds (113–116) produced 832 phase attempts. Each of the 25 runs that reached phase 17 saw all five events by then. The 61 curses left at least ten complete phases between consecutive interventions. Phase 18 stopped 11 of the 25 runs that got there. All nine phase 30 survivors made it through 32, the test limit. The game continues past that point.

| Approach | Runs | Phases attempted | Reached five spells | Cleared phase 32 |
| --- | ---: | ---: | ---: | ---: |
| Spells first | 20 | 290 | 20 | 2 |
| Early defence | 20 | 359 | 20 | 5 |
| Storm Quill | 4 | 74 | 3 | 0 |
| Storm Quill with Luck | 4 | 109 | 3 | 2 |

Treat these as examples of possible runs. The small Quill samples in particular cannot establish how much Luck helps. Each opening relic appeared on at least one route through phase 32.

Across 784 free hands the attribute slot rolled 547 Common, 108 Rare, 121 Epic and 8 Legendary cards across all 14 attributes. The school previews covered all 25 spells. The routes picked 22 different spells from these previews and equipped all 25 including starters. Of the 524 hands at five spells, 78 had a fourth option. Those hands and the 168 shops at five spells had no new spell, incompatible mutation or replacement. The guaranteed level on card three covered each equipped spell once per complete five-hand cycle.

The four approaches above prioritise other cards after the fifth spell, so a separate run picked the guaranteed level every time. In `build/trials5-paced-levels.log` each of the five school routes used seed 114. Across 49 phases, all 24 level picks increased the correct combat slot by one, with no change in spell order. The Fire, Ice and Bleed routes all entered phase 10 with five level 2 attacks. The Lightning and Venom routes ended in phases 9 and 7 respectively. The Fire route’s first full hand is below. `pick` is zero-based and `tabs` lists new spells available for preview.

```text
HAND {"faces":[["backdraft",3],["spell_damage",0],["furnace_wall",3]],"kind":"draft","luck":0,"phase":5,"pick":2,"preview":-1,"school":0,"seed":114,"start":1,"tabs":[]}
```

**Combat pressure.** The first column of results counts every attempt. The remaining columns describe cleared phases. The director can trim arrivals to respect the live cap, the bell or an early kill. Committed enemies are in windup or active attack. Close time is the mean share of combat with a foe within 5 m. Seconds include overtime and exclude hit stops.

| Phase | Clears | Planned | Arrived | Peak alive | Peak committed | Close time | Seconds |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 48/48 | 14 | 14 | 1–3 | 1–2 | 30% | 30 |
| 6 | 45/48 | 24 | 19–24 | 5–8 | 2 | 65% | 38–51.8 |
| 12 | 25/33 | 32 | 26–32 | 7–11 | 2 | 73% | 44–81.7 |
| 17 | 25/25 | 40 | 28–40 | 9–14 | 2–3 | 80% | 48 |
| 18 | 14/25 | 40 | 30–40 | 8–14 | 3 | 76% | 50–61.7 |
| 24 | 11/12 | 46 | 31–46 | 14–16 | 4 | 62% | 56.7–149.2 |
| 30 | 9/9 | 50 | 45–50 | 10–18 | 3–4 | 85% | 60–75.4 |
| 32 | 9/9 | 50 | 45–50 | 11–18 | 3–4 | 81% | 60 |

For enemies killed on phases 1–3, the median time from arrival to death was 1.8 s for a pursuer and 2.9 s for a warden. On phases 25–30 those medians were 13.0 s and 18.4 s. Swarm enemies still died quickly at 1.1 s. The later sample covers 735 pursuers, 187 wardens and 920 swarm enemies. These times include chasing and missed attacks. Enemies still alive at the bell are excluded. The longest interval with the entire floor empty across the 832 attempts was 5.5 s.

## Visual review

The game uses the same camera as the campaign. The [capture script](../../scripts/shots/trials_court.gd) places spells directly and keeps the Keeper invulnerable to compare the same moments. The [illustration notes](../art/TRIAL_SPELL_ART.md) list the generated PNGs and prompts.

| Effect | What to look for |
| --- | --- |
| Fireball and Meteor | The pack’s `explosion_fire_a/b/c` and `p10l_meteor_land` supply debris. The imported circular particle layer is suppressed. Rising plumes cool into smoke and embers. Persistent damage leaves flames and coals on the ground. |
| Frost and storm | `burst_frost`, `vx2_jav_frost`, the storm pack and `vx2_big_storm` combine with a broken ice surface, crystal ridges and branching ground flashes. |
| Venom and blood | `vx2_big_venom`, `status_poison_bubble`, `fumes_cloud`, `vx8_erupt` and `vx7_bleed_drips` accompany pools, thorn fences, blades and tethers. |
| Hostile attacks | The projected danger area follows the actual strike. A charge lane stays fixed during the warning. An offscreen attacker gets an edge cue. The Keeper’s coat and hood have a visibility pass. |

### Staged frame times

These samples ran sequentially under Godot 4.7.2, Forward+, Vulkan 1.4.357 on an NVIDIA GeForce RTX 3060 at 1600 × 900. Vsync was off. The stage script advanced one simulation step and one view update per rendered frame. It used the real camera and gameplay HUD with seed 113 and an invulnerable Keeper. It granted Fireball, Venom Orb, Blizzard, Sky Strike and Blood Thorns, both mutations on each spell, and two extra shots. Input, audio and alerts usually driven by the physics driver are outside this test.

Each sample measured real elapsed time between successive frames after 300 warmup frames, without saving screenshots. A 60 Hz frame has 16.67 ms available. In the first comparison both scenes ran over that budget on at least half the measured frames. These are offscreen samples for comparison. They do not establish a release frame rate.

Selected raw lines from `build/trials5-fps.log` and `build/trials5-fps-duel.log` follow.

```text
SCENE 29 double_trouble peak 18
FRAME WALL MS n=1450 p50=16.784 p95=25.969 p99=30.011 max=46.019
SCENE 30  peak 15
FRAME WALL MS n=1450 p50=17.132 p95=25.279 p99=30.413 max=88.428
```

On phase 29 a second pair of samples measured the work done each frame. Times can overlap. View sync includes applying the current game state to the 3D world and HUD. Render times come from Godot’s viewport counters. The [capture script](../../scripts/shots/trials_court.gd) reads them only with `perf profile`. Logs are `build/trials5-fps-low.log` and `build/trials5-fps-profile.log`.

| Effect density | Frame p50 / p95 | Input and step p50 | View sync p50 | Viewport CPU p50 | Viewport GPU p50 | Draws p50 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| High | 16.44 / 23.54 ms | 1.30 ms | 4.29 ms | 1.18 ms | 4.81 ms | 456 |
| Low | 14.86 / 21.01 ms | 1.30 ms | 4.09 ms | 0.94 ms | 3.83 ms | 376 |

In the instrumented high-density replay, updating attack forms averaged 0.964 ms per frame and drawing spell particles averaged 0.479 ms. Actor updates inside the world sync averaged 0.823 ms. These are parts of wider timings, so adding them to the viewport totals would double count some work. Selected lines from `build/trials5-fps-marks.log` follow.

```text
MARK sync_all 4.207 ms/frame
MARK vfx.hero.spell_fx.draw_fx 0.479 ms/frame
MARK forms.drawers 2.005 ms/frame
VIEW actors 0.823 ms/frame
VIEW attack_forms 0.964 ms/frame
```

The subsequent presentation changes skip material updates on empty batches and stop preparing sparks when the pool is full. They retire expired casts in place. Compact rows over crowds allocate their text only once they need to show a stack count. A change back to a normal row displays the current number.

The same high-density scenes after those changes produced the following samples in `build/trials5-run29.log` and `build/trials5-run30.log`. Median and p95 were lower in both. The phase 30 maximum stood out again, which called for a separate timed replay. Small differences between runs can also come from other activity on the machine.

```text
SCENE 29 double_trouble peak 18
FRAME WALL MS n=1450 p50=15.593 p95=23.703 p99=27.901 max=39.249
SCENE 30  peak 15
FRAME WALL MS n=1450 p50=15.97 p95=23.084 p99=26.946 max=96.858
```


### The Gatekeeper and the first rockfall

In the phase 30 replay, two long frames occurred at the same combat ticks in successive tests. Tick 600 was the Gatekeeper entering. The later spike was the first Warden rubble patch. The first change prepared the four champion models and both rubble meshes during loading. That addressed the rubble spike. The champions still took time to assemble again. The second change keeps the prepared bodies in the arena, hidden and inactive until called. The reward break after a champion prepares a fresh one for its next rotation. Exiting the scene also frees the unused models.

The trace prints the marked arrival and frames lasting at least 40 ms. These are selected lines from three sequential runs, with the same seed and profiling switches throughout. Each run samples the same 1,450 frames of the fight. This comparison tests two specific spikes. Other hardware and play styles can produce different frame times. At the end, p95 was still above the 16.67 ms target.

```text
build/trials5-gate-trace.out
SLOW OR MARK 600 arrival=true frame=59.321 step=1.244 sync=39.613 actors=28.553
VIEW DELAY 600 actors 28.553
SLOW OR MARK 1262 arrival=false frame=75.378 step=1.008 sync=62.353 actors=0.60799999999995
VIEW DELAY 1262 variant_fx 56.48
SCENE 30  peak 15
FRAME WALL MS n=1450 p50=16.502 p95=24.006 p99=27.825 max=75.378

build/trials5-gate-warm.out
SLOW OR MARK 600 arrival=true frame=56.469 step=1.15 sync=37.51 actors=23.685
VIEW DELAY 600 actors 23.685
SCENE 30  peak 15
FRAME WALL MS n=1450 p50=16.147 p95=23.936 p99=27.751 max=56.469

build/trials5-gate-reuse.out
SLOW OR MARK 600 arrival=true frame=24.008 step=1.394 sync=10.429 actors=1.66900000000001
SCENE 30  peak 15
FRAME WALL MS n=1450 p50=15.912 p95=23.375 p99=27.332 max=32.819
```

### Leaving a fight

The first combined test run passed its assertions and warned about 390 objects at shutdown. Running the audio tests alone reproduced that count. Short sessions could leave threaded sound requests outstanding. A separate campaign graphics check showed a similar warning even before equipping spells. The campaign HUD requested card icons without collecting the ones it never displayed. The audio director and HUD now collect those pending reads when leaving the tree. The rendered campaign check took all three screenshots and closed cleanly. The campaign retains its own four spell slots. The five-slot rule is local to Trials.

The six-script follow-up in `build/trials5-cleanup.out` exercised icon loading, audio, HUD, campaign spell pickups and the hall route.

```text
Scripts               6
Tests                57
Passing Tests        57
Asserts            3119
Time              83.525s
```

## Automated regression checks

The 46 targeted GUT scripts cover the hall transition, survival and overtime, rewards, casting, boss loading, effects, HUD, controller and pointer input, content and project rules. The run closed without the shutdown warning. The summary comes from `build/trials5-verdict.out`.

```text
Scripts              46
Tests               479
Passing Tests       479
Asserts           136126
Time              267.984s


---- All tests passed! ----
```

The hall test checks that the prepared Gatekeeper stays hidden until its entrance, that the same model enters combat and that a fresh one is ready during the reward break.

All 80 GDScript files checked in this pass also passed `gdformat --check` and `gdlint`. All 25 distinct local file targets linked from the design, playtest and art notes exist. This was a targeted check. A complete repository test run, release performance and a human late-game playtest remain outside these results.

## Reproducing the checks

Run from the project root with Godot 4.7.2, imported assets and the project’s native extension. The commands below use the console executable and a separate save directory. Local `build/` outputs are diagnostic files.

```powershell
$godot = Join-Path $env:USERPROFILE 'Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
$env:APPDATA = Join-Path (Get-Location).Path 'build/trial-runtime'
$env:LOCALAPPDATA = $env:APPDATA
& $godot --headless --path . --log-file build/trials5-storm-import.log --import
& $godot --headless --path . --log-file build/trials5-startup.log --quit-after 600 res://src/app/the_trials/the_trials.tscn
& $godot --headless --path . -s scripts/balance/trials_drafts.gd -- 128 180
& $godot --headless --path . --log-file build/trials5-retry.log -s scripts/balance/trials_loadouts.gd
& $godot --headless --path . --log-file build/trials5-projectiles.log -s scripts/balance/trials_projectiles.gd
& $godot --headless --path . --script res://scripts/balance/trials_pressure.gd -- '113,117,119' '30,24,17,12,3' sustain
& $godot --headless --path . --script res://scripts/balance/trials_pressure.gd -- '113,117' '30,24' mobile
& $godot --headless --path . --log-file build/trials5-paced-rush.log -s scripts/balance/trials_playtest.gd -- 4 32 schools 113 trace
& $godot --headless --path . --log-file build/trials5-paced-guard.log -s scripts/balance/trials_playtest.gd -- 4 32 schools 113 trace guard
& $godot --headless --path . --log-file build/trials5-paced-weapon.log -s scripts/balance/trials_playtest.gd -- 4 32 quill 113 trace guard
& $godot --headless --path . --log-file build/trials5-paced-luck.log -s scripts/balance/trials_playtest.gd -- 4 32 quill 113 trace guard luck
& $godot --headless --path . --log-file build/trials5-judge-close.log -s scripts/balance/trials_playtest.gd -- 1 24 venom 115 trace guard duel
& $godot --headless --path . --log-file build/trials5-paced-levels.log -s scripts/balance/trials_playtest.gd -- 1 11 schools 114 trace levels
& $godot --headless --path . --log-file build/trials5-paced-sustain.log --script res://scripts/balance/trials_pressure.gd -- '113,117,119' '30,24' sustain
& $godot --headless --path . --log-file build/trials5-paced-mobile.log --script res://scripts/balance/trials_pressure.gd -- '113,117' '30,24' mobile
& $godot --path . --log-file build/trials5-coals.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- fire
& $godot --path . --log-file build/trials5-bursts.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- fire meteor burst impacts full draft
& $godot --path . --log-file build/trials5-fps.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd perf
& $godot --path . --log-file build/trials5-fps-low.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd perf profile low
& $godot --path . --log-file build/trials5-fps-profile.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd perf profile
& $godot --path . --log-file build/trials5-fps-marks.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd perf profile breakdown
& $godot --path . --log-file build/trials5-fps-duel.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd duel perf
& $godot --path . --log-file build/trials5-campaign-shared.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/o10_spells.gd -- en
& $godot --headless --path . --log-file build/trials5-cleanup.log -s addons/gut/gut_cmdln.gd -gtest=res://tests/e2e/test_e2e_the_trials.gd,res://tests/unit/presentation/test_hud_style.gd,res://tests/e2e/test_e2e_hud_style.gd,res://tests/e2e/test_e2e_spells.gd,res://tests/unit/presentation/test_audio_director.gd,res://tests/unit/presentation/test_astral_cards.gd -gexit -glog=1 --fixed-fps 60
& $godot --path . --log-file build/trials5-run29.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd perf
& $godot --path . --log-file build/trials5-run30.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd duel perf
& $godot --path . --log-file build/trials5-slot.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- last draft
& $godot --path . --log-file build/trials5-gate-trace.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd duel perf profile breakdown
& $godot --path . --log-file build/trials5-gate-warm.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd duel perf profile breakdown
& $godot --path . --log-file build/trials5-gate-reuse.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd duel perf profile breakdown
& $godot --headless --path . --log-file build/trials5-verdict.log -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/app/test_the_trials.gd,res://tests/e2e/test_e2e_the_trials.gd,res://tests/unit/presentation/test_spell_view.gd,res://tests/unit/app/test_trial_seals.gd,res://tests/unit/app/test_trial_altars.gd,res://tests/unit/sim/test_player_kit.gd,res://tests/unit/presentation/test_ability_squares.gd,res://tests/unit/presentation/test_hud_still.gd,res://tests/unit/presentation/test_hud_perf_marks.gd,res://tests/unit/presentation/test_hud_style.gd,res://tests/e2e/test_e2e_hud_style.gd,res://tests/content/test_locale_coverage.gd,res://tests/arch/test_sim_purity.gd,res://tests/arch/test_layering.gd,res://tests/arch/test_line_cap.gd,res://tests/unit/app/test_trial_combat_view.gd,res://tests/unit/presentation/test_telegraph_parity.gd,res://tests/unit/presentation/test_boss_telegraph_parity.gd,res://tests/unit/presentation/test_enemy_batch.gd,res://tests/unit/presentation/test_status_visuals.gd,res://tests/unit/app/test_trial_arena.gd,res://tests/unit/app/test_trial_director.gd,res://tests/unit/app/test_trial_draft.gd,res://tests/unit/app/test_trial_rewards.gd,res://tests/unit/sim/test_trial_spell_expansion.gd,res://tests/unit/sim/test_trial_spells.gd,res://tests/unit/sim/test_spells.gd,res://tests/unit/sim/test_spells_roster.gd,res://tests/unit/presentation/test_vfx_pressure.gd,res://tests/unit/presentation/test_vfx_budget.gd,res://tests/unit/presentation/test_vfx_layer.gd,res://tests/unit/presentation/test_vfx_interpolation.gd,res://tests/content/test_assets.gd,res://tests/unit/native/test_native_shots.gd,res://tests/content/test_vfx_manifest.gd,res://tests/e2e/test_e2e_spells.gd,res://tests/unit/presentation/test_audio_director.gd,res://tests/unit/presentation/test_pack_fx.gd,res://tests/unit/presentation/test_w3s4_effects.gd,res://tests/unit/presentation/test_particle_shadow_off.gd,res://tests/unit/presentation/test_pack_fx_session_warm.gd,res://tests/unit/presentation/test_vx3_zones.gd,res://tests/unit/presentation/test_astral_cards.gd,res://tests/unit/presentation/test_shader_warmup.gd,res://tests/unit/presentation/test_view_build_queue.gd,res://tests/unit/presentation/test_boss_piece_models.gd -gexit -glog=1 --fixed-fps 60 2>&1 | Out-File -Encoding utf8 -FilePath 'build/trials5-verdict.out'
& $godot --path . --log-file build/trials5-duel-final.log --audio-driver Dummy --resolution 1600x900 --position -10000,-10000 --disable-vsync --fixed-fps 60 -s scripts/shots/trials_court.gd -- crowd duel
```
