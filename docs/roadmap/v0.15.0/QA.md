# Windows Boost validation

## Candidate and baseline

The candidate uses the production 4.8 merge `5e927f65`, the local gameplay changes through `c647d1bb2` and the expanded shader archives from `d94678fe4` and first-use power timing from `654572d98`. The executable is the migration session's six-patch Windows x64 template. The standard profile name is **Zero Depth 090 Boost**. The private launchers redirect both profile and cache paths. The actual tests use temporary folders on D: and no personal saves.

| Candidate file | SHA-256 |
|---|---|
| ZeroDepth.exe | `5a60ad5f60d951690cabac17b0d96cd805671edcaab7577d04a753e305250591` |
| ZeroDepth.pck · 909,739,500 bytes | `a2fd04fbf77940ddfdbde06a708f76a5851fab1a73fe36b5ad5636eb8a0e69d0` |
| Intermediate pack · 909,739,084 bytes | `3eec42266aba201744a5007602c9fbece99ea8b27b661743051111643ecb81b4` |
| Original preview pack · 892,067,000 bytes | `4452a62d26b1dff60ec4b268e83759858b101cff9dedc24e5068cfcde7f26d81` |
| zd_native.windows.template_release.x86_64.dll | `caf1bc9d1008e1f82017eca9e9b74861b2fa05f492cd1a3f423fa31c9683b816` |
| Previous 4.8 Tuned reference pack | `e0e91703022009c586b64de9dc1a348fe743b94a9408e910508c540b69bf62fc` |

This file tracks signed-off measurements separately from work remaining. The private workspace uses `D:\zerodepth\v015-work`. See `handoff/RELEASE-CHECKS.md` there for the local scripts, commands and evidence. [Playtest](PLAYTEST.md) explains the ten examples. [Recovery](DELIVERY.md) describes how to reconstruct a source tree without changing the existing project.

## Code and renderer checks

- Godot 4.8 stable `6b1d9928d` loaded all 585 changed project scripts. All 585 passed formatting and lint. The gameplay corrections passed 47 focused tests and 123,911 assertions in five scripts. The separate [power warmup](PACING.md) and its related views, portals, Continue and loading cover passed 91 tests and 10,167 assertions in 13 scripts.
- A fresh Vulkan capture used 17 independent sessions on an NVIDIA GeForce RTX 3060, Forward+, Vulkan 1.4.357. The base and motion-vector paths each exercised all four heroes, 11 gate samples, 54 Void samples and 35 Heart states. The additional recordings cover the Hall, ending, six Trials spells, Studio and 405 effects. No session warning or shader error. Both archive inventories matched the export log.
- The editor-only candidate `fd483f3b` captured 829 groups, including 695 byte-identical 4.8 groups and 134 additions. It missed 56 groups that had shipped before. On each of six new Windows profiles the game rebuilt the same 12 missing groups. Two more programs appeared in both the Starfall example and the crowded Loop 5 test.
- The [recording helper](../../../scripts/retain_windows_shaders.ps1) now keeps matching archive entries missed by the editor. Its [eleven checks](../../../scripts/checks/check_shader_retention.ps1) include a second identical pass, partial pairs, conflicts and invalid data. The revised 596-group base and 291-group art archive share no entries. All 751 original programs, 134 new editor captures and two additional release programs match their source bytes. The local audit validated 20 private profiles, individual GDSC variant lengths, both archive sizes, the template ID and duplicates. It excluded GPU-specific pipeline data.
- The export bundled 61 pose tables. The Windows template booted through the real title, Hall, build picker and first floor with VAT enabled. The [external probe](../../../tests/export/verify_boost_rigs.gd) compared the packed rows, image bytes, texture dimensions, joint counts and single-surface geometry with the runtime poses. All 61 tables and 22 combined assets passed. These include the six Void regulars, Fault Regent, the shrine, cracked stone, doors, six Heart structures and six power props.
- The first animation probe tried to advance while the real splash still owned input and did not finish. A second fixed-rate probe reached its frame limit during warmup. The successful run waited for the splash to release input before starting. The first two results are excluded. The renderer printed its standard experimental separate-thread warning. That is the selected Boost configuration. Safe rendering is available on the same player.

