# The Trials

Keeper · Endless · Playable build · 22 December 2026 · [Phase 30 decisions](THE_TRIALS_PHASE_30.md) · [Verification and next playtest](THE_TRIALS_PLAYTEST.md)

**The first fight should tell you what your build does.** Walk up to a relic. Pick a blade that rewards fighting inside a pack, a Fireball you can split by dashing, or a fast gun whose sixth hit calls lightning. Spend the next half minute learning that move under pressure. When the spirits fall quiet, make one decision about where to take it next.

## What changed after playing

| Playtest observation | Decision | What to check |
| --- | --- | --- |
| The whole room fit on screen and enemies looked small. | Use the campaign's following camera, scale, pitch and dead zone. Keep the 30 m floor. | Walk to the rim. The Keeper stays in frame and the far side disappears. |
| A few enemies died together and the cards came back. | Replace pack clears with timed phases containing several arrivals. One free pick after each phase. | Clearing a pack early brings more opposition. The player can keep moving and attacking. |
| Fireball and Meteor erased most of a fight at once. | Give each of the five automatic spells a turn when several become ready. Stagger casts. Use an expected damage curve to set health and stagger the enemies' attacks. | Focused builds gain breathing room. A poor roll can still survive by dodging. |
| Mutations were hard to find and recognize. | Every starting relic grants a specific mutation. Show it on the altar and in the active build. Offer compatible follow-ups early. | The player can trigger a mutation on their very first cast and identify what changed. |
| The same line crossed the floor over and over. | Rotate four hazards and replace them on selected phases with one of five events or three Crown curses. | All five events appear by phase 17. Leave at least ten complete phases clear between curses. |
| A run through phase 30 still felt empty. | Stagger up to 50 arrivals per phase and vary their roles, angles and health. Reserve attack opportunities for the floor and the champion. | Look for a moment when doubling back beats walking the same circle. |
| Ice, Venom and useful stats were hard to find. | Let the player inspect five schools until five spells are equipped. Rotate useful attributes with four rarity tiers. | Ice and Venom get the first two default previews. At five spells, levels for equipped spells take the place of new attacks. |
| Some explosions and zones looked like line drawings. | Use the campaign effects library, pooled 3D spell shapes, moving flames, ice, embers, venom and bright ground warnings. | The Keeper, an incoming attack and an escape route should remain visible during a Frenzy. |
| Everything looked like a card. | Walk among physical relic altars, draft one card between phases and occasionally visit a distinct Crown shop. | The player knows whether a choice costs anything before confirming. |
| Most runs converged on the same spells. | Give Strength, Haste, critical hits, survivability and spell specialization different payoffs. | Compare several routes on the same enemy schedule. See whether each can get through the first champion. |

The old twelve-wave finish, clear-every-pack gate, occasional missed draft, earlier spell limits and fixed overhead camera are retired. The hidden door, Keeper, rune spirits, Hollow Crown spectator, hidden crowd score, optional spending and escalating Luck stay. Heat and Vent stay off. The mode remains endless and independent of the campaign save. Death, restarting or leaving ends an attempt.

## How to play

[Play The Trials on Windows](../../Play-The-Trials.cmd) or run [the scene](../../src/app/the_trials/the_trials.tscn) in Godot with F6. In the hall, collect the Keystone and knock on the empty pedestal three times with **E**. Let the discovery fade and interact again. With the Aligned Key already found, interact once.

Move with **WASD** and approach an altar to inspect it. Use **E** to commit. Hold **left mouse** to chain the blade combo or aim and hold **right mouse** for the gun. Use **Space** to dash and **Q** for Scatter Blast. Controls on screen follow remaps and input device.

Automatic spells sit at the bottom right. The name of each mutation lights up when it takes effect. Six lights track Rapid Conduit. Press **Esc** to inspect your build. Hover over a spell, mutation or relic, or move through them with **Left** and **Right**. The damage figure counts enemy health actually lost to the Keeper during this phase. It includes all targets and excludes overkill and damage dealt by the floor.

**Draft controls.** Use Left and Right to select a card. Up and Down inspect the five schools on the spell card. You can also click a school. Use Enter to confirm. The starter counts toward the five-spell limit. After choosing a fifth spell the school selector closes for the run, and the third card offers a level for an equipped spell. In the shop Esc keeps your Crowns.

## The fight

