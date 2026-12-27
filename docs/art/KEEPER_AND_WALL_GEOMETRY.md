# Keeper and wall geometry

## Keeper

Use `docs/art/main-character-sheet.png` as the silhouette reference. The hood slopes forward from a square back to a shield-shaped opening. Recess the black face and centre the horizontal cyan visor. The diamond poncho spans about twice the hood width. Its lowest point faces forward and its V-neck sits beneath the chin. Lighter boot blocks separate the charcoal legs from the floor.

`PlayerAvatar.sync()` reads WorldReader once per tick. The view animates in frame time through `advance()`. Local +X points forward and +Z points right. SimPlane maps (x, y) to (x, height, −y). Keep the damped hem springs in the nonrotating frame so the cloth trails acceleration, flares on turns and settles at rest.

Alternating slashes twist the head and poncho in opposite directions. A thrust leans into the stab. The finisher turns the whole body once during the low lunge.

- **Lunge Cleave** reaches with the front leg and trails the rear leg while the head and poncho wind back. Follow `SkillVisuals.cleave_progress` through the final ticks, arrive on the far side at contact and recover over `SKILL_RECOVER_TICKS`.
- **Scatter Blast** braces low and square to the aim. Peak the backward lean and hood movement on the blast tick. Follow the actual step back with the legs as the recoil subsides.

## Procedural walls

`ProceduralWall.build()` consumes axis-aligned wall footprints, light niches, rooms, doorways and a floor seed. Each simulation wall gets its own surface so it can fade independently. Use the seeded cosmetic random stream and salted hashes to preserve deterministic geometry without advancing game randomness.

1. Cut the footprint union along every wall edge with WallGrid and refine it to `STEP`. Recess the core by `INSET`. Share faces at junctions to prevent overlaps, gaps and flicker.
2. Keep the top between `MIN_H` and `MAX_H`. Give each rim stone a flat top and connect it to lower neighbours with a step. Sample slumps at 4 m, collapsed spans at 7 m, notches at 1.5 m and remnants at 3 m. Thin walls use rim stones throughout. Beyond `RIM`, lower and darken the larger rubble fill so wide walls remain distinct from walkable platforms.
3. Align courses across corners. Stagger block lengths between `BLOCK_MIN` and `BLOCK_MAX`, leave `GAP` joints, recess or omit selected blocks, chip corners and lean upper courses inward. Add quoins at exterior corners and pilasters along long faces. Stop courses, pilasters and bent iron at the piers placed by WallPillars.
4. Keep fallen stones below `CHUNK_MAX_H`, inside rooms and at least `DOOR_CLEAR` from doorways.
5. Apply `tex_wall_<biome>` down the faces and `tex_wall_top_<biome>` on upward surfaces. Map in world metres at the biome tile size, typically about 4 m. Offset and flip per segment or top stone. Use mipmaps, anisotropic filtering, slow brightness variation and darker vertex colours at the base and recesses.
6. WallCalm reads the biome mood's `wall_*` settings. Keep the same sequence of random draws across settings so defaults reproduce the earlier geometry.
