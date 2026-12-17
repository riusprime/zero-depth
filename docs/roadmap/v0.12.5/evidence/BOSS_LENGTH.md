# BOSS_LENGTH: every boss fight 10-15 % shorter (v0.12.5 Step 29)

**Question.** Does cutting boss HP by 12 % (a starting value) make the boss fights 10-15 % shorter on the bots' mean?

**Build.** Base `aeefe649`; after `80f9782c` (the data change only). Owner's PC, Windows, Godot 4.7.2, native debug library,
`--headless --fixed-fps 60`, a quiet-ish machine (other Godot processes ran; fight lengths are sim ticks, so not timing-sensitive).

## What changed (data only)
- `data/bosses/*.tres` `hp` x 0.88: Gatekeeper 1750 to 1540, Warlord 1750 to 1540, Brood Mother 2000 to 1760,
  Clockwork Judge 2500 to 2200, Tidecaller 2500 to 2200, Twin Wardens 3000 to 2640, Siege Engine 2250 to 1980,
  Foundry 2375 to 2090, Hive Lens 2063 to 1815, Lantern Shade 2400 to 2112.
- The final bodies' HP comes from the damage meter (`FinalPace`: HP = dps x time), so the cut is on the time:
  `pace_ref_seconds` 120 to 105.6, `pace_min_seconds` 60 to 52.8, `pace_max_seconds` 180 to 158.4 in
  `data/final_boss/{colossus,prism,nemesis}.tres` (Nemesis = The Fallen). Their fallback `hp` fields too
  (Colossus 1200 to 1056, Prism 1400 to 1232, Nemesis 860 to 757). `pace_burst_seconds` (10) left.
- Scaling stays on top: `RunState.scale_bosses` multiplies the table's `hp` (per-floor, Deep, loop, floor-1 ease -20 %),
  so the cut is applied once at the base. The Nemesis (`mimic`) takes its HP from the build and is skipped there.
- Phase thresholds are all `hp_threshold_permille` (shares of max HP); none absolute. Absolute small numbers left alone:
  Brood Mother `egg_hp`; the Siege cart and Judge return are permille.

## Commands (before and after, same files, same order)
`GODOT=.../Godot_v4.7.2-stable_win64_console.exe APPDATA=C:/Users/extri/Desktop/zerodepth/appdata-short`
`godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/sim/test_<X>.gd -gexit`
for X in warlord_bots, judge_bots, foundry_bots, lens_bots, siege_bots, tide_bots, twins_bots, fallen_bots,
lantern_shade_bots, final_pace, boss_pace. The mean is the average of the `seconds=` of each `*BOT| weapon=W bot=B seed=S ...`
line over the 3 seeds (5, 6, 7). Raw output kept in `build/len/` (not tracked); example raw line (Warlord, gun, plays, seed 5, before):
`WARLORDBOT| weapon=gun bot=plays seed=5 dead=true ticks=9025 seconds=150.4 max_hp=100 hp_lost=1162 ...`

Exit codes before: all 0. After: warlord 1, siege 1, final_pace 1; judge, foundry, lens, tide, twins, fallen,
lantern_shade, boss_pace 0.

