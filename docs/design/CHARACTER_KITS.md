# Character playtest

Launch [Play-Zero-Depth-Characters.cmd](../../Play-Zero-Depth-Characters.cmd) on Windows. The game opens on a separate local profile. Select **Play**, walk to the hub’s Portal Machine and press **E**. Focus a character with the mouse or D-pad to see the animated model, controls and playstyle. Click the character or press Enter or A to select them. Selecting an unlocked character takes you straight through the portal.

[View the lineup](../art/concepts/characters-01/character-lineup.png) · [See the locked roster](../art/concepts/characters-01/character-locks.png)

Open [Play-Character-Combos.cmd](../../Play-Character-Combos.cmd) for two ready-to-play builds. Press **Enter** to start. During combat, **1** opens Summoner and **2** opens Engineer. Use **Tab** to change cards, **R** to restart or **B** for the boss. The six-wave draft offers the featured cards in its first column for Moonwheel and Rail Saw.

- **Summoner · Moonwheel + Brood + Blood Scent + Soul Thread**. Hold primary to steer the wheel into a group. Watch the two red marks and the thread between the little spiders. Dash past the group and press **E** to pull the pack through it.
- **Engineer · Rail Saw + Junction + Splitter + Dynamo**. The first room has two rails across the doorway. Point along the other track before a crossing. Look for the mint arrow. A small saw continues straight. Press **E** away from cells and machines to reverse both blades. Drag to replace either track. Dash near a machine to power it.

The presets and prebuilt rails belong to this practice launcher. Campaign runs keep their basic attacks and earn personal cards from rewards.

## Progression

| Character | Normal unlock |
| --- | --- |
| Keeper | Available at the start |
| Summoner | Clear floor 1 |
| Engineer | Clear floor 2 |
| Duelist | Defeat the Hollow Crown as the Keeper |

The special launcher uses `--character-playtest` on development builds. On first launch it copies the local profile into `user://character-playtest.json` and unlocks all four heroes there. Continue uses `user://saves/character-playtest.save`. Launch normally for the original profile and unlock rules. Runs with balance tweaks skip unlocks.

Summoner and Engineer enter with an empty form slot, just like the Keeper. Summoner starts with **Spirit command**. Hold primary to steer both spirits to the cursor, then let go to bring them home. Engineer starts with **Sentry**. Click to build up to two turrets that fire at nearby enemies. A third replaces the oldest.

Each character has six form cards in its reward pool. The first you take changes your primary attack. Taking another replaces the equipped form. Losing the form brings back your basic attack. You can take runes and parts before you find your first form. Collect runes or machine parts, reorder them in the Build screen and combine them with elements and stat cards. Ranks II and III add a specific effect to each rune or part. Each loop after the first opens one extra level above the normal cap of I for forms or III for modifiers. Each overlevel adds 15% to that card’s damage multiplier, or 30% with Twin Star. Damage from Brood and Splitter scales separately from the main attack. See [all ranks and combinations](CHARACTER_COMBOS.md). The build carries through floors and Continue. The bottom-right medallions show your attack, Q, E and dash. The gold rim counts down the time left to swap or ram. A blue glow on Q means a shard saved cooldown time. The card icons and [source sheets](../art/concepts/characters-01/card-art.md) are shared by the selector, build and reward panels.

Fire and Frost consume enemy stacks when Thermal Break deals damage. Both cards stay equipped. Watch the two colors under the lead spirits or machines and the pair icon on the lower right.

## Practice room

Open [Play-Character-Trials.cmd](../../Play-Character-Trials.cmd) on Windows or run [trial.tscn](../../src/app/character_trial/trial.tscn) with F6 in Godot 4.7.2. The practice room uses the project’s native library. It has no campaign progression or save writes.

## First comparison

Start with **Summoner → Moonwheel → Soul thread → Lanterns → Echo pack**. Choose **Play**. Hold the attack button over the doorway and let the orbit cut across the entrance. Press **Q** to lure enemies there. Press **Q** again to swap places with the decoy. Release the attack button and the orbit follows you home.

Open **Tab**, pick **Stampede** and resume with the same runes. Move sideways after sending the pack to change where it cuts through enemies on its way back. Then put Echo pack first and compare the copies. They still follow the path. Only the effects to the left of Echo pack get copied.

