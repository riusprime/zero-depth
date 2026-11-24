# v0.12.5 step 42: the Siege cart as a reward, the bots before and after

Machine: the owner's PC (i7-10700K), Windows, Godot 4.7.2, native debug library copied from the lead's worktree (scons missing). Raw `SIEGEBOT|` lines, unedited.

Command (both runs): `godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_siege_bots.gd -gexit`

## The pace, summed over seeds 5, 6, 7 (from the lines below; no retune, no target)

| Bot | Fight ticks before → after | HP lost before → after | Notes |
|---|---|---|---|
| Gun, plays | 18002 → 11004 (−39 %; 100 s → 61 s a fight) | 4333 → 2478 | breaks every cart (6 of 6), each costs the Engine 706–771 HP over the fight |
| Gun, ignores | 13279 → 12780 (−4 %) | 3105 → 3101 | 3 carts arrived, 3 rages |
| Blade, plays | 7084 → 7643 (+8 %) | 959 → 1049 | now walks to every cart; the break costs the Engine 28–195 HP, cut at the next phase gate (the Blade's fight is fast, its HP already near the gate) |
| Blade, ignores | 6900 → 6900 | 883 → 883 | the Engine dies before its cart arrives (0 rages), unchanged |

The brief's "ignoring the siege costs at least 30 % more HP" check: before, NOT MET for the Gun (225 vs 225 HP); after,
the test reports no pending (Gun: plays 80 siege HP, ignores 375).

## Before: a68ec4c6 (the cart blast hurts the hero; the bot breaks the cart near the Engine)

```
SIEGEBOT| weapon=gun bot=plays seed=5 dead=true ticks=5789 seconds=96.5 max_hp=100 hp_lost=1459 biggest=50 shell=0 shock=40 doom=40 blast=25 other=1354 locks=2 boulders=2 shock_hits=1 shock_covered=0 doom_taken=1 doom_covered=0 carts=2 carts_broken=1 strips=1 shell_cost=0 shock_cost=40 doom_cost=40 blast_cost=25
SIEGEBOT| weapon=gun bot=ignores seed=5 dead=true ticks=4510 seconds=75.2 max_hp=100 hp_lost=1102 biggest=50 shell=70 shock=0 doom=40 blast=0 other=992 locks=2 boulders=2 shock_hits=0 shock_covered=1 doom_taken=1 doom_covered=0 carts=2 carts_broken=0 strips=0 shell_cost=35 shock_cost=0 doom_cost=40 blast_cost=0
SIEGEBOT| weapon=gun bot=plays seed=6 dead=true ticks=5392 seconds=89.9 max_hp=100 hp_lost=1346 biggest=50 shell=0 shock=40 doom=0 blast=0 other=1306 locks=2 boulders=2 shock_hits=1 shock_covered=0 doom_taken=0 doom_covered=1 carts=2 carts_broken=1 strips=1 shell_cost=0 shock_cost=40 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=gun bot=ignores seed=6 dead=true ticks=4081 seconds=68.0 max_hp=100 hp_lost=994 biggest=50 shell=0 shock=0 doom=40 blast=0 other=954 locks=2 boulders=1 shock_hits=0 shock_covered=1 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=40 blast_cost=0
SIEGEBOT| weapon=gun bot=plays seed=7 dead=true ticks=6821 seconds=113.7 max_hp=100 hp_lost=1528 biggest=50 shell=0 shock=40 doom=40 blast=0 other=1448 locks=3 boulders=2 shock_hits=1 shock_covered=0 doom_taken=1 doom_covered=0 carts=2 carts_broken=1 strips=1 shell_cost=0 shock_cost=40 doom_cost=40 blast_cost=0
SIEGEBOT| weapon=gun bot=ignores seed=7 dead=true ticks=4688 seconds=78.1 max_hp=100 hp_lost=1009 biggest=50 shell=35 shock=40 doom=0 blast=0 other=934 locks=2 boulders=2 shock_hits=1 shock_covered=0 doom_taken=0 doom_covered=1 carts=2 carts_broken=0 strips=0 shell_cost=35 shock_cost=40 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=gun over 3 seeds: plays { "ticks": 18002, "hp_lost": 4333, "shell": 0, "shock": 120, "doom": 80, "blast": 25, "other": 4108, "shock_hits": 3, "strips": 3 }, ignores { "ticks": 13279, "hp_lost": 3105, "shell": 105, "shock": 40, "doom": 80, "blast": 0, "other": 2880, "shock_hits": 1, "strips": 0 }
SIEGEBOT| weapon=blade bot=plays seed=5 dead=true ticks=2432 seconds=40.5 max_hp=100 hp_lost=332 biggest=38 shell=0 shock=0 doom=0 blast=0 other=332 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=5 dead=true ticks=2361 seconds=39.4 max_hp=100 hp_lost=298 biggest=38 shell=0 shock=0 doom=0 blast=0 other=298 locks=1 boulders=0 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade bot=plays seed=6 dead=true ticks=2272 seconds=37.9 max_hp=100 hp_lost=337 biggest=38 shell=0 shock=0 doom=0 blast=0 other=337 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=6 dead=true ticks=2228 seconds=37.1 max_hp=100 hp_lost=312 biggest=38 shell=26 shock=0 doom=0 blast=0 other=286 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=26 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade bot=plays seed=7 dead=true ticks=2380 seconds=39.7 max_hp=100 hp_lost=290 biggest=26 shell=0 shock=0 doom=0 blast=0 other=290 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=7 dead=true ticks=2311 seconds=38.5 max_hp=100 hp_lost=273 biggest=26 shell=26 shock=0 doom=0 blast=0 other=247 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=26 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade over 3 seeds: plays { "ticks": 7084, "hp_lost": 959, "shell": 0, "shock": 0, "doom": 0, "blast": 0, "other": 959, "shock_hits": 0, "strips": 0 }, ignores { "ticks": 6900, "hp_lost": 883, "shell": 52, "shock": 0, "doom": 0, "blast": 0, "other": 831, "shock_hits": 0, "strips": 0 }
    [Pending]:  NOT MET, ignoring the siege costs at least 30 % more HP: gun: the siege cost the bot that ignores it 225 HP, the one that plays it 225 HP
    [Pending]:  NOT MET, ignoring the siege costs at least 30 % more HP: gun: the siege cost the bot that ignores it 225 HP, the one that plays it 225 HP
Tests                 2
Passing Tests         1
Risky/Pending         1
```

## After: 344afc15 (run on its code before the commit) (slow start, break = 30 % of the Engine, rage; the bot goes for every cart; `blast` is gone, `break_hp` and `rages` added)

```
SIEGEBOT| weapon=gun bot=plays seed=5 dead=true ticks=3529 seconds=58.8 max_hp=100 hp_lost=848 biggest=50 shell=0 shock=40 doom=0 other=808 locks=1 boulders=1 shock_hits=1 shock_covered=0 doom_taken=0 doom_covered=0 carts=2 carts_broken=2 break_hp=716 rages=0 strips=0 shell_cost=0 shock_cost=40 doom_cost=0
SIEGEBOT| weapon=gun bot=ignores seed=5 dead=true ticks=4052 seconds=67.5 max_hp=100 hp_lost=1090 biggest=50 shell=70 shock=40 doom=40 other=940 locks=2 boulders=2 shock_hits=1 shock_covered=0 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 break_hp=0 rages=1 strips=0 shell_cost=35 shock_cost=40 doom_cost=40
SIEGEBOT| weapon=gun bot=plays seed=6 dead=true ticks=3533 seconds=58.9 max_hp=100 hp_lost=890 biggest=50 shell=0 shock=40 doom=0 other=850 locks=1 boulders=1 shock_hits=1 shock_covered=0 doom_taken=0 doom_covered=0 carts=2 carts_broken=2 break_hp=706 rages=0 strips=0 shell_cost=0 shock_cost=40 doom_cost=0
SIEGEBOT| weapon=gun bot=ignores seed=6 dead=true ticks=4282 seconds=71.4 max_hp=100 hp_lost=1042 biggest=50 shell=70 shock=0 doom=40 other=932 locks=2 boulders=2 shock_hits=0 shock_covered=1 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 break_hp=0 rages=1 strips=0 shell_cost=35 shock_cost=0 doom_cost=40
SIEGEBOT| weapon=gun bot=plays seed=7 dead=true ticks=3942 seconds=65.7 max_hp=100 hp_lost=740 biggest=30 shell=0 shock=0 doom=0 other=740 locks=1 boulders=1 shock_hits=0 shock_covered=1 doom_taken=0 doom_covered=0 carts=2 carts_broken=2 break_hp=771 rages=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0
SIEGEBOT| weapon=gun bot=ignores seed=7 dead=true ticks=4446 seconds=74.1 max_hp=100 hp_lost=969 biggest=50 shell=35 shock=40 doom=40 other=854 locks=2 boulders=2 shock_hits=1 shock_covered=0 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 break_hp=0 rages=1 strips=0 shell_cost=35 shock_cost=40 doom_cost=40
SIEGEBOT| weapon=gun over 3 seeds: plays { "ticks": 11004, "hp_lost": 2478, "shell": 0, "shock": 80, "doom": 0, "other": 2398, "shock_hits": 2, "break_hp": 2193, "rages": 0 }, ignores { "ticks": 12780, "hp_lost": 3101, "shell": 175, "shock": 80, "doom": 120, "other": 2726, "shock_hits": 2, "break_hp": 0, "rages": 3 }
SIEGEBOT| weapon=blade bot=plays seed=5 dead=true ticks=2452 seconds=40.9 max_hp=100 hp_lost=331 biggest=38 shell=0 shock=0 doom=0 other=331 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=1 break_hp=106 rages=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=5 dead=true ticks=2361 seconds=39.4 max_hp=100 hp_lost=298 biggest=38 shell=0 shock=0 doom=0 other=298 locks=1 boulders=0 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 break_hp=0 rages=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0
SIEGEBOT| weapon=blade bot=plays seed=6 dead=true ticks=2686 seconds=44.8 max_hp=100 hp_lost=363 biggest=38 shell=0 shock=0 doom=0 other=363 locks=1 boulders=1 shock_hits=0 shock_covered=1 doom_taken=0 doom_covered=0 carts=1 carts_broken=1 break_hp=195 rages=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=6 dead=true ticks=2228 seconds=37.1 max_hp=100 hp_lost=312 biggest=38 shell=26 shock=0 doom=0 other=286 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 break_hp=0 rages=0 strips=0 shell_cost=26 shock_cost=0 doom_cost=0
SIEGEBOT| weapon=blade bot=plays seed=7 dead=true ticks=2505 seconds=41.8 max_hp=100 hp_lost=355 biggest=26 shell=0 shock=0 doom=0 other=355 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=1 break_hp=28 rages=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=7 dead=true ticks=2311 seconds=38.5 max_hp=100 hp_lost=273 biggest=26 shell=26 shock=0 doom=0 other=247 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 break_hp=0 rages=0 strips=0 shell_cost=26 shock_cost=0 doom_cost=0
SIEGEBOT| weapon=blade over 3 seeds: plays { "ticks": 7643, "hp_lost": 1049, "shell": 0, "shock": 0, "doom": 0, "other": 1049, "shock_hits": 0, "break_hp": 329, "rages": 0 }, ignores { "ticks": 6900, "hp_lost": 883, "shell": 52, "shock": 0, "doom": 0, "other": 831, "shock_hits": 0, "break_hp": 0, "rages": 0 }
Tests                 2
Passing Tests         2
```

## Step 42b: the Doom Shell removed (owner D71), the bots again

Machine: the owner's PC (i7-10700K), Windows, Godot 4.7.2, native debug library copied from the lead's worktree. Base a2141d5b plus the uncommitted step 42b change (the commit SHA is the one that follows it on branch `v0125-s42b`). Command: `godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_siege_bots.gd -gexit` (run in one process with the siege tests: 57 tests, exit 0). The bots no longer print the `doom*` columns, as no Doom Shell exists.

Before: the "After: 344afc15" block above. After (raw lines):

```
SIEGEBOT| weapon=gun bot=plays seed=5 dead=true ticks=3529 seconds=58.8 max_hp=100 hp_lost=848 biggest=50 shell=0 shock=40 other=808 locks=1 boulders=1 shock_hits=1 shock_covered=0 carts=2 carts_broken=2 break_hp=716 rages=0 strips=0 shell_cost=0 shock_cost=40
SIEGEBOT| weapon=gun bot=ignores seed=5 dead=true ticks=4057 seconds=67.6 max_hp=100 hp_lost=995 biggest=50 shell=35 shock=40 other=920 locks=2 boulders=2 shock_hits=1 shock_covered=0 carts=1 carts_broken=0 break_hp=0 rages=1 strips=0 shell_cost=35 shock_cost=40
SIEGEBOT| weapon=gun bot=plays seed=6 dead=true ticks=3533 seconds=58.9 max_hp=100 hp_lost=890 biggest=50 shell=0 shock=40 other=850 locks=1 boulders=1 shock_hits=1 shock_covered=0 carts=2 carts_broken=2 break_hp=706 rages=0 strips=0 shell_cost=0 shock_cost=40
SIEGEBOT| weapon=gun bot=ignores seed=6 dead=true ticks=4282 seconds=71.4 max_hp=100 hp_lost=970 biggest=50 shell=0 shock=0 other=970 locks=2 boulders=2 shock_hits=0 shock_covered=1 carts=1 carts_broken=0 break_hp=0 rages=1 strips=0 shell_cost=0 shock_cost=0
SIEGEBOT| weapon=gun bot=plays seed=7 dead=true ticks=3942 seconds=65.7 max_hp=100 hp_lost=740 biggest=30 shell=0 shock=0 other=740 locks=1 boulders=1 shock_hits=0 shock_covered=1 carts=2 carts_broken=2 break_hp=771 rages=0 strips=0 shell_cost=0 shock_cost=0
SIEGEBOT| weapon=gun bot=ignores seed=7 dead=true ticks=4442 seconds=74.0 max_hp=100 hp_lost=929 biggest=50 shell=35 shock=40 other=854 locks=2 boulders=2 shock_hits=1 shock_covered=0 carts=1 carts_broken=0 break_hp=0 rages=1 strips=0 shell_cost=35 shock_cost=40
SIEGEBOT| weapon=gun over 3 seeds: plays { "ticks": 11004, "hp_lost": 2478, "shell": 0, "shock": 80, "other": 2398, "shock_hits": 2, "break_hp": 2193, "rages": 0 }, ignores { "ticks": 12781, "hp_lost": 2894, "shell": 70, "shock": 80, "other": 2744, "shock_hits": 2, "break_hp": 0, "rages": 3 }
SIEGEBOT| weapon=blade bot=plays seed=5 dead=true ticks=2452 seconds=40.9 max_hp=100 hp_lost=331 biggest=38 shell=0 shock=0 other=331 locks=1 boulders=1 shock_hits=0 shock_covered=0 carts=1 carts_broken=1 break_hp=106 rages=0 strips=0 shell_cost=0 shock_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=5 dead=true ticks=2361 seconds=39.4 max_hp=100 hp_lost=298 biggest=38 shell=0 shock=0 other=298 locks=1 boulders=0 shock_hits=0 shock_covered=0 carts=1 carts_broken=0 break_hp=0 rages=0 strips=0 shell_cost=0 shock_cost=0
SIEGEBOT| weapon=blade bot=plays seed=6 dead=true ticks=2686 seconds=44.8 max_hp=100 hp_lost=363 biggest=38 shell=0 shock=0 other=363 locks=1 boulders=1 shock_hits=0 shock_covered=1 carts=1 carts_broken=1 break_hp=195 rages=0 strips=0 shell_cost=0 shock_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=6 dead=true ticks=2228 seconds=37.1 max_hp=100 hp_lost=312 biggest=38 shell=26 shock=0 other=286 locks=1 boulders=1 shock_hits=0 shock_covered=0 carts=1 carts_broken=0 break_hp=0 rages=0 strips=0 shell_cost=26 shock_cost=0
SIEGEBOT| weapon=blade bot=plays seed=7 dead=true ticks=2505 seconds=41.8 max_hp=100 hp_lost=355 biggest=26 shell=0 shock=0 other=355 locks=1 boulders=1 shock_hits=0 shock_covered=0 carts=1 carts_broken=1 break_hp=28 rages=0 strips=0 shell_cost=0 shock_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=7 dead=true ticks=2311 seconds=38.5 max_hp=100 hp_lost=273 biggest=26 shell=26 shock=0 other=247 locks=1 boulders=1 shock_hits=0 shock_covered=0 carts=1 carts_broken=0 break_hp=0 rages=0 strips=0 shell_cost=26 shock_cost=0
SIEGEBOT| weapon=blade over 3 seeds: plays { "ticks": 7643, "hp_lost": 1049, "shell": 0, "shock": 0, "other": 1049, "shock_hits": 0, "break_hp": 329, "rages": 0 }, ignores { "ticks": 6900, "hp_lost": 883, "shell": 52, "shock": 0, "other": 831, "shock_hits": 0, "break_hp": 0, "rages": 0 }
```

Pace, summed over seeds 5, 6, 7 (no retune, no target):

| Bot | Fight ticks before -> after | HP lost before -> after |
|---|---|---|
| Gun, plays | 11004 -> 11004 | 2478 -> 2478 (it breaks every cart: no arrival, so nothing changed) |
| Gun, ignores | 12780 -> 12781 | 3101 -> 2894 (3 arrivals, 3 rages; the 3 Doom Shells it took are gone) |
| Blade, plays | 7643 -> 7643 | 1049 -> 1049 |
| Blade, ignores | 6900 -> 6900 | 883 -> 883 (the Engine dies before its cart arrives) |
