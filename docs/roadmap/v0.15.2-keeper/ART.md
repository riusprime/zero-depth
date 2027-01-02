# Keeper art handoff

The five supplied characters are in Preview 6. The assembled Void pillar and gate remain in place. The owner will supply a final gate mesh later. Seven concept images, the close-up cloth study and the combat film are in the private guide.

## Character animation

Each mesh has its own Skeleton3D with named, parent-local transforms and up to four weights per vertex. The original topology and embedded image bytes remain intact. The five characters have 154 bones and 27 clips containing 2,470 sampled poses at 60 Hz, including endpoints. Character motion is tied to combat ticks and distance traveled. The game freezes a strike during hit stop.

| Actor | Rig | Timing and landmarks |
| --- | --- | --- |
| Iron Duelist | 23 bones · 2.45 m | Two measured steps precede a charged overhead chop or a rising slash. Both connect at pose 84. The forehand or reverse cut connects at pose 48. Their warnings alternate flanks, including after Continue. The blade tip passes through the center of the marked sector. |
| Rampart | 16 bones · 1.65 m | Four weighted limbs carry the heavy shell. The forepaws rake before frame 63. The banked charge releases at 48. A wall hit throws the plate back and leaves a 96-tick recovery. |
| Standard Bearer | 57 bones · 3.15 m | The pole plants at frame 60. The hold lasts up to 216 ticks. The pole base stays in its target while the banner, cape and aiming surface move. A broken guard opens an 84-tick stagger. |
| Harpooner | 29 bones · 2.15 m | Six tail joints unwind to release the hook at 60. The rope follows HookTip through the 42-tick slack window and 14-tick pull. Missing produces its own recoil. |
| Mender | 29 bones · 1.45 m | Both palms support the crystal. The moving and stationary healing clips share a 30-tick pulse. HealTip supplies the beam origin. The portrait uses the same model. |

### Cloth

The [cloth authoring code](../../../scripts/assets/keeper/fabric.py) applies gravity, acceleration and damping across neighboring strips. The Mender has five robe strips and a three-joint hood. The Bearer has five cape strips and three separate strips for the standard. [Runtime posing](../../../src/presentation/world_view/keeper_rig.gd) follows a live change in direction and carries the cloth across clip boundaries. The pole stops immediately. The cloth settles over 11 frames.

In the 60 Hz close-up, the center of the flag hem moved 3.25 cm across the plant and hold boundary, down from 37.98 cm before the handoff correction. The pole base stayed within 0.06 mm of its marker. Reusing an actor clears the previous turn. Reduced motion removes the additional turn response.

The cloth is baked with live turn response. It has no collision solve against itself or nearby actors. The source meshes join some hands, armor and fabric. Local stretching is possible, especially at the Bearer's elbow during a fast sweep.

### Rebuilding

The [model manifest](../../../assets/models/keeper/manifest.json) identifies the five GLBs, extracted textures and portrait. [The offline baker](../../../scripts/assets/keeper/bake.py) takes the folder of original GLBs as its positional argument and an optional `--dest` directory. It uses Python and NumPy. Keep the 60 Hz import settings and the per-track optimizer override. The GLBs face +Z and have a unit rest height. The runtime rotates them to +X and applies the actor height.

A second bake reproduced all five files byte for byte. Imported poses matched 13,584,355 independently evaluated vertex positions within 0.00000084 normalized units. A planted Duelist ankle moved under 1 mm during each measured step at the nominal travel speed. The game handles the actual lunge and charge distances.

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

- [Elite motion](../../../src/presentation/world_view/elite_motion.gd) controls timing, attack orientation and cloth targeting. The [avatar](../../../src/presentation/world_view/elite_avatar.gd) and [links](../../../src/presentation/world_view/elite_links.gd) use the posed skeleton. The [Mender](../../../src/presentation/world_view/mender_pose.gd) stays in the weighted renderer, including on Low.
- [Pillar and gate](../../../src/presentation/world_view/void_barrier.gd) keep the energy and interaction independent of the sculpt. Check the suspended crystal when idle, charging, fully lit and restored on Continue.
- Refresh the model manifest, licence counts, pose tables and changed shader groups when replacing a mesh. Check its first appearance and a second load in Windows Boost.
