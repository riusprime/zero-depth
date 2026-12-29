# Loop 5 combat replay

## Encounter

The verification script builds a fresh Ruins floor for each case. Seed 42 starts the Gun on Loop 5, Floor 3. It equips the cards, steps the interact and confirm inputs at the actual fusion shrine, then upgrades the result to level 8. Each case takes Twin 7, Rapid Fire 3, an Ember core and ten epic attack speed rewards. Bellringer, Crossfire, Wall of Needles, Passing Sentence and Pressure Valve have 5, 4, 5, 3 and 3 copies respectively. Actual visual triggers are counted from the reader. A held passive need not activate during the sample.

| Build | Aim and copies | What the replay checks |
| --- | --- | --- |
| Live Rail | Homing, eight lanes per release | Each complete lane reaches a visible tube. Joined segments of a Homing curve still count as one lane. |
| Storm Roost | Pierce, sixteen requested darts per release | Each active dart reaches a visible content-pack javelin or the Seeker needle fallback. The replay counts physical launches, copies folded into a volley, copies folded into the rolling window and contacts that actually remove HP. |

The two builds are separate because they use the same weapon slot. Each room starts with 32 real enemies selected from the Ruins roster, including melee and ranged warnings. The ordinary room spawner is replaced by a repeatable refill of up to three enemies per tick. The player's 100,000 HP keeps the encounter running without turning off enemy damage, hit reactions, freezes, armor or invulnerability windows. The hero circles the center, sweeps their aim, holds fire for 202 ticks, vents and pauses before a second barrage. AI, pathfinding, collision, death and damage use the campaign simulation.

## Reproduction

Run from the Godot project root with the matching 4.8 binary and imported assets. Use a private, writable results folder. The same source snapshot must be used for all rates. Set `--fixed-fps` and `hz` to the same value in each run.

```powershell
$results = 'D:/zerodepth/v015-work/fusion/stress'
foreach ($rate in 60, 30, 144) {
    $options = @("out=$results", "hz=$rate", 'setting=all', 'form=both', 'ticks=480', 'mode=verify')
    if ($rate -eq 60) { $options += 'shots=36,50,112,162,210,292,318,372,454' }
    & $env:GODOT --path . --windowed --resolution 1600x900 --fixed-fps $rate --audio-driver Dummy -s res://scripts/checks/late_build_replay.gd -- @options
    if ($LASTEXITCODE -ne 0) { throw "Replay failed at $rate Hz" }
}
& $env:GODOT --path . --headless -s res://scripts/checks/late_build_replay.gd -- "out=$results" ticks=480 mode=compare
```

The live physics clock stays at 60 Hz. At 30 Hz, two physics steps can share one render. At 144 Hz, some frames have no new tick. The view latches every tick and synchronizes once per frame with new simulation state. A failed assertion writes the affected tick and object ID. Comparison requires matching hashes at the initial state, every 60 ticks and the end, together with the same build, shot totals, deaths and exact incoming and outgoing damage. Each applied damage event is reconciled against the world totals on the tick it occurred.

## Measurements and scope

The rendered sample uses a complete 3D campaign view and the default robe, without menus, music, HUD, loading cover or save I/O. It observes ground cues, avatar windups, hostile projectiles, laser tubes, active Seekers and hero presence. It checks actor IDs and visibility in the scene tree and follows every windup through to the attack. This cannot prove every pixel stays clear through a flash. Review the saved PNGs at gameplay scale alongside the counts. Piercing can produce more than one damaging contact. A projectile that hits and disappears between render frames can deal damage without a separate frame on screen.

For timings, use the same invocation with `mode=timing` on an otherwise idle GPU. This disables image readbacks, intermediate state hashing and the detailed per-object checks. After twelve settled frames and the first 60 combat ticks, the script records per-frame CSVs and percentile summaries. Frame time is elapsed time between rendered frames. CPU step and view sync counters are measured sections. The render CPU and GPU counters come from the engine's viewport timing. These measurements overlap and should not be added together. The requested cadence controls simulated time, independent of sustained wall-clock FPS. This is a staged 3D combat test, with exported loading, endurance and release checks tracked separately.

