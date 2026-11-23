# v0.12.5 — the owner's v0.12.0 feedback (2026-11-23)

The owner's words, with an id per line. Some lines come from other people who played the build (the owner's
friends). The owner's rules for this round: **direct fixes are applied directly**; anything open ("we need to
change this" without saying how) is talked over first. Agents: up to 3 Sonnet for light tasks, 3 Opus for heavy ones.

Kind: **D** = direct fix (the owner said what to do), **Q** = open, discussed with the owner before building,
**+** = positive, nothing to do.

## 1. Enemies

| Id | Owner line | Kind |
|---|---|---|
| F1 | Needle, Night Rocks: "Weird visual issue on its body. (bottom part)" | D |
| F2 | Needle: "Projectiles initially appear too dark/almost black. They only become green after traveling some distance." | D |
| F3 | Needle: "Needle shots need to be more visible in general, particularly on Frozen Shore, where they are extremely difficult to see." | D |
| F4 | Rock-camouflaged enemies: "If an enemy hiding as a rock is the last remaining enemy during a lockdown or closed room, it should move after 7 seconds if the player hasn't found it." | D |
| F5 | Enemy discovery: "Every run displays messages such as "New Enemy: Needle" even when that enemy has already been discovered in previous runs." | D |

## 2. Cards, abilities and modifiers

| Id | Owner line | Kind |
|---|---|---|
| F6 | Fault Line: "Remove the Fault Line card. Don't like this one." | D |
| F7 | Aegis: "Rework or change Aegis. Players rarely choose it over Blink. Blink is significantly better, and Aegis should be a competitive alternative." | Q |
| F8 | Modifiers: "Make primary weapon modifiers clearer. It isn't clear enough what a modifier, a form, and a secondary modifier are. maybe we could add a small color tint over a card so the player recognizes the pattern. Improve how these distinctions are communicated to players." | Q |

## 3. Weapons

| Id | Owner line | Kind |
|---|---|---|
| F9 | Blade, balance: "Large swarms of enemies are difficult to kill with the blade. Melee combat makes avoiding damage very difficult, particularly against ranged enemies. It feels almost impossible to avoid getting hit while fighting with the sword. Uncertain whether the blade is suitable to ship with the game given its current balance and gameplay." | Q |
| F10 | Blade, animation: "The new blade visuals are very good and match what was originally intended. The swinging animation looks good overall." | + |
| F11 | Blade, animation: "The circular swing isn't completely smooth. During rotation, the movement forms noticeable straight segments, resembling a large octagon rather than a smooth curve. The rotation should be curved and smooth." | D |
| F12 | Blade vs bosses: "Boss testing with the blade is underway. Further feedback on how the weapon performs against bosses will follow." | (waiting) |
| F13 | Lance + Big Shot: "The combination should pass through obstacles. Currently, too many shots collide with walls." | D |
| F14 | Glaive: "Glaive should bounce back from walls by default." | D |

## 4. Bosses

| Id | Owner line | Kind |
|---|---|---|
| F15 | Siege Engine, attack overlap: "Too many attacks overlap, making certain sequences extremely difficult or practically impossible to dodge. The cart-dodging sequence, falling rocks, and the boss's shooting/shield mechanics can sometimes happen simultaneously. This becomes especially problematic during phases 2 and 3. The fight needs a clearer rhythm and better separation between attacks. The player should be able to dodge everything the boss does when playing correctly. Currently, too many mechanics happen simultaneously, making the fight feel unplayable at certain moments." | D (the goal is clear; the rhythm is proposed) |
| F16 | Siege Engine, room-wide dark ground attack: "The boss has an attack that covers the entire room floor with a darker color and deals damage. During one occurrence, the player was behind a rock and had no apparent way to avoid taking damage. This mechanic needs to be reviewed so the damage is avoidable. If this attack is related to the cart, the player needs a clearer indication of what is happening. A visual indicator or audio cue should draw attention to the cart when it appears, so the player understands that it needs to be attacked. The mechanic currently lacks sufficient clarity about what the player is supposed to do." | D |
| F17 | Gatekeeper: "Should never spawn in rooms filled with pillars or other obstacles. Obstacles make it very difficult to hit the rock spikes. Gatekeeper rooms should be more open and cleared of obstacles. Rock spikes should appear closer to the boss, rather than too far away." | D |
| F18 | Boss entry healing: "Some bosses heal the player when entering their arena, while others don't. Unclear what causes this inconsistency." | D (find the cause; the rule may be a question) |