1. **Enter.** Three relics point to three different openings. The player can inspect them safely. No enemy or spell clock runs during a choice.
2. **Survive.** The combat clock grows from 30 to 60 seconds. An opening patrol appears immediately. Later arrivals have a 0.8-second warning and enter in staggered groups. At the bell, ordinary survivors disperse without granting kills. You can win with a pack still on your heels.
3. **Hunt.** The third phase of each cycle brings an elite at 10 seconds. The sixth brings a champion. Both require survival to the bell **and** the marked kill. An early kill cancels support and gives a breather. If the arena stays empty, the next scheduled arrival can move forward with its full warning. If the target survives the bell, reinforcements and hazards stop. The duel continues with the target's remaining health. Champions rotate through the Gatekeeper, Warlord, Tidecaller and Clockwork Judge.
4. **Choose.** Recover up to 20 HP after survival, 25 after an elite or 40 after a champion. Gain three Crowns and take one free card. Visit the market every third phase. Every fourth phase, walk up to another set of altars until you have taken five bonus relics.
5. **Repeat.** Keep all upgrades, spells, mutations, relics, Luck and unspent Crowns. Rotate champions, enemy mixes, floor events and court colours. No victory screen interrupts the run.

| Phases | Combat time | Planned arrivals | Maximum present | Concurrent attacks |
| --- | --- | --- | --- | --- |
| 1–3 | 30–34 s | 14–18 | 5 | 2 |
| 4–6 | 34–38 s | 19–24 | 6–8 | 2 |
| 7–12 | 38–44 s | 25–32 | 8–11 | 2 |
| 13–18 | 44–50 s | 33–40 | 12–14 | 3 |
| 19–24 | 50–54 s | 41–46 | 14–16 | 4 |
| 25–30 | 54–60 s | 46–50 | 16–18 | 4 |
| 31+ | 60 s | 50 | 18 | 4 |

The entry budget includes the marked opponent. Formations can miss a slot when the arena is full. Chargers arrive in files, shooters fan out, wardens form wedges, and a fragile swarm can trail a durable front. After phase 12, interceptors can cut across a repeated route. At most two chargers or two shooters commit together. The attack allowance reserves room for a nearby floor threat and a living champion.

**Health budget.** Use a benchmark indexed by phase, independent of the live player's inventory or measured damage. The playtest example of 1,000 damage per second for 20 seconds means a 20,000 HP target. At 600 DPS it lasts about 33 seconds and at 1,400 about 14 seconds. Use the Keeper's actual scale in game. Budget short-lived attackers in fractions of that time, with more for armoured targets. Test actual time on target separately from the player's travel, dodges and the champion's invulnerable introduction. Never raise a particular enemy's HP in response to a lucky pick.

| Phase | Reference DPS | Example enemy | HP |
| --- | ---: | --- | ---: |
| 1 | 40 | Swarmer | 10 |
| 3 | 50 | Breaker | 600 |
| 6 | 67 | Gatekeeper | 1,206 |
| 12 | 122 | Warlord | 2,562 |
| 17 | 217 | Charger | 1,019 |
| 18 | 240 | Tidecaller | 5,760 |
| 24 | 414 | Clockwork Judge | 11,178 |
| 30 | 538 | Gatekeeper | 16,140 |

With `n` completed phases, start at `40 + 5n + floor(n² / 10)`. From phase 11 through phase 24, add one fourteenth of that phase's base reference per step, rounding the total down. From phase 24 onward use double the base. This gives late builds room to combine multiple legendaries, critical hits and mastery. Shooters rise from 1 to 4 seconds of reference damage, chasers from 1.5 to 7.5 and wardens from 3.2 to 15.2. Elite budgets rise from 12 to 23 seconds and champions from 18 to 32. Swarmers stay fragile. The encounter schedule and card rolls use separate random streams. Attack spacing reserves a response window when the ground is dangerous or a champion is active.

**Reading a formation.** Starting at phase 19, veteran chargers and wardens can move ahead of a steady orbit. A second marksman can join the far wing. The firing lane locks at the start of the warning. Cut inward, change radius or reverse after it appears. These crossings stay out of major events and curses.

**Threats.** The Turning Seal sweeps across the court with a safe gap. Starfall marks circles around the Keeper. Hollow Orbit leaves openings inside and outside rings. Shifting Lanes asks the player to leave lit stripes and then change sides. All have a warning and can hurt enemies. The court can change an escape route without burying the player under attackers.

**Major events.** One phase in each pair 4–5, 7–8, 10–11, 13–14 and 16–17 gets a different event. The Hunt gives pursuers a leader, Blackout gives lanterns a tactical advantage, Double Trouble links two brutes, the Flood sweeps the court and the Divide moves two gates through a wall that stops shots. The next five events use a fresh order. These phases have a timer and no mandatory kills.