### What the meter checks

[The replay harness](../../../scripts/checks/late_build_replay.gd) steps [the same fight](../../../scripts/checks/late_build_battle.gd) at all three cadences. [The meter](../../../scripts/checks/late_build_meter.gd) has four observation points.

| When | Evidence | Failure |
| --- | --- | --- |
| Every simulation tick | Trigger stamps, requested and retained copies, the sliding 60-tick count, authoritative damage and each new enemy windup | Missing primary action, cap breach, damage disagreement or an attack that became active without a prior visible warning |
| Once per rendered update with new ticks | Live avatar or VAT body, the hero's posed hood and garment, each ground cue, projectile ID, main laser lane and Seeker mesh | A missing body, ground shape, hostile projectile, lane or dart |
| After a rendered frame | Visible outer edge instances for packed and ordinary fireballs, lobs and rain, including interpolation frames | Fewer readable edges than active balls and airborne hazards |
| After the first 60 combat ticks | Mesh, particle, trail, bolt, sprite, decal, lighting, link and burst pressure | Exceeding any monitored hard allowance |

The Seeker check resolves each ID to the held javelin or individual needle that represents it. A projectile's presence in the model alone cannot satisfy it. The meter also records when an effect leaves the temporary pool before its stated expiry. Arrivals and removals within a single tick can escape an ID comparison, so the report separately records every tick at capacity.

The [negative controls](../../../tests/unit/presentation/test_late_build_meter.gd) deliberately omit view syncs, evict a live mark, hide a Seeker and hide a hostile projectile's outline without removing the shot. Each must produce a corresponding failure in the meter.

### Finding the hero in a crowd

[Combat cloth](../../../src/presentation/world_view/heroes/combat_cloth.gd) follows each playable rig's posed hood and fabric. ActorViews counts live hostile bodies within 2.4 metres during its regular visit. One or two enemies leave the wardrobe unchanged. At three, a cool crease starts to separate the hood from the player's own bursts. At six it reaches full contrast in four simulation ticks. The pass fades out on release, stops immediately on death and leaves the Trials' existing visibility material alone.

The [shader](../../../src/presentation/world_view/heroes/combat_cloth.gdshader) uses the original mesh, dye and depth test. Its geometry stops at the fabric, leaving the face and the floor alone. The projected swept discs of up to three nearby enemy shots cut matching holes in the effect. A fourth suppresses the extra layer. ShotViews checks these during its normal pass, before it dispatches special projectile types. ShaderWarmup requests the material from the same factory that the game uses.

The replay counts visible, masked and suppressed passes separately. A mask counts a conservative danger area, even if the projectile misses the visible cloth. [The focused tests](../../../tests/unit/presentation/test_combat_cloth.gd) cover all four rigs, custom projectiles, mixed hostile and friendly shots, pauses, changes of robe, death and Trials.

[Hood clearance](../../../src/presentation/world_view/heroes/hood_clearance.gd) uses the posed hood and camera axes once per busy frame. Enemy status badges and Passing Sentence seals can move radially within their own billboard plane. Drifting enemy damage numbers fade while crossing the hood. Neither adjustment changes the HP anchor, weapon, warning, shot position or hit area. The [focused checks](../../../tests/unit/presentation/test_hood_clearance.gd) cover quiet scenes, camera projection, the icon and count moving together, number opacity and the unchanged link geometry.

Two pairs of 180-tick captures at 1600 × 900 compared both builds, first with crowd contrast enabled and disabled, then with and without label clearance. The same 36, 50, 112 and 162 tick samples were inspected at native size. The Live Rail frame at 112 exposed a seal over the hood in the first pair. The second pair moved that seal aside while retaining the two projected shot cutouts. Both pairs retained the same simulation checkpoints and threat counts.

## Independent controls

