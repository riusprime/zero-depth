# v0.12.6 performance

## The Trials · local playtest, 22 December

The owner approved the [phase 30 plan](../../design/THE_TRIALS_PHASE_30.md) for the upper hall. Keep the 30 m Keeper arena endless. All phases require survival to the bell and marked phases also require the kill. The starting spell counts toward five. After the fifth pick, remove discovery from every hand and shop. Continue with equipment levels, mutations and compatible stats. The [playtest notes](../../design/THE_TRIALS_PLAYTEST.md) cover the encounter, card, effect and performance checks. These changes ship in [0.14.0](../v0.14.0/PLAN.md). The campaign retains its own progression.

## Performance scope

Rius, 2026-12-16 — “let's go for these pendings before moving into sound animation and VFX yes”. The PC is available for sequential rendered comparisons. Start from v0.12.5 at 86a17426 while PR #14 verifies. Keep that release independent. The [source review](../v0.12.5/PERFORMANCE_REVIEW.md) records the findings and acceptance criteria.

| Step | Scope | Proof |
|---|---|---|
| 1 | Correct the CPU probe, measure the rendered baseline | Zero to four ticks per frame, real settings and reported workload |
| 2 | Shared shot routing, interpolation and native preparation where justified | Compare identities, transforms, spawn and removal, hashes and whole frames |
| 3 | Attack forms, transparent layers, draw submission and idle work | Compare CPU, GPU and frame tails, preserve silhouettes and warnings |
| 4 | Actors, events, fire and ring membership | Profile first, preserve order, deterministic replays and snapshots |
| 5 | Duplication, assets and final comparison | Keep imports stable and compare against step 1 |

Use the existing C++ extension and Godot renderer. No new mechanics, reduced counts, balance adjustments or quality cuts. Preserve existing benchmark evidence and goldens. Record misses and unresolved work in PROGRESS. Version and release files wait for release work.

Rius subsequently requested a longer Seeker flight and testing a higher dart cap. Record these gameplay changes separately from the performance comparisons.

## Astra checklist as of 2026-12-16

The original phase numbers below match the [review](../v0.12.5/PERFORMANCE_REVIEW.md). See the [measurements and limitations](PROGRESS.md) before attributing a frame-rate change to any single optimization.

| Phase | State | Implemented | Remaining decision or check |
|---|---|---|---|
| 0. Measurement | Core complete | Corrected frame accounting for zero to four ticks, settings and workload reporting, fixed-input runs, CPU spans, GPU timings and boss presence checks | Repeat long sessions on other hardware and cover more boss phases |
| 1. Projectile routing | Partial | Six views share ordered projectile indices | Measure residual scans and interpolation costs in specialized forms |
| 2. Native preparation | Targeted | C++ prepares ordinary pulses, packed Seeker transforms and dense attack-form buffers. It also accelerates Seeker selection and turning | Mixed pulse packs retain their fallback. Measure the value of more native work in real fights |
| 3. Attack forms | Targeted | Active pools manage their own visibility. Busy pools use one native upload, small pools update changed rows and unchanged pools skip writes | Verify break-even occupancy on other renderers |
| 4. Transparency | Partial | Skip transparent coverage, batch compatible projectiles and Overclock embers, draw damage digits in two passes | Check overlapping hits, translucent effects and batches crossing screen edges |
| 5. Actors | Partial | Reused packed columns, skipped unused anchor work, removed hidden forecasts, combined elite bar layers, simplified marker geometry and reduced elite pose writes | Profile remaining elite and sniper mesh submissions across builds. Preserve silhouettes, tint and timing |
| 6. Damage and modifiers | Targeted | Repeated ring queries use a transient index. Fire membership stayed packed after the lookup comparison | Profile nested damage in heavy fights before considering native processing |
| 7. Events | Shared reads implemented | Consumers at the same cursor share a read-only slice until invalidated | Measure residual copying before any broader redesign |
| 8. Inactive work | Partial | Empty Seeker, Glaive, Scatter, heat, damage number, status payoff and projectile batch callbacks sleep. Status badges reuse unchanged layouts. The attack canvas skips unused pools. Held pack effects can pause constant animation tracks | Check remaining callbacks through fades and room changes |
| 9. Timing | Partial | Seeker and Glaive interpolation uses the preceding tick after catch-up. Tests exercise one, two and four ticks and a return to one | Check irregular cadence with moving cameras, special trails and beam forms |
| 10. Duplication | Deferred | Identified identical imported boss textures | Check residency, clean import, references and exports before changing generated assets |

The 60 FPS floor remains open. The [enemy and damage number pass](PROGRESS.md#enemy-rendering-damage-numbers-and-statuses) covers five fights, including a separate Venom build. See also the [shared rendering pass](PROGRESS.md#shared-rendering-and-animated-effects) and [native preparation, interpolation and boss benchmarks](PROGRESS.md#scene-and-rendering-pass).
