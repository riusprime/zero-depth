# Five Keeper wand modifiers · Preview 6

The five cards below were selected after the [15-card research pass](WANDS.md). Test them separately with **Encounters 25–29** and choose **Continue**. The first shot is aimed to the right in a Ruins room with a Warden and two Chargers. The Shotgun sample starts closer. Each launcher makes a fresh private copy.

| Trial | Modifier and test form | Rank I | Rank II | Rank III |
| --- | --- | --- | --- | --- |
| 25 | Accelerator · Void | 75 → 175% speed | 75 → 225% | 75 → 300% |
| 26 | Expansion · Wave | 60 → 150% size | 55 → 200% | 50 → 250% |
| 27 | Shotgun · Orbs | 3 pellets, 35°, 70% reach | 5 pellets, 50°, 60% reach | 7 pellets, 65°, 55% reach |
| 28 | Burst · Seekers | 3 beats, 7 ticks apart | 4 beats, 6 ticks apart | 5 beats, 5 ticks apart |
| 29 | Rewind · Ring | 40% return damage, 125% speed | 60%, 150% | 80%, 175% |

- **Accelerator** changes flight speed or front progression. The attack retains its existing reach and firing cost.
- **Expansion** starts smaller than the original form, including when Big Shot or a merged shot would enlarge it. The launch size is capped at 90% of the unmodified form and the peak at 3×. Void keeps its damage and pull footprints proportional. The return keeps the size at the turn.
- **Shotgun** pays 140%, 160% or 180% of the outward damage budget on a full point-blank hit. The bonus falls toward the edge. A partial overlap earns only the pellets that hit.
- **Burst** shares 105%, 110% or 115% across all beats. One paid cycle consumes heat once. Very short attack periods compress the schedule.
- **Rewind** follows the recorded path back to the original firing point. A return already built into an attack can improve once. New solid obstacles still stop the return. Moving the Keeper with Dash or Blink does not move the firing point.

## What changes by form

| Form | Behavior to watch |
| --- | --- |
| Orbs | The fan originates at the muzzle. A returning orb retraces actual turns. |
| Laser | A lit front advances along each ray. Burst uses pulses. Rewind retracts the front. |
| Void | A well grows from the first frame, gains speed and reverses before it collapses. The aura clock is separate from movement. |
| Lance | One charge feeds the fan and all beats. The return retains charge strength before the return multiplier. |
| Glaive | The existing catch and steering survive. Extra return damage uses that same pass. |
| Wave | The crest grows around its center. Swept contacts follow the advancing and returning front. |
| Rune Explosion | The expanding front, fan coverage and inward pass share the cast. |
| Seekers | Homing applies outward. A return can follow a recorded curve. |
| Wisps | The form keeps its native targeting and shares releases across the volley. |
| Ring | The radius, outward front and return remain synchronized with the visible ring. |

## Stacking and compatibility

The [card rules](../../../src/sim/abilities/keeper_wand_cards.gd) use active Keeper wand slots. The [offer table](../../../data/wand/attack_slots.tres) controls legal combinations. The [volley](../../../src/sim/combat/keeper_volley.gd) plans releases, the [flight code](../../../src/sim/combat/keeper_flight.gd) tracks paths, and [shared hit accounting](../../../src/sim/combat/wand_allowance.gd) keeps crit rolls, statuses and fusion rewards tied to the paid attack.

The ordinary limit is 12 launches in a cycle and 40 over a rolling second, with form-specific limits and space reserved for primary fire. Delayed children count when they launch. A merged projectile can represent several original lanes. It retains their damage and critical rolls. The same rolls are used on return. Fractions stay with their own target and damage channel.

The focused checks included 4,350 builds across ten forms, all five new cards at three ranks, 22 existing cards, and all ten new pairs at all nine rank combinations. The fusion suite covers 110 Keeper combinations and 80 Blade exclusions. A separate set of stationary hits checked that repeat contacts do not duplicate one-shot effects, loot or healing credit. The latest focused suite ran 164 tests with 18,604 passing assertions, including the character rigs. Windows Vulkan checks covered 28 English and Spanish offer and swap screens at 1,280 × 720 with 110% UI scale.

These are functional checks. The player will assess balance and crowded fights. Preview 6 has no new comparative frame-time or win-rate claims.
