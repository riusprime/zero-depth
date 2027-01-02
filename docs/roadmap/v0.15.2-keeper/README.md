# Keeper playtest · 0.15.2

The [numbered plan](PLAN.md) tracks two play sessions and the owner's corrections. This is a private Windows Boost preview from `feature/keeper-abyss`, based on `44a990d883204524c000ddb0deeeda4894d1946d`. The shipped version stays at 0.15.2. Preview 6 adds the five chosen [wand modifiers](MODIFIERS.md) and five [fully rigged models](ART.md). The Void shop is unchanged. The owner is keeping the current Void gate until a later art pass. All other card ideas remain proposals.

## Where to start

Open the offline guide at `Keeper-Abyss-Review/index.html` in the local workspace. It includes the new double arrival, the complete earlier Heart fight with sound and eight chapters, eight short videos with 46 marked frames and single-frame controls, sound samples, comparisons, practice shortcuts, art handoffs and a [research shortlist](WANDS.md). Select a labeled frame to pause at a specific hit, then use the arrow keys on the video to step through it. Choose **Note this frame** on the main page to keep time-stamped comments together. Copy or download your notes in the review section. The [six walks](SHARDS.md) in `Paths.html` let you scrub the Keeper’s position, charges and shard count for every pillar order on checkpoint 01. Open a Windows frame below the map to compare the HUD with the pickups left in the rooms. The Practice page has four more recordings with sound and shortcuts to the gate, Beacon payout, Fire Void burst and second Heart pick. The guide, synthetic saves, original PNG concepts and recorded footage stay outside the shipping pack.

- **For quick tests**, use a numbered command under `Playtests/0.15.2-keeper-abyss-6/Encounters`, then choose **Continue**. Each launch creates a disposable session. It cannot change your regular run. You can also use `--safe` on a numbered command.
- **For personal progression**, use `Play Zero Depth 0.15.2-keeper-abyss-6.cmd` or the preview's `Play Safe.cmd`. Both use the shared profile. The launcher checks a one-time backup under `PlayerData/ZeroDepth/Backups` before the first interactive launch of this pack.
- **Finish your preview run before returning to stable.** The preview restored six original saves with matching world hashes. Stable rejected three of seven synthetic saves written here because the generated floor changed. If you need to roll back an unfinished run, close both games, preserve your current files and restore the matching pre-preview profile and save together.

| Checkpoint | Focus |
| --- | --- |
| 01–02 | Enter the Void, recharge Blink, finish the third pillar and see the gate open. The returning visitor in 02 can earn another pick. |
| 03–05 | Charge a Beacon, fuse Live Rail, then push Fire Void into a crowd of 32. The first Vent lesson can pause play until you press F. |
| 06–08 | Play a full Heart defense or enter the last seconds before the first or third crossing. |
| 09–11 | Trigger the Gatekeeper punch and Hive Lens spiral. Try pinning Graftheart with escorts moving. |
| 12–13 | Walk the stairs at the Crown, then evade the outward and returning teeth. |
| 14–19 | Face the Breaker, the four new elites and a pack of Scrap Hounds with a Mender. |
| 20–22 | Bait the Crown into a pillar. Inspect the new Unstable Core and read Overkill with Blood Price. |
| 23–24 | Use W + A to enter the blue portal with 30 piles left on the floor. Try the second Heart reward at the altar. |
| 25–29 | Try Accelerator with Void, Expansion with Wave, Shotgun with Orbs, Burst with Seekers and Rewind with Ring. Each modifier starts at rank III. |

## Decisions to review after a run

1. **Basic Fire.** A second target really can ignite. The mark is half the original width and depth as requested. The burn retains the old radius. Keep the extra reach or match damage to the smaller texture?
2. **Void progression.** Is loop two, floor four the right point to offer the last multiplier? A player who already has both level III cards can still switch into Void.
3. **Heart.** Can you read both flanks and the gold rift when two squads arrive? Is there a lull if you clear the first Knight quickly? Is the extra altar pick on repeat clears worth the detour? Does the permanent opening after the third successful defense feel earned?
4. **Crown.** Is the missing quarter readable on the first pass, and can you tell the same gap is safe on the return?
5. **Art.** Can you read both Duelist combos and the weight of the moving fabric? Can you target the Standard Bearer's pole under pressure? Does the crystal glow stay subtle?
6. **Wand.** Are the new damage and range trade-offs legible? Check the first and last size of Expansion and the return path after you move. The [survey](CATALOG.md) records the slot shortage before the new cards.

## What changed

### Keeper and rewards

