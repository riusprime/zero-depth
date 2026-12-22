# Playable cast and Workshop

[Open the offline gallery](index.html) · [Return to the full Art Direction Hall](../index.html)

This is the visual reference for the four playable heroes, their Workshop equipment, the Duelist’s blade and the blue Needle’s volley. The original Hall keeps the evidence and ratings from the earlier audit. The current gallery adds 38 plates, five clips and the 24 actual Engineer card images. Files under `docs` are excluded from Godot imports.

## Release verification

The capture date in [the catalog](catalog.js) belongs to the original character session. On 22 December 2026, the 0.14.0 pass checked the change to [shared scene setup](../../../../src/presentation/world_view/world_view_root.gd). It prepares Trial champions and rubble behind the loading screen. The character rigs and Needle projectile code still match the original records.

The repeated Ruins encounter used seed 12151705, the Keeper, a Warden and two Needles. At frame 93 the old and new captures both showed four white plasma bolts. The reference remains at that frame to preserve its timing with the yellow volley. The manifest now checks the shared scene file against 0.14.0.

## What to compare

- [Needle](index.html#needle) shows the same tick before and after the change. The ordinary blue Needle borrows the Arc Caster’s white plasma and short trail. The dark edge locates the shot on a bright floor. Dim Needle and Sling Needle retain their own attacks.
- [Duelist](index.html#sheet-blade) wears the folded reed hat, twin teal scarf tails and asymmetric ivory mantle. [The blade comparison](index.html#sword) shows the shared cyan sword in combat. Standard play summons it for an attack. [The guard comparison](index.html#guard) includes the optional held setting and Lunge Cleave. The old steel GLB is retained in the asset archive.
- [Keeper](index.html#sheet-gun) has a squared hood, two folded layers and no sword. [The selection clip and frames](index.html#keeper) show the hand lift once, then return to rest while selection stays on him. Reduced motion skips the greeting. In play he reaches toward a shot, then lowers the arm.
- [Summoner](index.html#sheet-summoner) wears a long split plum coat, ivory front panel, gold-lined crescents and a suspended cyan diamond. Compare the gap above his hood in the side and back views.
- [Glyph Mason](index.html#sheet-engineer) is Engineer option 3. Use this sheet for his head, cuffs, collar and palette. The older four-character lineup predates the choice of Mason. Pine, basalt and ivory carry most of the surface area. Gold outlines the carvings and mint marks active magic.
- [Workshop](index.html#workshop) shows the complete kit in motion. [Flying glyphs](index.html#wings) share the same construction. Use the individual card selector to find the runtime icon and, where available, a timed combat example.

## Stable Workshop IDs

These names describe the visuals. Existing forms, upgrade slots and save identifiers remain valid.

| Internal key | Display name | Read in play |
| --- | --- | --- |
| BASE | [Glyph Sentry](index.html#card-base) | A floating dart aims from a carved base. |
| Form.PRESS | [Pulse Sigil](index.html#card-press) | The floor inscription pulses out to the damage radius. |
| Form.SAW | [Astral Orb](index.html#card-saw) | A faceted orb travels between two marked anchors. |
| Form.PRISM | [Prism](index.html#card-prism) | A suspended shard directs the beam. |
| Form.MORTAR | [Star Mortar](index.html#card-mortar) | The mount lifts and launches an arc. |
| Form.MINE | [Rune Mine](index.html#card-mine) | Low orange facets mark the armed trap. |
| Form.ROVER | [Seeker Stone](index.html#card-rover) | A pointed stone pursues its target. |
| Part.GUN_DRONE | [Bolt Glyph](index.html#card-gun_drone) | A forward point indicates the line of fire. |
| Part.MEDIC | [Mender Glyph](index.html#card-medic) | A mint core identifies the healer. |
| Part.BOMBER | [Blast Glyph](index.html#card-bomber) | Amber marks the payload. |

The kit also includes eleven passive parts, [Barrier](index.html#card-barrier), [Rune Bomb](index.html#card-bomb) and [Astral Tether](index.html#card-crane). The last tool belongs to the alternate loadout.

## How to read the evidence

Godot 4.7.2 rendered the current models. The [lineup](index.html#cast) uses the Ruins on seed `12151705`, staged poses, a close camera and portrait lights. [Lighting](index.html#lighting) compares the scene under game and portrait lights. The character sheets and the original lineup in the reference tab are concept images. The studio turntable isolates the rigs for rotation, stride and fabric checks. The portal clip is the live selection screen.

The [combat reel](clips/gameplay.mp4) uses scripted inputs, durable targets, a closer camera and a hidden HUD. Each take lasts 2.8 seconds. The repository clips are compact 30 fps copies of the 60 fps captures. Jump to the chapters inside the viewer for specific attacks.

## Source and validation

- [Rig selection](../../../../src/presentation/world_view/heroes/rigs.gd) points to the four procedural models. [Stride](../../../../src/presentation/world_view/heroes/stride.gd) uses distance travelled, planted feet and articulated two-link legs. [Garment](../../../../src/presentation/world_view/heroes/garment.gd) uses weighted rings of moving vertices with pinned shoulders, gravity, inertia and backstop constraints. The hierarchy uses Godot 3D nodes. No imported skeleton, baked walk clip or external cloth solver is required.
- [Portrait props](../../../../src/presentation/world_view/heroes/portrait.gd) and [combat sword](../../../../src/presentation/world_view/summoned_blade.gd) share [one blade builder](../../../../src/presentation/world_view/heroes/rune_blade.gd). [Shot routing](../../../../src/presentation/world_view/shot_views.gd) identifies ordinary Needle shots by ID at launch. [Fireball visuals](../../../../src/presentation/world_view/fireball_views.gd) keep the white appearance until each round expires.
- [Ground devices](../../../../src/app/character_trial/machine_rig.gd) and [flying glyphs](../../../../src/app/character_trial/drone_view.gd) share [carved shapes and colors](../../../../src/app/character_trial/mason_cut.gd). [Workshop](../../../../src/app/character_trial/workshop.gd) is the source for form and upgrade order.

Run these from the project root. Only the last command requires a graphical Godot renderer. Its output goes to a scratch directory for inspection.

```sh
node docs/art/hall/heroes/check.cjs
node docs/art/hall/register.cjs --check
node -e "require('./docs/art/hall/heroes/catalog.js'); console.table(globalThis.CAST.heroes)"
godot --path . -s scripts/art/mason_cards.gd -- res://build/mason-cards
```

[The manifest](catalog.js) exposes `globalThis.CAST` offline and the viewer offers a JSON download. Its `heroes`, `icons`, `clips`, `pairs`, `tests` and `sources` fields link the references to code, timing and checks. The freshness check compares SHA-256 digests of the listed sources with LF line endings and the original icon bytes. It checks media headers and test paths. It cannot detect every shader, lighting or runtime change. After a mismatch, inspect the affected views in Godot, replace stale captures, verify their matches by eye and then refresh the relevant records. Keep historical pairs at matched ticks.
