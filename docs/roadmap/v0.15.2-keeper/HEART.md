# Heart of the Abyss

[Playtest guide](README.md) · [Verification](VERIFICATION.md) · [Hunter timing and squads](../../../src/sim/ai/abyss_hunters.gd) · [Crystal attackers](../../../src/sim/ai/abyss_waves.gd)

## What to try

Start practice 06 and select **Continue**. Leave a few hunters alive on the first attempt. On the next, clear them as soon as the first rift closes. Compare the angle and timing of the next pair. The gold rift points to the threatened crystal. Violet rifts warn of enemies that will follow you. The opening clip in the offline guide shows the two different warnings, then a reserve pair and a double arrival.

Use 07 to start just before the first crossing and 08 to try the final one. These are isolated copies. Each opens with full health and a dash ready. The player's assessment of difficulty takes priority over results from the earlier fight.

## What changes during the 45 seconds

The defense runs for 2,700 active ticks at 60 ticks per second. It has eight main waves. Each normal rift reserves up to three hunters. When two rifts open together, the second adds up to two hunters from another direction. The gold Stalker has a separate job and a reserved place.

| Wave | Warning begins | Hunters land | Maximum main group |
| --- | ---: | ---: | --- |
| 1 | 0 s | 1.5 s | 3 |
| 2 | 5 s | 6.5 s | 3 and 2 |
| 3 | 10.5 s | 12 s | 3 |
| 4 | 16.5 s | 18 s | 3 |
| 5 | 21.5 s | 23 s | 3 and 2 |
| 6 | 28.5 s | 30 s | 3 |
| 7 | 34 s | 35.5 s | 3 and 2 |
| 8 | 40 s | 41.5 s | 3 |

- The four squad rotations lead with a Knight, Bloom, Ray or Knight. The phase changes which group goes first. A Mote can support a larger enemy. It never leads the main group or the reserves during defense.
- At most one extra pair can enter between two main waves. At 2.5 seconds after the main warning, four or fewer hunters can trigger the reserves. At three seconds, seven or fewer can trigger them. The 1.5-second warning must finish before the next wave. Killing more during the warning cannot increase the number promised.
- Keep the total at or below 12. Count living enemies and reserve slots for announced arrivals. Keep one slot for the Stalker chasing a crystal. The Heart, hero and allies are outside the count. The fight checks available space again when a group lands.
- The Heart still fires and pulls during combat. Watch the lifting debris and moving rim before the pull. Protect two crystals in the first round and three in later rounds. In the crossing, a lighter pair can pursue you and the Heart fires more slowly.
- A successful crossing clears pursuit and hostile shots. The exposed Heart takes 1.8× damage for up to nine seconds. The first opening ends at 35% health if the player reaches that threshold early. After the third successful crossing it stays exposed until the player finishes it. The fight pays once.

## What was measured

Both Windows players in Preview 5 loaded the same private checkpoint. The regular player used English and the Safe player used Spanish with Low effects, reduced motion and 110% UI. The Keeper held fire during the opening. The table uses defense time, so hit stop can make the recording run a little longer.

| Defense tick | What was visible | Enemies alive |
| ---: | --- | ---: |
| 76 | Crystal warning and a violet rift with three silhouettes | 0 |
| 137 | Knight, Mote and two Stalkers | 4 |
| 209 | A fresh warning for a pair on the other side | 4 |
| 272 | Bloom and Stalker have joined | 6 |
| 364 | Two simultaneous rifts with three and two silhouettes | 6 |
| 402 | Two Knights, two Blooms, a Sentry, four Stalkers and two Motes | 11 |

The 450-frame clip uses the Windows game picture and stereo mix. It lasts 7.5 seconds. The longer film in the guide records Preview 4, with fewer waves. Its outcome is historical. No win-rate trial was run for the new pacing.

The targeted tests checked the 12-enemy limit, replacement warnings, crossing cap, quiet openings, reduced effects, bilingual text, save migration and simultaneous portals. A private run restored 25 points on each of two paths, one entered from the earlier fight and one begun on this build. The visual check also drew both hunter rifts and the gold warning at the same time. The release checks exercised 06, 07, 08 and 24 in both languages.
