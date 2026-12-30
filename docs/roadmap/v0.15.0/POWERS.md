# v0.15.0 • Twelve campaign powers

This is the simulation and card record for section 3 of [The long run](LONG_RUN.md). See [progression](PROGRESSION.md) for rate, health and matched builds. The [fusion shrine](../../design/FUSIONS.md) offers the five selected recipes plus five additional Gun recipes. There are eight Gun and two Blade outcomes.

## What changes during play

The clock runs at 60 ticks per second. Paused choices, a shop and hitstop preserve the windows below. A weapon action is one committed primary, even when Twin fires several lanes. A direct hit is a landed, full-proc primary weapon hit. Its echoes, named effects, skills, damage over time and passive hits cannot refill the same triggers.

| Card | First copy | Additional copies and limit |
|---|---|---|
| 06 Bellringer | After 90 quiet ticks the next weapon hit produces a 2.45 m wave for 40% of the carried strike. Charging and Laser recovery count. | One delayed wave per copy, 10 ticks apart. Up to 8. |
| 07 Crossfire | Eight primaries with gaps below 60 ticks bring out a barrel for 2 s. It fires immediately and every 15 ticks. Shots deal base 8 and stop at first contact or cover. | A different position and angle per copy. Up to 6. Another sequence refreshes the duration. |
| 08 Wall of Needles | A missed Gun projectile or an untouched main Laser lane can leave a needle on a real wall. The next direct hit recalls the stored needles, one per tick, through enemies up to the next obstruction. Each contact deals base 9. | Four stored per copy. Up to 8 copies and 32 needles. |
| 09 Passing Sentence | A direct hit on a different enemy within 2 s shares a quarter of applied damage with the previous living target. Repeated hits refresh the time and never share back to the current target. | One more remembered previous victim per copy. Up to 6. |
| 10 Pressure Valve | Vent from 90% heat to just below overheat. The next primary releases a roughly 120° front over 4 m for base 18. Ordinary enemies slide away. Bosses and elites keep their position. | One stored blast per copy on a perfect vent. Up to 8. Each primary spends one. |
| 17 Field Hospital | Stand within 1.95 m of an unclaimed healing orb to intercept an ordinary enemy bullet. Boss attacks, elite shots and hazards pass through. The normal heal takes priority. | One more block in each rolling 60-tick window. Up to 6. |
| 19 Draw Cut | Exit a melee hit area in the final 6 ticks or dash through a melee hit. Swing within 1 s to pass behind that attacker and add a 55% spectral slash. Destination must be clear and within reach of the attacker. | One spectral strike per copy, 7 ticks apart. Up to 6. |
| 21 Treasure Fleet | A paid chest banks three rockets. The next direct hit launches them 4 ticks apart. Each takes 12 ticks to reach its aimed location, checks cover and bursts in 1.45 m for base 17. | Three per copy per chest. Up to 20 copies. Unlaunched stock carries over. |
| 22 Bad Luck Charm | A lost Fortune wager banks a die. The next direct hit on an elite or boss rolls it once. After a 24-tick reveal it deals one to six strikes for base 16 each, 4 ticks apart. | One die per copy per loss. Up to 12 copies. Rolls start 14 ticks apart. Wins keep the bank. |

## Three neutral auto-spells

The original 15 campaign spell indices and Trials’ 15–24 remain unchanged. The new spells occupy 25–27. They share the four campaign slots, existing replacement order and level limits. Each has draw weight 3, needs no elemental card and waits for a valid target. Second Hand additionally requires a weapon. Fast Hands reduces their cooldowns.

| Spell | Base period | Rank 1 → 5 |
|---|---|---|
| 11 Rune Beetle | 12 s | Rolls at 12 m/s. Hits 2, 3, 4, 4, 5 distinct enemies for base 21, 24, 28, 31, 37. The first applied element coats the shell. Rank 4 admits a second distinct element. An uncoated beetle still rams. |
| 14 Fault Line | 10 s | Seeks dense groups within 13 m at 16 m/s. Sends 1, 2, 2, 3, 4 branches for base 23, 27, 32, 38, 45. Each rank adds a possible turn along cover. Every segment rechecks obstacles. Eruptions reach 1.8–2.4 m. |
| 15 Second Hand | 14 s | Records 3 s of weapon impacts. Retains the latest 4, 6, 8, 10, 12 positions. Replays newest first every 8 ticks, carrying 35, 38, 42, 46, 50% into a 1.15–1.35 m burst. Hits within 0.4 m merge before rounding. |

## Offers, saves and instrumentation

- Ordinary altars and shops may replace one eligible stat or modifier with a passive. The initial chances are 27% and 22%. An independent seeded roll preserves normal loot randomness. Filtering protects epic or higher cards, the altar’s only compatible card, jackpots, special picks and pending stock. A passive consumes no wand or spell slot.
- The filters check the weapon, form, real firing period, heat, healing orbs, chests and likelihood of a Fortune failure. The special Trials spell roster remains independent. English and Spanish names, descriptions and gains use the same IDs as the art.
- Ownership, unlaunched stock, the die roll serial and beetle coatings cross floors. In-flight effects, timers, jobs and exact results survive a mid-floor save. A floor transition clears room geometry and targets. Prior saves without powers retain empty arrays and no active scheduler.
- Each derived hit has player ownership, a distinct effect ID, the ability tag and a zero proc coefficient on the hit event. Bellringer, Passing Sentence and Second Hand use carried amounts without reapplying ordinary attack stats. Area checks and swept paths respect cover.
- The reader exposes `power_cards_taken()`, `power_status()` and `power_effects()`. The first counts the nine passives. Spells stay in the regular spell list. Status reports copies, current value, maximum, remaining ticks and readiness. Effect rows carry stable per-floor IDs, phase, spatial endpoints, current position, age, duration, radius, angle, branch or copy, value and shell elements. The transient visual queue holds 160 rows and prioritizes die reveals. Damage jobs resolve independently.

## Verification

The four focused scripts cover every rank and eligibility branch, real casts, primary versus derived hits, cover, movement, banks, deterministic replay and bilingual card data. See `test_run_powers.gd`, `test_power_magic.gd`, `test_power_offers.gd` and `test_power_card_view.gd`.

| Probe | Result |
|---|---|
| 400 Gun and 400 Blade seeds | All nine passives appeared. 162 altar trios, 180 shop stocks and 181 shop rerolls contained a passive. 250 altar trios included a spell. |
| Ten copies of Treasure Fleet | One chest banked 30 rockets. All 30 launched and landed in the controlled target test. |
| Maximum concurrent stacks | A forced stress fixture ran all nine passive caps, three level-5 neutrals, a full 32-needle wall and live salvos. Peak transient rows were 94 and peak pending jobs 22. A resumed world reproduced the same hashes. The fixture intentionally combines incompatible loadouts. |
| 12 existing v0.14.1 archives | Three seeds across four 4.7 / 4.8 delivered and rebuilt sets restored original health, stats, items and spell slots at tick 240. After adding six passives and all three neutrals, both sides of the save round trip agreed through tick 660. |
