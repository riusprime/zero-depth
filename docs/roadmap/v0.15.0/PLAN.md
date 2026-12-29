# Living floors • Campaign spawning plan

The [approved long-run roadmap](LONG_RUN.md) extends this work for the same v0.15.0 release. Preserve the campaign director and its playtest record.

25 December 2026 · Development target v0.15.0 · Branch feature/intensity-spawning · Boost base 0ba5a80499af5b84ae689fce2642774d7d8d141c

## Playtest build

The four steps are implemented. The figures below describe the initial plan. [Progress](PROGRESS.md) tracks the experiments and the [combat check](evidence/CAMPAIGN_CHECK.md) reports the final values. The [playtest guide](PLAYTEST.md) includes two Night Rocks starts with different bosses and first preferences.

## Context

The player moves freely while enemies pursue them across rooms. A floor should build to a memorable fight, let the player finish what they started and change the type of pressure on the next rise. A fast clear, risky detour, powerful build and direct boss rush are all legitimate victories. The floor clock still sets difficulty. Hidden intensity decides when reinforcements can arrive. Local conditions influence who arrives and from which side. A biome contributes tendencies that transfer across bosses.

Use the current open-floor path from FloorPlan through ContentCompiler.compile_floor_spawning and World._step to SpawnDirector.advance. The existing director already has four states. Its 40% Build-up interval sends packs faster than Peak. A previous [Blade study](../v0.10.5/evidence/O4_DIRECTOR.md) found a quick refill and crowded recovery. That study predates Boost and regional surges. Use it as a hypothesis. This is a gameplay branch, with no release version change, asset work or new screen.

## Owner brief and boundaries

| Request | Decision and check |
| --- | --- |
| Keep intensity and constant spawning | Retain Build-up, Peak, Pull back and Quiet. Keep the 60 Hz simulation, seeded durations, room gates, difficulty curve, post-boss exploration and open exits. No room triggers, fixed sequences, wave objectives or encounter rewards. |
| Keep the challenge | Keep both thresholds (750 and 600), HP loss, close kills, standing HP boundaries, timed recovery, population and pack caps, curve, elite and boss rules, damage, HP and economy. The first rise and sustained cadence remain aggressive. Compare combat outcomes on paired seeds. |
| Improve intensity and ordered spawns | Four steps below. Keep opportunities for chaos and overwhelming victories. No extra spawns at Peak. Never read the player's equipment, DPS or chosen boss to select a counter. |
| Preserve agency | No compulsory specialists, guaranteed elites, repeated scripts, locked rooms, forced inactivity, passive AI, despawns or visible intensity meter. Keep existing arenas, Lockdowns, Overrun and The Trials separate. No attack, collision or immunity changes. |
| Protect performance | No frame callbacks, additional path floods, per-enemy pathfinding, unbounded searches, new rendering effects or new per-tick allocations for formations. Reuse existing proximity work. Bound projectile sampling and placement probes. Compose only on eligible ordinary pack attempts. No FPS campaign or claim of FPS parity. |

## Steps and specifications

### 1. Refill and surge coordination • simulation, tests and scripted comparison

- Carry a short re-entry window after a completed Quiet only. Ease the first few intervals if survivors still occupy the area, reaching the current 400 per mille by six active seconds at the latest. An empty battlefield keeps full pace. Leave initial floor timing, Peak cadence and the timed end of Quiet intact.
- A planned surge remains due. Hold new announcements during Pull back, Quiet and a crowded Peak until ordinary Build-up or a clear Peak. Existing room holds take precedence. At the next eligible opening start once, without increasing the count, banking missed enemies, bursting an overdue queue or cutting a running surge. Preserve the ten-second spread, cap and HUD cue. Existing enemies, ongoing surges and attacks remain dangerous.
- Avoid stacking a fresh fast refill and a surge when crowded. Keep the original cap on ordinary spawns and hard ceiling for surge members. Do not spend or postpone a surge to punish a strong player.

### 2. Read real danger • simulation, tests and scripted comparison

