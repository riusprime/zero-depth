# Summoner and Engineer • Attack combos and loops

The first playable pass is in the [character worktree](CHARACTER_KITS.md). Open [Play-Character-Combos.cmd](../../Play-Character-Combos.cmd) for the two featured builds. The tables below preserve the original design targets and pre-change findings.

## Playable version

Both kits have six form cards. Brood, Blood Scent, Junction and Splitter are personal modifiers. The Build screen previews the eligible effects to the left of Echo Pack and Aftershock. Picking a personal card in a run uses its ordinary ranks first. Further copies follow the loop table below. Form ranks and geometry modifiers improve attack damage. A modifier with its own damaging effect improves only that effect. Continue preserves active turns, marked targets and pending attacks.

With the Loop Device transition on seed 4404, both heroes carry the equipped cards, receive three constellation choices and reach form II and modifier IV. In a controlled test, an attack of 100 becomes 115 with form II or 130 with form II and Twin Star. A rank IV spiderling or split blade then deals 169 on the same 100-point example with Twin Star. This extra multiplier stays off the main attack.

The [combat tests](../../tests/unit/application/test_character_combos.gd) exercise all twelve form counters and the ten-tick repeat. They compare live and restored play, including an active split, Recall and two separate marks. The tests use granted cards and synthetic inputs. Full-run difficulty and player preference still need playtesting.

**Details of this pass.** Spiderlings can acquire nearby visible prey while the wheel moves into position. A saw can reverse its small blade at rank I. Rank III lets it strike the same enemy again on the return. When a saw never turns, the extra blade forks at the end of the track. A Junction arrow shows the selected exit at a rail crossing. Other machines show their route when they fire.

## First two builds to try

### Summoner • Moonwheel + Brood + Blood Scent

Steer the wheel through a doorway. On the half-turn pulse, two little spirit beasts peel off and circle different enemies. A dying target passes its beast to the next enemy. The big wheel stays under your cursor. Dash past the pack and press E. All of them cut home through the room, so the angles of the return are yours to set up.

| Pick | What changes on screen |
| --- | --- |
| Moonwheel | One orbit you steer. Release to bring the orbit home. |
| Add Brood | Two smaller orbits ride the lead spirits. Keeping the rim on a target matters. |
| Add Blood Scent | The small orbits break away and hunt individual targets. Suddenly you control three centres of attack. |
| Add Soul Thread | The two hunting beasts trail a cutting thread between them. Sweep that moving line through the pack by changing which enemies you tag. |

Against one boss, the little wheels orbit opposite shoulders. Move the main wheel across the boss to line up a crossing, then Recall from the other side. Shared hits use a damage limit per target. Holding both wheels inside a stationary boss should not be the best play.

### Engineer • Rail Saw + Junction + Splitter

Lay a horizontal track through a doorway and a diagonal track toward the back line. As the blade reaches the crossing, aim up the diagonal. It takes that exit and a smaller blade keeps going straight. Press E just after the split to reverse both blades through the same group. Ram the shield to shove the next wave into the crossing.

| Pick | What changes on screen |
| --- | --- |
| Rail Saw | Blades patrol the tracks you draw. E reverses and accelerates them. |
| Add Junction | A blade can change tracks. The cursor selects the exit. A small chevron previews the choice before the blade arrives. |
| Add Splitter | At the first turn, a second blade continues down the abandoned route. You can cover the door and attack the back line at once. |
| Add Dynamo | Dash past a machine to fire and power it. You decide when to send the next blade through the crossing. |

Against a boss, cross the rails under its next landing spot. Reverse after the first pass to catch the recovery. If the second rail disappears, the blade stays on its original track.

## Compatibility audit before implementation

I used Godot 4.7.2, seed 4404 and in-memory campaign worlds. A forced Loop Device transition exercised the actual floor carry, constellation offer and Continue path. I granted the cards for each probe to isolate their effects. I measured whether effects fired. Damage balance and complete natural runs still need playtesting.

