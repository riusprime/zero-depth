# Windows Boost validation

## Candidate and baseline

The candidate uses the production 4.8 merge `5e927f65`, the local gameplay changes through `4025ccfa` and the shader archives from `fd483f3b`. The executable is the migration session's six-patch Windows x64 template. The standard profile name is **Zero Depth 090 Boost**. The private launchers redirect both profile and cache paths. The actual tests use temporary folders on D: and no personal saves.

| Candidate file | SHA-256 |
|---|---|
| ZeroDepth.exe | `5a60ad5f60d951690cabac17b0d96cd805671edcaab7577d04a753e305250591` |
| ZeroDepth.pck · 892,066,840 bytes | `86857bcd6435ed7ca566d583395d4343fa719911f7d4bc1648a6da4a4ef7080b` |
| zd_native.windows.template_release.x86_64.dll | `caf1bc9d1008e1f82017eca9e9b74861b2fa05f492cd1a3f423fa31c9683b816` |
| Previous 4.8 Tuned reference pack | `e0e91703022009c586b64de9dc1a348fe743b94a9408e910508c540b69bf62fc` |

This file tracks signed-off measurements separately from work remaining. The private workspace uses `D:\zerodepth\v015-work`. See `handoff/RELEASE-CHECKS.md` there for the local scripts, commands and evidence. [Playtest](PLAYTEST.md) explains the ten examples. [Recovery](DELIVERY.md) describes how to reconstruct a source tree without changing the existing project.

## Code and renderer checks

- Godot 4.8 stable `6b1d9928d` loaded all 562 changed project scripts. All passed formatting and lint. The final focused run covered 64 tests and 3,424 assertions in 11 scripts.
- A fresh Vulkan capture used 17 independent sessions on an NVIDIA GeForce RTX 3060, Forward+, Vulkan 1.4.357. The base and motion-vector paths each exercised all four heroes, 11 gate samples, 54 Void samples and 35 Heart states. The additional recordings cover the Hall, ending, six Trials spells, Studio and 405 effects. No session warning or shader error. Both archive inventories matched the export log.
- Of 751 previous shader groups, 695 are byte-identical. There are 134 additions and 56 retirements across the two banks, for 829 distinct groups. All previous shader families remain. The primary bank contains 596 groups, the art bank 233. Checks include decompression, cache headers, uniqueness across both archives and the renderer build identifier. The input archives are stored in `addons/transition_shaders`.
- The export bundled 61 pose tables. The Windows template booted through the real title, Hall, build picker and first floor with VAT enabled. The [external probe](../../../tests/export/verify_boost_rigs.gd) compared the packed rows, image bytes, texture dimensions, joint counts and single-surface geometry with the runtime poses. All 61 tables and 22 combined assets passed. These include the six Void regulars, Fault Regent, the shrine, cracked stone, doors, six Heart structures and six power props.
- The first animation probe tried to advance while the real splash still owned input and did not finish. A second fixed-rate probe reached its frame limit during warmup. The successful run waited for the splash to release input before starting. The first two results are excluded. The renderer printed its standard experimental separate-thread warning. That is the selected Boost configuration. Safe rendering is available on the same player.

## Packed content

The stock 4.8 console binary loaded the exported pack in a separate directory. It passed 65 resource and playability checks and an additional 11 shortened replay checks. Two independent 20-seed batches matched byte for byte. The 600-tick reference stayed at `17691dd5df93b65244b1d8445ef1115f0637062613020971d0a0487c13a85043`. The source and pack resolved the same manifest of 841 definitions with zero errors. Every sound cue resolved. The test framework, gallery and tests stayed outside the shipped pack.

All 27 reduced scenery meshes passed with 45,996 triangles. The crate faded and restored without affecting its neighbor. The Tuned comparison's old validation assumed that migration was always disabled. That assumption rejected the production profile in the first attempt. A correction briefly shadowed the scene tree's root in the external test. The final rerun checked migration enabled for the production name, the exact private data path on D:, and absence of a legacy folder inside the fresh session. All diagnostics were clean. No player or migration code changed for this test.

## Ten practice saves

The private player passed eleven launches on ten independent snapshots. Each copied the sample through the preview launcher's directory logic, checked the source hash, used the real Continue button and inspected a living hero on the expected floor. Screenshots from the launched player were 2560 × 1440. Each example has no personal history, so late examples can show first-time hints and achievement notices. All checks wait for the real splash to finish before checking the VAT preference. An early attempt checked the static default before loading the profile. That result was discarded.

