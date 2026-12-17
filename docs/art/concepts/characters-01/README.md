# Zero Depth · Character concepts 01

## Selected designs · 17 December 2026

The owner selected **Duelist A (Reed)**, **Summoner A (Crescent)** and **Engineer B (Pincer)**.
The three selected models now appear in the [character selector](character-lineup.png). See the [playtest guide](../../../design/CHARACTER_KITS.md) and [painted card icons](card-art.md).

## Combat motion

[Watch both kits in Godot](character-motion.mp4). The first nine seconds show the two command poses, [seven spirits](spirit-study.png) and [seven machines](machine-study.png). The rest shows Hunters and Prism in the practice room with the camera closer and the HUD hidden. [Dash in motion](dash-wake.png) shows how the trail follows the equipped costume.

The creature rigs use distance travelled for stride and the last hit for jaw and head movement. The machines use the same positions, firing ticks and landing times as the simulation. The [motion tests](../../../../tests/unit/presentation/test_character_motion.gd) cover foot contact, repeated frames, recoil, held poses, and reduced motion.

## Crescent and Pincer in Godot

[Watch the 12-second animation](crescent-pincer-v1.mp4) for a full turn, a run, a dash and two views of each signature gesture. The [studio](../../../../scripts/shots/atelier.gd) moves both rigs with the existing player simulation. These early gesture studies preceded the campaign builds.

![Crescent and Pincer, each from the front and back in Godot](crescent-pincer-turns.png)

Both models use hand-built geometry. The [shared rig](../../../../src/presentation/world_view/tailored_avatar.gd) uses the player's gait and eight hem springs. Each model defines its own silhouette and how the fabric hangs from the shoulders. The motion tests cover cloth recovery, tool articulation, the floating stones and reduced motion.

To loop the review from the project root, run the following command. Replace `live` with `movie` to capture all 720 frames in `build/atelier/`. Omit `-- live` to save just the key poses.

```sh
godot --path . --fixed-fps 60 --audio-driver Dummy -s scripts/shots/atelier.gd -- live
```

## Original concept sheets

The earlier lineup below shows the Wanderer, Reed, **Choir (option B)** and Pincer.
Use the left pair in the Summoner sheet for the chosen Crescent design.

![Wanderer, Reed, Choir and Pincer in the ruins](lineup.png)

Each sheet shows **A** from the front and back on the left, then **B** from the front and back on the right.
The names below identify visual options only.

## Duelist

![Two Duelist body designs](duelist.png)

**A · Reed** wears a folded travel hat and a teal scarf. **B · Rook** has a swept crest and angular shoulder plates.

**Approved · Reed.** See the [first animated model](reed-v1.mp4). The clip opens with a full turn, then follows a run and dash. The four-hit combo and Lunge Cleave play at half speed. [Night Rocks captures](reed-night-rocks.png) show the same character with the game's camera, lighting and combat effects.

![Reed in Godot](reed-front.png)

The [body](../../../../src/presentation/world_view/duelist_avatar.gd) is constructed from flat-shaded facets in Godot. The mantle follows the existing eight hem springs. Each [scarf tail](../../../../src/presentation/world_view/duelist_scarf.gd) has three independently driven segments. The hands settle at his sides between swings and use the existing two-handed grip during strikes. Combat and collision rules are unchanged.

To try Reed, start a Blade run in a plain or coloured robe. The hat and mantle take the robe colour. The Fallen and Divine outfits keep their original full-body rigs. The Gun and hub retain the Wanderer.

The [studio capture script](../../../../scripts/shots/duelist.gd) saves poses to `build/duelist/` with the following command. Append `-- movie` to capture all 660 frames at 60 fps.

```sh
godot --path . --fixed-fps 60 --audio-driver Dummy -s scripts/shots/duelist.gd
```

## Summoner

![Two Summoner body designs](summoner.png)

**A · Crescent** carries an open moon framing a floating diamond. **B · Choir** has a trailing hood and two small spirit masks.

**Selected · Crescent.** The [Summoner rig](../../../../src/presentation/world_view/summoner_avatar.gd) has a pointed hood, an open moon that trails behind movement, and a floating diamond. When the sleeves open, two smaller stones rise to meet the diamond. Reduced motion keeps the diamond still at rest and skips the smaller stones.

## Engineer

![Two Engineer body designs](engineer.png)

**A · Kiln** wears a welding hood and a twin-stack furnace pack. **B · Pincer** carries a pair of articulated wrench arms.

**Selected · Pincer.** The [Engineer rig](../../../../src/presentation/world_view/engineer_avatar.gd) has a striped helmet, open work jacket, swinging gloves and two articulated wrenches. Each tool unfolds from a pack socket, turns twice at the wrist and folds back. The two sides move slightly out of phase. Reduced motion shortens the reach and wrist turn.

## References

The [Wanderer sheet](../../main-character-sheet.png) sets the proportions. The [avatar](../../../../src/presentation/world_view/player_avatar.gd) and [arms](../../../../src/presentation/world_view/hero_arms.gd) show how the current body moves. [Generation prompts](prompts.md) reproduce the instructions for these four concept images.