## Full regression run

All 14 test groups finished in the private 4.8 checkout. The report covers every one of the 925 test scripts with no missing files, failed tests or script errors. The eight pending boss-bot cases have the same exclusions as the 4.8 baseline. They are outside the passed column.

| Area | Scripts | Passed | Pending | Assertions |
|---|---:|---:|---:|---:|
| Simulation | 296 | 3,045 | 8 | 3,043,374 |
| Menu and gameplay flows | 161 | 306 | 0 | 12,205 |
| Presentation | 329 | 2,560 | 0 | 2,142,224 |
| Content, profile, native, editor and other tests | 139 | 844 | 0 | 165,878 |
| **Total** | **925** | **6,755** | **8** | **5,363,681** |

Five engine messages came from deliberate failure tests. One refuses a segment query on the wrong grid type. Two cover a failed migration copy with the original intact. Two verify that the hub editor rejects an incomplete resource without saving. The preserved build completed ten simulation groups before shutdown. On December 30 the two end-to-end groups, presentation and remaining checks ran again from the same isolated source. See `QA/Gates/LongRun-reconciled-d-audit/summary.json` for script membership, totals and the individual pending tests. This report precedes the post-playtest revisions. The owner completed five loops manually and waived automated Windows endurance.

## Packed content

The stock 4.8 console binary loaded the exported pack in a separate directory. It passed 65 resource and playability checks and an additional 11 shortened replay checks. Two independent 20-seed batches matched byte for byte. The 600-tick reference stayed at `17691dd5df93b65244b1d8445ef1115f0637062613020971d0a0487c13a85043`. The source and pack resolved the same manifest of 841 definitions with zero errors. Every sound cue resolved. The test framework, gallery and tests stayed outside the shipped pack.

All 27 reduced scenery meshes passed with 45,996 triangles. The crate faded and restored without affecting its neighbor. The Tuned comparison's old validation assumed that migration was always disabled. That assumption rejected the production profile in the first attempt. A correction briefly shadowed the scene tree's root in the external test. The final rerun checked migration enabled for the production name, the exact private data path on D:, and absence of a legacy folder inside the fresh session. All diagnostics were clean. No player or migration code changed for this test.

The larger pack includes the restored shaders and the new combat programs. The executable and native DLL hashes match the preview. The 61 decoded animation records and the 22 model reports are also identical. The player logs Godot's standard experimental render-thread notice when starting the inherited Boost configuration. A separate safe-render launcher is available.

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

The second set of eleven launches used the exact same saves after the two enemy counter corrections. The final state of the purple-gate and opening Heart samples was captured one tick later and one tick earlier respectively. All other recorded endpoint fields matched. The new recording has 639 gameplay frames and three chapters. It shows the confirmed fusion and each gate from the same starting save.

The first-use changes were then rechecked with eleven more launches. All saved ticks, HP values, arrivals and final states matched the second set of launches. The decoded pose tables and all model reports also matched.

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

## Public package and local playtests

The delivery tool at `944d19802` checked all 10,190 game pack entries. The public ZIP has **16 files** with SHA-256 `424db21fc66879157864cbdd3c9a1b2cdd3feb6131398051d191ba997d5ed845`. The PCK, native DLL and executable match the measurements above. The ZIP contains no profile, save, local launcher, junction, backup, test fixture or practice kit. It includes the regular portable safe-rendering command.

The [local delivery workflow](../../boost/PLAYTESTS.md) installs a normal play command and safe-rendering alternative outside the public directory. They point at the same D: profile and take a backup before the first manual launch of each pack. The packaging and verification tools never launch either personal mode. Seven packaging tests used synthetic data. They checked progress across versions, retained snapshots, missing profiles, interrupted backups, archive membership, local paths and linked directories. The two preview modes and root launch command passed the check-only path. Running the ten practice commands twice in disposable test copies produced 20 distinct save directories, each with the expected run bytes and no account profile. These command tests stop before launching a game. The in-game Continue checks are documented separately.

## Performance checks

