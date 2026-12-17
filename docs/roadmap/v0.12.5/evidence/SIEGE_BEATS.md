# Siege Engine beats (v0.12.5 Step 1)

Build: commit `7548e2c5` (on `dc5a4266`); the runs below were made on that exact working tree just before it was
committed. Machine: the owner's PC (i7-10700K), Windows, Godot 4.7.2 headless, native debug library built by
`scripts/native/ensure.sh`. Other agents were using the PC: the times are not timing evidence.

## 1. Beats, cover and views

```
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_siege_cover.gd,res://tests/unit/sim/test_siege_beats.gd,res://tests/unit/presentation/test_siege_views.gd -gexit
```

Exit code 0. Raw lines:

```
    boulders: 200 seeds, 459 raised, 193 pushed the hero out
    beats: 200 seeds x 1920 ticks: { "locks": 223, "carts": 200, "shocks": 75, "heavy_in_calm": 0, "overlaps": 0, "bare": 0 }
Tests                42
Passing Tests        42
Asserts             359
Time              245.873s
```

`overlaps`: ticks with two big beats running at once. `heavy_in_calm`: a mortar or barrage started while a beat ran.
`bare`: a Shockwave that struck with no boulder standing on the tick before.

## 2. Bots, content and the siege e2e

```
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_siege_bots.gd,res://tests/content/test_boss_validation.gd,res://tests/content/test_boss_pace.gd,res://tests/e2e/test_e2e_boss_dodge_3.gd,res://tests/e2e/test_e2e_boss_hazards.gd -gexit
```

Exit code 1: **FAILED**, 25 of 26 tests pass. The failure, raw:

```
- test_ignoring_the_siege_costs_clearly_more
    [Failed]:  [0] expected to be > than [0]:  and a cart
          at line 296
    (four times: blade plays seed 6, blade ignores seed 6, blade plays seed 7, blade ignores seed 7)
Asserts           1358/1362
Time              144.846s
```

The Blade kills the Engine in 46-68 s; its phase 2 is shorter than the new schedule's cart (19 s into the phase,
after the Lock, its calm and the 6 s gap; it was 14 s), so in four of six Blade fights no cart comes. Not retuned:
the lead's and the owner's call (for example a shorter phase-2 gap, or the cart first in phase 2). The 30 % rule
("ignoring the siege costs at least 30 % more") is met for both weapons (no `NOT MET` line was printed). Raw bot
lines:

