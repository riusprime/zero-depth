# Combat and lighting in playable 090

[Play the regional route](../../build/Play-Regions-090.cmd) and choose a new run. The launcher uses the separate character playtest profile. Continue resumes its saved route. Seeds 12151695 through 12151697 each start in Wispwood, Silent Belfry and Hanging Market. The regular executable still draws a random route.

The [review gallery](../../build/combat-090/index.html) has four silent recordings and two lighting comparisons per region. The recordings use staged in-engine encounters, a hidden HUD and controlled player movement. Some shots use a closer camera and damage protection. The Stowaways split is triggered on cue. Graftheart's timer arc received a small adjustment after capture.

## What to look for

| Encounter | How to read the attack | Time to react |
| --- | --- | --- |
| [Graftheart](../../build/combat-090/wispwood.mp4) | Bait the thorns across the marked seed and dodge when the direction locks. Look for petal volleys. | 3.40 s to aim and 0.75 s to escape |
| [Tollmaster](../../build/combat-090/belfry.mp4) | Meet the chime on the lit resonator. The last phase adds a second beat. The brass volley leaves a gap through the middle. | 3.50 s per beat, with the plate live for the final 1.15 s |
| [Silk Leviathan](../../build/combat-090/hanging_market.mp4) | Follow the raised marks to both moorings while dodging ribboned bolts. The sequence pulls the ship within reach. | 6.45 s for the sequence |

The nine regional attackers use moving accents on top of the simulation's warning shapes. Follow a thorn as it erupts, the hook as its chain goes taut, or the two edges of a carpet as it gathers speed. At seven simultaneous warnings and impacts the renderer draws fewer decorative strokes. At thirteen it keeps the main strokes and trims secondary arcs. It holds the lower detail for 16 ticks so accents stay stable between beats. Danger boundaries have their own rendering path. On the arrival altar the strokes and warnings follow the height of each tread.

## The Stowaways

[Watch the split](../../build/combat-090/stowaways.mp4). The carrier braces, the lower knife cuts across and the rider stabs down. At death the two imps separate. Each runner has one knife, a short mantle, a closed hood and a faster stride.

The [local preparation script](../../scripts/assets/stowaways_prep.py) uses the single approved source model. Run it from the project root with `--inspect` to check the cuts, then without the flag to rebuild the GLB and update its manifest hash. The projected 4,600 triangle limit applied to Tripo's source. It returned 4,496 triangles. Local cut caps and the solo tunic give 5,016 triangles in the stacked form and 2,324 per runner. They share one 1024 px texture. The live joint poses and VAT use the same [rig](../../src/presentation/world_view/splitter_model.gd).

## Measurements

Static, matched 1080p camera pairs on an RTX 3060, High, 120 frames each. Median GPU time changed by at most 0.039 ms.

| Room | Before, ms | After, ms |
| --- | ---: | ---: |
| Ruins | 4.216 | 4.224 |
| Wispwood | 3.753 | 3.757 |
| Silent Belfry | 3.302 | 3.330 |
| Hanging Market | 2.845 | 2.884 |

The [regional benchmark](../../scripts/checks/regional_frames.gd) used the exported pack with the Godot 4.7.2 console runner. Settings were 1920 × 1080, Forward+, High, proxy shadows, VAT enabled, audio and VSync off. Each scenario measured 240 frames after 90 warmup frames. The stress case adds 48 enemies while a guardian is active and returns the camera to the main hall. Figures are mean and 95th percentile frame times in milliseconds.

| Region | Landmark | Boss | Stress before this pass | Stress after |
| --- | ---: | ---: | ---: | ---: |
| Wispwood | 6.32 / 6.97 | 7.28 / 8.00 | 12.80 / 15.32 | 13.16 / 16.80 |
| Silent Belfry | 6.17 / 6.95 | 7.34 / 8.08 | 13.73 / 16.69 | 14.06 / 16.12 |
| Hanging Market | 6.36 / 7.12 | 7.74 / 8.72 | 13.78 / 18.37 | 13.40 / 18.51 |

The slowest Wispwood and Market samples exceeded the 16.67 ms budget for 60 FPS. This is a short synthetic workload. It does not cover a full late-game run with summons. See the [previous measurements](../../build/studio-pck.txt), [first effects pass](../../build/combat-pck.txt) and [final measurements](../../build/combat-crowd-pck.txt).

The [regression run](../../build/combat-all.txt) covered 276 tests across 37 scripts. The [packed content check](../../build/combat-smoke.txt) and [three-route check](../../build/combat-route.txt) passed.
