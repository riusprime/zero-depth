# Loading and combat in Windows Boost

[Release checks](QA.md) · [Five-loop stress test](STRESS.md) · [Campaign](ENDURANCE.md) · [Recovery](DELIVERY.md)

## What the comparison measures

The reference is the preserved Godot 4.8 Tuned player. Both releases use the same six-patch Windows x64 template and the same release DLL. The production version stores its profile under Zero Depth 090 Boost. Each trial redirects that location to a fresh folder on D:. Only the immediately following return reuses that trial's profile. The operating system and GPU driver caches are shared. Each pair alternates which executable runs first. An independent monitor checks that no other game instance overlaps the measurement.

The test PC has an Intel Core i7-10700K, 32 GB RAM and an NVIDIA GeForce RTX 3060. The comparison uses the Forward+ renderer at 2560 × 1440, native resolution, TAA, high lighting, high shadows, high effect density and enemy VAT. VSync, ambient occlusion and glow are off. Trials use an uncapped frame rate or the in-game 60 FPS limit. The regular render thread and fixed 60 Hz simulation are active. The sound driver is silent and the measurement window takes no screenshots.

For each frame limit, three empty application profiles and three matching returns select Blade, start the Belfry on seed 1239528712, pass through Starfall and Wispwood and make two death restarts in Red Canyon. These 12 launches and 60 loads run once per build in each round. The five wall counts are 96, 118, 139, 92 and 89.

Each load timing starts at the input that initiates the transition and stops when the player regains control. The cover may lift earlier. The reported intervals measure time between game updates. Partial handoff frames are itemized in the boundary file. Counts use the complete intervals ending before control. Startup, Hall and character selection have their own windows, starting after the test controller initializes. The timings do not measure display presentation or the interval from launching Windows to the first script update.

## What changed during testing

The first Windows preview passed gameplay and graphics checks. On a fresh profile it still built twelve renderer programs from source that previously shipped with the 4.8 player. All six independent profiles had exactly the same misses. The 17 editor sessions had recovered 695 of 751 prior groups and added 134. A Starfall practice run and a crowded battle independently produced two further matching groups.

The revised pack restores every previously shipped group, adds those two, and keeps the editor recording intact. The two archives share no entries. All 887 programs were checked individually against the inputs. The revised player generated zero additional Vulkan groups on all six fresh profiles.

| Earlier test | Intervals over 33 ms in 60 loads | At least 100 ms | At least 200 ms | Worst load gap | Startup gaps at least 100 ms |
|---|---:|---:|---:|---:|---:|
| Tuned, first comparison | 60 | 3 | 2 | 996.71 ms | 3 |
| First preview · 829 groups | 74 | 14 | 2 | 755.27 ms | 25 |
| Tuned, second comparison | 62 | 1 | 1 | 246.55 ms | 3 |
| Revised archives · 887 groups | 68 | 5 | 0 | 133.22 ms | 1 |

Localized spikes affected both builds. A job name in a trace is a clue to concurrent work and cannot by itself establish the cause. The repeatable first-floor gap survived the archive correction. Four of the five remaining gaps above 100 ms occurred at that point. On three uncapped launches, the interval immediately following hidden surface setup lasted 120.89, 131.56 and 133.22 ms.

### First-use effects

Four isolated probes used the same route. They are separate from the paired release numbers.

- Registering all hidden scene children earlier still gave 130.97 and 131.05 ms gaps. The change was discarded.
- Omitting the nine new power samples for diagnosis reduced that specific interval to 60.58 ms. An unrelated first-floor task took 240.51 ms on that run. All nine effects remain enabled in the game.
- Using the safe render thread left a 91.91 ms gap during surface setup. Several other intervals became longer. The normal renderer remains the default.
- Drawing the nine power samples together in a separate warmup behind the closed cover gave 63.98 and 45.64 ms first-floor peaks uncapped, and 33.06 and 32.79 ms capped. On those two capped routes all ten load peaks stayed below 35 ms. One uncapped Starfall transition still reached 101.88 ms. The two smaller batches cost around a quarter of a second of additional first-entry time in the uncapped sample. Headless checks and synchronous tools still build one group.

## Final paired load results

The release player `run6` uses both fixes. Its six independent caches compiled zero portable Vulkan groups outside the archives. The controller, settings, rendering template, native DLL and reference pack matched the previous rounds. For the raw measurements, use `Benchmarks/run6/Pacing.md`, `pacing.json`, `QA/FrameBudget/release-routes` and the matching `QA/Loading/release*` and `QA/Quiet/release*` records under the same benchmark folder.

All 24 launches passed, with 60 loads for each build. The new build had **zero complete load intervals of 100 ms or more**. The longest interval was 96.89 ms during a fresh Starfall gate. The first-floor peak was 49.66 ms uncapped and 58.32 ms with the 60 FPS cap. All 58 intervals above 33 ms occurred with the loading screen fully closed. Outside that section the maximum was 18.06 ms during the transitions. The matched Tuned build had 52 intervals above 33 ms and zero of 100 ms or more. During the separate startup window both builds had two gaps of at least 100 ms, peaking at 142.33 ms on this release and 180.65 ms on Tuned.

The table gives median waits in seconds, then the 99th percentile and maximum interval between updates in milliseconds. Each first-floor row covers three starts. Gate and restart columns each cover six visits. The five-wait total is the median of the route totals.

| Build | FPS | Profile | First floor | Gate | Restart | Five waits | p99 ms | Peak ms | Over 33 ms |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|
| Tuned | Uncapped | New | 13.115 | 6.508 | 6.929 | 39.989 | 8.56 | 79.47 | 7 |
| 0.15.0 | Uncapped | New | 13.730 | 6.659 | 6.996 | 41.087 | 8.47 | 96.89 | 7 |
| Tuned | Uncapped | Return | 13.313 | 6.394 | 6.903 | 40.033 | 9.16 | 42.59 | 8 |
| 0.15.0 | Uncapped | Return | 13.768 | 6.491 | 6.987 | 40.802 | 9.07 | 47.09 | 9 |
| Tuned | 60 | New | 15.481 | 6.875 | 8.061 | 45.282 | 24.53 | 38.62 | 12 |
| 0.15.0 | 60 | New | 16.414 | 7.075 | 8.141 | 46.796 | 24.39 | 34.38 | 12 |
| Tuned | 60 | Return | 17.198 | 6.834 | 8.052 | 47.038 | 25.53 | 71.67 | 25 |
| 0.15.0 | 60 | Return | 17.845 | 7.017 | 8.199 | 48.229 | 26.02 | 58.32 | 30 |

**Remaining cost.** Median first entry takes 0.46 to 0.93 seconds longer. Over five waits the additional time is 0.77 to 1.51 seconds. Median peak working set increased by 222 to 242 MiB and sampled graphics memory by 19 to 43 MiB. The largest of the four release group medians was 5,612 MiB of working set and 2,641 MiB of graphics memory. These figures describe this PC and the tested routes. They cannot establish a frame-time limit elsewhere.
