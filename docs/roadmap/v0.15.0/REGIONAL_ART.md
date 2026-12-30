# Regional enemy art

[Combat changes by region](REGIONS.md) and this visual pass use the same eight motion keys. The fourteen ordinary families keep their own animation, body scale and role. A Shield Bearer still leads with its shield, for example. Its shield fittings and its shoulder armour move independently with the existing joints.

## Recognizing a region

| Region | Silhouette and palette | Cast accents |
| --- | --- | --- |
| Frozen Shore | Broken ice fans on blue and lavender shells, pale split points | Cold enamel gathers inside the warning before release |
| Red Canyon | Rust, brick red and furnace gold, with blackened vents of unequal height | Orange heat pulses along the fittings |
| Ruins | Bronze axles, masonry braces and block counterweights in the established role colors | Squared pieces close around the strike |
| Night Rocks | Pale blue geodes inside dark blue crescents, with shells near the Arc Caster and Mender hues | A late brightening follows the feint and the offset closes toward commitment |
| Starfall | Tilted orreries, crystal pins and faceted pink and violet plates | Satellite pieces sweep toward the committed shoulder |
| Wispwood | Branching shoots, pale fruit and tapering leaf blades | An early green charge followed by a short inward sweep |
| Silent Belfry | Gray and violet crossbars, bell mouths and silver clappers | The accents move and brighten to the same fifteen-tick beat as the attack |
| Hanging Market | Ochre, clay, warm glass and copper, pleated sun sails with a knotted tassel | A shallow reverse sweep around the mirrored weapon angle |

The Charger, Needle, Sniper and Warden have different seats for their large region pieces. The Charger's knees move with its gait, both shooters have a separate barrel treatment and both of the Warden's striking fists carry armour. The Swarmer has paired wings and jaw pieces. The Hatchling has a breathing shell and an independently leaning jaw. The Splitter equips the rider, carrier and both blades. The Splitling carries the smaller carrier and blade set.

On the airborne and support families the mounts are the Lens Drone's pod and ring, the Bomb Drone's rig and cradle, the Mine Layer's hopper and head, and the Mender's hovering crystal and cross. The Arc Caster has a hood and staff. [Pieces](../../../src/presentation/world_view/regional_gear/pieces.gd) maps each part to its existing animated joint.

The Splitter and Splitling use their cloth texture for relief with region dye on both rendering paths. Eyes, metallic fittings and hit flashes have separate roles. The Hatchling and Lens Drone receive the current shell tint. Local signature enemies retain their own models. The Bell Keeper uses silver metal and the Carpet Rider keeps the woven pattern in desert colors. Shared elites and the Void have separate looks and never receive these fittings.

## Attack readability

The base attack supplies the shape, progress, direction, radius and release state. [The cast accents](../../../src/presentation/world_view/regional_gear/attack_cues.gd) add solid, lit pieces within the tracked disc, along the leading shoulder, at a muzzle or behind a moving charge. Mines use the active centers. The Mender uses the ordinary support beam endpoints. Night Rocks cancellations leave no release flash. Partial floor snapshots without the new motion field keep their original tells.

The extra pieces use one small shared mesh and a bounded MultiMesh for the attack pass. Support beams reuse that mesh in their own pass. Reduced motion removes the sweeping component, and low density trims secondary pieces. Seven simultaneous warnings or releases start simplifying accents. At thirteen, a cast retains at most one main accent on its warning. Pieces near the player's feet yield first. The warning remains on its original path and the cap of 192 accents cannot evict a warning.

## Poses and rendering

[Mount](../../../src/presentation/world_view/regional_gear/mount.gd) builds the fitted meshes once per visited family in the current district. It retains the arrays for the asynchronous VAT preparation path. Changing district clears the current kit cache. The live path merges fittings into its normal posed assembly. VAT stores the pieces on their original parent joints in the single mesh for each body. The pose table keys, drive ranges and clips are unchanged. The cast and support batches share their shader, and the hidden first-use pass also touches the warmup mesh.


## Verification

A hidden Godot 4.8 Vulkan run captured all eight 1680 × 1050 lineups twice, once on the normal VAT path and once with the fallback rigs. An additional 32 native duels used the Charger, Warden, Needle and Arc Caster in each region. Their 960 × 540 pairs show the windup at 72% of its actual duration and the same attack three ticks past commitment. Every windup retained its own warning and showed at least three raised accents. The Charger continued to report its running threat. The original ground disc on the Warden ended at commitment, while the separate fittings broke outward.

[The gear tests](../../../tests/unit/presentation/test_regional_gear.gd) found a unique fitted geometry per region for every ordinary family. No fitted body added more than 448 triangles. Every rig used at least two of its existing moving pieces. On the two sampled packed poses per body the maximum position error was 1.255 mm for Charger vertices and 1.190 mm for the other families. The fitted VAT body remained a single mesh surface.

[The cue tests](../../../tests/unit/presentation/test_regional_cues.gd) observed all 112 family and region combinations, including active mines and valid healing targets. They also cover cancellation on Night Rocks, an ordinary lab fight with no region, a 35-Warden warning burst, reduced motion, repeated render syncs and a long gap with no synthetic impact. [The larger encounter](STRESS.md) checks warnings during real campaign combat.

The final eight-script focused suite passed 44 tests and 12,253 assertions. It covered the regional casts and gear, the hero's hood, native attack rules, save and Continue, warning parity, statuses and shader warmup.

An independent export-shaped check regenerated all fourteen neutral pose tables, wrote compressed rows and loaded them through the production VAT reader. A fresh bake of each of the 112 equipped rigs matched the corresponding restored table byte for byte. The original tables held 20,610,704 uncompressed bytes. This check covers the shared ordinary rigs. The release export and separate Void models have their own validation.
