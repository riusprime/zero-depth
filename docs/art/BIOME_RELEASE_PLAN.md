# Three biome release plan

The [090 regional art and gameplay report](REGIONAL_FLOORS_090.md) covers the subsequent scenery pass, current Windows build, same-seed comparisons and performance results. The figures below describe the initial integration.

## Scope and safeguards

Each run selects five of eight regions. Keep earlier saved orders and biome indices stable.

## 2. Biome design and encounters

| Region | New signatures and small horde creature | Reused variant | Unique boss and three-stage fight |
|---|---|---|---|
| The Wispwood | A walking mangrove closes two lanes with forked hands. A curled pangolin opens a gap before shedding thorns. A leaf-capped acorn skitters on roots. | Briar Charger catches on cover | Graftheart, a huge carnivorous bloom. Learn the root sweep, bait its lunge through a seed, then navigate overlapping thorns while lining up another trap. |
| The Silent Belfry | A paired bell mechanism marks alternating sectors. A hooked chain spirit pulls unless blocked. A tiny twin-key tick winds as it runs. | Echo Warden adds an outer aftershock | Tollmaster, a suspended bell automaton with two mallets. Read alternating strikes, time a counter-chime, then handle the echo as the safe side changes. |
| The Hanging Market | A rider banks a curled rug through a lane. A floating kiln inflates a breakable globe. A painted clay scarab scuttles low. | Sling Needle uses a three-shot fan | Silk Leviathan, a flying woven manta. Learn the wind and broadside, exploit moorings to ground it, then change anchors under crossfire. |

The dedicated encounter takes the boss slot of its own biome at any floor depth. The original biomes retain their existing pool. New enemy and boss decisions run in C++. Wire the cues through the normal simulation and presentation boundary. Match existing scaling, phase gates, room seals, portal rewards, save/reload and boss bar conventions. Communicate interactions in the room. Keep hostile projectiles readable.

## 3. Procedural floors and playable integration

- Reuse the campaign floor generator, its seeds, connectivity and collision dimensions. Register all eight in the run definitions. Use distinct room palettes, alternate large-room furnishings, shop, secret, puzzle, timed door, shrine, hazard and breakable treatments. Keep clearances at doorways, rewards and spawn points.
- Supply wall face and cap textures, paving, parallax depth, mood lighting, optional shafts, edge scatter, moving details and back-wall landmarks. Honor low effects and reduced motion. Cull distant work. Use moss and wisps, slate and gears, dyed awnings and tile. Compare generated rooms to the approved trial from the real camera.
- Place one-use root traps, bell pulses and cargo runs only on valid combat floors. Preserve interact prompts, controller timing, audio, spent states and save snapshots. Test avoidance and counterplay. Supply matching shop lighting and landmarks without extra collision.
- Register English and Spanish names, hints, Codex, achievements, sounds, music routing, warmup and the model manifest. Provide isolated campaign launch and review tools alongside the old art study. Keep test captures and prompts out of exports.

## 4. Verification

- Validate all content, references, hashes, triangle and texture budgets, rigs, VAT poses, C++ debug and release builds and deterministic save continuation.
- Exercise all floor depths, loops, encounter exclusivity, room purpose and placement coverage, navigation, boss gates, counterplay, damage windows, rewards and final route. Inspect live renders of all three regions and bosses. Run a low-effects crowd check.
- Check export inclusion with Godot and run the packaged game if the matching templates are present. Record open defects and any missing release checks. Keep changes in playable 090 without publishing.

### Verification in 090

- The final content and gameplay sweep passed 335 tests across 47 scripts and 25,807 assertions. It covered the campaign, guardian poses at the strike frame, model and audio integrity, counterplay, save/load, old final-boss saves and the final fight. Separate checks exercised 200 generated floors and 600 five-floor boss draws with no duplicate bosses.
- All nine VAT enemies stayed within 2 mm of the live pose reference. The three guardian GLBs passed joint, triangle, texture and animation checks. All three native counters were exercised through their phase changes. A scripted run produced 38 encounter frames and a second run captured 27 generated rooms.
- The Windows x64 release launched with its release library. The exported data pack passed the 600-tick deterministic fixture, manifest comparison, English and Spanish checks, all 206 audio cue loads, every new enemy file and a real floor entry into all three guardian fights. The packaged data excludes the tests and the raw art. The offline sound generator reproduced the bank exactly.
- Local review files are in `build/region-review.html`, `build/region-verified.log`, `build/region-packed-smoke.txt` and `build/biome-crowd-low.json`. The unmodified campaign entry point is `build/regions-windows/Zero Depth.exe`. The practice launcher runs from source and leaves the regular save untouched.
- The standalone `scripts/content/print_manifest.gd` check reports 704 content files and zero validation errors, then warns that 42 script resources were still loaded at tool shutdown. The release executable startup, pack checks, room captures and guardian captures exited cleanly. The campaign ZIP in `build/Zero-Depth-090-Regions-x64.zip` contains the executable, data pack and release DLL. All three archived files were checked against the originals.

### What to check in play

The native decision and counter code works alongside the existing combat clocks, room logic, hit resolution and presentation. Each guardian has a signature cast in phase two and added pressure in phase three. Check the visibility of the markers behind large summons, the reach of a close-range attack during recovery, and floor-one survival without upgraded cards. A scripted high-health Blade test took 15 damage from Graftheart and 436 from Tollmaster in one seed. It cannot establish the intended difficulty for a human player.

The low-effects rendering benchmark used 120 visible actors at 1080p on an RTX 3060, alternating old and new sets, with 480 measured frames per set. Mean frame times in milliseconds were 6.27 for Wispwood, 6.53 for Silent Belfry and 5.92 for Hanging Market. The highest regional 95th percentile was 8.95 ms. Full combat with effects, companions and projectiles still needs playtesting. GPU time fell in all three comparisons while draw calls rose. Forcing the signature actors into the existing shared batch disables native updates for mixed groups, so they retain the existing VAT path.
