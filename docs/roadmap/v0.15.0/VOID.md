# v0.15.0 • The Void and regional encounters

This is the implementation record for section 6 of [The long run](LONG_RUN.md).

## Travel

Awakening the purple dais adds a second exit when the boss falls. A late awakening opens it independently. The player chooses by stepping inside. An exit that opens around the hero waits for them to leave and return. Blue restores the original schedule. Purple sends the **next numbered floor** to The Void with the Deep threat, enemy scaling, event rules, bonus chest and curse-free epic altar applied once.

The first opportunity follows the existing roll on floors 2 and 3. Every non-final Void floor offers another dais. Each return must be earned. Floor 5 keeps its boss and ending. The final arena retains the journey history and its own difficulty. A saved legacy Deep floor keeps its biome and gate walls through its exit. The Gun’s Void form remains independent.

## Regional encounters

The first ordinary pack on floor 1 is a single local skirmisher. Later packs favor an eligible local lead after two shared leads. Full roles, closed rows and blocked spawn points retain their normal limits. A Rock Lurker is never forced as an opener.

| Biome | Signature pair | Local variant | Combat read | Shared / signature / variant |
|---|---|---|---|---|
| Ruins | Wire Weaver, Scrap Hound | Rubble Warden | Bronze and stone. The Warden sheds seven shoulder and back stones into its slow zone. | 125 / 34 / 33 |
| Night Rocks | Rock Lurker, Stone Thrower | Dim Needle | Cold blue armor, amber accents and ambushes near cover. | 141 / 27 / 48 |
| Red Canyon | Kiln Beetle, Cinder Priest | Ember Charger | Fired clay plates and a burning trail. | 130 / 54 / 38 |
| Frozen Shore | Frost Spitter, Glacier Turtle | Frost Charger | Pale ice edges, teal recesses and a sliding trail. | 130 / 54 / 38 |
| Starfall | Star Warper, Gravity Node | Split Sniper | Pink crystals, violet light, displacement and split firing lanes. | 155 / 54 / 5 |
| The Wispwood | Rootbinder, Thornback | Briar Charger | Green plates, thorns and a charge that can snag at walls. | 103 / 36 / 30 |
| The Silent Belfry | Bell Keeper, Chain Wraith | Echo Warden | Bell metal and delayed follow-up strikes. | 123 / 33 / 20 |
| The Hanging Market | Carpet Rider, Glassblower | Sling Needle | Bright cloth, glass and angled volleys. | 136 / 37 / 21 |
| The Void | Obsidian Stalker, Abyssal Knight | Rift Sentry | Pounce, delayed twin fists and a split diamond that fires three bolts. | 0 / 130 / 42 |

These are actor counts from `test_regional_roster.gd`. At two depths per biome it samples 30 packs each and exercises arenas, Overrun, lockdowns and Chaos shrines. Seeds are 411 plus depth. Depths are 1 and 4, or 2 and 4 in The Void. Each region also had 18 swarm members, one elite and 12 authored boss summons, counted separately. The Void uses Abyss Motes for its swarm. The fixture removes actors between probes, so these numbers describe roster coverage rather than difficulty.

Breaker, Rift Hunter and Conduit remain shared. The Fault Regent replaces an existing Void elite slot on a one-in-three room roll. Its two slabs orbit, lock into parallel strips, then collapse after 1.6 seconds. The gap accounts for the hero’s radius. During recovery the Regent takes ×1.45 damage for 1.4 seconds. It gives the usual elite credit and reward.

## Starfall elite decision

Keep Starfall’s three shared elites for v0.15.0. In the roster sample, 54 of 214 ordinary enemies were Star Warpers or Gravity Nodes, matching Red Canyon and Frozen Shore for the highest signature count. Only five were Split Snipers. If the region feels too familiar, check how often the sniper appears in ordinary play first.

At tick 78 of the Starfall encounter in `fold_sweep.gd`, the Gravity Node’s pull already crosses the Star Warper’s landing ring. The player can dodge the Warper or stand on its star to stun it. The shared Rift Hunter rewards leaving its mark. Splitting a falling star into two more danger circles would compete with these cues on the bright ground and repeat the same dodge. Reconsider the idea if it offers a distinct decision that stays clear beside the Warper’s star at gameplay zoom.

## Landscape and controls

The Void uses square stone paving and carved cover in the playable area. Broken basalt contains a recessed violet seam with small floating fragments. Inverted stairs, rough pillars and rising light sit beneath the rim. They dim during a fight and stop moving with reduced motion. The player's collision and the existing cover fade are unchanged. Floor controls on darker biomes have a narrow mineral edge, warm on Red Canyon. The stone recess, icons and bindings use the same cut mask.

## Evidence and reproduction

Godot 4.8 stable, Windows, Vulkan, RTX 3060, 1600 × 900. These are editor viewport samples with a fixed 60 Hz simulation. Release frame pacing and cold loads need the Boost player.

