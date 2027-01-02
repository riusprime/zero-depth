# The Forgotten Self

**Try the Duelist first.** From an imported Zero Depth checkout, run `python3 scripts/review_forgotten.py collector` on macOS or `py -3 scripts/review_forgotten.py collector` on Windows. The violet seam just ahead is optional. Walk fully through it to begin. The other route through the floor still leads to all three pillars and the Heart.

The shortcut gives you a sample build at the door. You control the hero. Defeat the double and watch three dim lights rise. One binds automatically. The game derives the soul and its visual slot separately from the run seed and absolute floor. These commands choose a reproducible route and never override the reward. All review profiles and campaign saves stay in memory.

## Reproduce each result

Use the case in place of `collector`. The table gives first-loop routes. Room numbers are internal, starting at zero. The game does not label rooms with these IDs.

| Case | Seed | Hero | Activate purple runes | Void room and center (m) | Result |
| --- | ---: | --- | --- | --- | --- |
| `collector` | 10 | Duelist | F2 The Hanging Market #2 | F3 #12 (44.54, 13.07) | Amber, 75% total shard retention |
| `fallen` | 26 | Keeper | F3 The Silent Belfry #9 | F4 #7 (24.09, 7.16) | Ivory, one rescue at 35% maximum HP |
| `forsaken` | 1 | Summoner | F2 The Wispwood #6 | F3 #14 (−40.93, 45.37) | Rose, half the remaining HP deficit |
| `devourer` | 2 | Keeper | F2 Red Canyon #3 | F3 #8 (14.88, −6.20) | Violet, one modifier sacrifice per floor |
| `cartographer` | 208 | Engineer | F2 The Silent Belfry #6 | F3 #7 (−7.05, −22.52) | Cyan, an unresolved crack at (−37.22, −11.56) |
| `no-secret` | 15 | Keeper | F1 Ruins #2 | F2 #7 (−7.02, −12.47) | Cartographer, no entrance to mark |

- Add `--from-start` to play from floor 1 without fixture upgrades. Take ordinary gates until the listed rune floor. Interact at the purple dais with E or X, beat that floor’s boss and enter the purple portal. Relaunch the command for a repeat. Restart advances the seed.
- Add `--capture` for scripted combat, status, map or card checks and PNGs. Add `--journey` instead to continue through the pillars, Heart, up to two portals, death and restart. Travel, unrelated bosses, the Heart’s last strike, and selected receipt inputs are staged. The duel uses ordinary combat inputs. Output goes to `build/forgotten/local/<case>/`.
- Use `--es`, `--small` (1280 × 720), and either `--low` or `--calm` for Spanish, a smaller window, fewer effects or reduced motion. The default is English at 1600 × 900. For example, run `python3 scripts/review_forgotten.py devourer --es --small --journey`.

## What to check

**Entry.** Step back before crossing. The room remains open. Dash, Blink or walk all the way through. Every door seals, companions follow, and the 150-tick assembly protects the hero. Pause should hold the action. Reduced motion keeps the camera still.

**Fight.** The Keeper locks a volley, beam or bounded Void orb. Dodge the Duelist’s marked dash and return cut separately. Break the Summoner’s echoes or evade their return lanes. Destroy the Engineer’s turret or step outside the cone and armed strip. A second-half reposition still gives the full warning. Dying or losing the enemy actor cannot produce an award.

**Binding.** The reward is fixed before the 150-tick reveal. Continue must preserve that result and clear every seal after binding. Try returning to the room, looping with a spent Fallen, or skipping the offer until another loop. A claimed soul leaves a quiet graveyard. A skipped encounter remains eligible. Starting a new run clears the claim.

| Soul | Expected behavior |
| --- | --- |
| Fallen | An available City’s Heart protects first. A later lethal hit or damage tick restores at least 1 HP, rounded down from 35% of effective maximum. At 8/100 the result is 35/100. Check one second of protection, the ivory fracture, then a later true death. The recap keeps the spent soul. The Heart’s scripted collapse, voluntary costs and practice protections do not consume it. |
| Collector | The journey stages 81 held and 22 loose. After pickup, keep 77 of 103 and lose 26. Ordinary retention keeps 51. Check the arrival receipt and wallet. |
| Forsaken | Ordinary healing and new maximum HP apply first. On the staged low-health exit, 103/145 becomes 124/145. A full bar gains zero. Continue, the same room and the final arena give no new heal. |
| Devourer | Outside combat open Pause › Build. Highlight Split Lv 2 with 2, press D or Y/Triangle, or click Devour. Cancel has initial focus. Check both levels, lost effects and combos, and the 135-shard quote. Confirm with Right and Enter/A or click Consume. Reopening must show the spent allowance. A new floor makes it available again. |
| Cartographer | Compare the minimap with the full map (hold Tab or View). One cyan diamond should appear through fog before visiting the host. A crack still needs breaking, a rune still needs solving and an expired timed door loses its pin. Astral adds no duplicate. |

## Set up the checkout

Godot 4.8 stable, revision `6b1d9928d`, is required. Close any running editor before rebuilding the native extension. Use the [native guide](../../../native/README.md) for the compiler and pinned bindings. In a Python environment with SCons on PATH, run the common commands below in a terminal on Mac or Git Bash on Windows. On Windows set `GODOT` to the absolute path of the matching console editor and use `python` if needed.