| Plan | Behavior in this build |
| --- | --- |
| 01 | Merge shards only within 0.5 m, even above 24 stacks. Cash in the remaining piles on exit. The receipt separates auto-collection, the 50% loss and the amount kept. [Wallet and live kill checks](SHARDS.md) |
| 02 | Keep the current projectile shape from first appearance through impact. Reuse compact versions of the same shapes when full. [Hive Lens and the full boss audit](PROJECTILES.md) |
| 03 | Only the base Fire residue loses its standing flames. A target crossing at 1.05 m still ignited with the 1.2 m level-one radius. The mark now reaches 0.6 m. Burning Ground remains independent. |
| 04–05, 23 | Fire Void every 48 ticks, up from 36, for 25% fewer launches per second. Retain damage, projectile speed and the 18-tick aura. Animate Fire, Storm, Frost, Venom, Bleed and combinations within the lens. Batch dense bursts and defer the final Twin III plus Split III combination in ordinary Void offers. [Costs, damage trials and limits](PERFORMANCE.md) |
| 06 | Give the landing its own impact. Replace metallic contact, attack and defeat sounds. Each elite has its own warning, with English and Spanish captions for the new tells. Remove the high Void layer. Ordinary gain stays full through 10 m, then drops to 75%, 50%, 25% and silence at 15, 20, 25 and 30 m. Recheck sustained voices. Mender healing requires the same room. Boss attacks bypass the range cutoff. [Sound comparisons](SOUNDS.md) |
| 07, 22 | Pulse the charging Beacon and show the actual reward icon and name for 120 playing ticks after acceptance, including a delayed power swap. Keep the phase text clear of the award. Canceling a swap shows no reward. Keep Blink usable while showing time and progress toward its second charge. |
| 10–11 | Hold the elite damage strip for 0.1 seconds once, then drain over 0.2 seconds even under fire. Measure benefits, form text, costs and replacement ribbons together on curse cards. Pause the Codex or build tip until the card flight finishes, leaving the reward title and controls clear. |
| 25, 28 | Use the new Unstable Core at both detail levels. Connect the actual biomes in the recap, with a separate Void branch, floor numbers and loop labels. Full build details remain accessible. |

### Enemies and models

| Plan | Behavior in this build |
| --- | --- |
| 08 | Scrap Hounds circle, feint, mark a clear lane and leap. A stationary player facing them can no longer prevent every pounce. |
| 09 | The Breaker has 1,500 base HP, distance-driven steps and new strike, charge and slam poses. The lower of two increases gave more reading time. The 126 controlled fights did not show a higher special completion rate at 1,750. |
| 12–13 | Match class cloth highlights, folds and finish to Divine Hollow Crown while preserving class colors. The Mender uses the supplied mesh, a 29-bone rig, a new Codex portrait and a beam attached to its moving crystal. |
| 14–16, 35 | Add faint light to decorative crystals. Keep walls opaque and fade large freestanding obstructions only when they hide the hero. Carry the Crown beam above the wall silhouette. Remove the flat violet orbit from the hall portal. |
| 36 | Eight elite types. Sidestep the Iron Duelist's alternating two-hit combos, bait Rampart into a wall, break the Standard Bearer's guard or evade the Harpooner's tether. [Motion and artwork](ART.md) covers the four new elites, Mender and the two Void devices. |

### Void and run events

| Plan | Behavior in this build |
| --- | --- |
| 17–18 | No barrels in the Void. Step into three separate 2.45 m circles in any order. Each takes 2.5 seconds and pauses on exit. Each charge releases one gate strand. When safe, a protected 118-tick reveal shows the gate. Combat and reduced motion use a HUD cue. Preserve the first-clear Void unlock and epic altar. Give returning visitors one additional choice after all three charges and a victory. |
| 19 | The shop stays in place. |
| 20 | One 50% roll per eligible run, then a random first-loop floor, room and safe point. A crowded floor can use a checked landing-hall location. Save the placement and usage. |
| 21 | A defense lasts 2,700 active ticks. Eight waves arrive 5–7 seconds apart. Waves 2, 5 and 7 can open a second rift at the same time. A reserve pair can follow if numbers fall. [The 12-enemy cap](HEART.md) includes one Stalker attacking a crystal. Rifts warn for 1.5 seconds, and gravity lifts debris a second before it moves the player. Protect two crystals first, then three. Slower fire and up to two hunters continue during crossings. A successful crossing clears the arena and grants 1.8× damage for nine seconds. The first opening stops at 35% boss health. The third successful opening remains quiet until the player finishes. |
| 26 | Schedule one Hollow Crown's Pact and a 20% roll for a second, at least three floors apart. Declining counts. Never schedule adjacent offers across loops. Recheck the price on use. |
| 27 | Source floors one, two and three roll 15%, 35% and 60% respectively for a detour on the following floor, conditional on no earlier offer in the loop. Declining spends the offer. Floor five remains normal. The theoretical no-offer probability is 22.1%. |

### Bosses and research

| Plan | Behavior in this build |
| --- | --- |
| 29 | Gatekeeper's first phase-two warning takes 144 ticks instead of 420 after the transition. Aim locks for the final 33. Flight still takes longer with distance. |
| 30 | Graftheart leans into attacks. Thornback, Rootbinder and Briar Charger pressure different lanes while the boss can still be pinned. In paired scripted trials, long quiet intervals fell from 68 to 36 and all 12 pin attempts still worked. |
| 31–34 | A solid Crown altar has working stairs. New dark eruption teeth retain their original timing. Bait a dash through a pillar for a visible stagger. The dark safety circle keeps its timing. The last phase adds [Broken Crown](CROWN.md), which sends a ring of teeth outward and recalls it through the same lanes. |
| 24 | [15 original proposals and references](WANDS.md), with an offline picker for the owner. The later selection approved five [Keeper cards](MODIFIERS.md). Other proposals are outside this build. |

See [verification notes](VERIFICATION.md) for the Windows build identity, test scope, save checks and remaining risks.
