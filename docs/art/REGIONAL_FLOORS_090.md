# Three regional floors in playable 090

See the [combat and lighting update](COMBAT_090.md) for the latest playable route, encounter recordings and performance measurements.

The three additions participate in the existing five-floor route. A new run draws five different biomes from eight before the Hollow Crown. There are 6,720 possible orders of those biomes. Any two routes still share at least two biomes. Seeds, restored runs and the debug tools can deliberately repeat a floor.

## Art direction

| Region | Landmark | Construction and light |
| --- | --- | --- |
| Wispwood | A tree sheltering a hanging seed, surrounded by an overgrown garden | Mossy piers and worn flagstones, ivy, fungi, copper leaf drifts, soft canopy shadows and points of warm light |
| Silent Belfry | A broken bell between two Gothic supports and its service winches | Dark slate tile, aged brass fittings, suspended chains, clock arcs, long windows and shafts of light |
| Hanging Market | Two awnings, rugs and a fountain beside a trading lane | Stamped terracotta, teal mosaics, low sandstone parapets, blossoms and pennants |

Compare the [playable frames and original paintings](../../build/biome-studio/index.html). Each landmark view is from a real first floor. Seeds are 729, 561 and 536 respectively. The gallery also includes the same floor seed and room before and after the changes, plus two views of each guardian. For combat coverage the test moved the Keeper between rooms, disabled damage and hid the HUD. Third-floor shots advance the wave clock to 90 seconds. Enemy counts and camera positions vary between captures. The 99 combat frames document the iterations, while the three landmark frames show final lighting. The paintings guide composition, colour and silhouette. There is no objective percentage match between a painting and a moving playable room.

The [asset log](../../art_raw/region_studio/production.json) contains the six sheet descriptions, model settings and task prefixes. Six Tripo requests at 30 credits each produced 24 separate textured props. The API balance after this pass was 580 credits. No additional generation is needed to rebuild the game. With the earlier eight jobs the biome project used 14 requests and 420 credits.

Run [the sheet splitter](../../scripts/assets/split_biome_scenery.py) in inspection mode before reinstalling a kit. It checks for separable geometry. Each asset has a local origin, a front, authored world dimensions and a registered manifest hash. Three new surface atlases supply two paving fields, a wall face and a cap per district. A fourth atlas supplies oak, moss, brass and cedar. Room dressing uses a separate cosmetic stream, shared surfaces and a batch per room for ground details. Boss chambers have their own floor art. The ordinary crystal clusters are absent from these regions. Gameplay crystals and rewards are still visible.

## Variety and playability

[RegionalRooms](../../src/sim/map/regional_rooms.gd) draws one of eight patterns without replacement for each footprint family until the bag empties. Mirroring, rotation, two prop palettes, door checks and variations in dimensions layer onto these patterns. Each floor has one purpose-built landmark, on a large room along the route or in the arrival hall. Old saves retain their previous geometry.

Measured on the same 100 campaign seeds before and after the change, five floors each, using campaign sizing. All 500 floor plans were distinct after normalizing translation, rotation and reflection. A repeated design means the same footprint and base pattern. This counts rotated or mirrored copies as repeats. Special and utility rooms are excluded from this metric.

| Measurement | Previous | Updated |
| --- | ---: | ---: |
| Floors with repeated designs across all eight biomes | 471 / 500 | 312 / 500 |
| Floors with repeated designs in the new three | 166 / 175 | 7 / 175 |
| New regional floors with adjacent duplicates | 98 / 175 | 0 / 175 |
| New regional floors with copies in the same orientation | 74 / 175 | 2 / 175 |

The other five biomes keep their existing room generator. The sample measures repetition within a floor. It cannot rule out seeing a familiar room in another run. Separate checks covered clearance and interaction points in 653 rooms on 45 seeds, save round trips, 120 generated shop placements and 64 shops on campaign floors.

## Guardian encounters