```bash
# Use a fresh shell. Select one editor for this checkout.
export GODOT=/Applications/Godot.app/Contents/MacOS/Godot  # macOS stock editor
# export GODOT="$PWD/build/macos/Godot.app/Contents/MacOS/Godot"  # tuned Mac
# export GODOT=C:/Tools/Godot/4.8/Godot_v4.8-stable_win64_console.exe  # Git Bash
python3 -m pip install -r native/requirements.txt
bash scripts/native/build.sh all
ZD_NATIVE_PREBUILT=1 bash scripts/native/ensure.sh
"$GODOT" --headless --path . -s scripts/checks/native_fixtures.gd
bash scripts/native/check_release.sh
```

**Mac.** The launcher honors `GODOT` or `--godot`. Otherwise it prefers `build/macos/Godot.app` and falls back to the installed editor. See the [Mac editor setup](../../macos/README.md). With the tuned build, [prepare Metal shaders](../../macos/metal-cache.md) again after the new materials. The recording includes assembly, warning, winning light and follower. Device caches stay local.

**Windows.** Follow the [4.8 setup](../../boost/GODOT_4_8.md), [Boost export](../../boost/README.md#how-to-export) and [playtest packaging](../../boost/PLAYTESTS.md) instructions. The private reviewer uses the editor and x64 debug DLL. A release needs the pinned six-patch template, release DLL, baked poses and both matching Vulkan archives. Use a disposable QA profile, never a personal campaign or old preview junction.

```powershell
$GodotBin = (Resolve-Path 'C:/Tools/Godot/4.8/Godot_v4.8-stable_win64_console.exe').Path
$env:GODOT = $GodotBin
py -3 scripts/review_forgotten.py cartographer --calm --journey
pwsh -NoProfile -File scripts/prepare_windows_shaders.ps1 -GodotBin $GodotBin -PresetName 'Windows Boost' -StageOnly
```

Inspect the staged recordings. The normal and motion Void routes should each log `LONG RUN void` with 64 samples. On the Windows build machine, refresh the matching pair using the recording command without `-StageOnly`, clear `ZERO_DEPTH_RECORD_SHADERS`, then run `pwsh -NoProfile -File scripts/export_boost.ps1 -GodotBin $GodotBin`. Test both Boost and Play Safe on Windows, including gamepad focus, first use, repeat entry, consecutive portals and restart. The shipped pack excludes scripts, tests and review saves. A packaged player can use `-- --seed=10` on its first new run with the Duelist unlocked.

## Repeat the automated checks

Use the same imported tree and a private test home. The four focused GUT files exercise input, progression, saves, combat, warning meshes, sound routing and all blessings. The controller test drives the Keeper through the doorway, the whole fight and a return visit. The first Vent lesson should wait until the room opens. The on-demand scripts test generation, natural gate routing, result distribution and timed combat.

```bash
qa="$PWD/build/forgotten/qa"
mkdir -p "$qa"
export HOME="$qa" CFFIXED_USER_HOME="$qa" XDG_DATA_HOME="$qa"
if command -v cygpath >/dev/null; then
    export APPDATA="$(cygpath -w "$qa")" LOCALAPPDATA="$(cygpath -w "$qa")"
fi
"$GODOT" --headless --fixed-fps 60 -s addons/gut/gut_cmdln.gd -gexit -gtest=res://tests/unit/app/test_forgotten_encounter.gd,res://tests/unit/sim/test_bound_souls.gd,res://tests/unit/presentation/test_forgotten_cues.gd,res://tests/e2e/test_e2e_forgotten.gd
"$GODOT" --headless -s scripts/checks/forgotten_rooms.gd -- 100 1
"$GODOT" --headless -s scripts/checks/forgotten_routes.gd
"$GODOT" --headless -s scripts/checks/forgotten_combat.gd
```

For frame timing, run `"$GODOT" --fixed-fps 60 --audio-driver Dummy -s scripts/shots/forgotten_self.gd -- void build/forgotten/time normal gun 15 2 --timing`. Replace `gun` with `blade`, `summoner` or `engineer` and `15 2` with `26 4` for the late route. Read the RESULT and RENDER lines. Measurements include waiting for the frame draw. Use the actual Boost player to measure Windows scheduling.

## Tuning notes

- The first loop trades the floor 3 Void vendor for this encounter. Floors 2 and 4 also get it, despite the ordinary odd-floor shop cadence. Later loops use the absolute floor for that cadence. The ordinary route and Heart rewards are unchanged.
- The ordinary fixture gives Fire I, Soul Thread I or Bolt Glyph I. The initial 8 early and late fights took 26.50–36.32 seconds. An unupgraded Engineer lost both trials. The starting Keeper lost on floor 4. Strong builds won in 11.77–18.62 seconds. Check the Engineer’s room to dodge before raising difficulty.
- In a controlled comparison with no intervening fights, the actual post-duel HP left room for Forsaken in 5 of 23 victories. It restored 1–15 HP. Player-run frequency will depend on the fight with the Heart and pickups before exiting.
- Devourer uses half the unmodified floor price for the card’s rarity, rounded down once. Split costs 270 on floor 3. Forms, fusions, embedded components, non-modifiers and locked cards stay protected.
- The acquisition floor gets Cartographer pins immediately. A quiet graveyard replaces future offers after any binding. These two defaults, Forsaken’s value and the scope of eligible modifiers are the main tuning choices.

The authoritative rules live in `ForgottenRoom`, `ForgottenEncounter`, `ForgottenDuel`, `ForgottenState`, `BoundSoul` and `SoulDevour`. The camera, particles, avatar, lights, sound and menu controls are downstream of the simulation. Pre-feature saves regenerate their old current floor, including its Void vendor. The new placement rule starts on the next real floor.