- Both builds kept their form and level 3 modifier through the transition. Loop 2 offered three constellations. The form and modifier could reach levels 2 and 4. Continue restored those ranks with matching state hashes for both heroes.
- A controlled 100-point direct strike became **112** with a level 2 form. It stayed **112** with Twin Star. With that form and a level 4 modifier the strike dealt **148**. The common overlevel calculation returned **115%**, then **130%** with Twin Star.
- With Fire III, Starfall and guaranteed Echo Cast repeats, all twelve personal forms dealt damage. **Zero** attacks advanced Meteor and **zero** repeats queued. A separate four-second Keeper control using Shoot advanced the counter 27 times and queued repeats. The control checks the trigger, not relative attack speed.
- The [character attack](../../src/app/character_trial/hero_world.gd) goes straight to [weapon contact](../../src/sim/combat/attacks.gd). It reaches the shared hit and kill rules. The [weapon launch](../../src/sim/combat/player_kit.gd) and [overlevel calculation](../../src/sim/abilities/card_levels.gd) are separate paths.

### All seven constellations

| Constellation | Current compatibility | Action |
| --- | --- | --- |
| Prism | Tested. Two picks raised the element limit from two to four on both heroes. | Replace the Gun-only wording with the active hero's slot count. Distinguish the constellation from the Engineer's Prism form. |
| Twin Star | Broken for personal cards. Shared elements have their own overlevel path. | Use the common multiplier once. Update the reward preview and Build screen together. |
| Glass Sky | Shared damage and max HP paths apply. | Test HP clamping on pick and damage on a secondary hit. |
| Starfall | The crit counter works. Fire III replaces it with Meteor, whose attack counter stays at zero. This can switch off a working reward. | Count each primary attack once, including sustained attacks. |
| Deep Wounds | Applies through real burn, poison and bleed stacks. | Ghost Trail's visual fire and Workshop Coolant alone do not count as those statuses. Keep actual elemental cards on the shared path. |
| Supernova | Tested. One Starbound stack became two. Echo Cast still needs a launch to repeat. | Use the existing stack calculation, including the repeat cap. |
| Hunter's Sky | Shared damage path covers elite and boss hits and damage over time. | Check boss damage with a concentrated pack and converging machines. |

### All five Starbound cards

The regular altar pool is active for both heroes from loop 2. These cards are separate from personal modifiers and stack without consuming a build slot.

| Starbound card | Current compatibility | Action |
| --- | --- | --- |
| Arc Jump | Chains fired. One spirit sweep can assign a fresh attack ID per enemy. Machine impacts often share an ID across a whole group. | Allow one initial chain per original attack. Never start a chain from each child hit. |
| Rising Edge | Crit stacks increased. | Keep per-crit growth and the current room cap. |
| Echo Cast | Offered, but the personal attacks never launch the repeat. | Repeat one short attack at 10 ticks, using the existing 25% chance per stack and maximum of three repeats. Never place another permanent machine or summon. |
| Fervour | Kills counted. Haste reaches the periods that use attack speed. Some timers are fixed, including Moonwheel's half-turn. | Make the damage cadence benefit while keeping steering speed and animation readable. |
| Detonation | Kills produced bursts. | Keep the current burst budget and elite and boss scaling. |

Glass Sky, Deep Wounds and Hunter's Sky were traced through source. The direct probes covered the other rows. The five enemy and room rules such as Swift and Shielded remain separate. Use the actual direction of spirit passes and machine strikes when testing Shielded. An impact exactly at a target's centre can bypass a front-facing check.

## Four new cards, twelve builds

Give each new card a useful effect before any form drops. A new rune also brings an ally, following the current Summoner rule. The current pack builder maps six distinct runes to six species. Keep the eight-ally cap and give each new rune its own species, including in the companion model and save data. Keep the existing six forms per character. Nothing below needs another button.

- **Brood** summons a spider. Its two temporary spiderlings perform smaller versions of the current form. With Spirit Command, they follow the leaders and spring through the cursor. One active pair per pack. A new pair replaces the last.
- **Blood Scent** summons a hound. Each leader marks the first enemy it touches during an attack. Followers pursue separate marks and inherit the nearest visible prey on a kill. Player-steered leaders always obey your aim. With no valid mark, the pack regroups.
- **Junction** lets an attack change route once through a crossing, a linked machine or your shield. With just one machine, a commanded shot can bank once off a wall toward the cursor. Preview the outgoing direction.
- **Splitter** leaves a weaker copy on the original course when the attack turns. Without a turn, fork once on first impact. A basic Sentry can split a rivet from a front enemy into the back line. Split copies cannot split again.

