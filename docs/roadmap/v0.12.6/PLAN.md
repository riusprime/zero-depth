# v0.12.6 performance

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