The [loading comparison](PACING.md) and [six Loop 5 builds](STRESS.md) used the exact release files. All 24 loading launches, six renderer and shutdown controls, six visual launches, six separate portal trials and twelve timed combat launches completed. The five wall sets retained 96, 118, 139, 92 and 89 visible colliders. Both combat replays reproduced their own endpoints in all three trials per version. The regional attack changes affected enemies, outcomes and encounter density. The Night Rocks recording reaches different encounters across the two versions.

## Evidence map

| Check | Relative path under the local workspace |
|---|---|
| Code load, formatting and lint | `logs/release-classes-e-script.log`, `logs/integrated-style11-*.log` |
| Last targeted tests | `logs/focused-accept-b-gut.log`, `logs/power-warm-check-a-gut.log` |
| Shader manifests and scene logs | `qa-boost-stage/build/shader-recording/2b0c31db12f7470ba4c9a9bb351ebc0a/audit.json` |
| Portable coverage and 20 Windows profiles | `qa-boost-stage/build/shader-recording/6eef38cf2c1649a398b7dbbd35153858/audit.json`, `evidence.json`, `logs/retain-keeperB.log` |
| Pack creation | `logs/boost-f.log` |
| Actual character and prop extraction | `QA/RigTrials/run6/report.json` |
| Content, scenery, seed comparison and profile path | `QA/PackCheck/qa-boost-stage-verifyF/review.json` |
| Continue checks, screenshots and recorded interactions | `QA/ExampleRuns/shotsE/summary.json`, `handoff/Zero-Depth-Windows-015RC.mp4` |
| Consecutive Void visits, Spanish restore and both restarts | `QA/Crossings/crossingE/summary.json` |
| Public ZIP and private launchers | `QA/KitTrials/ReleasedA/check.json`, `logs/pkg-unit-B.log`, `logs/delivery-a.log` |
| Paired loads, walls and combat | `Benchmarks/run6/Pacing.md`, `Benchmarks/run6/QA/Runs`, `handoff/Throne-pair.png`, `handoff/Night-pair.png` |
| Heart, regional gallery and reveals | `handoff/index.html` |

## Windows accounts and endurance

On December 30 two standalone launches from the original ZIP reached a cold menu and exited normally. The new user received no progress. The returning user ran Safe, retained 37 of 86 earned fragments, portal access and the exact synthetic Continue hash. The menu observer independently verified disabled and enabled Continue respectively. See `QA/AccountTrials/AccountJ/review.json` for the unmodified game and `QA/AccountTrials/AccountC/review.json` for the separate observer. Both trials are private. The public ZIP stayed unchanged.

Short frame-count deadlines could interrupt loading on the hidden Windows desktop and leave an early exit waiting on a worker. The completed checks used a real frame cap during boot and allowed the menu to initialize fully. A close while the scene is still loading remains a separate edge case.

Automated Windows endurance was waived following the owner's manual five-loop run. The [102-minute campaign replay](ENDURANCE.md) used the headless engine. Its scene outcomes and sampled state do not measure display performance.

[Follow-up gameplay](FOLLOW-UP.md) is verified separately from this candidate.

### Paired startup observations

All 24 observed menu launches finished, covering three fresh and three returning accounts per player and frame limit. The earlier short trial and the overlapping interactive session are excluded. The migration observer measured script updates through menu input becoming available. See `Benchmarks/run6/Playback.md` and `Playback.json` in the private evidence folder.

| Player | Cap | Fresh median | Returning median | Peak update interval |
| --- | --- | --- | --- | --- |
| 4.8 Tuned | Uncapped | 18.684 s | 10.371 s | 93.63 ms |
| Original v0.15.0 | Uncapped | 20.037 s | 11.360 s | 80.85 ms |
| 4.8 Tuned | 60 fps | 20.784 s | 10.694 s | 70.84 ms |
| Original v0.15.0 | 60 fps | 22.024 s | 11.720 s | 64.14 ms |

The preserved build took about one additional second to reach the menu. Neither follow-up preview is part of this comparison. The only rendered endurance evidence is the owner’s manual five-loop run.