The examples below include extensions to familiar cards. The Press combination already works today. For Rail Saw, define a crossing as the intersection of two placed rails. For other forms, a valid junction is the nearest visible allied machine within eight metres or the point where the attack meets the shield. Prevent revisiting a node on one pass. The last column also defines the attack that Meteor counts and Echo Cast copies. Use the unmodified form's base hit for Meteor. A repeat replays the attack at its original aim or recorded path, without movement, placement, resource costs or new commands.

### Summoner

| Build | What the player can do | One attack |
| --- | --- | --- |
| Hunters + Blood Scent + Soul Thread | Mark opposite edges of a group. On a kill the free hunter finds new prey, swinging the thread through the middle. Reassign one end to steer the cut. | A coordinated bite cycle. The two leaders share the cycle. |
| Stampede + Brood + Ghost Trail | The adults charge out. The spiderlings race back along the burning tracks. Sidestep to give the adults a different return line and trap enemies between paths. | One departure including its return. |
| Moonwheel + Brood + Blood Scent | Peel hunting wheels off the rim. Use E to collapse them through the pack. | One half-turn pulse. |
| Wardens + Lanterns + Brood | When a pulse reaches a lantern, a spiderling carries a smaller wave out from that spot. Space the posts so waves meet just as enemies enter. | One pulse per post. |
| Ambush + Wide Formation + Blood Scent | Holding paints prey on the flanks. On release the leaders crash into the centre while marked prey are pounced on from behind. Cast Q first to lure the pack into the gap. | One released ambush. |
| Procession + Ghost Trail + Echo Pack | Walk a hook around a column and lash forward. The shade follows your old route and reignites the earlier trail. Recall across the open side to close the trap. | One lash, or one timed moving pass while trailing. |

### Engineer

| Build | What the player can do | One attack |
| --- | --- | --- |
| Press + Magnet + Aftershock | Drag enemies into the first slam, move the press forward and let the delayed pull catch stragglers at its old position. Reverse the cards for a clean second slam without the pull. | One piston stroke. |
| Rail Saw + Junction + Splitter | Route a blade through a crossing, leave a copy on the first rail and reverse both with E. | One traversal per original blade. Reversing mid-pass preserves its ID. |
| Prism + Junction + Third Machine | Hold to bounce a beam from a side emitter toward your aim. Place the third around cover to make a triangle, then ram Q through it to change the outgoing angle. Each leg obeys line of sight. | One focus pulse across the network. |
| Mortar + Splitter + Magnet | The ranging shell draws enemies in. E detonates it early, throwing two smaller shells across the edges of the group. Hold your command if the pack has not yet gathered. | One original shell launched. |
| Trip Mine + Junction + Power Line | Power a mine. Its link becomes a tripwire that carries the detonation to the next mine. Launch a mine with E to swing the wire across a doorway. | The first trigger of a chain. |
| Rover + Junction + Dynamo | Dash by a rover to start its drill charge. Use the shield as a banked turn, then ram the shield to send it across the boss again. | One committed charge or automatic drill cycle. |

### When no form is equipped

Count one Spirit Command pass when the pair sets out and one per timed coordinated sweep while steering. Count one Sentry volley when it fires. Tapping to place a machine does not itself roll a repeat. Repeating a volley attacks the original aim even if the device has since been replaced.

### Order should be visible

Keep the current left-to-right rule. Echo Pack and Aftershock copy only the cards to their left. With **Ghost Trail → Echo Pack**, the delayed path burns. With **Echo Pack → Ghost Trail**, the copy cuts and only the real pack leaves fire. **Coolant → Shatter** bursts on the first contact. The reverse order primes the next contact on an unpowered machine. Show the difference in the card preview before a player confirms a reorder.

Echo Cast is a separate roll on the original attack. The Starbound repeat carries the recorded shape and the existing secondary element chance. It cannot create another echo, another permanent body, a new Arc Jump chain or another Meteor count. If a form has two leaders or three emitters, budget their copies together. Start with one secondary branch per original emitter or leader. Keep the existing cap of three Starbound repeats. Recall, decoy, shield, dash and automatic companion bites stay out of the primary counter. A commanded machine firing counts its stroke or volley once, with no second count for the command itself.