## Summoner

[Spirit command in a run](../art/concepts/characters-01/basic-summoner.png) · [See the full pack](../art/concepts/characters-01/mastery-summoner.png)

| Primary attack | What you control |
| --- | --- |
| Hunters | Click an enemy per spirit. Double up or split the hunters. Try Soul thread and Reins to cut across a pack from three sides. |
| Stampede | Click to send both spirits charging out and back. Hold to repeat. Change the return path by moving. Wide formation spreads the two lanes. |
| Moonwheel | Hold to steer the centre of the orbit. Release to bring it back. The center pulses every half-turn. Lanterns adds smaller orbits around the spirits. Ghost trail leaves fire behind them. |
| Wardens | Post each spirit separately. Their expanding waves can overlap a doorway or a boss. |
| Ambush | Hold to flank a group. Release to collapse both spirits on your mark. |
| Procession | Lead both spirits along your route. Hold to lash them toward your aim. |

**Q · Decoy.** Cast at the cursor. Enemies plan their attacks toward the decoy for 3.5 seconds. Press Q again during that window to trade places with it once. Existing projectiles and attacks that already locked on still travel toward their original targets. The swap gives a short moment of protection.

**E · Recall.** Both lead spirits cut through enemies on the way back and stagger nearby foes on arrival, even with no charge. Every form can fill the six pips above E. The cooldown drops from three seconds to 1.2 seconds at full charge, before other cooldown bonuses. At six pips a guardian joins you for five seconds. Try pulling your spirits through a doorway as you retreat.

**Growing the pack.** Each rune adds a different ally alongside its usual effect. Normal ranks and every other floor add more of your equipped kinds, up to eight companions. The number beside your primary icon counts the two lead spirits, those companions, live spiderlings and the guardian. Echo copies do not count toward the cap.

| Rune | New companion |
| --- | --- |
| Soul thread | A moth fires from the orbit around you. |
| Ghost trail | A wolf runs down prey near a lead spirit. |
| Echo pack | A shade follows a lead spirit and cuts on contact. |
| Reins | A sentinel staggers enemies who close in. |
| Lanterns | A ram charges through groups. |
| Wide formation | A panther blinks into biting range. |
| Brood | A spider joins the pack. Two spiderlings mirror the form and cut back on Recall. |
| Blood Scent | A hound follows marked prey. A mark can jump to a new target when its prey dies. |

**Crystal drops.** The little shard clusters left behind by enemies are the game's currency. You can spend them in the campaign shop. Each pickup also cuts one second off Q recovery for either character. With Q ready, you can bank up to three seconds for your next cast. Shards do not charge Recall. The large blue cubes on pedestals in Workshop are power cells.

## Engineer · Workshop

[Sentry in a run](../art/concepts/characters-01/basic-engineer.png) · [See the shield with a rail saw](../art/concepts/characters-01/rail-saw.png) · [See converging beams](../art/concepts/characters-01/mastery-engineer.png)

| Primary attack | What you control |
| --- | --- |
| Press | Click to place a piston. Hold to drive it toward the cursor between slams. Try Pile driver at the doorway. |
| Rail saw | Drag between two points to lay a track or tap to connect your position to the target. Command the saw to reverse at triple speed. Try Icebreaker across the entrance. |
| Prism | Tap to build an emitter. Hold to converge beams from every emitter on the cursor. The beams split into fans on command. Release to stop. If none are built, the first hold places one. |
| Mortar | Place an automated launcher. Hold to aim split shells. A command in flight detonates a shell early. |
| Trip mine | Lay rearming traps close enough for one explosion to set off its neighbours. Hold to launch them toward the cursor. |
| Rover | Deploy mobile drills. Hold to steer them in a series of charges and release to let them hunt. |

**Q · Shield.** Raise a barrier facing your aim for four seconds. It blocks enemy shots and keeps ordinary enemies back. Press Q again to send it forward. Lay a saw track behind a pack and ram it onto the track. Ram through a machine to fire it and power it for three seconds. Bosses resist the shove. You can use the shield without installing a machine.

