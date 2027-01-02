# Keeper art handoff

The playtest includes a new Mender model and portrait, four articulated elite prototypes and two modular Void devices. Seven original PNG references accompany the local playtest. The owner will choose any final Tripo meshes after reviewing the designs. None of the live assets require Tripo to run.

Work in metres. Use Y up, ground at Y = 0 and +X forward. Keep an unscaled copy of the active rig for comparison. Check the first and last frame of each tell, the point of contact and a moving silhouette before replacing an asset. Replacing a model should leave the simulation, hit volumes and timing intact.

## Mender

**Healing caster · 1.45 m**
Reference file `Mender.png`. Replacement model and portrait in game.

The mint crystal lifts in both hands as the healing beam begins. Keep the four-point flower readable above the hood in the top-down view.

Split the model into body, crystal and cross. The crystal pivot is (0.395, 0.761, 0). The flower turns about (0.111, 1.313, 0). Keep the same pivots at rest. The game adds the hover.

## Iron Duelist

**Warrior · 2.45 m**
Reference file `Iron-Duelist.png`. Prototype · row 1.

Two short steps lead to a straight lunge. The shoulder and shield then turn into a sweep. Preserve the opening behind the sword arm.

The shield goes on −Z. Its two panels open independently. Keep the sword on +Z, hinged at the hand. Match chest, feet, shield, both halves and blade to the existing joint names.

## Rampart

**Heavy charger · 1.65 m**
Reference file `Rampart.png`. Prototype · row 2.

The forehead plate should lead the silhouette. Make space between it and the front paws. The animal scrapes the floor before it banks once and exposes its flank on a collision.

Separate the plate, chest and four paws. Keep the horns above the warning stripe in the game camera. The front of the plate should follow the existing windup, turn and wall recoil.

## Standard Bearer

**Support · 3.15 m**
Reference file `Standard-Bearer.png`. Prototype · row 3.

The raised banner is the landmark. Keep the face visible from above as the staff plants. Its two cloth panels shorten when guard is depleted.

Separate both cloth panels, staff, chest and feet. Match the staff pivot at (0.42, 1.21, 0.53). Hits on the bearer deplete its planted guard and carry excess damage into its health.

## Harpooner

**Ranged hunter · 2.15 m**
Reference file `Harpooner.png`. Prototype · row 4.

Leave air around the hook so it reads in silhouette. The loose line straightens for 0.7 seconds before the drag. The weapon arm recoils on a miss.

Keep the barb detachable. Align the launch flash and line to the same local point (0.94, 1.23, 0.54). The game draws the tether and end hook in flight.

## Void pillar

**One per chamber · 1.4 m base diameter**
Reference file `Void-Pillar.png`. Modular Godot model in game.

Leave a clear space for the hovering crystal above the six-pronged base. Each stone stands at the center of a reachable room. Its ring fills in 2.5 seconds and pauses when the player leaves.

Fit the base on the room center at ground level. Prongs end near 2.11 m. The floating core rises from about 1.93 m to 2.52 m. Preserve the separate crystal, charge circle and 2.45 m interaction radius.

## Void gate post

**One asset, two sides · 3.25 m veil**
Reference file `Void-Gate-Post.png`. Modular Godot model in game.

The two posts frame the passage. Suspended stone fragments move independently. Charging each pillar breaks one strand. The veil vanishes on the third charge.

Author one post with a separate sill and four floating pieces. Local +X faces the Heart. Each socket is 0.24 m beyond the edge of the opening. The veil, locks and collision stay in Godot.

## Campaign cloth

The Divine Hollow Crown, Summoner, Engineer and Duelist ran through the same inputs on seed 42, floor two. I used the campaign rigs, real level generator, hero light and normal companions in a Wispwood room and a Void room. The start position, full turn and movement matched across all eight runs. I selected the destination biome for this comparison and skipped the entrance. The approach used normal play inputs and the actual class attacks, with the camera following the character.

The guide’s four-second film `Cloth.mp4` shows the eight takes together at 60 fps. It keeps the standard camera angle and moves closer to the cloth. Pause near frame 76 for the back view or frame 160 for an attack. Each tile contains 240 frames straight from the game view. The camera, scaling and 4× MSAA match across the two rows. Wispwood’s light through the leaves makes the tops of the hoods much brighter than the hems. In the Void, the trim and the silhouette do more of the work.

I also checked 64 unzoomed 1,280 × 720 images in the running scene at a camera span of 17. A 60 × 60 sample around the player in each image had no pixels with all three channels above 249. Some individual channels did reach 255. The sample includes the character, nearby effects and part of the background. The original lighting study and the earlier meshes are available in the guide under the film. The private checks are `outfitScene2`, `live-cloth.gd`, `live-hood.mjs` and `clothFilm`.

## Integration

- [Mender generator](../../../scripts/assets/mender_prep.py) defines the body, crystal and cross. The current model uses 1,304 triangles. Recheck the Codex portrait, the healing beam, shadows, animated crowd poses and low detail.
- [Elite rig](../../../src/presentation/world_view/elite_prototypes.gd) owns the reference pivots. [Avatar](../../../src/presentation/world_view/elite_avatar.gd) and [links](../../../src/presentation/world_view/elite_links.gd) own poses and endpoints. The four names and kits remain provisional.
- [Pillar and gate](../../../src/presentation/world_view/void_barrier.gd) keep the energy and interaction independent of the sculpt. Check the suspended crystal when idle, charging, fully lit and restored on Continue.
- Refresh the model manifest, licence counts, pose tables and changed shader groups when replacing a mesh. Check its first appearance and a second load in Windows Boost.
