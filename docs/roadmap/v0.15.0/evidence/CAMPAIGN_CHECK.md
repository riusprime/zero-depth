# Campaign pressure check

Local gameplay revision `a4f516e8` on Boost main `0ba5a80499af5b84ae689fce2642774d7d8d141c`. Godot 4.7.2.stable.official.ed1daf0bf, matching Windows Boost debug extension, private data folders, headless fixed 60 Hz. No export or frame-rate measurement. [Plan](../PLAN.md) · [Playtest starts](../PLAYTEST.md) · [All paired records](MATCHED_RUNS.csv) · [Raw excerpts](CHECKS.md)

## Decision

Keep the original enemy stats, curve and caps. The campaign bot killed 5,335 enemies against 5,067 on Boost, **5.3% more per minute**. Average HP loss was **3.6% lower**. Every campaign pair had the same number of surge cues. All three profiles cleared more enemies per minute in the full campaign. The sample supports a playtest. It leaves a real possibility that some runs feel easier, especially with a stationary ranged build or an unusually favorable spread of attack angles.

At the end of Quiet there were 6.0 living enemies on average, down from 8.3. After five seconds there were 16.1, close to the prior 16.7. The strongest change appears at the end of recovery. Average population over the entire run was 11.7% lower. Keep an eye on how much travel time feels empty and whether the next fight ramps up too soon.

## Campaign floors

Each cell gives **Boost → candidate**. Values are per-run averages except cue totals and the paired population samples. The last population column gives counts at Quiet exit and five seconds later on each version. There were 186 completed samples on Boost and 196 on the candidate. A cue counts when a surge starts. The alive cap can still prevent some members from entering.

| Blade damage | Kills/min | HP lost | Emergency heals | Mean alive | Alive while sending | Quiet exit to +5 s | Cues |
| --- | ---: | ---: | ---: | ---: | ---: | --- | ---: |
| 0.4× | 28.42 → 31.04 | 753.3 → 735.0 | 7.60 → 7.20 | 13.58 → 11.52 | 11.20 → 10.41 | 10.0 to 18.5 → 7.0 to 17.2 | 14 → 14 |
| 1× | 34.98 → 36.38 | 665.4 → 637.5 | 6.50 → 6.20 | 11.90 → 10.66 | 10.75 → 10.08 | 7.7 to 15.6 → 5.5 to 15.4 | 14 → 14 |
| 2.5× | 37.94 → 39.28 | 614.5 → 588.4 | 6.00 → 5.70 | 11.63 → 10.58 | 11.18 → 10.84 | 7.2 to 16.0 → 5.3 to 15.8 | 14 → 14 |
| All | 33.78 → 35.57 | 677.7 → 653.6 | 6.70 → 6.37 | 12.37 → 10.92 | 11.04 → 10.44 | 8.3 to 16.7 → 6.0 to 16.1 | 42 → 42 |

- Seeds 11–15 gave 34.49 → 35.49 kills/min and 679.5 → 633.4 HP lost. Seeds 21–25 gave 33.07 → 35.64 and 676.0 → 673.9. The follow-up sample is useful because it did not drive the first tuning pass.
- In 20 of the 30 pairs the bot lost less HP. Seed 14 at 1× went from 697 to 495 HP lost with 27 more kills. Seed 11 at 2.5× went from 564 to 727 HP lost with 12 fewer kills. These are the largest shifts in either direction. A single seed is a poor proxy for the whole game.
- The largest net increase in living enemies over one tick was five on both versions. Simultaneous deaths can hide arrivals in this observation. Unit tests separately check that ordinary and surge members share the correct remaining slots.

## Ordinary packs only

The SaveLab floor omits the regional horde critter. This isolates ordinary pressure and formation behavior. There were 185 and 196 completed recovery samples respectively. The same seeds and damage settings were used.

