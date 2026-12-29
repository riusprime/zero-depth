# Artwork and animation for The Long Run

## What the game draws

The [card ledger](ART.md) covers 326 paintings and retained atlas entries. This page covers the 20 new combinations of geometry and vertex animation textures (VAT). Four use the approved Tripo meshes. The rest were modeled locally. All use articulated reference poses. Each ships as a single animated surface. A gate frame, wall trim, shadow or a separate effect may add other surfaces. The Forge and the new enemies follow reviewed images. The other devices follow the campaign's weapon, masonry and icon designs.

| Render key | Reference and animation | Vertices | Largest sampled error |
|---|---|---:|---:|
| `void_stalker` | Obsidian Stalker study. Four articulated legs, crouch, planted stride, launch and landing at the pounce warning. | 5,507 | 0.614 mm |
| `void_sentry` | Rift Sentry study. Split diamond, hovering halves, exposed core, volley and recovery. | 700 | 0.349 mm |
| `void_knight` | Abyssal Knight study. Mask, moving shoulders and fists, anticipation and release into two marked impacts. | 3,636 | 0.879 mm |
| `void_ray` | Rift Ray. Paired wings fold over a swept dive, with a segmented tail and independently turning mask. | 312 | 1.178 mm |
| `void_bloom` | Hollow Bloom. Ten separate petal hinges in two tiers, counter-rotating pale bud and a suspended root. | 1,165 | 1.207 mm |
| `void_weaver` | Gloam Weaver. Two telescoping bow mounts, six legs, articulated knees and two alternating tripods. | 2,824 | 1.100 mm |
| `abyss_vault` | Heart. A tilted disk, rotating rubble, collapsing architecture and shell breakup. | 5,160 | 1.905 mm |
| `abyss_obelisk` | Four identical rune pillars with separate open, break and spent positions. | 4,514 | 1.280 mm |
| `abyss_rim` | The circular arena boundary. Stone segments rise from the abyss to close the fight. | 4,139 | 0.674 mm |
| `abyss_relic` | Gold core. Pulse shards, spiral orbs and architecture use the same set of joints with their own meshes. | 533 | 0.382 mm |
| `fault_regent` | Knight silhouette adapted for the Void elite. Raised stone plates, windup and impact either side of the safe lane. | 3,577 | 1.024 mm |
| `fusion_altar` | Shrine study B. Opposed hinges, raised sockets, floating central shard, merge and spent rest. | 4,986 | 0.550 mm |
| `fractured_wall` | Hand-cut masonry matching regional stone. The illuminated fracture collapses away from the dash, blocks topple and settle below the opening. | 4,295 | 2.635 mm |
| `void_clasps` | Basalt boss door. Paired teeth retract on both faces as the stone descends. All four joints follow the existing opening progress. | 5,410 | 0.210 mm |
| `rune_beetle` | Painted Rune Beetle. Hinged shell, rolling motion at travel speed and separate elemental inlays. | 5,555 | 0.212 mm |
| `spectral_gauntlet` | Second Hand. Lift, poised hand and descending fingers, timed to the strike. | 5,595 | 0.200 mm |
| `crossfire_barrel` | Crossfire. Raise a side weapon and retract the barrel on each shot. | 3,788 | 0.018 mm |
| `salvo_casket` | Treasure Fleet. The chest opens and presents its launch tubes. | 4,327 | 0.143 mm |
| `treasure_rocket` | Treasure Fleet. Fins deploy on the arcing path, before the hit and separate impact effect. | 1,123 | 0.281 mm |
| `cinder_die` | Bad Luck Charm. Tumble, settle on the actual roll, then strike. Opposite faces add to seven. | 3,327 | 0.543 mm |

Measurements compare the reference articulation with evaluated texture coordinates at the same drive values. They are sampled maxima, rounded to the nearest 0.001 mm. They exclude the model's world transform. The thirteen device rigs use 31 samples per rig, including both endpoints. The six ordinary Void enemies use 48 samples per rig. Tests also cover the alternate Regent body. The additional terrain and effects use the existing wall, surface, instancing and effect systems. The merchant and Warden reuse existing animated characters.

