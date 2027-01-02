# Boss projectile review • Keeper 0.15.2

## Hive Lens, phase III

The test starts real attacks in a generated arena. A live Arc Caster also fires a fan every three ticks for the first two seconds. Its shots fill the pool early and then leave, making full slots available while compact heads are still flying. High is the normal effects setting. Low is reduced.

| Attack | Boss shot IDs | Peak heads | Peak compact, high / low | Head positions checked per setting |
| --- | ---: | ---: | ---: | ---: |
| Fast spiral | 108 | 105 | 57 / 85 | 20,545 |
| Long gaze, 11.2 s active | 350 | 197 | 71 / 167 | 79,736 |

On Forward+ the pink heads stayed round through overlapping waves in both settings. The blue-white fans in the comparison stills belong to the caster. I recovered rendered centers from the individual transforms or the compact batch's first mesh with its local offset removed. No visible ID changed its renderer, disappeared, or drifted over 1 mm from the simulation endpoint. These are isolated stage captures with the boss and projectiles, without the rest of the combat HUD.

The regression lives in `tests/unit/presentation/test_boss_shot_identity.gd`. It checks identity, previous and current positions, edge count, zero generic cores and trails, removal on impact, the hit tick and amount by projectile ID, and the final world hash at both densities.

## Phase and volley coverage

The headless sweep used the compiled boss tables, scripted stream and twin attacks, the sealed Heart arena state and each final form. Each cast ran with the normal encounter actors and with competing Arc Caster waves. The checks followed visible IDs and respected Lantern Shade's dark mask. Forecasts were counted separately from live Heart bodies. Ground marks and beams have no flying shot ID.

| Route | Boss and attack family |
| --- | --- |
| Packed or compact head | Brood Mother web spiral, Siege Engine turret cross, Warlord shield wall and javelins, Hive Lens spiral, bloom and gaze, Foundry fountains and furnace waves, Tidecaller ring streams, Clockwork Judge gears, Prism bolts |
| Twin Wardens | Amber bolt, violet crossfire and orb volley. Forward+ matched 31,719 native violet body transforms to simulation IDs within 1 mm, including volleys beyond the 128-plume cap. |
| Authored silhouettes | Gatekeeper rock rings, Lantern Shade wisps, Colossus leap debris, Prism rings, spirals and flowers, Fallen crescents and storm |
| Regional meshes | Graftheart petal fan, Tollmaster bell peal and Silk Leviathan broadside. These use the guardian mesh tied to the shooter at launch. |
| Heart of the Abyss | Pulse, barrage and spiral. Each live ID belongs to the Heart renderer once and stays out of FireballViews. |

Of 103 attack and phase windows per setting, 86 produced visible boss shots. Every one of those 86 had simultaneous caster shots in the forced overlap pass. The mixed pass tracked 5,159 visible boss shot IDs per setting and 157 impacts. Every recorded source ID, damage amount and hit tick matched across settings, as did each ending world hash. No missing or swapped heads appeared in the checks. The control omitted the additional caster and kept the bosses' own summons enabled.
