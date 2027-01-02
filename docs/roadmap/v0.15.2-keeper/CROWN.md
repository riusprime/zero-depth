# Hollow Crown review • Keeper 0.15.2

## Broken Crown, the final body's third signature

The Fallen already punishes standing still with Severance and leaving a safe circle with Return. Broken Crown rewards recognizing negative space twice. Keep the existing safe-circle timing.

| Beat | Active ticks | What the player sees and can do |
| --- | --- | --- |
| Warning | 72 | The Fallen plants its feet. Thirteen dark, gold-edged teeth form a broken ring. Thin tracks point outwards. Three adjacent missing teeth leave a broad open quarter beside the aimed lane. The aim locks immediately. Walk sideways into that sector. |
| Outward | 60 | Teeth fly from the ring along the marked spokes. Each sweeps a 0.64 m diameter disc. Only a moving tooth hurts. A hit uses the normal Fallen damage rules with a base of 24% of the hero’s maximum HP before the normal cap. |
| Recall warning | 48 | The shards stop. The tracks brighten violet and the points turn inward. The same gap remains open. Stay in it or step between the now separated tracks. |
| Inward | 60 | The teeth retrace their lines. Each pass can hit at most once across the whole ring. They disappear at their initial radius. No hidden final blast. |
| Recovery | 72 | The ring vanishes and The Fallen stays still. Close in for damage before the next ordinary attack. |

On the first attempt, follow the empty quarter. With practice, slip between two spokes farther out and move back in behind the recalled teeth. Neither path requires a dash. The side of the gap alternates on later casts.

Schedule after the initial Severance and Return pair, outside the mimic warning and active window. Defer while a memory or theft is in progress. Hold the regular attack slot through recovery so no safe circle, copied move or borrowed pillar sequence begins over it. Save the locked origin, direction, elapsed attack ticks and hit flag through the ordinary boss state.

## Listen for the turn

When the gap opens, a rising breath and three taps accompany the warning. A sharp crack marks the outward release. The intake of breath as the teeth stop gives you 0.8 seconds before the return. A deeper impact marks the inward release. With captions on, the warning and turn are called out in English and Spanish. Both cues carry across the arena.

The five-second study in the playtest guide starts with the warning on frame 1. The outward strike, turn and recall play on frames 72, 132 and 180 at 60 fps. The audio test first reproduced a generic warning followed by silence. It now checks all three beats at active ticks 0, 60 and 108, including a held frame that must stay quiet. For a live attempt, use practice checkpoint 13.

In the installed player, the simulation enters the warning at tick 3,859. The release, turn and recall cues on ticks 3,931, 3,991 and 4,039 give the full 72, 60 and 48 ticks between sounds. The movie fixture calls the attack before its first step, so the first frame shows the first tick of that windup already spent. This explains the one-frame difference between measuring from the start of the clip and measuring from the live warning. In both tests the final two cues are exactly 48 ticks apart.

## Walking the opening

The local `crownTrials.gd` check used a vulnerable Keeper on seed 725 and the arena's third form, centered for a controlled cast. I put the player on the initial aimed lane at 2.6, 6.0 and 9.5 m, starting from 16 directions equally spaced around the boss. Both sides of the gap were tested. Each row covers all 96 combinations. The driver walked toward the middle of the open quarter from the indicated time, stopped at the end of the warning, and stayed still through the outward sweep and recall. It never used Blink, dash or a health refill.

| Time before starting to walk | Avoided both passes | Hit twice | Damage per double hit |
| --- | ---: | ---: | ---: |
| 0.40 s | 96 | 0 | — |
| 0.90 s | 96 | 0 | — |
| 1.15 s | 0 | 96 | 76 |
| Stood still | 0 | 96 | 76 |

The 0.90-second response left 18 ticks to walk before release. At 1.15 seconds only three ticks remained, and this trial deliberately stopped moving at release. The latter is not a universal cutoff. A player farther from the boss can keep moving after launch. No hit landed during the windup or the stationary recall warning. All 384 attempts used the actual collision code. The probe holds other attacks out to isolate this one move. Its output is in `crownDirections1/script-godot.log` under the private QA folder.

## Does the move fit a full fight?

Nine further trials on seed 21 used the existing `test_final_pace.gd` hero. The simulation played through all three bodies, including the damage meter, shatters, rises, mimic windows and regular attack choices. The pacing bot refills its health each tick. These trials test scheduling and cannot give a player win rate.

The columns change the remembered boss pool. An empty history uses the game's fallback. The last column includes Clockwork Judge, Tidecaller, Gatekeeper and Twin Wardens. Times are seconds from the first tick of the third body to its first Broken Crown warning, including the rise.

| Setup | Fallback | Gatekeeper only | All four |
| --- | ---: | ---: | ---: |
| Keeper · loop 1 · Twin II, Big Shot I, Echo I | 48.33 | 51.40 | 48.33 |
| Keeper · loop 3 · Void I, Twin III, Split III, Fire II | 43.52 | 49.22 | 43.52 |
| Duelist · loop 1 · Double Slash III, Wave III, Fire III | 47.48 | 50.32 | 47.48 |

In all nine, the first two signatures were Severance and Return. Every third body reached Broken Crown and completed all 312 ticks through recovery. No tick of the move coincided with a mimic window or running memory. The Void run with fallback memories started a second cast and won the fight 18 ticks into its warning. The cast did not extend the fight. The original Blade pace fixture referenced a retired card. The repeat used active cards only and checked the exact slot and rank of every item on all three builds. See `natural_crown2.gd` and `naturalFinal2/script-godot.log` under the private QA folder.

## Other checks

- The approach keeps the stairs open and blocks the altar's sides, including dash and Continue. The geometry sinks away for combat.
- Colossus eruptions retain the old footprint, animation and hit timing. Their fractured dark tips should read separately from Gatekeeper spikes.
- The Fallen's quake dash should visibly lock onto the intervening pillar, break it on contact and use the existing single stun multiplier.