- **Graftheart** locks onto the player. Line up a seed, wait for the lock and dodge clear so the thorn lane hits the seed. The last phase adds a warned volley.
- **Tollmaster** asks the player to stand on a resonator on the beat. The third phase uses two beats. The repaired bell rim stays attached to the shell when the mallets rise.
- **Silk Leviathan** forces the player to reach marked moorings against the wind. Solving the sequence pulls the hull within melee reach. The last phase adds crossfire.

The boss stages use their own perimeter models and floor markings. Timing and visual tests cover the warnings and the opening after a successful counter. The scripted captures give the Duelist controlled inputs. Human difficulty and the readability of a fully upgraded Summoner still need a live run.

## Verification

The 382-test regression pass found stale stagger timings and an outdated generated credits count. Both were corrected. The focused rerun passed all 66 tests and 26,944 assertions. The Windows executable booted, the content and simulation smoke test reported zero misses, and all three playable files were verified after compression in [the Windows ZIP](../../build/Zero-Depth-090-Studio-x64.zip).

[Floor generation benchmark](../../scripts/checks/regional_room_pace.gd) on 30 paired seed and size samples, 435 rooms, measured the planning step alone. Mean generation took 66.73 ms on the new path and 352.96 ms on the legacy path. The regional 95th percentile was 90.89 ms. The two paths produced the same room graph. A separate standalone timing run reported cleanup warnings during engine shutdown.

The [frame benchmark](../../scripts/checks/regional_frames.gd) ran against the exported pack using the matching Godot 4.7.2 console engine, 1920 × 1080, Forward+, high effects, proxy shadows, VAT enabled, VSync off and audio disabled, on an RTX 3060. The regular launcher did not execute the external benchmark script. Each figure uses 240 frames after 90 warmup frames per scenario. The last column is a synthetic load with 48 extra enemies and an active guardian, camera returned to the large hall. Mean and 95th percentile are in milliseconds. This does not model a complete late-game build.

| Region | Landmark | Guardian | Stress |
| --- | ---: | ---: | ---: |
| Wispwood | 7.33 / 9.54 | 8.54 / 10.86 | 12.80 / 15.32 |
| Silent Belfry | 6.57 / 8.49 | 7.78 / 9.71 | 13.73 / 16.69 |
| Hanging Market | 6.60 / 7.37 | 8.07 / 9.73 | 13.78 / 18.37 |

[Raw frame measurements](../../build/studio-pck.txt) include simulation, GPU time and draw counts. A 60 FPS frame has 16.67 ms available. The busiest Belfry and Market samples exceeded that budget. An independent 1600 × 900 static-camera comparison measured a 0.10 to 0.24 ms increase in median GPU time for the new wall dressing.

### Startup and floor transitions

The direct frame probe bypasses the normal boot cache. The first synchronous build took 34.3 seconds in the development project and 40.1 seconds against the exported pack. This includes loading models for the whole game. A [separate probe](../../build/audit-packed.txt) started the usual shared model worker before building any floors. The worker took 9.92 seconds. The following three synchronous floor builds took 9.33, 4.18 and 3.66 seconds. A [second run with all nine rendering scenarios](../../build/studio-warm.txt) measured 9.86 seconds on the worker followed by 9.36, 4.26 and 3.80 seconds for the three builds. The first build includes the first use of shared enemy views. The production loader schedules this work across frames. These measurements isolate build costs. Actual player transition times may differ.

Both extra startup probes reported ObjectDB cleanup warnings after completion. A verbose Wispwood pass listed 147 RefCounted instances at shutdown. Moving the asynchronous load ahead of scene creation [also reproduced the warning](../../build/studio-warm-async.txt) with 149 instances. This does not establish a per-floor increase in retained memory. A diagnostic that immediately joined the worker before allowing frame updates stalled and was stopped. The normal Windows boot, packed smoke test and frame run without a separate startup probe exited cleanly. The practical limits to check in a longer session are cold loading, high-density combat with summons, and light and warning overlap in the last guardian phases.