**E · Overdrive.** Away from sockets and machines, press E to command the whole workshop at your cursor. Holding primary repeats the order except while drawing a rail. Each part and normal rank speeds up the command cycle, from 0.8 seconds to a minimum of 0.4 seconds before attack speed bonuses.

At a socket, E collects a cell. A blue star on E means you are carrying one. Next to a machine, E installs the cell for a permanent arc attack or fires that machine on a separate short timer. Sockets recharge in seven seconds.

**Parts.** Junction routes attacks through other machines or a shield. Splitter forks the attack. Magnet pulls toward the current attack shape. Hydraulics rewards centring the hit. Aftershock repeats that impact at its original location, with earlier effects. Coolant before Shatter bursts enemies immediately. Reverse them to prime the next hit. Power grid rewards dashing between machines within eight metres of one another. Demolition detonates the oldest machine on replacement and transfers its cell.

## Practice controls and modes

- In the selector, use **Z / X / C / V / N / M** for the six forms. Click cards or press their numbers to equip or remove them. Click a filled slot to move it to the front. **Enter** applies the changes. **Tab** or **Esc** cancels. Switching characters or changing rooms starts a new encounter.
- During combat, **Tab** pauses to edit the build. **1** opens Summoner and **2** opens Workshop.
- **B** swaps the three-wave Breach encounter and the Gatekeeper fight. **R** retries. Move with WASD, aim with the mouse, dash with Space and vent with F at 40 heat or above. Esc pauses. Edited fights are excluded from best times, which are kept per form, ordered build and encounter while the window stays open.
- In the six-wave draft, your selected form stays locked. [Choose one of three upgrades](../art/concepts/characters-01/workshop-draft.png) before waves 1, 3 and 5. Each pick fills the next slot. Enemies in the final three waves have twice their normal health. Esc at a pick exits the draft.
- On a controller, **LB** opens the selector. The D-pad and A select cards and buttons. RT attacks, LT casts or recasts, X recalls or interacts, RB dashes and B vents. Use the D-pad in combat to change kits, Back to change rooms, Start to pause and Y to retry.

Practice and campaign share combat rules. Practice has a three-upgrade bench and an optional six-wave draft. Campaign uses the regular build slots and floor rewards.

## Original design proposal

This section preserves early design notes. The playable Engineer uses the Workshop machines described above. The wire prototype has been retired.

| Character | What you watch | What a good play looks like |
| --- | --- | --- |
| Gun | A moving target and a firing lane | Keep shots landing while dodging. |
| Blade | The edge of your reach and the next combo step | Step into range, land the finisher and get out. |
| Summoner | Two hunters, their prey and the charge each brings home | Split them to interrupt two threats or commit both to one, then choose when and where to recall. |
| Engineer | A fixed jaw, a moving jaw and the space between | Draw a pack into the vise, close it on the group and leave a working trap behind. |

Start with the unmodified attacks. [Wisps](../../src/sim/combat/wisps.gd) already shoot autonomously, [Spitter Vine](../../data/spells/spitter_vine.tres) already provides stationary fire and [Threadline](../../data/modifiers/gun_threadline.tres) already links shots. Another source of automatic projectiles would leave too much of the Gun's rhythm intact.

## Summoner A · Crescent

**Hunt.** Two small spirits wait in the open moon. Tap attack to send one to the enemy closest to the aim within a forgiving cone. It pounces immediately, briefly interrupts a normal enemy on arrival, then bites that target at short intervals. A second tap can split the pair or focus both. With both away, tap a different enemy to redirect the longest-assigned spirit. Repeating an order on the same enemy cannot restart the pounce or skip the bite timer. An empty aim leaves the current orders alone.

Each spirit banks up to three bites. At full charge it stays on its prey and keeps biting, but any further charge is wasted. On a kill the hunter comes home with its charge. It can go straight back out. There is no kill requirement, pet health bar or resurrection chore. Show the two charges on opposite horns of the moon and a small matching mark over each target.

**Homecoming, the skill.** Both spirits break off and race back. When they arrive, their banked bites fuel one burst around Crescent. Even a single bite gives a useful close shove. Two full spirits fuse into a large guardian for one heavy slam. The attack centres on Crescent's position at impact. It spends both banks and leaves the pair ready for fresh orders. Allow ordinary movement during the return. A spirit already home contributes its charge too. An empty recall is unavailable.

