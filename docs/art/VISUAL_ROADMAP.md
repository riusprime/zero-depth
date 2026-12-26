# Zero Depth • Art direction and rendering plan

The user approved the in-game Ruins, Wispwood and Night Rocks looks and asked for the whole visual roadmap. The target is a readable, deliberately lit, low-poly game with tactile materials and strong contrasts. Preserve Zero Depth’s own art, camera, attack language and silhouettes. Work on the local art branch based on Boost v0.14.1 at `0ba5a804`. This is a development milestone. Keep release numbering and publishing separate.

## Review and delivery

1. Keep the approved three-map build and its [implementation notes](BIOME_LIGHTING_PREVIEW.md) as the first playable checkpoint. Use the existing before, concept and actual frames as the art reference. The three illustrations are targets only.
2. Build the remaining work in the isolated Godot project. Keep the established controls and debug keys. Provide layer comparisons without changing combat input or saves. The normal preview opens with retained features combined. A/B the same checkpoint from a fresh start when an option requires rebuilding materials or geometry.
3. Validate a combined candidate using the same real campaign recordings. Keep the original Boost player and the approved checkpoint usable while trying it. Package the new player separately, with native DLL, safe launcher, licenses, a private profile, real room entrances and the comparison report.
4. Record what actually shipped in each phase, measurements, evidence and known gaps. Keep changes reviewable and isolated from unrelated gameplay and sound branches. Do not silently publish or tag a release.

## Eight implementation phases

| Phase | Scope | Exit check |
| --- | --- | --- |
| 1 · Lighting and visual hierarchy | Extend the approved cool shadows and warm local light to the rest of the biome roster. Tune grade, exposure, fog and palette per map using existing lights. Preserve the intentional identities of the newer regional floors. | Look at quiet and busy frames, including ordinary enemies and telegraphs over light and shade. Check the original and new looks side by side. |
| 2 · Depth, materials and weathering | Bake reusable relief and occlusion into static artwork. Add restrained contact darkening, edge wear, cavity and exposure masks, material differentiation and biome wear. Use existing bevels and geometry where possible. | Inspect corners, bases, silhouettes, capstones, seams, wall fading and breakable passages. Verify mesh counts, imports, bounds and deterministic generation. |
| 3 · Atmospheric light | Finish the amber roof openings, silver pools and canopy. Add motivated local color, dust, distant depth and a small set of map-specific accents through the existing shader and atmosphere layers. | Light stays world-anchored. No per-enemy lights, extra fog volumes or screen passes. Check the low and reduced-motion paths. |
| 4 · Character readability | Give the player a restrained signature edge and separate cloth, metal and crystal. Add selective boss and elite separation where the shared materials allow it. Protect warning, hurt, invisibility and death states. | Review the hero and priority enemies during a volley and in crowds. Preserve enemy VAT, silhouettes, batching, animation and shadows. |
| 5 · Combat effects | Improve the impact shape, directional flash, decay and elemental signatures of representative melee, burst, projectile and boss effects. Reuse pooled geometry, masks or baked animation. Keep anticipation and recovery inside existing visual lifetimes. | Match damage, RNG, hit times, attack duration, warning shapes, collision and input. Compare a busy fight. No new per-hit burst of scene nodes. |
| 6 · Environmental storytelling and movement | Compose a few distinct small landmarks and coherent prop groups using the existing kit and art where possible. Add restrained wind, drift or magical movement on shared materials. Keep decorative detail away from play lanes. | Check portals, hidden rooms, holes, collisions, visibility culling, repetition and reduced motion. No independent scripts on decorative objects. |
| 7 · Water and biome specialities | Evaluate a low-cost under-ice light or water shimmer, glacier color, shoreline movement, celestial effects and biome-specific accents. Keep expensive screen-space solutions off. | Review actual Frozen Shore and specialty-biome frames. Keep the feature only if it remains legible and within budget. |
| 8 · Consistency and optimization | Resolve noisy or overbright combinations. Refresh only needed portable Vulkan groups. Verify the player, first-launch defaults, safe mode, deterministic replays, visible walls through transitions and restarts, performance and comparison controls. | No material repeatable regressions. Publish a local package, frame comparisons, measured results, caveats and development handoff. |

## Biome language