## 5. Stores

| Id | Owner line | Kind |
|---|---|---|
| F19 | Old store model: "During a blade run starting on Frozen Shore, an outdated store model appeared. It was the original vending-machine-like store with a small screen. This model should no longer appear anywhere in the game. Only the new store model should be used. Investigate why the old version was loaded." | D |
| F20 | Shop healing: "Make the shop's healing effect more visually noticeable. (something green that makes the player see it better)" | D |

## 6. Visual effects and combat feedback

| Id | Owner line | Kind |
|---|---|---|
| F21 | Auto-attacks, Blizzard and Venom: "Some auto-attack effects are excessively bright and visually dominant. Blizzard's ice effects are particularly noticeable. Some Venom effects have the same problem. The mechanics and effects themselves are good, but their visual intensity should be reduced. Effects should remain clearly visible without becoming the main focus of the scene." | D |
| F22 | Damage / hit feedback: "Improve visual feedback when the player gets hit. Hits are currently not noticeable enough, and players frequently don't realize they've taken damage." | D (the goal is clear; the look is shown before it ships) |
| F23 | Wave: "Improve Wave's visual presentation." | Q |

## 7. UI, minimap and navigation

| Id | Owner line | Kind |
|---|---|---|
| F24 | Minimap: "Change minimap icons to make them more understandable. Improve the overall readability of the minimap." | Q (mockups) |
| F25 | Minimap: "Remove the separate window/background around the minimap. Make it transparent and overlay it directly over the player/gameplay. Explore making the minimap larger while keeping it unobtrusive." | D (size: mockups) |
| F26 | Rooms: "Make rooms more clearly signposted." | Q |
| F27 | Previously selected cards: "Improve how previously chosen cards (mostly not build cards, the player should be able to see what he's taken, dmg, speed, haste etc, in a subtle way but maybe checkable from the pause menu more in depth) are displayed outside the Build screen. Use the new card icons." | Q (mockups) |

## 8. Tutorials and onboarding

The owner, for all of this section: "For this tutorials we don't want something that bloats the screen and
uncomfortable for the player, we need a subtle but effective way to make the player understand it."

| Id | Owner line | Kind |
|---|---|---|
| F28 | Controls and abilities: "Explain the game's controls and abilities more clearly. specially dash and vent, go over a bit of tutorial or something that helps the player understand the mechanic." | Q |
| F29 | Heat bar: "The heat bar is good placed there but the sound and it are not enouch to be able to realize that you are reaching the cap we need something else to make the player notice that it is almost full." | Q |
| F30 | Vent: "Explain how the Vent mechanic works and how it relates," | Q |
| F31 | Difficulty progression: "Clearly explain how difficulty increases throughout a run (the top bar) it should wink that it is difficulty related, because players didnt notice." | Q |
| F32 | Difficulty: "The game might be too difficult at the beginning, easy a bit on floor 1, so the player gets to understand the mechanics on first floors." | D (numbers proposed) |
| F33 | Floor time bonus: "Explain the time-based bonus associated with each floor. We could add something if completing a floor too fast or taking to long based on the difficulty increase of both situations, don't know what yet." | Q |
| F34 | Weapon modifiers: "Clearly explain primary weapon modifiers. Make the difference between modifiers, forms, and secondary modifiers easier to understand on the card text, maybe the terminology is not that good and understandable." | Q (with F8) |

## 9. Sound

| Id | Owner line | Kind |
|---|---|---|
| F35 | Proximity audio: "Enable proximity-based sounds for items/enemies/hidden door sound. Items should produce audible cues when players get close to them." | D (sounds from the owner where none exist) |

## 10. Performance

| Id | Owner line | Kind |
|---|---|---|
| F36 | "Performance has improved significantly. Very happy with the progress made on optimization." Performance tweaks stay out of this round. | + |
