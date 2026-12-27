# Biome lighting preview for Boost

This is an isolated art pass on top of `0ba5a804`, the v0.14.1 Boost development baseline. Keep the existing Windows Boost preset and the matched native extension. The work changes presentation and imported art only. No gameplay, enemy counts, camera angles, collision shapes or simulation code change.

## What to look for

| Map | Material change | Combat check |
| --- | --- | --- |
| Ruins | Broken amber sunlight across blue-grey paving, lit slab tops and edges on crates, wrecks and pipes. The light mask is a projection of openings in an imagined roof. | Inspect red rings over both sun and shadow, the Duelist's orange attacks, and faded pillars. |
| Wispwood | Cooler jade undergrowth, yellow-green light through leaves and a brighter mossy cap on exposed walls. The existing canopy keeps its motion preference. | Check the Graftheart's spike line, the warning circle and the Duelist's dense room. |
| Night Rocks | Slate planes under soft moonlight, amber braziers, cooler masonry edges and dimmer clouds. The original gate keeps its rig, pivots, seal and source texture. Its imported albedo is limited to 256 px to quiet fine noise. | Check the gate crossing and the Twin Wardens' volleys on both light and dark stone. |

The art is a world-space approximation. Light stays fixed as the camera moves. Openings do not track real roofs, cast a second set of shadows or light moving characters. Existing direct lights still shade the meshes. Repetition can be visible in large arenas. The ground and wall shaders add no render pass, scene lights, particles, mesh instances, runtime image generation or per-tick simulation work. GPU and material costs still need measurements on target hardware.

## Editing the look

- Tune the three resources under `data/biomes/` for the light, palette and grade. Leave simulation data, cover placement and wall geometry intact.
- `src/presentation/world_view/regional_stage.gd` selects the shared texture for Night Rocks and Ruins and includes it in the existing warmup. `stage_ground.gdshader` uses region −2 for Night Rocks and −3 for Ruins. Region −1 remains Frozen Shore. A single filtered field lookup replaces the ground sample on the two stone maps. The 32 m repeat and X shear must agree with the wall projection in `wall_calm.gd`.
- `stage_view.gd` and `procedural_wall.gd` bind the same field on solid and translucent wall materials. `stage_kit.gd` reuses that shader and caches both forms per selected cover material during construction. Finish 0 is the procedural wall, 1 is cut stone, and 2 preserves the color of specific Ruins props. Avoid per-frame material duplication. Keep faded warmup and the normal restoration path.
- `biome_backdrop.gd` changes the Night Rocks mid-layer brightness only. Wispwood continues to use its original course atlas and canopy calculations. Reduced motion still freezes leaf drift.
- The checked-in `assets/textures/kit/stone_fields.png` is a 1024 × 1024 tile of masks. Red stores slate planes, green stores moonlight, blue stores masonry relief and alpha stores broken sunlight. RGB is encoded for the shader's color sampler. Alpha is linear. Preserve mipmaps, repeating UVs, lossless import, disabled alpha-border fixing and no premultiplication. Changing the importer can damage RGB data where alpha is zero.

To edit the tile, change `scripts/assets/bake_stone_fields.gd` and run the following from the Godot project root with the pinned 4.7.2 executable on the path. The bake is offline and is only needed after editing its recipe.

```powershell
godot --headless --path . -s res://scripts/assets/bake_stone_fields.gd
godot --headless --path . --import
```

## Building and checking

The existing [Boost guide](../boost/README.md) applies. F5 uses the normal development profile and requires the debug extension. This branch needs no new C++ build. A previous Windows player keeps its own PCK until re-exported. Use the same custom Windows template, both matching DLLs and `scripts/export_boost.ps1`. Retain the safe launcher and license files. Keep generated poses, private saves, recordings, test controllers, driver caches and player binaries out of source control.

For a separate review package, stage the project in an isolated worktree. Give `project.godot` and the first-launch directory check in `src/application/game_settings.gd` the **same** temporary user directory name, `Zero Depth Biome Preview`. Changing just one skips the measured graphics defaults on new profiles. Restore both files after export. Never rewrite a player's settings or move their saves. The regular release retains `Zero Depth 090 Boost` in both locations. Test an empty profile through the actual packaged player, including the first boot marker and a normal close.

The preview retains all 648 baseline intermediate Vulkan groups. Ten additional groups were recorded from the new ground and both solid and faded wall programs on the real maps. Only portable Godot shader files from the same engine revision were admitted to the archive using the project's packer. Player and driver caches stay local. Revisit coverage after further shader edits. Follow the [shader and native build guidance](../boost/README.md) and check which profile the recording tool reads. GPU drivers can still need device-specific pipeline creation.

Run the presentation tests, including `test_stage_ground.gd`, `test_boss_door_view.gd`, `test_biome_backdrop.gd`, `test_procedural_wall.gd` and the loading, cracked-wall and floor cases. Include the first-run settings tests for private packages. Review visible geometry after a floor transition and both death and pause restarts. Replay state hashes cannot detect a missing mesh. For performance, alternate release players on the same recorded inputs, use the same render scale and effects, and collect screenshots in a separate pass. Retain the dense rooms even when their timings are worse.

To bring this work forward, review the art commit against the current development branch. Merge archive changes by shader group if someone else has changed the portable Vulkan archive. Regenerate and verify the resulting package before release. Leave unrelated gameplay and audio changes in their own branches.
