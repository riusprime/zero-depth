# Living floors • Implementation log

## Where we are

On the gameplay branch based on Boost main 0ba5a804. The [four steps](PLAN.md) were agreed for a playtest. No version bump, release export, art or native changes. Worktree tests use Godot 4.7.2.stable.official.ed1daf0bf with the matching debug extension, private user data and fixed 60 Hz simulation. Scripted combat is a check on difficulty. Final feel and frame rate are for the owner to playtest.

| Step | Local commit | Result |
| --- | --- | --- |
| Plan | 3f1291a8 | Design, exclusions, numerical starting points and checks |
| 1 | 8980e8d8 | Recovery and surge timing implemented |
| 2 | Pending | Pressure signals and first tuning pass |
| 3 | | Pack choices and formations |
| 4 | | Regional tendencies |

## 1 • Recovery and surges

A Quiet ending with more than two enemies within 8 m starts at a 700 per mille interval. It returns linearly to 400 over at most six seconds of Build-up. Otherwise the original first and sustained pace remains. A running surge and local crowd together set a 550 per mille lower bound on the Build-up interval. A due surge waits through Pull back, Quiet or a busy Peak. Both a delayed start and time held in a room shift subsequent windows to keep the rolled gaps. A started surge still runs through Quiet. Continuing a pre-change snapshot starts with zero refill ticks.

- Formatting and lint clean. Focused GUT on intensity_director, intensity_fairness, horde_surges and campaign_pressure passed 42/42 tests (753 assertions), including old saves, room holds, full cap and a delayed second cue.
- The floor-1 Blade probe in `scripts/checks/director_fairness.gd` runs each profile for 300 s with 5 m leash and full heals below 15% HP. The Boost baseline for seeds 11–15 averaged 17.8 / 24.3 / 30.0 kills per minute and 7.6 / 7.2 / 6.6 refills of HP for weak / expected / strong. One new seed-11 run fell from 337 to 283 total kills. Check all seeds and keep this sample visible when judging the final tune.


## 2 • Read local danger

The standing calculation now requires at least four living enemies within 8 m before a slow kill rate can grant assistance. Low HP still works independently. A single actor pass counts the 3 m and 8 m bands and checks attack state. A rotating sample of up to 32 projectiles every six ticks examines the next 24 ticks for a near pass. One committed attack and one plausible projectile can each make a wall query per sample. No new damage or invulnerability rules.

| Signal | Current tuning during Build-up |
| --- | --- |
| First close enemy, hit and close kill | Same gains as Boost |
| Extra bodies in 3 m | Up to an extra sixth of the base close rate with four or more |
| Approaching hostile shot or committed attack | +4 once per 30 ticks shared between them |
| Actual hostile hit avoided by dash immunity | +10 once per 45 ticks |
| Kill outside 3 m through 16 m while already threatened | +2 once per 30 ticks. This cannot extend combat by itself |
| All secondary signals | 45 points total until the next Quiet ends. Included in saves and hashes |

The first full five-seed pass after step 1 gave 16.0 / 21.2 / 28.6 kills per minute. A 75-point limit and shorter 600-to-400 return over three seconds gave 14.6 / 22.4 / 26.6. Both reduced throughput. Reduce the extra signals, ease from 560 to 400 over at most **two** seconds, cancel the taper on a clear and keep 480 as the floor only for a crowded live surge. Keep the original curve and thresholds.

The default scripted check uses SaveLab, which omits the regional critter. Added an opt-in `campaign=1` path using FloorPlan, plus observed HP loss, death, surge count and five-second return counts. Test the identical script on a clean export of the base commit and the candidate. A 100-second smoke test observed a surge in the actual floor builder.

- The six focused GUT scripts including damage and world snapshots passed 71/71 (7,589 assertions). An initial migration fixture had tried to apply an old save to a stepped world containing dynamic doors. Rebuilt the same floor as Continue does and retained the strict geometry check. After retuning, the five pacing and damage scripts passed 55/55 (834 assertions).
- Formatting and lint clean for the simulation, tests and probe before numerical retuning. Recheck all touched scripts at handoff.