- Preserve direct damage, first close enemy, close kills and calm drain. Count additional nearby enemies with diminishing returns. Use a short, bounded sample of approaching hostile projectile paths and committed attacks, plus actual dash saves. An outgoing volley, a distant idle enemy or the player's own projectiles should not masquerade as pressure.
- Account for distant kills conservatively under active threat. A single burst of automatic kills cannot buy a Quiet. Cap secondary contributions and rate-limit volleys and evades. Keep pressure separate from the existing recent kill window. Require local engagement for the slow-kill assistance so distant leftovers cannot grant assistance alone.
- New future-affecting state must be hashed and saved. Migrate earlier snapshots with neutral defaults. No reward, save or RNG reset at a doorway or on Continue.

### 3. Compose and position ordinary packs • simulation, tests and scripted comparison

- Group eligible enemies by pursuit, projectiles, commitment, area denial, support and displacement. Read local living threats when a pack is due. Encourage complementary roles and existing relationships. Downweight redundant control, support or displacement while leaving legal draws possible. Include authored partners in the checks. Respect floor unlocks, regional roster, scripted room exclusions and cap slack. No extra Peak pack.
- Consider a small bounded set of valid anchors. Prefer reinforcement, side pressure or occasional interception according to existing pressure. Leave a retreat direction when the player is already surrounded. Retain safe arrival distance, room and obstacle checks. No forced spawn, teleport or change to steering.
- Shape multi-enemy arrivals into lines, wedges, files or loose groups oriented toward the fight. Keep solo specialists. Preserve ordinary placement as a fallback whenever a shape cannot fit. Never shrink an otherwise legal pack just to force a pattern. Keep swarm and partner layouts compatible.

### 4. Biome personalities • simulation, tests and scripted comparison

One seeded preference per intensity cycle. Only a minority of ordinary selections receive the extra bias. Mixed uses the broad pool. Discourage repeats without a fixed rotation. No per-biome boss tables. Starting weights follow the design discussion.

| Region | Hunt | Crossfire | Swarm | Siege | Unstable ground | Mixed |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Ruins | 20 | 10 | 10 | 20 | 10 | 30 |
| Night Rocks | 10 | 25 | 5 | 20 | 10 | 30 |
| Red Canyon | 15 | 5 | 25 | 5 | 20 | 30 |
| Frozen Shore | 15 | 10 | 10 | 5 | 30 | 30 |
| Starfall | 10 | 25 | 5 | 5 | 25 | 30 |
| Wispwood | 25 | 5 | 20 | 5 | 15 | 30 |
| Silent Belfry | 10 | 15 | 10 | 20 | 15 | 30 |
| Hanging Market | 20 | 20 | 10 | 10 | 10 | 30 |

Hunt favors pursuit, Crossfire separated shooting angles, Swarm concentrated light bodies, Siege protected groups and Unstable ground movement control. Existing role availability always wins. Start with roughly one in three preference rolls. Keep existing RNG streams isolated from additional choices.

## Verification

- Use local [Godot 4.8 stable](../../boost/GODOT_4_8.md) and matching Boost debug DLL with private application data. Run targeted GUT tests for intensity, fairness, surges, pairings, pack placement, roster, snapshots, architecture and relevant normal entry paths. Check the actual shipped configuration, thresholds on both sides, disabled mode, deterministic replays, old saves, room gating, tight layouts, full cap and empty candidates. Run formatting and lint on edited scripts.
- Compare seeded combat on the Boost base and candidate with the same damage profiles. Use kills, exposure, refill and crowd pressure as diagnostics. Investigate aggregate throughput drops greater than 10% or systematically reduced danger. Never hide a missed target by weakening a check. Exercise multiple heroes and floor depths on focused fixtures. No full performance run.
- Manual acceptance remains a player decision. Check that the quiet feels earned, fast clears still get fed, enemies can be outplayed, two visits to a region differ and an open path still allows a rush. Compare on a fresh and continued run. No FPS verdict from headless tests.

## Open items

The numeric weights and limits are playtest defaults. Reduce an intrusive bias or shorten re-entry if combat becomes predictable or easier. If a location lacks a safe formation, use the ordinary scatter. Document actual tuning and checks in [progress](PROGRESS.md). No new player-facing text or art approvals are needed for this scope.