| Floor | Light and surface | Priority |
| --- | --- | --- |
| Ruins | Golden openings, dusty blue shade, warm firelight, worn concrete and oxidized props | Keep orange attacks and danger circles distinct from sunlit areas. |
| Night Rocks | Indigo ground, silver pools, crisp cool stone, mineral blues and warm gate lights | Preserve the Twin Wardens' volleys and laser over the lightest pool. |
| Wispwood | Jade shadow, warm leaf gaps, moss and living vegetation | Preserve the spike line, ground warnings and the player's silhouette. |
| Red Canyon | Rust, warm dust and cooler mineral shade | Avoid a uniform red wash behind damage cues. |
| Frozen Shore | Glacier blue, pale turquoise and isolated amber fire | Keep the ice surface quiet under combat and preserve shoreline visibility. |
| Starfall | Midnight violet, luminous cyan and controlled rose accents | Keep the cosmic backdrop below the brightness of moving projectiles. |
| Silent Belfry | Cool dressed stone, muted metal and amber window light | Keep the architectural shafts distinct from attacks. |
| Hanging Market | Sun-dried terracotta, dyed fabric and cooler awning shade | Use textiles and small landmarks without hiding the path. |

## Performance and safety

- Target native 2560 × 1440 at 100% render scale on the RTX 3060 and i7-10700K. Use the Windows Boost release player. Keep TAA, 2× filtering, high shadows, high lighting, high effects, proxy enemy shadows and enemy VAT. Keep VSync and frame caps off for timing. No default SSAO or bloom.
- Preserve or improve average FPS and 1% lows, aiming above 100 FPS. Recheck a repeatable slowdown around 2% or worse and inspect new recurring spikes. Count intervals over 16.67 ms. Report actual dips even when the average is high. A finite screen cannot guarantee a 60 FPS floor on every map.
- Use small, local checks per change. The shared five windows cover Ruins full horde and late lockdown, Wispwood Duelist and Graftheart, and the Night Rocks Twin Wardens. Real saves and recorded inputs keep actor counts, builds and ticks matched. Include representative views of all other biomes. Measure changed high-risk paths with a short targeted check if needed. Avoid a full campaign per tweak.
- Separate still captures, functional tests and timing. Exclude overlapping game or editor loads from performance comparisons. Report hardware, settings, timed gameplay seconds, active actor and projectile counts, CPU and render intervals, GPU timing, draw calls, state hashes and overlap exclusions.
- Keep the 60 Hz simulation, native extension, input, RNG, collision, saves and ordering untouched. Preserve the wall-loading fix, pooled effects, GPU animation, culling and reduced-motion settings. Use shader time, static meshes and offline work where possible. Avoid ray tracing, dynamic GI, extra real-time shadow lights, camera blur, frame generation and expensive full-screen effects.
- Use existing licensed project meshes wherever they fit. Consider a grouped Tripo generation only for a clear, visible asset gap after checking cost and approval. Track credits separately from development work.

## Implementation record

The combined playable art preview follows the eight phases above. The approved three-map build remains available. See [the final handoff](ART_PREVIEW.md) for reproduction, limitations and the measurements. The original Boost executables and save data remain separate.

| Phase | Result in this preview |
| --- | --- |
| 1 | Eight palettes and lighting setups. Red Canyon uses cooler mineral shade. Starfall uses blue-violet basalt and restrained rose points. The Belfry and Market keep the window and awning lighting that defines those spaces. |
| 2 | Two packed 1024² terrain fields for selected maps, local shade baked on 27 reduced meshes and weathering on the shared masonry. Original placement, footprints, wall handling and actor shadows are preserved. |
| 3 | Roof light in the Ruins, moon pools on Night Rocks, canopy contrast in Wispwood and accents on the regional floors. Existing atmosphere budgets, settings and visibility rules still apply. |
| 4 | Material separation for heroes, boss fittings and elites. The player visor, state effects, priority cues, hurt flashes and existing VAT path remain intact. |
| 5 | Directional impacts, blade wave, pulse, nova and selected enemy effects use the existing visual lifetimes. No new damage, warning timing, hit tests or per-hit scripts. |
| 6 | Thirty-five baked variants for nine families of repeated cover. The Ruins example uses a cistern and a broken wall with a ladder. Shared foliage motion and new detail groups preserve the original placement budget. |
| 7 | Frozen Shore uses icy facets, seam glints and a livelier water surface. The specialty ice shading remains separate from the matte paving optimization. |
| 8 | Verified the launch selector, both rendering modes at boot, 423 focused tests, ten campaign entrances, 28 frame pairs, two restarts and five real-time combat windows. Native 1440p over the five matched windows measured 130.2 → 133.3 average FPS, with 19 → 13 intervals over 1/60 s. The late Ruins sample still had a 74.1 ms hitch. |

The interactive comparison is in the local Reports directory alongside the earlier three-map review. The local package includes an all-layers launch, a seven-switch launch screen, safe mode and ten playable entrances with isolated save folders. No release or merge is implied by this checkpoint.
