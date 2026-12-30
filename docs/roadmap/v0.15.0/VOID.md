# v0.15.0 • The Void and regional encounters

This is the implementation record for section 6 of [The long run](LONG_RUN.md).

## Travel

Awakening the purple dais adds a second exit when the boss falls. A late awakening opens it independently. The player chooses by stepping inside. An exit that opens around the hero waits for them to leave and return. Blue restores the original schedule. Purple sends the **next numbered floor** to The Void with the Deep threat, enemy scaling, event rules, bonus chest and curse-free epic altar applied once.

The first opportunity follows the existing roll on floors 2 and 3. Every non-final Void floor offers another dais. Each return must be earned. Every fresh Void floor, including Floor 5, ends at the [Heart of the Abyss](ABYSS.md). The first clear grants the Gun’s Void form. The Floor 5 decision and separate final arena retain the journey history and their own difficulty. A saved legacy Deep floor keeps its biome and gate walls through its exit.

## Regional encounters

The first ordinary pack on floor 1 is a single local skirmisher. Later packs favor an eligible local lead after two shared leads. Full roles, closed rows and blocked spawn points retain their normal limits. A Rock Lurker is never forced as an opener.

| Biome | Signature foes | Local variant | Combat read | Shared / signature / variant |
|---|---|---|---|---|
| Ruins | Wire Weaver, Scrap Hound | Rubble Warden | Bronze and stone. The Warden sheds seven shoulder and back stones into its slow zone. | 125 / 34 / 33 |
| Night Rocks | Rock Lurker, Stone Thrower | Dim Needle | Cold blue armor, amber accents and ambushes near cover. | 141 / 27 / 48 |
| Red Canyon | Kiln Beetle, Cinder Priest | Ember Charger | Fired clay plates and a burning trail. | 130 / 54 / 38 |
| Frozen Shore | Frost Spitter, Glacier Turtle | Frost Charger | Pale ice edges, teal recesses and a sliding trail. | 130 / 54 / 38 |
| Starfall | Star Warper, Gravity Node | Split Sniper | Pink crystals, violet light, displacement and split firing lanes. | 155 / 54 / 5 |
| The Wispwood | Rootbinder, Thornback | Briar Charger | Green plates, thorns and a charge that can snag at walls. | 103 / 36 / 30 |
| The Silent Belfry | Bell Keeper, Chain Wraith | Echo Warden | Bell metal and delayed follow-up strikes. | 123 / 33 / 20 |
| The Hanging Market | Carpet Rider, Glassblower | Sling Needle | Bright cloth, glass and angled volleys. | 136 / 37 / 21 |
| The Void | Obsidian Stalker, Abyssal Knight, Rift Ray, Hollow Bloom, Gloam Weaver | Rift Sentry | Pounce, twin fists, straight dive, an open-centered ring, crossed shards and a three-bolt fan. | 0 / 131 / 41 |

These are actor counts from `test_regional_roster.gd`. At two depths per biome it samples 30 packs each and exercises arenas, Overrun, lockdowns and Chaos shrines. Seeds are 411 plus depth. Depths are 1 and 4, or 2 and 4 in The Void. Each region also had 18 swarm members, one elite and 12 authored boss summons, counted separately. The Void uses Abyss Motes for its swarm. The fixture removes actors between probes, so these numbers describe roster coverage rather than difficulty.

Breaker, Rift Hunter and Conduit remain shared. The Fault Regent replaces an existing Void elite slot on a one-in-three room roll. Its two slabs orbit, lock into parallel strips, then collapse after 1.6 seconds. The gap accounts for the hero’s radius. During recovery the Regent takes ×1.45 damage for 1.4 seconds. It gives the usual elite credit and reward.

### Which attacks work on Void enemies

The Rift Ray is vulnerable to Storm and resists Wave. The Hollow Bloom is vulnerable to Glaive and resists Storm. This gives each of the six native enemies a distinct combination. Across all 53 enemy records each of the nine attack types is strong against five or six enemies and resisted by five or six. The three extra natives originally repeated the Sentry's Laser and Frost pairing and made some counters more common. The updated table restores the same balance range as before.

## Starfall elite decision