**The Hollow Crown.** The first curse arrives on an eligible ordinary phase from 5 through 10. After ten complete clear phases, the Crown picks one of the next two eligible ordinary phases. Echoing Steps strikes your trail. Crown’s Gaze locks a beam. Tithe sends spirits toward the throne. An intercepted spirit explodes, while an escaped one protects a pursuer. Each curse takes the place of the floor hazard and guarantees an Epic or better attribute in the next hand.

**The crowd.** A close dodge, quick counterkill, three quick kills, clean phase, concentrated Scatter Blast or a mutation hitting a pack can start a cheer. Points fade quickly. A chain triggers six seconds of Frenzy and spell echoes. Show the spirits reacting, a short message and sound. Keep the score hidden.

## Build routes

| Starting altar | First interaction | Follow-up to look for |
| --- | --- | --- |
| Thorn Guard | Take 20% less damage. Land the fourth swing to heal 1 HP. Blood Thorns also hits the centre and restores up to 3 HP. | Strength and Reach for cleaving. Add Frost Nova to freeze the next opening or Armour for sustained contact. |
| Pilgrim's Thread | Dash through a Fireball to split it three ways. The two-second trail also splits it and boosts spell damage by 75%. The first split per dash refunds half its cooldown. | Add Afterburn to paint three paths. Time a dash just before Meteor lands or launch a Ball Lightning orb along the trail. |
| Storm Quill | Faster shots. Each sixth weapon hit calls a bolt. | Haste and critical chance feed more strikes. Storm Dial cuts the time until Scatter Blast. |

You can spend early picks on the weapon and keep room for an attack you want. Try Ice Lances with Blizzard to freeze a file of chargers, or lead enemies through a Venom Orb pool. With five spells equipped, every choice develops the current build. A spell rank adds power to that spell alone. Completing both mutations on the same spell grants mastery.

| Spell | First mutation | Second mutation |
| --- | --- | --- |
| Fireball | Fork splits the moving ball when crossed. | Afterburn paints a damaging trail behind each branch. |
| Frost Nova | Still Image repeats a nova from the start of a recent dash. | Ice Bridge projects ice along aim and shatters enemies caught twice. |
| Ball Lightning | Slingshot redirects the orb on a dash. | Live Wire turns the tether to the Keeper into a weapon. |
| Meteor | Bait pulls enemies in when the Keeper leaves the mark. | Second Sky drops another strike at the Keeper's position. |
| Blood Thorns | Heartbloom fills the centre and heals on contact. | Thorn Fence leaves a damaging perimeter. |
| Sky Strike | Rapid Conduit calls a bolt every sixth weapon hit. | Storm Chain makes both Sky Strike and Rapid Conduit jump to two additional enemies. |
| Ice Lances | Crosscut sends shards sideways. | Ice Return draws shards back toward the Keeper. |
| Venom Orb | Corrosive Pull draws enemies together. | Toxic Burst consumes the pool on a dash. |
| Static Field | Static Tide grows and shrinks the field. | Chain Field arcs to targets outside it. |
| Blizzard | Storm Eye steers the storm. | Deep Freeze freezes on every third pulse. |