```
SIEGEBOT| weapon=gun bot=plays seed=5 dead=true ticks=7373 seconds=122.9 max_hp=100 hp_lost=1669 biggest=50 shell=35 shock=80 doom=80 blast=0 other=1474 locks=4 boulders=3 shock_hits=2 shock_covered=0 doom_taken=2 doom_covered=0 carts=3 carts_broken=0 strips=0 shell_cost=35 shock_cost=40 doom_cost=40 blast_cost=0
SIEGEBOT| weapon=gun bot=ignores seed=5 dead=true ticks=9543 seconds=159.1 max_hp=100 hp_lost=2385 biggest=50 shell=105 shock=0 doom=80 blast=0 other=2200 locks=5 boulders=4 shock_hits=0 shock_covered=1 doom_taken=2 doom_covered=0 carts=2 carts_broken=0 strips=0 shell_cost=35 shock_cost=0 doom_cost=40 blast_cost=0
SIEGEBOT| weapon=gun bot=plays seed=6 dead=true ticks=7382 seconds=123.0 max_hp=100 hp_lost=1774 biggest=50 shell=0 shock=40 doom=80 blast=0 other=1654 locks=4 boulders=3 shock_hits=1 shock_covered=0 doom_taken=2 doom_covered=0 carts=2 carts_broken=0 strips=0 shell_cost=0 shock_cost=40 doom_cost=40 blast_cost=0
SIEGEBOT| weapon=gun bot=ignores seed=6 dead=true ticks=9194 seconds=153.2 max_hp=100 hp_lost=2297 biggest=50 shell=105 shock=40 doom=40 blast=0 other=2112 locks=5 boulders=3 shock_hits=1 shock_covered=0 doom_taken=1 doom_covered=1 carts=2 carts_broken=0 strips=0 shell_cost=35 shock_cost=40 doom_cost=40 blast_cost=0
SIEGEBOT| weapon=gun bot=plays seed=7 dead=true ticks=8165 seconds=136.1 max_hp=100 hp_lost=1899 biggest=50 shell=105 shock=40 doom=0 blast=0 other=1754 locks=4 boulders=3 shock_hits=1 shock_covered=0 doom_taken=0 doom_covered=1 carts=2 carts_broken=0 strips=0 shell_cost=35 shock_cost=40 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=gun bot=ignores seed=7 dead=true ticks=9470 seconds=157.8 max_hp=100 hp_lost=2336 biggest=50 shell=140 shock=40 doom=80 blast=0 other=2076 locks=5 boulders=3 shock_hits=1 shock_covered=0 doom_taken=2 doom_covered=0 carts=2 carts_broken=0 strips=0 shell_cost=35 shock_cost=40 doom_cost=40 blast_cost=0
SIEGEBOT| weapon=gun over 3 seeds: plays { "ticks": 22920, "hp_lost": 5342, "shell": 140, "shock": 160, "doom": 160, "blast": 0, "other": 4882, "shock_hits": 4, "strips": 0 }, ignores { "ticks": 28207, "hp_lost": 7018, "shell": 350, "shock": 80, "doom": 200, "blast": 0, "other": 6388, "shock_hits": 2, "strips": 0 }
SIEGEBOT| weapon=blade bot=plays seed=5 dead=true ticks=4098 seconds=68.3 max_hp=100 hp_lost=590 biggest=38 shell=0 shock=0 doom=30 blast=0 other=560 locks=2 boulders=2 shock_hits=0 shock_covered=1 doom_taken=1 doom_covered=0 carts=2 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=30 blast_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=5 dead=true ticks=3087 seconds=51.5 max_hp=100 hp_lost=371 biggest=38 shell=26 shock=0 doom=0 blast=0 other=345 locks=2 boulders=0 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=26 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade bot=plays seed=6 dead=true ticks=3230 seconds=53.8 max_hp=100 hp_lost=421 biggest=38 shell=0 shock=30 doom=0 blast=0 other=391 locks=2 boulders=1 shock_hits=1 shock_covered=0 doom_taken=0 doom_covered=0 carts=0 carts_broken=0 strips=0 shell_cost=0 shock_cost=30 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=6 dead=true ticks=2772 seconds=46.2 max_hp=100 hp_lost=365 biggest=38 shell=26 shock=0 doom=0 blast=0 other=339 locks=2 boulders=0 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=0 carts_broken=0 strips=0 shell_cost=26 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade bot=plays seed=7 dead=true ticks=3108 seconds=51.8 max_hp=100 hp_lost=411 biggest=38 shell=0 shock=0 doom=0 blast=0 other=411 locks=2 boulders=1 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=0 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=7 dead=true ticks=3005 seconds=50.1 max_hp=100 hp_lost=345 biggest=38 shell=52 shock=0 doom=0 blast=0 other=293 locks=2 boulders=0 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=0 carts=0 carts_broken=0 strips=0 shell_cost=26 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=blade over 3 seeds: plays { "ticks": 10436, "hp_lost": 1422, "shell": 0, "shock": 30, "doom": 30, "blast": 0, "other": 1362, "shock_hits": 1, "strips": 0 }, ignores { "ticks": 8864, "hp_lost": 1081, "shell": 104, "shock": 0, "doom": 0, "blast": 0, "other": 977, "shock_hits": 0, "strips": 0 }
```

## 3. "Behind a boulder and still took damage" (F16, owner's follow-up)

