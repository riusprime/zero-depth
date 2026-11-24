# v0.12.5 — playtest sheet: the v0.12.0 feedback pass

Written by the lead for the owner. The owner's answers go under "Owner answers", in their own words (`OWNER ONLY`).
The lines are the ids of [`FEEDBACK.md`](FEEDBACK.md) (F1–F36).

## The build

Play from the owner's folder on the branch the lead names, after:

```bash
bash scripts/native/build.sh all
godot --headless --path . --editor --import --quit
```

Bosses are reachable from the dev panel (F10); the Playground works too. A run saved before this version may be
refused. Nobody has watched the new boss rhythms, the minimap or the sounds move: they were checked by tests, bots and
stills only. The screenshot tour is `NOT YET RUN`.

## What to try, line by line

### 1. Enemies (F1–F5)
- **F1–F3 Needle:** meet a Needle in Night Rocks and on the Frozen Shore. Is its body clean underneath, are its shots
  green from the muzzle, and can you see them on every floor?
- **F4 Rock Lurker:** leave one hidden as the last enemy of a sealed room. After 7 s does it walk out?
- **F5 "New: enemy":** play two runs. Does the second run stay quiet about enemies you have already met?

### 2. Cards and abilities (F6–F8)
- **F6 Fault Line:** it should never be offered.
- **F7 Aegis:** take it instead of Blink for a whole run. Is it a real choice now (a 1.5 s bubble, 30–70 absorbed, a
  burst, 10 s cooldown)? Is it too strong, too weak, too short?
- **F8 and F34 card roles:** read a few build cards. Do the corner gem and the coloured role word (Passive, Ability,
  Spell, Boost) make the pattern obvious without reading the text? Is Boost's rose right?

### 3. Weapons (F9–F14)
- **F9 Blade balance:** fight a big swarm and a ranged enemy with the Blade. Does the 6 m slash wave at the end of the
  combo make it viable? Is it still too hard to avoid damage?
- **F11 Spin:** is the circular swing smooth now?
- **F12 Blade vs bosses:** your notes are still to come (`OWNER ONLY`).
- **F13 Big Lance:** with Lance and Big Shot, do shots now pass pillars and stop at the room's walls?
- **F14 Glaive:** does it bounce off a wall once by default? With Ricochet, three times?

### 4. Bosses (F15–F18)
- **F15, F16 Siege Engine:** play phases 2 and 3 properly. Can you dodge everything when you play right? Is it clear
  that the cart is the thing to hit (arrow, glow, fuse)? Does a boulder protect you from the Shockwave?
- **F17 Gatekeeper:** is its room open, and are the spikes close enough to hit?
- **F18 Boss heal:** does every boss room heal you 30 % when the door seals?
- **Rhythm, every boss:** is there ever more than one big mechanic at once (the Twin Wardens may do two things
  together by design)? Does each phase show its mechanic soon enough? Is the calm between too long or too short?
- **Fight length:** every boss has 12 % less HP. Do the fights feel 10–15 % shorter, and not thin?
- **Brood Mother:** does her summon come earlier, and is her hardest beat now under 40 % of your health?

### 5. Stores (F19, F20)
- **F19:** you should only ever see the tent stall. Report any old console.
- **F20:** buy a heal. Is the green glow on the hero easy to see?

### 6. Effects and feedback (F21–F23)
- **F21 Blizzard and Venom:** are they visible without taking over the scene?
- **F22 Hits:** is the red edge flash and the blink enough that you always know you were hit?
- **F23 Wave:** is the new crest, spray and sparks as wide as the hit band and good to look at from the game's angle?

### 7. UI, minimap, navigation (F24–F27)
- **F24, F25 Minimap:** are the silhouette icons understandable? Is the 380 px size unobtrusive? Does the fade to 40 %
  in fights help?
- **F26 Signposts:** do the door runes tell you what is in each room?
- **F27 Taken cards:** is the bottom-right row subtle, and does the pause panel show your stats in depth? The new
  stat icons are missing for eight stats (see below).

### 8. Onboarding (F28–F34)
Nothing is explained in words, by your rule. Play a fresh profile for the first floors:
- **F28, F30 Dash and Vent:** do the cues teach them on their own? Did you work out how Vent relates to heat?
- **F29 Heat:** above 90 % do the glow and hiss make you notice before the cap?
- **F31 Danger bar:** does the skull and the tier pulse make it read as difficulty?
- **F32 Floor 1:** is it gentle enough to learn on, and not boring?
- **F33 Floor time bonus:** declined; nothing was built.

### 9. Sound (F35)
- **F35 Proximity:** walk up to items, chests, hidden walls and enemies. Can you hear them? **All these sounds are
  placeholders** until your recordings arrive: judge the idea, not the sound. Do they stop on pause?

### 10. Performance (F36)
Not touched. Tell us if anything got slower.

## Questions

1. **Per boss: did you die at least once, and by the second or third try did you know why and what to do?**
2. **Per boss: was there ever too much at once to follow, or too much empty time?**
3. **Which new card or ability change (Aegis, roles, Blade slash, Lance, Glaive) changed how you build?**
4. **Could you tell, without text, what dash, vent, heat and the danger bar are for?**
5. **What do you still miss when you take a hit, find a room's contents or read the minimap?**

## Known before you play (the lead's notes, not results)

- **Bot lines marked `NOT MET`, nothing retuned.** Where the bot that ignores a mechanic loses no more than the bot
  that plays it (numbers in `PROGRESS.md` and `evidence/BOSS_BEATS.md`): the Siege Engine with the Gun (225 against
  225 HP), the Tidecaller with the Blade (1211 against 1160), the Warlord with the Gun (2707 against 2687), the
  Foundry with the Blade (the forge cost 40 HP ignored, 38 played), the Hive Lens (a mechanic is missed in a short fight;
  ignoring is not slower) and The Fallen (no card is taken in the scripted fights). Whether ignoring a mechanic is costly enough is for you to judge
  with real dodging; the bots do not dodge.
- **Placeholder sounds:** the proximity loops for items, chests, hidden walls and enemies use borrowed sounds.
- **Eight stat icons are missing:** the stat row and the pause panel show the placeholder `icon_unknown` for area, armour, cooldowns, crit damage, move speed, pickup range, regen and shard gain (OWNER_TODO).
- **`OWNER ONLY`:** whether the final bodies' minimum fight length of 52.8 s (OWNER_QUESTIONS OQF1) is a target to keep; it is a pending
  line, not retuned.
- **The Blade's speed** against bosses was left alone (your answer), and the fights are shorter by 12 %.
- **Not measured on this build:** frame time and the screenshot tour.

## Owner answers

`OWNER ONLY` —

## Free notes

`OWNER ONLY` —
