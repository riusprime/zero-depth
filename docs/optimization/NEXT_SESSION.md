# Zero Depth · Next session

## Windows verification for v0.15.2

Continue [PR #24](https://github.com/riusprime/zero-depth/pull/24) on `feature/optimization`. S03, S17 and S04 are implemented. S01 ended with the Market textures unchanged. The [integration results](../../graphify-out/RESOURCE_INVESTIGATION.md#v0152-integration) cover the Power Beacon and Hanging Market. Preserve the earlier v0.15.1 results as history.

1. Compare `main` at `44a990d88` with the integrated PR on the same Windows x64 Vulkan desktop. Record each exact revision and [build matching Boost exports](../boost/README.md#how-to-export) with the six-patch template, native DLL, baked poses and both archives (596 base and 348 art groups). Use [disposable profiles](../boost/PLAYTESTS.md#verify-without-using-personal-data) and leave personal launchers and saves alone.
2. Follow the [Windows capture procedure](../../graphify-out/RESOURCE_INVESTIGATION.md#windows-capture-still-required). Record regular Boost and Play Safe as separate series. Match seed, input, cache state, graphics, sound and frame cap. Alternate the two builds in both orders. Record at least three pairs per condition with [measure.py](measure.py). Compare the combined PR with v0.15.2. An individual optimization needs its own predecessor and original controls.
3. Check the beacon before, during and after defense, toggle reduced motion and watch the other pedestal. Check Market crystals around scenery, walls and minimap across two portals and two death/restarts. Include a busy fight, Continue and the final arena. Report frame pacing, memory, sound, physical input and visible response. Keep missing evidence pending.

Keep speculative loading off. No further optimizations, merge, publishing or deployment are part of this verification.

## Archived v0.15.1 implementation prompt

The steps below describe the completed Mac work and its original branch. Use the Windows verification above for the current PR.

<details>
<summary>Original implementation scope and measurement method</summary>

Work in `/Users/alex/workspace/zero_depth` on the ongoing `feature/macos-native` branch. My goal is lower memory, CPU, GPU and energy use throughout play with graphics and performance preserved or improved. About 33 seconds to start on Mac is fine.

I authorize targeted testing, low-risk implementation, documentation and local commits **only for S03 → S17 → S04, one at a time**. Start with the first unresolved item. Review a prior result before resuming. Do not start medium-risk or high-risk work, including S01. Keep speculative loading off. Do not publish, push, deploy or release. Use existing access. I may be away.

## Start with the current game

Read `AGENTS.md`, verify the repository, branch, version, dirty files, index and actual HEAD. Preserve existing work, including uncommitted ranking and report edits. Do not fold those edits into an implementation commit. The review used `4db5a65b4` and v0.15.1. Recheck for drift. Use `docs/optimization/index.html`, `docs/optimization/measure.py`, `graphify-out/RESOURCE_INVESTIGATION.md` and the existing graph. S00, M01 and W01 contain partial evidence. Reuse applicable observations. Fill specific gaps for this change without rerunning the whole investigation.

Use Frontier Planning in execution mode at `/Users/alex/workspace/ia3/new_skills/planning/SKILL.md` and Graphify at `/Users/alex/.codex/skills/graphify/SKILL.md`. For each linked plan, inspect `export`, `next` and `preview --all`. Check owners, source anchors, exclusions, prerequisites, peer changes and outstanding S00 checks. Reconcile with `revise`, preserve history, invalidate stale evidence and validate sources. Record work in progress, generate the focused brief and use a fresh executor and independent reviewer. Keep scope, measurements, tracker edits and acceptance with the coordinator. Serialize trials, shared edits and commits.

## Prove the cost first

1. **S03** — Measure distinct room-building data after the last queued reader and on two revisits. Check `dressRetained` and real process memory. Count aliases once. Protect art tools and both build paths.
2. **S17** — Count material `writes` per second and time `EventPedestalViews._process` directly in a diagnostic pass. Normalize by actual callbacks and completed pedestals. Compare clean CPU time and frame pacing separately. Keep `view95` as a check on view sync, which runs outside this callback. Test active neighbors, ordinary and curse choices, both motion settings and reuse at 60 and supported high refresh.
3. **S04** — Measure `finalCount`, `finalMs` and `world` for ordinary floors. Preserve the final arena, attack tables, boss scaling, Loop, Ascension and Continue.

Follow each full plan’s checks. If cost is absent, unmeasurable or already fixed, document that decision and leave game code alone. Never stack a change on an unverified candidate.

## Freeze the baseline before editing

Use disposable private profiles, never personal saves, installed player files or system cache clearing. Bound tests and logs. Use the patched Godot 4.8 Metal editor with recovery, incremental preparation, compiled libraries and archive fixed. Keep the matching native extension. Windows requires the six-patch export and matching Vulkan archives. Record Boost and Play Safe separately. Old Windows v0.15.0 numbers and scripted Mac runs cannot substitute for missing matched controls.

For each available target and workload, use the commands below from the repository root. Replace PLAN, TARGET, CONTROL_ID and FILE. Save and fill each template as a separate JSON file outside the game tree before adding it. Targets are `metal`, `boost` and `safe`.

```sh
python3 docs/optimization/measure.py template PLAN TARGET
python3 docs/optimization/measure.py add FILE
python3 docs/optimization/measure.py template PLAN TARGET --after CONTROL_ID
python3 docs/optimization/measure.py add FILE
python3 docs/optimization/measure.py check
```

Record the control **before changing game code**. Include exact revisions, build, hardware, route, seed, inputs, graphics, cap, audio, cache state, sample counts, raw evidence and limits. On a shared route use `--also S17 S04` on the original S03 template if those counters can be collected. Add `input` for input-to-visible-response p95 and applicable platform fields to the original JSON metrics before `add`. Keep the same fields on both sides. Use null with reasons for unavailable fields. Never use a missing value as zero.

Preserve a runnable original and the last verified build. Alternate control and candidate in both orders for at least three matched pairs per tested condition. Keep trial arrays paired. Recheck controls in the same conditions. Compare each change with its immediate verified predecessor and the original. When a route or counter differs, start a separate matched series. If the builds differ, rerun the original and predecessor for that route and link original → predecessor → candidate using `--after` twice. Without the original build label the comparison “since series start” and the overall change “unknown”. Never pool scenarios or add percentages. Separate diagnostic counters from clean timings.

## Show whether it helped

Check settled and peak memory, CPU time for equal work, GPU time and memory, frame-time tails, late frames and input. When supported, put active energy in joules, sampling method and duration in `notes` and raw evidence for both builds. The `power` metric is only for a fully hidden window. Check a real busy fight as available. Distinguish the loading cover, actual control and movement on screen. Update rate and displayed FPS are different. Preserve 60 Hz simulation, actor order, damage, RNG, graphics, effects, sound and response. Inspect visible walls against collision and minimap after two consecutive portals and two death/restarts. Check Continue. State hashes alone cannot pass visual or sound checks.

Inspect raw logs and captures independently. Require a paired median improvement above control variation and measurement resolution, in both run orders, with no repeatable regression or delay shifted into gameplay. Keep ambiguous outcomes open. Reject regressions and restore only your own failed edits. Missing hardware leaves that target pending. Finish independent checks without claiming full acceptance.

Update the tracker, plan and affected dependencies. Use `PASS RUN_ID evidence` or `FAIL RUN_ID evidence` in the right target slots. Both passes must name the same trial. Leave untested slots pending. Recheck the plain English report, numeric comparisons, anchors, links and graph. Preserve the custom Godot extraction and semantic relationships. Refresh only changed relationships. Use a fresh commit agent for one verified implementation at a time. Verify each SHA and parent. Exclude unrelated edits, raw traces, profiles and build output. Never make an empty commit.

After each decision give me a short, plain English report. Lead with what the player gains or loses. Show before → after, amount and percent where meaningful, total change from the original, graphics, sound, responsiveness, confidence and missing checks. Say “no proven gain” when appropriate. Include the evidence path, decision and any commit SHA. Move to the next listed plan only from a verified build or an unchanged baseline. Stop after S04.

</details>