The cause found in the code: the cover read was a single 0.05 m line from the Engine's centre to the hero's centre
(`EnemyAi.sees_player`), while the hero's body is 0.35 m in radius and the teal shadow is the boulder's exact
silhouette. A hero with most of its body in the shadow but its centre just past the edge was seen and hit.
`test_a_hero_mostly_behind_a_boulder_is_covered_though_its_centre_peeks_out` builds that case and asserts the old
line sees the hero (`sees_player` true) while the new rule covers it. A second way to lose cover existed before this
step: the Lock ran on its own clock, so a shell could land during a Shockwave's windup and crumble the oldest boulder
over the cap; with the beats a Lock never runs during a Shockwave. Which of the two the owner met cannot be told
from the code: `OWNER ONLY` (a replay of that moment).

## Goldens and hashes

No golden file changed. The siege's hashed fields changed (`sg_beat_*` added; `sg_lock_due`, `sg_landed`,
`sg_held`, `sg_doom_due` removed), so a Siege Engine fight's state hash differs from before.

## Owner checks

Whether the fight now reads one beat at a time, and whether the cart's glow, arrow and fuse draw the eye: `OWNER ONLY`.

## 4. Step 1c: the cart first in phase 2, a 2 s gap in phase 3 (lead's decisions)

Build: commit `316945db`. Sections 1 and 2 above are from `7548e2c5` and are kept as history.

Run A, on 316945db's `src`/`data` (only tests changed after it):

```
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_siege_cover.gd,res://tests/unit/sim/test_siege_beats.gd,res://tests/unit/presentation/test_siege_views.gd,res://tests/unit/sim/test_siege_bots.gd,res://tests/content/test_boss_validation.gd -gexit
```

Exit code 1. 51 of 56 pass, 4 fail, 1 pending. The failures were tests that still expected the old order or the
old phase-3 gap of 0 (cover: boulder flood, save mid-fight; beats: lock count, phase-3 schedule). Those tests were
updated, then re-run:

```
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_siege_cover.gd,res://tests/unit/sim/test_siege_beats.gd -gexit
    boulders: 200 seeds, 459 raised, 193 pushed the hero out
    beats: 200 seeds x 2400 ticks: { "locks": 217, "carts": 200, "shocks": 75, "heavy_in_calm": 0, "overlaps": 0, "bare": 0 }
Tests                32
Passing Tests        31
Failing Tests         1      (the save mid-fight test: no boulder yet at 34 s)
```

That test now runs the fight until a boulder stands. Re-run alone:

```
godot ... -gtest=res://tests/unit/sim/test_siege_cover.gd -gunit_test_name=test_deterministic -gexit
exit 0; Tests 1, Passing Tests 1
```

Bots (Run A): every fight meets a cart now (`and a cart` passes). The 30 % rule is **NOT MET**. Raw:

