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
