# Combat read for four powers

All four effects read the current floor's dated events through `WorldReader.power_effects()`. Their geometry goes through the player's shared attack canvas, threat dimming, screen culling and pooled uploads. The first pass preserves the primary shape for each visible event. The second pass adds the supporting motion and light, and the final pass spends remaining room on debris. Reduced motion keeps the paths and impact cues while removing the ejected fragments, recoil wobble and decorative rotation.

| Trigger | Visual cue | Gameplay alignment |
| --- | --- | --- |
| Bellringer | A rolled, fluted bronze lip and a warm translucent pressure front rise around the contact. Gold fragments catch the outer edge. | The centre and radius come from the impact. Delayed copies begin on their own recorded ticks. |
| Wall of Needles | Silver blades with cyan tips and inset fins lodge in the solid. Earth chips break free as the darts extract. The tapered backwash follows the moving steel. | The surface anchor and outward normal orient the shaft. The return is limited to the wall-clipped segment. |
| Passing Sentence | Matching garnet seals hover beside the marked bodies. A compact pair of hollow, articulated gold links and fragments passes from the latest hit to its previous victim. | A short pulse accompanies each shared hit. The remaining seals continue to follow victims while their two-second window lasts. |
| Fault Line | Hot strata and pried-up teeth appear along the advancing fissure. The ground heaves outward at the end of each branch. | Each leg uses the exact corner and endpoint from combat. Overlapping bursts share their exposed perimeter. Low front stones and shallow centre cracks preserve the view of enemies. |

The opaque mesh profiles reuse the forge's faceted material. The bell has a separate pressure shader whose opacity comes from the same event strength and threat budget. Pools open when the corresponding card or neutral spell enters the loadout. The canvas interpolates motion using the fractional render tick. It never advances an event before its start tick or beyond the clipped end of its segment. There are no independent timers, gameplay writes or random draws.

When at least eight threats or more than ten power marks are present, Passing Sentence keeps one gold link per destination within 0.78 m. Up to seven distinct destinations get this pulse at once. Compact links are smaller, carry less glow and have no extra floor pool. The victim seals, damage and individual simulation records remain intact. The replay counts neighboring links combined and additional destinations omitted separately.

## Visual checks

Run `scripts/shots/impact_power_review.gd` with a renderer and `-- out=<folder>` for Ruins. Add `only=ice` to check a different terrain or `only=low` for low effects and reduced motion. The helper uses a generated third floor and actual combat callbacks. It captures the single and stacked waves, embedded and recalled needles, the transfer pulse and settled seals, the advancing fracture, the single eruption, its decay, a level-five branch and eruption, and a combined volley.

`tests/unit/presentation/test_impact_powers.gd` checks the same material profiles, actual weapon events, a wall corner, duplicate eruption centres, camera culling, a tight allowance, subframe animation and the complete attack view with Twin Live Rail and Bellringer active in the same volley. The simulation tests in `test_run_powers.gd` and `test_power_magic.gd` cover damage, hit propagation, cooldowns and saved state.