```
    [Pending]:  NOT MET, ignoring the siege costs at least 30 % more HP: gun: the siege cost the bot that ignores it 140 HP, the one that plays it 230 HP; blade: the siege cost the bot that ignores it 116 HP, the one that plays it 120 HP
SIEGEBOT| weapon=gun bot=plays seed=5 dead=true ticks=5777 seconds=96.3 max_hp=100 hp_lost=1433 biggest=50 shell=0 shock=40 doom=0 blast=25 other=1368 locks=2 boulders=1 shock_hits=1 shock_covered=0 doom_taken=0 doom_covered=0 carts=2 carts_broken=1 strips=1 shell_cost=0 shock_cost=40 doom_cost=0 blast_cost=25
SIEGEBOT| weapon=gun bot=ignores seed=5 dead=true ticks=5023 seconds=83.7 max_hp=100 hp_lost=1325 biggest=50 shell=35 shock=0 doom=0 blast=0 other=1290 locks=2 boulders=0 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=1 carts=1 carts_broken=0 strips=0 shell_cost=35 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=gun bot=plays seed=6 dead=true ticks=6383 seconds=106.4 max_hp=100 hp_lost=1520 biggest=50 shell=35 shock=0 doom=40 blast=25 other=1420 locks=2 boulders=1 shock_hits=0 shock_covered=1 doom_taken=1 doom_covered=0 carts=2 carts_broken=1 strips=1 shell_cost=35 shock_cost=0 doom_cost=40 blast_cost=25
SIEGEBOT| weapon=gun bot=ignores seed=6 dead=true ticks=5145 seconds=85.8 max_hp=100 hp_lost=1398 biggest=50 shell=70 shock=0 doom=0 blast=0 other=1328 locks=2 boulders=0 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=1 carts=1 carts_broken=0 strips=0 shell_cost=35 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=gun bot=plays seed=7 dead=true ticks=6738 seconds=112.3 max_hp=100 hp_lost=1381 biggest=50 shell=0 shock=40 doom=0 blast=25 other=1316 locks=3 boulders=1 shock_hits=1 shock_covered=0 doom_taken=0 doom_covered=0 carts=2 carts_broken=2 strips=2 shell_cost=0 shock_cost=40 doom_cost=0 blast_cost=25
SIEGEBOT| weapon=gun bot=ignores seed=7 dead=true ticks=5613 seconds=93.5 max_hp=100 hp_lost=1229 biggest=50 shell=35 shock=0 doom=0 blast=0 other=1194 locks=2 boulders=0 shock_hits=0 shock_covered=0 doom_taken=0 doom_covered=1 carts=2 carts_broken=0 strips=0 shell_cost=35 shock_cost=0 doom_cost=0 blast_cost=0
SIEGEBOT| weapon=gun over 3 seeds: plays { "ticks": 18898, "hp_lost": 4334, "shell": 35, "shock": 80, "doom": 40, "blast": 75, "other": 4104, "shock_hits": 2, "strips": 4 }, ignores { "ticks": 15781, "hp_lost": 3952, "shell": 140, "shock": 0, "doom": 0, "blast": 0, "other": 3812, "shock_hits": 0, "strips": 0 }
SIEGEBOT| weapon=blade bot=plays seed=5 dead=true ticks=3615 seconds=60.3 max_hp=100 hp_lost=465 biggest=38 shell=0 shock=30 doom=30 blast=0 other=405 locks=1 boulders=1 shock_hits=1 shock_covered=0 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=30 doom_cost=30 blast_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=5 dead=true ticks=3087 seconds=51.5 max_hp=100 hp_lost=375 biggest=38 shell=0 shock=0 doom=30 blast=0 other=345 locks=1 boulders=0 shock_hits=0 shock_covered=0 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=30 blast_cost=0
SIEGEBOT| weapon=blade bot=plays seed=6 dead=true ticks=3299 seconds=55.0 max_hp=100 hp_lost=461 biggest=38 shell=0 shock=0 doom=30 blast=0 other=431 locks=1 boulders=1 shock_hits=0 shock_covered=0 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=30 blast_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=6 dead=true ticks=2921 seconds=48.7 max_hp=100 hp_lost=409 biggest=38 shell=0 shock=0 doom=30 blast=0 other=379 locks=1 boulders=0 shock_hits=0 shock_covered=0 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=30 blast_cost=0
SIEGEBOT| weapon=blade bot=plays seed=7 dead=true ticks=3410 seconds=56.8 max_hp=100 hp_lost=409 biggest=38 shell=0 shock=0 doom=30 blast=0 other=379 locks=1 boulders=1 shock_hits=0 shock_covered=1 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=0 shock_cost=0 doom_cost=30 blast_cost=0
SIEGEBOT| weapon=blade bot=ignores seed=7 dead=true ticks=3017 seconds=50.3 max_hp=100 hp_lost=389 biggest=38 shell=26 shock=0 doom=30 blast=0 other=333 locks=1 boulders=0 shock_hits=0 shock_covered=0 doom_taken=1 doom_covered=0 carts=1 carts_broken=0 strips=0 shell_cost=26 shock_cost=0 doom_cost=30 blast_cost=0
SIEGEBOT| weapon=blade over 3 seeds: plays { "ticks": 10324, "hp_lost": 1335, "shell": 0, "shock": 30, "doom": 90, "blast": 0, "other": 1215, "shock_hits": 1, "strips": 0 }, ignores { "ticks": 9025, "hp_lost": 1173, "shell": 26, "shock": 0, "doom": 90, "blast": 0, "other": 1057, "shock_hits": 0, "strips": 0 }
```

