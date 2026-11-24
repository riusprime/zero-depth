# v0.12.5 G2 mockups: card roles (step 18) and the minimap (step 22)

The owner picks one variant per screen (or a mix); the pick goes into PROGRESS "Gates" and the step builds it.
Shots are made on the owner's PC (RTX 3060, GPU renderer) by shot scripts that drive the real `main.tscn`; the
mockup-only drawing lives in the shot scripts, so no game code path changes before the pick. Images are under
`build/shots/v0125_g2/` (not committed); re-make them with the commands below.

## Card roles (step 18, DQ2 "Rename + role tint")

Script: `scripts/shots/mock_card_roles.gd`. A Gun run's real 3-card pick at an altar (the offer is forced and the
altar opened directly, because floor 1's opening lockdown keeps its altars shut). The role words come from a runtime
translation in the script (en + es); the real build adds them to `locale/strings.csv` and drops "Modifier". The
title and the inlay keep their theme colour (CardFrames); the role colour is a second, separate channel.

```
godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/mock_card_roles.gd -- variant=A lang=en cards=1
```

Role colours used: Form `#F4E2A6` white-gold, Volley `#5AA9FF` blue, Trait `#62D98A` green, Element the element's
own core colour (`ElementLooks.CORE`), Passive `#A9A398` stone, Ability `#B784FF` purple, Spell `#3FD8C6` teal,
Boost `#FFA04A` warm orange.

| Variant | What it is | Image |
|---|---|---|
| A | A band in the role colour along the card's top edge, between the cut corners, the role word carved on it in dark Cinzel. The rarity line is the rarity alone. A levelled card's "Lv 1/3" badge moves onto the band's right end (it sat where the band is) | `build/shots/v0125_g2/cards_A_en_1.png` (Form, Trait, Boost) |
| A (es) | The same, in Spanish, with a Volley, an Element (fire) and a Boost: "RÁFAGA Nv 1/3", "ELEMENTO Nv 1/3", "MEJORA" fit the band | `build/shots/v0125_g2/cards_A_es_2.png` |
| B | A cut gem in the role colour on the card's top-left corner; the rarity line reads "Trait · Common" with the role word in the role colour | `build/shots/v0125_g2/cards_B_en_1.png` |
| C | A thin line in the role colour round the whole carved frame, and a small role glyph before the role word on the rarity line (Form a diamond, Volley three bolts, Trait a ring, Element a drop, Passive a disc, Ability a star, Spell a crescent, Boost a chevron) | `build/shots/v0125_g2/cards_C_en_1.png` |

Open points for the owner:
- A fire Element card (orange) and a Boost (orange) look alike in every variant. Either Boost takes another colour,
  or Element cards wear one fixed role colour and keep the element on the icon.
- In C the focused card's icy rim sits over the role line, so the focused Form card's white-gold line nearly vanishes.

## Minimap (step 22, F24 + F25)

Script: `scripts/shots/mock_minimap.gd`. A Gun run on floor 1, the hero moved to the room with the most rooms round
it, the rooms within 75 m posed as found. The HUD's corner map is swapped for `MockMapView` (a `MinimapView` drawn
directly every frame). **One icon set in all three variants**, silhouettes in the existing map colours: chest (a box
with a domed lid; grey when you can't afford it), shop (a striped awning over a counter), boss (a skull, placed just
past the boss door once that door is known), portal (a ring with a lit core; grey ring while sealed; the Deep portal
violet in red), altar (a crystal over its plinth), gamble shrine (a die), event (a lantern), curse room (an eye),
arena and Overrun (crossed blades; grey once cleared). The door runes (step 23) should wear these same shapes and
colours.

```
godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/mock_minimap.gd -- variant=A
```

| Variant | What it is | Image |
|---|---|---|
| A | 380 x 380 px at 4.5 px/m, icons 10 px from centre to edge (about 20 px across), room lines at 0.45 alpha, the room you're in bright | `build/shots/v0125_g2/minimap_A.png` |
| B | The same lines and scale, 440 x 440 px, icons 12 px, the whole map at 60 % over the floor | `build/shots/v0125_g2/minimap_B.png` |
| C calm | As A | `build/shots/v0125_g2/minimap_C.png` |
| C fight | As A, faded to 40 % while a fight is on (here: 8 enemies posed round the hero; the real rule would be enemies alive in the room) | `build/shots/v0125_g2/minimap_C_fight.png` |

Open points for the owner:
- The map is clipped hard at its square's edge (no frame), so a room line ends in mid-air there. A soft fade at the
  edge would hide it; not in these shots.
- The size is in screen px at 1920 x 1080; at other resolutions it scales with the HUD as today.

## Q6: the safe spot (step 33, P6)

