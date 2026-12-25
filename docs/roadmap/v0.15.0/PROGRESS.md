# Living floors • Implementation log

## Where we are

On the gameplay branch based on Boost main 0ba5a804. The [four steps](PLAN.md) were agreed for a playtest. No version bump, release export, art or native changes. Worktree tests use Godot 4.7.2.stable.official.ed1daf0bf with the matching debug extension, private user data and fixed 60 Hz simulation. Scripted combat is a check on difficulty. Final feel and frame rate are for the owner to playtest.

| Step | Local commit | Result |
| --- | --- | --- |
| Plan | 3f1291a8 | Design, exclusions, numerical starting points and checks |
| 1 | Pending | Recovery and surge timing implemented |
| 2 | | Pressure signals |
| 3 | | Pack choices and formations |
| 4 | | Regional tendencies |

## 1 • Recovery and surges

A Quiet ending with more than two enemies within 8 m starts at a 700 per mille interval. It returns linearly to 400 over at most six seconds of Build-up. Otherwise the original first and sustained pace remains. A running surge and local crowd together set a 550 per mille lower bound on the Build-up interval. A due surge waits through Pull back, Quiet or a busy Peak. Both a delayed start and time held in a room shift subsequent windows to keep the rolled gaps. A started surge still runs through Quiet. Continuing a pre-change snapshot starts with zero refill ticks.

- Formatting and lint clean. Focused GUT on intensity_director, intensity_fairness, horde_surges and campaign_pressure passed 42/42 tests (753 assertions), including old saves, room holds, full cap and a delayed second cue.
- The floor-1 Blade probe in `scripts/checks/director_fairness.gd` runs each profile for 300 s with 5 m leash and full heals below 15% HP. The Boost baseline for seeds 11–15 averaged 17.8 / 24.3 / 30.0 kills per minute and 7.6 / 7.2 / 6.6 refills of HP for weak / expected / strong. One new seed-11 run fell from 337 to 283 total kills. Check all seeds and keep this sample visible when judging the final tune.
