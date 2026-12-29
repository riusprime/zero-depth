# Version 0.14 · Visual revisions

[Open the six comparisons](index.html) locally. Click a thumbnail to change the subject. **Before** uses the corrected Godot audit. **Concept** shows the approved study. The right frame and all films come from the game. Select a frame to enlarge it. Clips play only when requested. Escape closes a preview.

The [visual map](../index.html#audit) preserves its pre-revision ratings. The four boss links lead to the original records. No revised boss models are included here.

## Six comparisons

The left and right columns are game captures. The middle column is the concept art. For the title, the final brief called for a black background. Select any image for a larger view.

| Study | Before | Concept | 0.14.0 |
| --- | --- | --- | --- |
| **Title screen** | [![Storm clouds behind a bright red portal](media/menu-before.webp)](media/menu-before.webp) | [![A stepped path and a red beam against blue](media/menu-concept.webp)](media/menu-concept.webp) | [![The animated portal, hood and blade against black](media/menu.webp)](media/menu.webp) |
| **Ice Lances** | [![Three ice hits on the training blocks](media/ice_lances-before.webp)](media/ice_lances-before.webp) | [![A fan of shards at each point of contact](media/ice_lances-concept.webp)](media/ice_lances-concept.webp) | [![Blue rays and separate shard tips at tick four](media/ice_lances.webp)](media/ice_lances.webp) |
| **Blood Thorns** | [![The original blood pulse around the Keeper](media/blood_thorns-before.webp)](media/blood_thorns-before.webp) | [![Inward-facing hooks on a ruby band](media/blood_thorns-concept.webp)](media/blood_thorns-concept.webp) | [![Eight groups of thorns with two clear damage boundaries](media/blood_thorns.webp)](media/blood_thorns.webp) |
| **Sky Strike and fire** | [![Five simultaneous effects in Red Canyon](media/overlap-before.webp)](media/overlap-before.webp) | [![A straight beam between fire and violet lightning](media/overlap-concept.webp)](media/overlap-concept.webp) | [![The original Laser crossing the new lightning and two field rims](media/overlap.webp)](media/overlap.webp) |
| **Frozen Shore** | [![Pale snow and ice across the walking surface](media/frozen_shore-before.webp)](media/frozen_shore-before.webp) | [![An open slate path between banks of snow](media/frozen_shore-concept.webp)](media/frozen_shore-concept.webp) | [![Snow gathers by rocks and leaves the center of the path clear](media/frozen_shore.webp)](media/frozen_shore.webp) |
| **Ruins wreck** | [![The original car between pieces of cover](media/car_wreck-before.webp)](media/car_wreck-before.webp) | [![A buckled roof and dark windows](media/car_wreck-concept.webp)](media/car_wreck-concept.webp) | [![The crushed rust-colored wreck at gameplay scale](media/car_wreck.webp)](media/car_wreck.webp) |

## Staging

The renderer was Godot 4.7.2 Forward+ on Windows. The source frames are at 1280 × 720, with a 1600 × 900 menu. The comparison files use WebP and silent H.264. Combat clips start twelve ticks before casting and play at sixty frames per second. The menu samples every other rendered frame at thirty frames per second. A looping clip restarts the recording at its end.

| Study | How to read the pair |
| --- | --- |
| Ice Lances | The same three contacts at tick 4. The extra stills give the old and new view at tick 14. Six targets are shown in the later-loop level-five example. |
| Blood Thorns | A pulse at tick 4. The wall in the level-five clip persists longer than the initial hooks. |
| Sky Strike and fire | Red Canyon seed 12151718, tick 2. Four Ember Chargers face the Keeper. Laser, Sky Strike, Burning Ground, Fireball and Static Field overlap. The original Laser remains in use. |
| Frozen Shore | Seed 12151710. The third camera position at tick 128 shows the main path. Other frames show the entrance and normal HUD. |
| Car wreck | The prop study places the asset beside stone cover, lit with the Ruins palette. The current model is also in the library under its GLB filename. |
| Title | The right side uses the actual menu. The title brief changed after the concept, so the background is black. The Keeper holds the blade in the illustration. The Duelist carries it in combat. |

The spell study uses seed 12151705 and stationary test blocks. It hides most HUD elements and fixes the camera for comparison. The skill levels, projectiles, damage numbers and timing come from the game. Staged shots show how a combination reads. They do not measure its frequency in a run. The playable cast changed between the source audit and these captures.

## Ground and combat comparisons

The Frozen Shore sample pairs six camera stops at simulation steps 48 and 128. They cover the start, two ordinary rooms, arena, shop and boss area. Downsample each frame to 384 × 216. Within the central 192 × 108 pixels, compute luma as 0.213 R + 0.715 G + 0.072 B. Count pixels differing by more than eight from the mean at two pixels north, east, south and west. The median of twelve frame percentages dropped from 53.5% to 20.2%. Characters, shadows, effects, JPEG compression in the audit and changes to the cast also affect this measurement. It measures local contrast only.

[The 29 matched frames](matched-frames.csv) include these 12 observations and 17 combat pairs. Bright pixels have luma above 210. Near-white pixels have all three channels at least 220. In the five-attack view at tick 2 the near-white share fell from 10.41% to 5.60%. Local contrast rose from 26.63% to 35.54% as more distinct edges became visible. At tick 26 the sparks still contribute some near-white pixels (0.09%). The readings describe individual frames. They cannot establish how often enemies are hidden or how a player experiences a flash.

The CSV names the audit originals for provenance. The archive keeps their review sheets. The current measurements use the source frames before WebP or video encoding. Motion and particle timing can shift the numbers slightly between runs.

## Repeat the game captures

[art_direction.gd](../../../../scripts/shots/art_direction.gd) stages the selected casts, two map visits and the menu. Use Godot 4.8 stable with its matching native library and an isolated user profile. The campaign runs use memory-only stores. A fresh process for each study keeps the time and particle state comparable. Start from the repository root in Bash.

```sh
for study in spells shore wreck title sizes
do
  resolution=1280x720
  case "$study" in title|sizes) resolution=1600x900 ;; esac
  godot --path . --windowed --resolution "$resolution" --fixed-fps 60 --disable-vsync --audio-driver Dummy -s scripts/shots/art_direction.gd -- "$study" || break
done
```

Open `build/shots/v0.14.0` and inspect the result from each study. The spell filenames count 18 setup ticks, so the frame numbered 022 shows tick 4. The wreck shares the Ruins seed with the spell tests. The title test samples 240 frames. The sizes test checks two stationary frames with reduced motion before switching language and aspect ratio.

[The repacker](capture.cjs) uses Node, `sharp` and FFmpeg with libx264. Set the `FFMPEG` environment variable if the executable is outside the command path. After inspecting the captures, use `node docs/art/hall/v014/capture.cjs --write` to replace only the game views and clips. Run it again without the switch to check all 22 current stills and the presence of the source frames for the six clips. The audit, concept and boss references stay intact.

## Maintenance

The six keys in [looks.js](looks.js) correspond to the [review ledger](../review.json). Current media use the key alone, with `-before` and `-concept` reserved for the two historical views. Keep the approved comparison stable when replacing shots. Update the source fingerprints when a new capture replaces a revision. The Hall lives under the documentation ignore marker, outside the playable package.

Run `node docs/art/hall/v014/check.cjs` from the repository root. [fingerprints.json](fingerprints.json) records SHA-256 digests of the selected game sources and the bundled media. It also checks that every comparison still has a concept, audit view and current frame. The check normalizes line endings on text sources so a Windows checkout gives the same answer. The fingerprints cover the listed dependencies. They cannot detect an unrelated camera or lighting change.

For a new pass, run the game again and review the affected captures side by side. Rebuild the [index](../register.cjs) after changing the [Trial evidence](../README.md#updating-the-trial-studies) or card definitions. Only then use `node docs/art/hall/v014/check.cjs --record` to save a new baseline. Run the check again without that flag. Preserve the old concept and before images unless their labels or source records were wrong.