- In a rush, send one spirit to interrupt a shooter and the other to check a flanker. Recall early when the pack surrounds you, or risk waiting for the guardian.
- Against a boss, commit both hunters, dodge the pattern and move close for the slam during the opening. The boss takes damage without being interrupted or moved. A player who stays far away gives up the strongest hit.
- First tuning pass starts at 0.6 seconds per bite, a 0.25 second recall and a 3 second skill cooldown. Give the guardian enough damage that timing a safe approach matters. Watch for idle circling and repetitive double-tapping on bosses.

## Engineer B · Pincer

**Vise.** Press attack to plant one jaw on visible ground in the aimed direction. The other stays on the backpack. A broad, harmless preview connects them, with a bright notch at the midpoint. Hold attack and move or dash to sweep the strip across the room. Release to drive both jaws together. Everyone in the strip takes one hit. Normal enemies slide toward the centre. Enemies already in the notch when the jaws start closing take a stronger hit. A quick tap gives an immediate short attack using the same geometry.

Use a capped placement distance and clip to walls. With a stick, choose a comfortable default distance along the aim and show the notch before placement. Do not require pixel-precise cursor range. If the tether would cross a wall or exceed its reach, retract the anchor without spending heat or firing through cover.

**Lock, the skill.** Press skill while holding to plant the backpack jaw where Pincer stands. The machine closes immediately, opens and repeats twice at the same spot. Pincer is free to leave. Show the remaining closures on the pack. A new attack reclaims the pair immediately and cancels any remaining cycles. Releasing the original hold after locking has no extra effect. Only one pair can exist.

- In a rush, plant beyond a pursuing crowd, sidestep until the pack fills the strip and close. Leave the vise cycling at a doorway if another wave is coming. Reclaim it if enemies change route.
- Against a boss, preview the centre on the boss during its recovery, lock, then head for safety. The centre bonus works on immovable targets. If the boss moves, abandon the old setup and rebuild.
- First tuning pass starts at 5 m placement, 7 m maximum separation, a 1.4 m strip, 0.8 seconds between automatic closures and a 4 second skill cooldown. Test quick taps at point-blank range and retraction around pillars. Avoid rewarding repeated taps more than a well-placed crush.

## What the prototypes share

Keep movement, dash, utility, the skill button, the [wand's left-to-right order](WAND.md), elements, damage rules, Vent and the existing [heat system](../../src/sim/heat/heat.gd). Give each character its own basic attack, skill and modifier pool. Begin with no Gun or Blade form cards in either pool.

Add heat once per hunter's first landed bite after dispatch, once per damaging recall and once per successful manual closure (including the first closure of Lock). Redirects preserve the bite timer and heat credit until the hunter returns. Extra bites, simultaneous targets and automatic repeats should not multiply heat or trigger chains. Start by pausing both mechanisms during an overheat stall. Tune with the actual heat meter and check that both can reach Overclock in sustained combat.

| Proposed card | Change to play |
| --- | --- |
| Pack Hunt | Split the hunters. When one prey dies, its hunter leaps to the other hunter's prey and carries its charge along. |
| Eclipse | The guardian strikes the last shared target instead of Crescent if both were hunting it at recall. Trade emergency cover for a ranged finish. |
| Side Feed | The closing vise scoops enemies from the sides of the strip. A narrower centre rewards precision. |
| Flywheel | A centre hit earns one extra automatic closure at the same point. An automatic closure cannot earn another. |

**First experiment.** Prototype Pincer first. Controller placement and the speed of setting a trap are the biggest unknowns. Then test Crescent in the same encounters. Use one mixed pack with a ranged threat and cover, then one mobile boss with no adds. Run both without upgrades on mouse and controller. Add the first two cards per character once the base decisions are fun.

Record whether players redirect the spirits, choose early and full recalls, move the vise before closing and abandon a bad lock. Compare clear time and damage taken with Gun and Blade. If circling without issuing orders or repeatedly tapping in place wins as reliably as deliberate play, change the basic action before adding more cards.