| Snapshot | Player observation |
|---|---|
| 01 | Wave and Frost entered the real Fusion Shrine panel. Calving Tide appeared only after confirmation and the number of occupied slots fell from four to three. |
| 02 | Two independent copies arrived in Silent Belfry at tick 13,778 with 428 HP. Waiting left the choice open. Walking into blue led to Starfall. Purple led to the Void. Both arrived with 439 HP. Only the purple choice had the Deep floor flag. |
| 03–04 | The Void entry and active Starfall overrun restored with 439 and 620 HP. |
| 05–06 | The two Hollow Arena approaches restored alive on Floor 5 of Loops 1 and 3. Neither had summoned the final boss. |
| 07 | The Loop 3 Ruins fight resumed at 777 HP. |
| 08–10 | All three restores showed the correct Abyss state and one visible boss health bar. Broken Anchors resumed with a live dash prompt and a decreasing timer. The late save restored the exposed disk. All three kept 239 HP. |

The probe used normal input through the driver for walking and interaction and the Fusion panel's own selection callbacks. Frame readback and fixed simulation timing keep these recordings separate from frame-rate measurements. The three chaptered clips contain 350, 146 and 143 frames respectively, captured in the actual player and encoded at 60 fps for review.

## Two consecutive Void floors

The packed player ran two staged crossing tests from a private Floor 2 save, once in English and again from a round-tripped snapshot in Spanish. Both produced the same two Heart victories, six arrival records, route flags, structural wall and collision counts. Each had 25 screenshots at 2560 × 1440. The comparison stages positions, boss damage, chest availability and the two deaths. It exercises normal cooldowns, swept dash contact, crystal flight, portal selection, rewards, covered floor loads and restarts. It does not measure fight difficulty.

| Arrival | Route | Structural wall nodes | Collision walls |
|---|---|---:|---:|
| Wispwood · Floor 2 | Starting snapshot | 122 | 210 |
| Void · Floor 3 | Purple | 194 | 463 |
| Void · Floor 4 | Purple | 193 | 577 |
| Ruins · Floor 5 | Blue | 170 | 525 |
| Red Canyon · Floor 1 | First restart | 95 | 411 |
| Hanging Market · Floor 1 | Second restart | 96 | 172 |

Every arrival accepted the first movement input, had a current gameplay camera and drew structural geometry. The first Heart played its 180-tick ending. The next played its 75-tick version. Both blocked oversized hits at each threshold and consumed two and then three distinct dash-released cores without a timeout. The epic altar excluded curses. A staged ordinary chest offered one, and it carried forward. The recap showed the two consecutive Void entries and the normal fifth floor.

The first external crossing attempt directly mounted a level while an off-duty Hall camera remained in the tree. It also staged damage at the room entrance before the Heart had risen. Its grey captures and failed hit were discarded. The final adapter uses the real title's Continue flow, steps inside the court and waits for both the shell and invulnerability to clear before applying damage. The release executable and pack stayed unchanged.

## Evidence map

| Check | Relative path under the local workspace |
|---|---|
| Code load, formatting and lint | `logs/release-classes-c-script.log`, `logs/integrated-style8-*.log` |
| Last targeted tests | `logs/late-present-e-gut.log` |
| Shader manifests and scene logs | `qa-boost-stage/build/shader-recording/2b0c31db12f7470ba4c9a9bb351ebc0a/audit.json` |
| Pack creation | `logs/boost-c.log` |
| Actual character and prop extraction | `QA/RigTrials/run3/report.json` |
| Content, scenery, seed comparison and profile path | `QA/PackCheck/qa-boost-stage-verifyC/review.json` |
| Continue checks, screenshots and recorded interactions | `QA/ExampleRuns/shotsB/summary.json`, `handoff/Zero-Depth-Windows.mp4` |
| Consecutive Void visits, Spanish restore and both restarts | `QA/Crossings/crossingB/summary.json` |
| Private playable preview | `delivery/run3/ZeroDepth-090-Boost/Play Preview.cmd` |
| Heart, regional gallery and reveals | `handoff/index.html` |

## Release gates still open

The complete regression suite, paired timing and rendered endurance campaign require their own checks. The [109-minute campaign replay](ENDURANCE.md) used the headless engine. Its scene outcomes and sampled state do not measure display performance.