A fixed-camera 960 × 540 A/B render used the original and updated laser shaders on the same isolated beam, with bloom enabled. Of the 1,555,200 RGB channels, 31,263 were above 170. All bytes matched. With the new crowd factor set to 1, the central light changed while the unshared length retained its bright core. In the 180-tick comparison with eight live lanes, dark rails and Passing Sentence, all four simulation checkpoints matched the pre-adjustment pilot. The gameplay rendering sweep below uses the actual first-run graphics settings.

An independent snapshot probe gave the same Storm Roost damage for each Twin level with 1, 3, 7 or 12 projectile slots available. These figures are accumulated base damage before armor, critical hits and proc effects, including the fraction stored for the next shot. This controlled trigger starts with a base of 9 and a 3.159-point dart.

| Twin | Requested | Emitted when 12 fit | Damage and carry |
| ---: | ---: | ---: | ---: |
| 1 | 10 | 10 | 31.590 |
| 2 | 11 | 11 | 34.749 |
| 3 | 12 | 12 | 37.908 |
| 4 | 13 | 12 | 41.067 |
| 5 | 14 | 12 | 44.226 |
| 6 | 15 | 12 | 47.385 |
| 7 | 16 | 12 | 50.544 |

Under the old merged rounding, Twin 5 and 6 both produced 46.332 in that last column. A focused 21-script pass completed 184 tests with 6,415 assertions, including the ordinary and fused launch paths, live rolling window, labels in both languages, reused laser materials, grouped link pulses, Hall, save and controller scenarios.

The no-render preflight ran the 480-tick sequence twice per build. Both attempts matched simulation checkpoints. The hazard audit rejected 67 Live Rail and 62 Storm Roost strikes when the view was deliberately absent from the sample. The negative control establishes that unchanged damage and correct replay hashes alone cannot pass the rendered visibility checks.

A six-script Godot 4.8 headless pass completed 37 tests with 3,011 assertions. It covered the four rigs, campaign wardrobe, Trials silhouette, shader warmup, stress controls and the [first-encounter loss and Continue path](INTERACTIONS.md) after extracting the shared idle-death helper. A subsequent meter-only pass completed all four controls with 69 assertions, including the hidden Seeker and hidden fireball checks.


## Integrated regional verification

The three render cadences used a single development snapshot with the new Ruins enemy motions, attack accents, fitted shells, VAT and hero protection active. Every result below refers to this staged floor on Godot 4.8 stable, Windows, Forward+, 1600 × 900. The two builds ran under low effects density, high effects density and high density with reduced motion. The renderer kept TAA, high shadows and enemy VAT enabled, with glow and ambient occlusion off. These settings are shared across the three profiles.

| Check | Live Rail | Storm Roost |
| --- | ---: | ---: |
| Triggered primaries | 8 | 30 |
| Lanes or dart copies requested | 64 | 480 |
| Visible lane launches or emitted darts | 64 | 234 |
| Copies folded by per-attack limit | 0 | 120 |
| Further copies folded by rolling 60-tick limit | 0 | 126 |
| Direct contacts | 186 | 580 |
| Direct damage | 9,608 | 4,255 |
| Total damage dealt | 58,382 | 21,389 |
| Total damage taken | 327 | 131 |
| Kills | 4 | 0 |

All nine runs of each build matched at each of their nine simulation checkpoints, including the initial state. No primary action was lost. Storm Roost peaked at exactly 40 emitted darts in a sliding 60-tick window. Its 246 folded copies contributed to volleys using the damage carry described above.

| Peak observed / allowance | Low | High | Reduced motion |
| --- | ---: | ---: | ---: |
| Attack meshes | 281 / 384 | 707 / 1,024 | 706 / 1,024 |
| Fusion share | 256 / 256 | 682 / 682 | 682 / 682 |
| Attack particles | 20 / 300 | 60 / 1,200 | 60 / 1,200 |
| Hero sprites | 60 / 60 | 160 / 160 | 160 / 160 |
| Shared sprites | 234 / 2,000 | 281 / 2,000 | 206 / 2,000 |
| Shared lights | 10 / 10 | 10 / 10 | 10 / 10 |