Keep Starfall’s three shared elites for v0.15.0. In the roster sample, 54 of 214 ordinary enemies were Star Warpers or Gravity Nodes, matching Red Canyon and Frozen Shore for the highest signature count. Only five were Split Snipers. If the region feels too familiar, check how often the sniper appears in ordinary play first.

At tick 78 of the Starfall encounter in `fold_sweep.gd`, the Gravity Node’s pull already crosses the Star Warper’s landing ring. The player can dodge the Warper or stand on its star to stun it. The shared Rift Hunter rewards leaving its mark. Splitting a falling star into two more danger circles would compete with these cues on the bright ground and repeat the same dodge. Reconsider the idea if it offers a distinct decision that stays clear beside the Warper’s star at gameplay zoom.

## Landscape and controls

On 29 December the owner chose the darker Void. Near-black square paving carries tapering, branching violet currents through angular fractures. Recessed seams split the basalt and rose crystal fans grow beside the wall and cover. Broken stairs, floating rocks, rough pillars and light rising from a swirling black abyss sit below the rim. Combat dims the reflections. Reduced motion stops the environmental clock, and low effects remove loose drifting particles. The merchant’s plum canopy and pink finials frame a warm counter. Door beacons retain their amber light.

The paving runs in world space so the seams continue across room boundaries and revealed secrets. The floor retains the same collision and cover fade. Tall spines hug the wall, with a lower limit on camera-facing obstructions. Floor controls on darker biomes have a narrow mineral edge, warm on Red Canyon. The stone recess, icons and bindings use the same cut mask.

## Heart presentation

The [Heart encounter](ABYSS.md) drives every cast from the same world-reader snapshot as the HUD. In a new run the 44 × 44 m chamber contains a 36 m combat disk. The four obelisks stand on cardinal stair landings 12.5 m from the center. The black sphere and its shell span 1.58 times their preview size. The target radius is 2.45 m. The 13 m legacy encounter keeps its original scale and reach on Continue.

The broken opening is visible before the player crosses the seal. The surviving edge stones reach 2.46–3.35 m from the center. Their irregular faces drop past two recessed courses into darkness. The outer seal raises the rim and exposes the suspended piers and broken arcade. The same cut passes through the stone and the ground beneath it. The north and south aprons stay clear. On victory the rim sinks and the central opening closes before control returns. Broken tile traces remain level with the exit floor.

Loose paving tips out of individual sockets. The detached stones accelerate on a curved path and shrink into the black core. Replacements rise from below. Pulling wells and Consumption loosen additional stones. The beam aligns debris along its sides and scatters it on release. Exposure drops the lifted fragments. The final implosion draws in the remaining pavement. All of these transitions are visual. The playable floor, melee reach and attack geometry still come from the simulation.

- In **close combat**, the player’s silhouette cuts through stone, the black core and its tilted disk. Pulse and spiral shots use physical crystal bodies. Threats keep a colored rim behind stairs, obelisks and the moving stones. The damaging footprints remain legible on the uneven surface. The only circular target marks are at unbroken gold crystals during Consumption. The directions on the floor preview only the next volley.
- **Status counts** sit above the vault and leave with its last HP. The open shaft stays clear of body-sized mist, status shells and ground patches. Calving Tide sinks planted ice at the rim. Moving crests keep their full hit width until the fight ends, then fold away in 15 ticks. New waves can use the same mesh at full strength. During victory, pulses, discs, darts and Void orbs drift toward the center. Reduced motion keeps the positions fixed. Shots from the last volley and their planted fins stay hidden after a skip. A Continue after the collapse uses the existing legendary altar ID to distinguish earlier shots from later ones, even after pickup. The Playground has no altar and retires only the shots seen during the collapse. A fresh shot reusing a slot remains visible.
- The dotted outer radius of a **gravitational well** shows the extent of the pull. The burning center marks the damaging area. The beam warns at its locked width and leaves a fading scar along its last heading. Its rotating stream, smoke and local refraction sit above this ground cue.
- During **Consumption**, the gold diamonds separate from the runes, leave spent pedestals, and follow the positions of their simulated flights. An absorbed hit curls up into the disk. Gold eruptions follow individual core arrivals. The opening and rupture are visible even when the camera and decorative motion are still.
- Both the first **reward** and repeat clears use the recorded burst and gift ticks. The full burst sends a wide tilted wave and 36 tumbling basalt pieces out from the core. The pieces disappear before the gift, including on skip. The Low setting removes that extra layer, the refraction and shot trails. Reduced motion also freezes the decorative orbit and leaves the timing, crystal transfers, warning widths and shots intact.