- `fold_review.gd` measured the same paused room in alternating 21-frame windows. Median GPU time was 2.43 ms with both gates, 2.29–2.30 ms with refraction off and 2.28 ms with both gates hidden. The lens added one draw. Overdraw debug frames changed across 4.24% of the screen with both portals enabled. Two matched lens toggles showed no channel change above 15/255 in either hero sample or the blue gate sample.
- The mean displayed luma in Starfall’s first sampled room rose from 33.3 to 61.3 on a 0–255 scale. At equal exposure of 1.05, Wispwood measured 59.0 and The Void 43.2. The calculation uses 0.2126 R + 0.7152 G + 0.0722 B on the saved RGB pixels.
- `fold_sweep.gd` samples 45 frames per view. Repeated Void cliff medians were 1.85–2.39 ms with the rising light and suspended rock added. The active pack sample ranged from 3.02 to 5.41 ms across runs. Concurrent test activity produced occasional 11–14 ms p90 readings across several regions. Use an isolated player for a release budget.
- `fold_starts.gd` also holds a Knight warning beside the abyss. In four samples the rising light took six draws, with median viewport GPU times of 2.31–2.91 ms versus 2.26–2.61 ms when hidden. The crossing fist uses one extra draw for the hero’s silhouette during the strike.
- `test_regional_walk.gd` walked all nine regions through the rune room, boss door and exit in 3,033–3,542 ticks with invulnerability and direct boss damage. `test_void_journey.gd` covers both gates, a save at the choice, consecutive Void entries, late activation and the Floor 5 branches.
- `fold_crossings.gd` starts on Wispwood floor 2 with seed 1 and two earned purple choices, then takes blue to Ruins. The entrance checks found 122, 137, 144 and 170 drawn structural wall meshes on floors 2–5. Two death restarts showed 95 and 96. The fresh English run and the restored Spanish run matched at all six locations. Every first movement input registered. The first Void visit also exercised the free epic altar and a forced cursed chest.
- `test_e2e_purple_portal.gd` takes the gate through normal player input. A second test restores a Floor 3 Void save from the menu, restarts that floor unchanged, then starts a new normal run.
- `test_void_catalogue.gd` verifies 18 sound takes, seven shaders, the regional definitions and 28 bilingual strings. `test_guard_powers.gd` covers the shelter, vent and blade during Continue, interpolation, low density and reduced motion.
- `guard_review.gd` measured three 45-frame windows per state on a stacked warning. The gun and shelter cost seven draws with median GPU times of 2.77–3.17 ms versus 2.74–3.19 ms when hidden. The blade and shelter cost six draws, 2.98–3.42 ms versus 2.97–3.43 ms.
- `fold_starts.gd` frames the opening controls at the regular 17 m camera width. Across 12,780 fixed glyph pixels, mean absolute luma difference from a paired frame without engraving rose from 25.7 to 42.3 in Red Canyon, 35.9 to 59.5 in Wispwood and 50.4 to 59.9 in Starfall. The bright Market was unchanged at 76.2.

Use an imported development checkout and a private profile. Run these with the editor binary as `$env:GODOT` from the project root. Replace the output path with a scratch folder on D. The capture scripts stage the indicated encounters.

```powershell
$dest = 'D:/zerodepth/v015-work/void/repro'
$flags = @('--path', '.', '--fixed-fps', '60', '--audio-driver', 'Dummy', '--windowed', '--resolution', '1600x900')
& $env:GODOT @flags -s res://scripts/shots/fold_review.gd -- gates $dest
& $env:GODOT @flags -s res://scripts/shots/fold_sweep.gd -- starfall $dest 'ruins,night_rocks,red_canyon,frozen_shore,wispwood,belfry,hanging_market,void'
& $env:GODOT @flags -s res://scripts/shots/fold_starts.gd -- starfall "$dest/first" 'red_canyon,night_rocks,ruins,wispwood,belfry,hanging_market,frozen_shore'
& $env:GODOT @flags -s res://scripts/shots/fold_starts.gd -- void "$dest/ordinary"
& $env:GODOT @flags -s res://scripts/shots/fold_crossings.gd -- void "$dest/fresh"
& $env:GODOT @flags -s res://scripts/shots/fold_crossings.gd -- void "$dest/restored" resume
& $env:GODOT @flags -s res://scripts/shots/guard_review.gd -- void $dest gunperf
& $env:GODOT @flags -s res://scripts/shots/guard_review.gd -- starfall $dest bladeperf
```

## Player review

Try choosing blue after awakening the dais, then take two earned purple gates in another run. Check whether the invitation to return feels frequent enough, whether the Regent’s opening is clear among overlapping warnings, and whether Starfall’s pink crits remain legible on a bright display. Look for the Split Sniper’s three-way shot when judging Starfall’s enemy mix.