Each peak is the maximum of individual rendered samples after tick 60. The figures can come from different frames. Across all profiles the active Seeker layer peaked at 28 of 48, decals at 3 of 64, and cached attack effects at 20 of 256. The dedicated live bolt allowance is 32 on low and 96 on high and reduced. Neither of these two builds needed that path. On a single crowded frame up to 117 repeated link samples shared a shape, 79 secondary strokes went undrawn, 24 nearby light requests merged and 17 status lights yielded. Hero detail reached 15 dimmed and 30 skipped sprites on low and 40 dimmed and 57 skipped on high and reduced. No whole bursts were dropped. The 160-entry transient power pool filled for one tick per Storm Roost replay. The reader also emits ongoing combat state, which brought the maximum combined list to 168. A separate simulation probe located both early removals at tick 104 of Storm Roost. They were Passing Sentence share flashes 199 and 200, each with one tick remaining of its ten-tick life. The replay retained every damage event and finished with the same hash.

Across 7,200 view syncs, there were 47,394 cue observations, 6,771 ground checks, 40,623 avatar windup checks, 85,506 hostile shot checks and 43,347 Seeker checks. Of the latter, 41,303 used their javelin and 2,044 used the needle fallback. On render frames including interpolation the meter also verified 133,305 enemy projectile edges. No strike began without an observed tell. No hero, avatar, ground cue, projectile, edge, dart or laser lane was missing. No monitored budget or damage reconciliation failed.

The cloth pass ran on 6,450 syncs, including 2,181 with cutouts for enemy shots. It yielded entirely on 438 further syncs. These counts describe the active protective layer. The base hero continues to render throughout. The 54 saved frames at 60 Hz include uncluttered aiming, the central collision and the vent. Seals and grouped arcs remain dense during the peak collision, and active projectiles can legitimately cross the hood.

The frozen run had the new Ruins enemy behavior and fittings. A subsequent studio pass adjusted parts on the Wispwood, Starfall, Belfry and Hanging Market models. These do not participate in this Ruins replay.

## Separate timing pass

The other Godot jobs paused for one six-case timing pass on an Intel Core i7-10700K and an NVIDIA GeForce RTX 3060. The private development renderer used the same Ruins fixture and graphics settings at 1600 × 900. Each row covers 420 samples, from ticks 61 through 480, with one simulation step per frame. The main column gives the median, 95th and 99th percentiles in milliseconds. Simulation, sync, rendering CPU, rendering GPU and draw calls use the 95th percentile. The final count measures frames slower than 16.67 ms.

| Build and effects | Frame p50 / p95 / p99 | Sim | Sync | Render CPU | GPU | Draws | Over 16.67 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Rail low | 12.02 / 15.41 / 51.49 | 2.22 | 4.75 | 1.26 | 6.71 | 620 | 9 |
| Rail high | 13.47 / 18.56 / 58.09 | 2.29 | 4.86 | 1.52 | 8.06 | 786 | 66 |
| Rail reduced | 12.57 / 17.79 / 58.95 | 2.28 | 4.77 | 1.54 | 7.85 | 783 | 52 |
| Roost low | 14.23 / 26.86 / 30.95 | 11.62 | 6.39 | 1.36 | 6.29 | 624 | 112 |
| Roost high | 15.88 / 29.34 / 34.92 | 11.79 | 6.93 | 1.88 | 7.09 | 758 | 180 |
| Roost reduced | 15.63 / 29.29 / 35.64 | 12.02 | 7.00 | 1.91 | 7.27 | 754 | 170 |

All six runs retained their verified final state, damage, shot counts and kills. These counters come from a fixed-step development replay. They exclude HUD, audio and loading, and include the harness overhead. Single-run percentiles describe this machine and encounter.

The slowest Rail frames repeated near ticks 107, 160 and 404 at all three settings. On high, the worst frame took 85.83 ms and included 40.96 ms of simulation, 18.08 ms of view sync and 5.76 ms of measured GPU time. Roost had more frequent slow simulation frames. These profiles exceed a steady 60 FPS frame budget in dense combat. Peak reported static and video memory were 1,208 and 2,025 MiB respectively.