## Table: mean fight length, seconds, 3 seeds (bot "plays" is the main row; "ignores" for reference)
| Boss | Weapon | Bot | Before s | After s | Change |
|---|---|---|---|---|---|
| Warlord | gun | plays | 123.5 | 108.7 | -12.0 % |
| Warlord | blade | plays | 58.0 | 54.3 | -6.4 % |
| Warlord | gun | ignores | 125.1 | 114.8 | -8.2 % |
| Warlord | blade | ignores | 70.7 | 61.1 | -13.6 % |
| Clockwork Judge | gun | plays | 106.4 | 94.3 | -11.4 % |
| Clockwork Judge | blade | plays | 71.2 | 64.4 | -9.6 % |
| Clockwork Judge | gun | ignores | 268.3 | 230.1 | -14.2 % |
| Clockwork Judge | blade | ignores | 129.5 | 110.5 | -14.7 % |
| Foundry | gun | plays | 81.9 | 75.0 | -8.4 % |
| Foundry | blade | plays | 54.4 | 50.9 | -6.4 % |
| Foundry | gun | ignores | 158.9 | 112.2 | -29.4 % |
| Foundry | blade | ignores | 53.3 | 44.9 | -15.8 % |
| Hive Lens | gun | plays | 115.5 | 100.1 | -13.3 % |
| Hive Lens | blade | plays | 80.6 | 76.7 | -4.8 % |
| Hive Lens | gun | ignores | 100.8 | 91.6 | -9.1 % |
| Hive Lens | blade | ignores | 57.7 | 54.3 | -5.9 % |
| Siege Engine | gun | plays | 105.0 | 83.4 | -20.6 % |
| Siege Engine | blade | plays | 57.4 | 51.0 | -11.1 % |
| Siege Engine | gun | ignores | 87.7 | 72.1 | -17.8 % |
| Siege Engine | blade | ignores | 50.2 | 45.9 | -8.6 % |
| Tidecaller | gun | plays | 80.9 | 63.7 | -21.3 % |
| Tidecaller | blade | plays | 74.4 | 67.6 | -9.1 % |
| Tidecaller | gun | ignores | 77.3 | 61.7 | -20.2 % |
| Tidecaller | blade | ignores | 61.2 | 53.7 | -12.3 % |
| Twin Wardens | gun | plays | 126.3 | 120.5 | -4.6 % |
| Twin Wardens | blade | plays | 53.1 | 53.4 | +0.6 % |
| Twin Wardens | gun | ignores | 190.1 | 167.9 | -11.7 % |
| Twin Wardens | blade | ignores | 63.7 | 55.4 | -13.0 % |
| The Fallen | gun | plays | 122.1 | 106.1 | -13.1 % |
| The Fallen | blade | plays | 104.2 | 92.4 | -11.3 % |
| The Fallen | gun | ignores | 125.9 | 111.8 | -11.2 % |
| The Fallen | blade | ignores | 110.3 | 97.0 | -12.1 % |

Per boss, "plays" mean of the two weapons (before to after): Warlord 90.8 to 81.5 (-10.2 %); Judge 88.8 to 79.4 (-10.6 %);
Foundry 68.2 to 63.0 (-7.6 %, MISSED); Hive Lens 98.1 to 88.4 (-9.8 %, just under); Siege 81.2 to 67.2 (-17.2 %, over);
Tidecaller 77.7 to 65.7 (-15.5 %, over); Twin Wardens 89.7 to 87.0 (-3.0 %, MISSED); The Fallen 113.2 to 99.3 (-12.3 %).
Not measured by any bot: Gatekeeper, Brood Mother (no fight-length bot), Lantern Shade (its bot prints no seconds).
The Colossus, Prism and Fallen bodies in `test_final_pace` (base blade, mean of 3 fights, bodies in seconds):
[100.2, 97.2, 140.0] to [86.9, 88.3, 125.0] (-13.2 %, -9.1 %, -10.7 %).

## Tests that changed status (not edited, not retuned)
- `test_final_pace.gd`: before exit 0 with 1 pending; after exit 1, about 35 failing assertions. Its expected numbers are the old
  120 / 60 / 180 s (7200 / 3600 / 10800 ticks, "never under 60 s", the loop-ease values). The code is right; the test values need
  the new 105.6 / 52.8 / 158.4 s. Pending "NOT MET, the Fallen's pace" still prints (strong blade body 2: 176.2 s mean, base 125.0 s).
- `test_warlord_bots.gd`: `a duel was fought` fails on two "ignores" blade fights (seed 6, seed 7: duels=0), the shorter fight ends
  before the duel. The NOT MET pending line is as before.
- `test_siege_bots.gd`: `a Target Lock came` fails on one "ignores" blade fight (seed 6: locks=0). The NOT MET pending line is as before.
- All other bot files and `test_boss_pace.gd` (5/5) pass, with their existing NOT MET lines unchanged in kind.

## Interpretation
The cut works on average (most boss/weapon rows between -5 % and -21 %), but 3 seeds per row are noisy because the bots'
fights diverge once the HP changes. Outside the 10-15 % band on the "plays" mean and reported, not retuned: Foundry (-7.6 %),
Twin Wardens (-3.0 %, the blade fight even +0.6 %), Hive Lens (-9.8 %), Siege Engine (-17.2 %), Tidecaller (-15.5 %).
Whether to retune or add seeds is the lead's and the owner's call.