## Progression and rank design

| Loop | Form cap | Rune or part cap | Available overlevels |
| --- | --- | --- | --- |
| 1 | I | III | None |
| 2 | II | IV | One per card |
| 3 | III | V | Two per card |
| 4 onward | One more each loop | One more each loop | The same rule continues |

Use ordinary ranks for new behavior. Keep the companion and mastery progression up to eight companions and eight mastery. Replace the universal +12% per rank when the new behaviors ship. Separate ordinary ranks from overlevels. A loop rank should not also buy an extra ally, another cooldown reduction and the old damage bonus.

For every personal card, the multiplier is **1 + 0.15 × overlevels** or **1 + 0.30 × overlevels with Twin Star**. Read the rates from the shared balance table. A second overlevel on the same card gives 1.30× or 1.60×. Apply the multiplier once to the damage that card creates. Put cards that only change geometry or timing in the normal weapon multiplier. Keep elements on their own path. Copies inherit scaled damage once. Never increase body count, branch count, repeat depth or stun duration without limit.

| Card | Proposed rank II → rank III | What overlevels scale |
| --- | --- | --- |
| Soul Thread | The thread bows around the first prey → a crossing of two threads snaps once | Thread damage |
| Ghost Trail | Trail lasts longer → Recall burns back along it | Trail damage |
| Echo Pack | Echo follows a longer path → Recall releases its remaining path immediately | Echo damage |
| Reins | Tethers reach farther → swapping with Q sweeps the tethers once | Tether damage |
| Lanterns | Wider orbit → one lantern detaches on a command and returns | Lantern damage |
| Wide Formation | Spread while steering → tighten on release for a concentrated pass | Weapon damage |
| Brood | Longer-lived spiderlings → a kill lets them finish one extra pass | Spiderling damage |
| Blood Scent | Marks last longer → a kill transfers a mark once more | Weapon damage |
| Magnet | Pull from farther away → pull again as the impact ends | Weapon damage |
| Hydraulics | Wider central hit → a well-centred hit recovers part of the windup | Central hit damage |
| Aftershock | Wider second impact → a command can trigger it early | Repeated impact damage |
| Coolant | Chill lasts longer → the first chilled enemy leaves a short cold patch | Weapon damage |
| Shatter | Wider burst → the burst can break one nearby chilled target | Burst damage |
| Power Line | Longer link → a third machine can close one triangle | Link damage |
| Dynamo | Longer charge → the first dash through a link powers both ends | Weapon damage |
| Third Machine | Narrowing falls from 20% to 10% → full width | Weapon damage |
| Salvage | Larger demolition → send the blast along the vacated link | Demolition damage |
| Junction | Broader turn window → one more turn through a different node | Weapon damage |
| Splitter | Wider fork → a split copy follows the next reversal | Copy damage |

All form overlevels use weapon damage. For a 100-point example, Moonwheel II takes that hit to 115. With Twin Star that becomes 130. Brood IV then scales only the spiderlings’ share of that hit by 1.15× or 1.30× respectively. The main wheel is unchanged by the Brood overlevel. Round after calculating the final hit, carrying fractional damage on tiny hits. Keep the physical footprint stable so a successful build still works on the next loop. The basic Spirit Command and Sentry have no form card to level.

## First playtest

1. Fix Meteor, Echo Cast and Twin Star first. Give each original attack a stable ID. A continuous primary needs a timed attack even when the player holds the button. Never use every frame, every contact, or the cosmetic cast timer. Save pending repeats, target IDs and the attack counters for Continue.
2. Run Moonwheel and Rail Saw on the same seed with the form alone, with each new card individually and with both together. Keep the two original loadouts selectable. Turn off damage numbers for one pass. A player should be able to tell which card was added by watching the attack.
3. Try a doorway, an open arena, a shielded pack and a lone moving boss. Compare steering with standing still. A player should have a reason to redirect, reverse or recall even when enemies are already taking damage.
4. Force four Echo Cast stacks for a guaranteed repeat. Five original attacks should produce one Meteor with Starfall and Fire III. Repeat with Supernova, Echo Pack or Aftershock. More copies should never make Meteor arrive sooner. Save mid-attack and compare the replay after Continue.