Read of the numbers, not a retune: the bot that plays now breaks the early cart near the Engine and takes its blast
(25 each, `blast=75` for the Gun), and gets hit by Shockwaves it tried to hide from (Gun `shock_hits` 2 against 0);
the bot that ignores lets the cart arrive and its Doom Shell missed it in 4 of 6 fights (`doom_covered`).

The Gun bot's hiding (lead: left as is): in both runs the bot that plays takes more Shockwave hits than the one
that ignores (4 against 2 in section 2; 2 against 0 here). Why was not looked into (its `_hide` walks to the
nearest spot behind a boulder once the windup starts); NOT YET RUN: a trace of those hits.

## 5. Step 30: the shared rhythm (R26, R27, R28, R31)

Build: the working tree of `3a38b453` (branch `v0125-beats`), before that commit's test-file edits and its one-line
`BossBeats.may_pick` change (which only reaches a lab whose phase has no great javelin). Machine: the owner's PC,
Windows, Godot 4.7.2 headless, native debug library. Other agents were using the PC, so the times are not timing
evidence. Base for comparison: `898821dc` (step 29 merged), run in the same worktree with the step-30 work stashed.

What changed for the Siege Engine: the first beat of a phase comes 3 s after the kneel (was 6 s). The phase's first
round has the calm only, with no gap. The order is unchanged (R27). The light attacks are unchanged (R28). A shell whose
boulder does not fit where it lands puts it at the nearest spot within 3 m that does fit. A Shockwave with no boulder
standing waits one Lock's length, then is passed (R31).

```
godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_boss_beats.gd,res://tests/unit/sim/test_siege_beats.gd,...,res://tests/unit/sim/test_siege_bots.gd,res://tests/unit/sim/test_tide_bots.gd,res://tests/unit/sim/test_warlord_bots.gd -gexit
```

The beats test, raw:

```
    beats: 200 seeds x 2400 ticks: { "locks": 297, "carts": 200, "shocks": 100, "heavy_in_calm": 0, "overlaps": 0, "bare": 0 }
```

The bots: `a Target Lock came` now passes in every fight. It was red after step 29 on the base: 4 failed asserts,
every one from a Blade fight with `locks=0`. The asserts were not edited. The 30 % rule: **NOT MET** for the Gun, and
met for the Blade (no NOT MET line for it). Raw:

```
    [Pending]:  NOT MET, ignoring the siege costs at least 30 % more HP: gun: the siege cost the bot that ignores it 225 HP, the one that plays it 225 HP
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
```

The same bots on the base `898821dc`: `NOT MET`, Gun 190 HP (ignores) against 205 HP (plays), Blade 90 against 90.
The Shockwave seen in the fights, counted as shock_hits plus shock_covered:

| | Gun plays | Gun ignores | Blade plays | Blade ignores |
|---|---|---|---|---|
| Base `898821dc` | 3 of 3 fights | 0 of 3 | 0 of 3 | 0 of 3 |
| Step 30 | 3 of 3 | 3 of 3 | 0 of 3 | 0 of 3 |

The fighter who stands up close (the Gun bot that ignores the siege) now meets the Shockwave in every fight: R31
works. The Blade fights last 37–41 s. Each meets 1 Lock and 1 cart, and phase 3 ends before its Shockwave is due.
That is reported here, not retuned.

Hash: the siege's beat fields now live in the shared `beat_*` block (Step 30a), so a Siege Engine fight's state
hash changed. No golden file changed (`tests/golden`: exit 0).