The [fifteen additional attacks and their thirty mutation paths](THE_TRIALS_PHASE_30.md#mutation-paths-for-the-fifteen-additions) bring each school to five attacks. A fresh spell gets priority for a compatible mutation. The [art notes](../art/TRIAL_SPELL_ART.md) cover the 25 spell paintings and 50 mutation paintings.

**Bonus relics.** First Light echoes the opening spell. Dusk Mirror turns a well-timed dodge into an echo. They share one pending echo and Frenzy can add one more. Ruby Heart heals every fourth kill. Glass Star trades defence for damage. Storm Dial rewards critical hits with a faster skill. Void Boots refreshes the dash on skill use. Iron Vow protects the Keeper below half health. Spark Engine makes attacks feed spell timers. Choir Bell heals when Frenzy begins.

**Attributes.** Strength raises weapon damage. Haste improves attack speed. Critical chance unlocks Critical damage in the draft. Reach enlarges swings and bolts. Vitality, Armour, Mending, Swiftness and Lightstep help you stay in danger longer or escape it. Arcana improves all spells and Quickening shortens spell cooldowns. Extra Projectile fans out a gun shot or compatible spell at 40, 55, 70 or 85 percent power, up to two extra shots. Gun bolts, Ice Lances and Fireballs can land one bonus hit per target in a volley. A second extra shot can hit another enemy. Both mutations together grant a spell 40% extra damage. Each rank adds 25% of its base power before mastery.

**Luck and Crowns.** Luck cards add 5, 8, 12 or 15 points. The normal hand contains a build upgrade, a rotating attribute and a new attack while space remains. Once all five slots are filled, the third card offers a level for each of the five spells in shuffled order before repeating. The other cards can also offer levels. Luck can reveal a fourth option. At least one Rare or better attribute is offered by phase 3 and an Epic or better by phase 9. Thereafter at most five consecutive hands can miss Epic. Show the total, never the probabilities. Luck improves the quality and range of choices as the run goes on. It cannot grant an extra pick. A shop visit allows one purchase or a free exit. With 9 Crowns after phase 3, a common costs 3 and a rare costs 7. Saving reaches 18 by phase 6, enough for a legendary at 16. Even buying a common delays that legendary.

## Earlier build history · 21 December

These first playtests predate the phase 30 changes. See the [current verification notes](THE_TRIALS_PLAYTEST.md) for the new build.

| Observation | Decision |
| --- | --- |
| A moving elite could take over 40 hits from the same piercing blade wave. Its health was gone in two seconds. | Give each finisher wave one hit per target. Keep the ability to cleave several targets. |
| Six of six scripted blade runs reached phase 24. With the same seeds the best Fireball run reached phase 8. | Reduce healing per landed finisher from 2 HP to 1. Reward a dash timed just before a spell lands. The two-second trail boosts all spells, including an already active pool or storm. |
| The median phase 24 champion fight took just over eight seconds in those runs. | Allow for combinations of upgrades in the reference health curve after phase 10. Keep the opening unchanged. |
| Hit pause could carry an armed Meteor past its impact time. | Resolve the last pull on the first resumed tick. Check that actors remain on the floor during every spell combination. |

### Earlier playtest baseline

The tuning sample used seeds 113 through 118, three starts each and a test limit of 24 phases. Those 18 runs played 220 phases including defeats. The first phase brought six to eight groups. At most nine enemies were alive together in the sample. It took a median 11.3 seconds to defeat the first elite after it arrived.

| Champion phase | Starting runs that defeated it | Median time from entrance to defeat among wins |
| --- | ---: | ---: |
| 6 | 11 of 18 | 17.4 s |
| 12 | 6 of 18 | 18.6 s |
| 18 | 2 of 18 | 14.0 s |
| 24 | 2 of 18 | 13.5 s |

Five blade runs, three Fireball runs and three lightning runs cleared the Gatekeeper. The two runs that cleared the last two rows started with the blade and lightning. The sample is small, especially late. These numbers reflect the scripted player's decisions. They should guide the next playtest, without setting a required win rate. In the separate 108-loadout check, all ten spells cast and all twenty mutations activated across the set.

**Fireball in the earlier build.** On those same six seeds, the player who prioritised spell damage and cooldowns cleared the Gatekeeper three times. Keeping Afterburn but prioritising Mending, Vitality and critical chance led to five clears and two runs through phase 18. One combined Storm Dial and Hunter's Eye with Sky Strike. Another used Frost Nova with Ice Bridge, Still Image and Spark Engine. The current version of this route is available with `godot --headless --path . -s scripts/balance/trials_playtest.gd -- 6 18 hybrid`.

## Playtest checklist

- Follow the Keeper to all four edges. Look for clipped scenery, unreadable tells or threats that hit from outside the view.
- Try each opening without adding a second spell. Record time spent fighting, any long gaps, damage taken and how the first elite feels.
- Fill all five slots. Check the next free hand, Luck bonus and shop. Every offered attack level and mutation must belong to a spell already in the build.
- Check every mutation in context. Watch for an effect being mistaken for enemy danger or a second hit hiding the first.
- Compare builds at the same phase and seed. Look for an attribute that always wins or an altar that never feels worth walking to.
- Keep going past the first champion. Verify free picks, the Crown trade, bonus altars, health growth and repeated cycles without exhausting offers.
- Revisit permanent progression, saving a run and other classes after the combat and build choices hold up in player tests.

[Encounter logic](../../src/app/the_trials/trial_world.gd) · [Rewards](../../src/app/the_trials/rewards/trial_rewards.gd) · [Spell behaviour](../../src/sim/abilities/trial_spells.gd) · [Crowd reactions](../../src/app/the_trials/acclaim.gd)