| Blade damage | Kills/min | HP lost | Emergency heals | Mean alive | Alive while sending | Quiet exit to +5 s | Cues |
| --- | ---: | ---: | ---: | ---: | ---: | --- | ---: |
| 0.4× | 19.70 → 20.46 | 771.3 → 757.5 | 7.80 → 7.60 | 12.53 → 10.13 | 10.28 → 8.85 | 9.8 to 17.5 → 6.7 to 14.3 | 0 → 0 |
| 1× | 24.46 → 27.14 | 720.2 → 636.2 | 7.20 → 6.40 | 11.54 → 10.18 | 10.15 → 10.00 | 8.4 to 17.2 → 6.2 to 15.5 | 0 → 0 |
| 2.5× | 30.62 → 28.58 | 621.0 → 649.8 | 6.40 → 6.50 | 10.72 → 9.66 | 10.62 → 9.46 | 6.0 to 15.7 → 5.8 to 15.1 | 0 → 0 |
| All | 24.93 → 25.39 | 704.2 → 681.2 | 7.13 → 6.83 | 11.60 → 9.99 | 10.35 → 9.44 | 8.1 to 16.8 → 6.3 to 14.9 | 0 → 0 |

The strong profile fell from 30.00 to 26.36 kills/min in the first five seeds. The ten-seed difference was 6.7% with slightly more HP lost. The standard profile lost 11.7% less HP in this scenario, a larger reduction than in the campaign. Ordinary seed 11 finished with 318 kills across the three profiles against 337 on Boost and 283 with the first return settings. A powerful build feeling starved, or a mid-strength one avoiding most pressure, should be reported with the seed and recent fight. No profile lost 10% or more throughput across either ten-seed set.

## What was measured

- Ten run seeds per scenario, three Blade damage multipliers, two scenarios, two gameplay versions. Each run stepped 18,000 input frames. FightBot was steered back toward the start after moving more than 5 m away. A full heal below 15% HP kept it in the fight. No deaths were recorded. This cannot measure death rate, escape-route usability or how a player values a breather.
- HP lost sums positive decreases across individual simulation steps before forced heals. It can miss same-step healing. The other numbers are cumulative kills per five minutes, emergency heals and whole-floor living enemy counts, including survivors far from the player. Sending means Build-up or Peak. Individual population means are logged at one decimal place and then averaged.
- Each completed return samples the first Build-up frame after Quiet and the frame 300 steps later. Only matched exits with enough time left contribute. In the CSV, divide each sum by its sample count or sum both columns across the selected rows before dividing. Cues, observed net arrivals and heals are separate fields.
- Combat used the first floor. The other builds, depths and regions are covered by targeted fixtures, save continuations and first-pack checks. Later high-density gameplay, actual movement through doors, a non-Blade build and frame pacing are priorities for human play.

## Reproduce the comparison

Use separate project and user-data directories. Begin with a clean copy of each revision and the matching local Boost extension. In the baseline copy use the same [director check](../../../../scripts/checks/director_fairness.gd) from the candidate while keeping the simulation and content at Boost. The early baseline output labeled some extended Quiets differently. None of the numbers in these tables uses that label. Run from each project root. Split the seed list into two groups of five if desired.

```text
godot --headless --path . --editor --import --quit
godot --headless --path . --fixed-fps 60 -s scripts/checks/director_fairness.gd -- campaign=1 seeds=11,12,13,14,15,21,22,23,24,25 seconds=300 log=0
godot --headless --path . --fixed-fps 60 -s scripts/checks/director_fairness.gd -- campaign=0 seeds=11,12,13,14,15,21,22,23,24,25 seconds=300 log=0
```

Save stdout separately for each run. Each invocation also replaces its own project’s `build/director_fairness.txt`. The two log lines to join on seed and profile begin with `RUN` (the kills line) and `CHECK`. The CSV contains no player data.

## Other checks

- The real-floor fixture sampled six anchors in each of eight generated regions. With four members per line, wedge and file and eight per loose group, 40 lines, 33 wedges, 33 files and 32 loose groups fit at 48 points per shape. Original rings remained the fallback. This measures fit at the sampled positions. It does not estimate how often players will see a formation.
- Nine fresh Blade runs verified the first cycle, the opening region and persistence through live tuning. The [seed guide](../PLAYTEST.md) gives the runs. Boss selection remains with the campaign’s original pools and guardians.
- A local compatibility check wrote true Boost saves in a private folder for Blade, Gun, Summoner and Engineer. It used seed 223391, temporary invulnerability and empty input through the sixth surge member. At tick 3840, the surge was at tick 74. The candidate restored each original state hash with the surge running. Two independent continuations of 1,200 frames each agreed at every one-second checkpoint, 80 comparisons total. Gameplay after loading follows the new rules.
- See the [implementation log](../PROGRESS.md) for the automated test groups, limitations and remaining manual checks.