Script: `scripts/shots/mock_safe_spot.gd`. A real World (TideLab's walled 24 m room, the Tidecaller on the Frozen
Shore) stepped into a High Tide's cast (tick 261, 540 ‰ of the cast, the water half up), the hero at (6.3, 4.0), 15 m
from the dry circle at (-4.42, -6.49), radius 4 m. Drawn by the real WorldViewRoot and HUD at the game's own camera
size (17), centred on the hero, so the circle sits just past the screen's left edge and today's ring arrow shows. All
three are wordless. The mockup-only looks are added by the script; nothing in `src/` changes before the pick.

```
godot --path . --position -10000,-10000 --audio-driver Dummy --resolution 1920x1080 -s scripts/shots/mock_safe_spot.gd -- variant=A
godot --headless --path . -s scripts/shots/mock_safe_spot.gd -- compose=1
```

| Option | What it is | Image |
|---|---|---|
| A | The inner-ring arrow 2.8x today's base size (1.75x step 35's), in the circle's warm gold with a dark outline, a soft glow and a second chevron behind it; the pack's light pulse (`bx_pulse_light`, gold) ripples out from the circle | `build/shots/v0.12.5/g2_q6/safe_spot_A.png` |
| B | Today's arrow, plus the pack's light pillar (`pillar_area_vfx_01`, the scene `bx_pillar_light` plays, warm gold) rising from the circle to the top of the screen, seen even when the circle is off screen | `build/shots/v0.12.5/g2_q6/safe_spot_B.png` |
| C | Today's arrow, plus the room's floor darkening as the cast fills (35 % to 95 %), darkest far from the circle; the circle and a soft margin round it stay bright | `build/shots/v0.12.5/g2_q6/safe_spot_C.png` |
| A, B, C | Side by side, each at a third | `build/shots/v0.12.5/g2_q6/safe_spot_ABC.png` |

Lead's recommendation: —

Notes for the owner:
- The other "go to the safe spot" mechanics the pick also applies to (ObjectiveMarkers reasons): the Foundry's
  Overpressure (its nearest safe slab, `foundry_slab`), the Siege Engine's Shockwave / Doom Shell (the boulders as
  cover, `siege_boulder`) and the Twin Wardens' charge (stand so the violet Warden is on the amber one's line,
  `twins_ward`). The Tidecaller's Riptide (its dry strip) and the Wardens' Crossfire gap are safe spots with no marker
  today.
- Today every boss hint shows only in the first 2 runs that meet it (MechanicHints) and only with Options "Boss hints"
  on. B's pillar and C's darkening are world looks, not hints, so they could show every time; A is the hint itself.
- C's darkening is a plain floor shade (not a pack effect); the circle's own look is unchanged.
- One frame each, the pulse and pillar held at their brightest; the motion is not shown.

## Q10: element-combination cards (step 37, P10)

Script: `scripts/shots/mock_pair_cards.gd`. Where the old icons are: an element pair's HUD badge (the bottom-right
combo row) and its ticker line when it turns on both draw `ComboIconView`, the two elements' old `ItemIcons`
overlapped. The pick card of an element that would make a pair shows the new card icon and only a text line
("Pair: Thermal Shock"). The shots: a Gun run holding Fire and Lightning (Ignition Arc on, its badge in the HUD), an
altar's real 3-card pick offering Frost (would make Thermal Shock with Fire) and Venom (Toxic Fumes) next to a normal
card (Homing, a Trait). Each option is drawn on the two combination cards' corner gem (the role mark, step 18's
variant B) and on the Ignition Arc badge; the mockup marks live in the script.

```
godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/mock_pair_cards.gd -- variant=A
godot --headless --path . -s scripts/shots/mock_pair_cards.gd -- compose=1
```

| Option | What it is | Image |
|---|---|---|
| A | Split gem: the corner gem cut down the middle, left half the card's own element, right half its partner's; the badge the same gem, larger | `build/shots/v0.12.5/g2_q10/pair_cards_A.png` |
| B | Split tint: the gem stays the card's element; the card's edge line and a soft corner wash split between the two (top-left the card's, bottom-right the partner's); the badge a tile split on the diagonal with the two new icons | `build/shots/v0.12.5/g2_q10/pair_cards_B.png` |
| C (redone) | One combined medallion, 1.4 times the first try, no gap: the two elements' whole new card icons in one round medallion ringed half in each colour, in the gem's place and on the badge. C1: each icon whole in its own half, the halves meeting on a thin bright seam. C2: the two icons side by side, overlapping a little, no seam (the ring's two meeting points marked). The zooms crop the Frost and Venom medallions and the badge, 3x | `build/shots/v0.12.5/g2_q10/pair_cards_C1.png`, `pair_cards_C2.png`; zooms `zoom_C1.png`, `zoom_C2.png` |
| A, B, C | Side by side, each at a third | `build/shots/v0.12.5/g2_q10/pair_cards_ABC.png` |

Lead's recommendation: —

Notes for the owner:
- With Fire and Lightning held, Frost would make two pairs (Thermal Shock with Fire, Cold Circuit with Lightning);
  the card names the first, as the game's preview does today.
- The ticker line when a pair turns on would take the same mark as the badge; it is hidden in these shots (it lingered
  over the altar's title, still with the old icons).
