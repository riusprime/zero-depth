# v0.12.5 — Questions for the owner (asked while they were away)

The owner, 2026-11-24: "im going to sleep if you have any questions don't stop the plan, save the questions and keep
going until done". Each row has the lead's default: what was built meanwhile. Every default can be reversed.

| # | Question | Lead's default (built meanwhile) | Owner's answer |
|---|---|---|---|
| OQ1 | Fire Element cards and Boost cards both read orange under the role tint (card variant B). Should Boost get another colour, or should every Element card wear one fixed role colour and keep its element on the icon? | Boost gets its own colour, rose `#E07AA0`. Element cards keep their element's hue | `OWNER ONLY` |
| OQ2 | Minimap C: should the map's square edge fade softly, so room lines don't stop mid-air? | Yes, a soft fade over the outer 24 px | `OWNER ONLY` |
| OQ3 | Minimap C fades to 40 % "while a fight is on". What counts as a fight? | A live enemy in the hero's room, or the room is sealed (arena, lockdown, boss) | `OWNER ONLY` |
| OQB1 | Boss rhythm (step 30), Warlord: the audit orders the Great Javelin as a beat in phase 1 (R4) and before the Duel in phase 3 (R6), but says nothing about phase 2. Is it a beat there too? | Yes. Phase 2 plays Banner, then the Great Javelin, round and round. The javelin is never thrown outside its beat | `OWNER ONLY` |
| OQB2 | Boss rhythm, the gap after each beat's calm once the first round is over. The audit gives only the Warlord's phase 1 (6 s) | Gatekeeper 2 s ("one Fist Slam"). Warlord 6 s, 2 s and 6 s by phase, so a banner and a duel come about as often as before. Brood Mother 2 s | `OWNER ONLY` |
| OQB3 | Brood Mother, phase 1 (the audit gives the order for phases 2 and 3) | Egg Storm, then Burrow, then Brood (phase 2's order without the Leap Chain, which phase 1 does not have) | `OWNER ONLY` |
| OQB4 | Brood Mother: when 4 eggs and hatchlings are already on the floor and an Egg Storm or Brood beat comes due, should it wait or be skipped? | Skipped. The order moves on, and the next round tries again | `OWNER ONLY` |
| OQB5 | Light attacks are set per phase, not per beat. So in the Warlord's phase 2, Javelin Fan may still start during the Great Javelin's beat (R4's "no two recalls" was written for phase 1). Should it be per beat? | Per phase, as built | `OWNER ONLY` |
| OQB6 | A kneel ends the beat that is running (R30). For the Siege cart and the Great Javelin, that removes the cart and the javelin from the floor at the kneel. OK? | Yes, as built | `OWNER ONLY` |
| OQB7 | An attack that is a beat in a phase's order (Shock Lanes, Egg Storm, Leap Chain, Burrow, Brood) is no longer picked between beats. It still comes as an entry attack or as the punish. OK? | Yes, as built | `OWNER ONLY` |
| OQE1 | Brood Mother, measured by the new bots (`test_brood_mother_bots.gd`): her summon (Brood) came in 1 of 6 Gun fights, and its phase 1–2 version never came. One beat hit costs a Gun hero 50 of 100 HP, above the 40 % rule. A fast Blade fight (about 34 s) ends before most of her order. Should her order put Brood earlier, and should her beat hits be softened? | Nothing retuned. Reported as `NOT MET` lines for your playtest. The rhythm otherwise works: 0 overlaps | `OWNER ONLY` |