The Playground reserves a hidden arena because its boss picker can add the Heart after the room opens. Removing the boss clears its effects so a second placement can begin elsewhere on the same tick. The Training Room skips these pools. Campaign floors prepare them for a planned or restored Heart.

The six device VAT tables are `abyss_vault`, `abyss_obelisk`, `abyss_rim`, `abyss_relic`, `abyss_paver` and `abyss_causeway`. The relic shares its joints across the gold core, crystal, spiral orb and three masonry shots. The last two tables also drive the loose arcade pieces and obelisk stairs. In `test_device_vat.gd` their base meshes measured 5,160, 4,514, 4,164, 533, 409 and 1,943 vertices respectively. The 626-vertex loose arcade and the 2,143-vertex stair landing reuse their base rig’s pose textures. The greatest sampled displacement from any of the six animated rigs and those two variants was at most 1.29 mm. `test_abyss_art.gd` also exercises an actual guardian, forecast and shot counts, absorption, lock width, well radius, the hero’s viewing gap and low and reduced settings.

## Evidence and reproduction

Godot 4.8 stable, Windows, Vulkan, RTX 3060, 1600 × 900. These are editor viewport samples with a fixed 60 Hz simulation. Release frame pacing and cold loads need the Boost player.

- The darker pass used seed 42 on Void Floor 3 and the `fold_starts.gd` room walk. At room 13, with camera size 17, the median RGB in the clear 305 × 162 tile sample starting at pixel (557, 185) was (19, 3, 43). A similar stretch of the owner reference measured (19, 5, 42). This compares paving brightness, with no implication of matched geometry. The review also checked camera size 9.2, low effects, reduced motion, Knight warnings, the shop and gate movement. The reduced-motion clock remained fixed.
- For a ten-second camera rehearsal, run `scripts/shots/heart_idle.gd` at 60 Hz with the arguments `-- void D:/review normal --boost-graphics`. The rehearsal uses a disposable profile and extends only the boss’s idle pause. It logs the start frame after 169 settling ticks. A headless soak on seed 42 completed all 600 extra ticks at a vertical camera span of 20.8 m. The encounter stayed idle through age 772. The focused presentation run passed 31 tests and 1,203 assertions. A movie capture can use `--write-movie D:/review/idle.avi --quit-after 820` before the script flag. Use `--entry` for the landing and `--clean` to remove the HUD.
- The expanded arena rehearsal covered 35 Heart states. It schedules attacks and HP thresholds for reproducibility. The seed 42 approach used a 22.97 m vertical view. Combat near the center used 20.8 m. A separate viewport check held six poses for three 21-frame windows each. Only the arena effects switched between High, Low and High again, with 11 settling frames before each sample. Second High GPU medians ranged from 1.48 to 2.15 ms. The first idle sample had a 5.84 ms median and an 8.87 ms 90th percentile. These measurements cover individual poses at fixed speed. At victory tick 124, High drew 36 drifting stones. Low and reduced motion drew none. At tick 158 the reward was visible with the burst gone.
- Two cold Continue replays of the same Floor 4 fight checked Calving Tide during Consumption and the killing volley. At tick 13,489 the Heart had two frost stacks and 18 planted fins within four metres. The previous mist filled the opening. The revised frame showed the stack counter, open shaft and all four gold paths. At tick 15,486 the ray stayed legible. The eight overlapping waves at the end were gone before the burst and stayed hidden through the gift. Both runs matched their prior simulation hashes. The final replay ended at tick 15,943 with 239 HP and a single altar. `test_heart_clearance.gd` checks the same drawing rules without the private saves.
- Six additional compressed save restores checked the full ending and the earliest skip. Both kept eight old waves and 213 ice pieces off the screen after victory and again after the card pick. All three waves fired after the pick appeared while five earlier waves remained hidden. Each restored world matched the saved simulation hash.
- The table above was rerun with the six native Void foes. The following performance samples and travel timings predate the dark pass and the new boss. Recheck them on the final build.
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
& $env:GODOT @flags -s res://scripts/shots/long_run_shaders.gd -- void "$dest/heart" normal --boost-graphics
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