- [Device tests](../../../tests/unit/presentation/test_device_vat.gd) exercise articulation, bounds, reuse, every die face and the transition to a spent shrine. [Power tests](../../../tests/unit/presentation/test_power_figures.gd) exercise pause, culling, first use, thirty rockets and effect density.
- [Void actor tests](../../../tests/unit/presentation/test_void_avatars.gd) compare skeletal reference vertices to the baked poses, check batching and hold, and match the released hands to the impact models. [Regent tests](../../../tests/unit/presentation/test_regent_avatar.gd) cover the elite.
- [Door tests](../../../tests/unit/presentation/test_boss_door_view.gd) check the threshold, marker, frame and landing. [The Void doorway capture](../../../scripts/shots/fold_door_review.gd) samples the actual GPU instance drive against the simulation while the clasps open. The dummy headless renderer cannot read the stored instance data.

## Source decisions

The approved purple citadel, floating sentry, masked knight and climbing stone debris set the proportions and color. The creature references isolate legs, air gaps, core and face plates to keep their moving pieces distinct. The shrine started with two studies inspired by the current Blood, Chaos and Fortune scenery. The second showed a complete silhouette, two open card sockets, identifiable hinges and a single central output. The first study was retained for comparison. No 2D effects were baked onto an animated surface.

The four full-size images, model previews, cost log and original GLBs remain in the D: handoff. The filenames are `fusion-shrine-b.png`, `void-stalker.png`, `void-knight.png` and `void-sentry.png`. Each approved source received one P1 job. The account charged 50 credits for each job, 200 in total. The recorded balance fell from 520 to 320. The three additional ordinary enemies and the Heart use original local geometry. No further paid jobs were used.

| Source | Tripo job | Source triangles | Cut triangles | Moving geometry |
|---|---|---:|---:|---|
| Fusion Shrine B | `0e81fcd2-8ef3-4557-8dcd-d65740f179d5` | 4,668 | 5,441 | Two hinges, a floating moonstone, matching card positions and a gold inlay |
| Obsidian Stalker | `2a0b9f2c-6486-4eb1-ac67-c3e1bbf9ac7f` | 3,220 | 5,404 | Four legs with independent knees, two shoulder plates, porcelain mask and a lit core |
| Abyssal Knight | `89aa55b7-66e7-4b01-8b31-d145571e4a34` | 4,453 | 5,317 | Independent arms, fists, legs, pauldrons, mask and core |
| Rift Sentry | `cf81a592-3f0d-4912-84d7-d4c53bd0e446` | 1,014 | 1,014 | Floating halves and central gem |

The source geometry was checked for invalid samples, components, open edges and joint clearances. [Preparation](../../../scripts/assets/prepare_fold.py) verifies the four source hashes, samples the material for vertex colors and makes articulated cuts. The [importer](../../../scripts/assets/import_fold.gd) checks layer sizes, normals, indices and bounds, saves the compressed plates and compares their bytes after reloading. The [model ledger](../../../assets/models/manifest.json) records the resulting assets. The tests pin the approved source hashes, cut digests, part counts and triangle counts alongside the resource checks. Keep the GLBs and temporary cuts outside the game.

The prism, moving hands and crystal cores retain separate release cues. The shrine panels, card rails and inlays add vertices to the plates above. The Stalker gains an emissive diamond over the chest. The runtime compares the same assembled mesh in the reference and packed pose paths.

The follow-up lineup study `void-next-three.png` guided the manta silhouette, suspended flower and double crescent of the Weaver. Moving parts were modeled around their joint origins in [void_relief.gd](../../../src/presentation/world_view/biome_foes/void_relief.gd). [fold_motion.gd](../../../src/presentation/world_view/biome_foes/fold_motion.gd) controls both the live rig and the pose tables. The hero-facing cast volumes use the actual locked attack shapes. Their coverage tests include the safe center of the annulus and either obstructed bow.

## Export verification

The [baker](../../../scripts/assets/bake_pose_tables.gd) collects every supported crowd rig and the fifteen device rigs, including the chipped floor cubes and broken causeways of the Heart, writes compressed rows, reads each file back and compares all float bytes before writing the index. The editor uses the same rig definitions. The [release probe](../../../tests/export/verify_boost_rigs.gd) checks the resource bytes found in a packed player against the in-memory pose and texture source after a real floor opens. It checks unique keys, a nonempty combined animated surface and VAT enabled in the release view. The disposable QA copy adds the probe externally. No probe or override is installed in the playable package.
