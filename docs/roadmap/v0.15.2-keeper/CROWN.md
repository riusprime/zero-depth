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

## Other checks

- The approach keeps the stairs open and blocks the altar's sides, including dash and Continue. The geometry sinks away for combat.
- Colossus eruptions retain the old footprint, animation and hit timing. Their fractured dark tips should read separately from Gatekeeper spikes.
- The Fallen's quake dash should visibly lock onto the intervening pillar, break it on contact and use the existing single stun multiplier.
