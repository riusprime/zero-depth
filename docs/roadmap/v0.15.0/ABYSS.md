# Heart of the Abyss

Approved 29 December 2026 after the owner’s design discussion. This adds to [The long run](LONG_RUN.md). Treat timings, damage and percentages below as initial values for playtesting. Keep the chosen interaction, continuous health, gradual escalation, boss identity and access rules.

## What players see

Every visit to a Void floor ends at the Heart, including Floor 5. Preserve all normal biome boss selection, one Deep reward set, the Floor 5 decision and the separate final encounter. The first Void clear unlocks the existing Gun Void form. Preserve access already earned. Repeat clears must never duplicate unlocks or rewards.

The Heart is the stationary singularity on the right of the approved image. The body is a black core and a brilliant tilted lavender accretion disk with gravitational lensing. Fragments of basalt shell, steps, pillars and broken arches orbit it. Four ancient rune obelisks stand at even intervals around a broad, roughly circular platform. The dark obsidian tiles have flowing violet fissures, pink crystal clusters and a swirling abyss beyond the island. Preserve open firing and walking space, a reachable melee target and clear danger cues. Keep the body recognizable from the gameplay camera even as a Blade user fights beside it.

## The broken court

Use the same handcrafted arena on every visit. The first tuning target is an 18 m combat radius inside a 44 m square buildable interior, up from 13 m. Scale the visual Heart by roughly 1.5 to 1.7 and keep the playable edge stable for melee. The four obelisks rise from the remains of processional bridges. Broken stairs, floating architecture and distant lensing carry their lines into the abyss.

The Heart has already eaten through the floor before the player arrives. Show a jagged gap wider than the floating black core, with a different silhouette on each side, missing sections, tilted slabs, broken stone faces and visible depth. Leave the gap open between animation cycles. Remove the red circle entirely. The outside paving is dark and scored by violet light. Moving inward, the paving separates into blocks. At the fractured rim, stones lift out of their sockets, curve inward, accelerate, shrink and disappear. Replace them discreetly from below. The effect continues during idle to a deep heartbeat. Keep the debris cosmetic.

As pull builds, brighten the fissures and detach more stone. Line debris up briefly with the beam before throwing it aside. During Consumption the core swells, the disk spins faster and the rim sheds bigger pieces at greater height. Drop suspended blocks on rupture with heavy impacts. At death, collapse the remaining fragments into the center before the beat of silence and the final implosion.

Check melee footing, projectile gaps, warnings and ray locks at all camera angles the player can reach. Test the slowest unupgraded hero, dash recharge, anchor routes, crystal flight time and frame cost again at this size. Show the idle loop and the reactions at gameplay zoom.

## Escalation

Use one large continuous health bar with no refills, section labels, stage numbers or phase UI. Introduce the patterns individually with an almost intact shell. When health crosses 70%, start the first Consumption. After the first rupture increase the disk, break off shell fragments, brighten the fissures and introduce rotation. At 35%, start a second Consumption. After that rupture expose the disk fully, scatter the last plates into a faster orbit and darken the arena. Use visual and musical escalation. Later loops add moves. A player with high damage cannot bypass, repeat or instantly resolve a threshold.

## Consumption and the broken anchors

1. Wind down every attack and neutralize outstanding hostile shots, wells and damaging ground before traversal. Open the shell, increase the disk and pull debris inward. Apply mild central attraction that an unupgraded hero can walk out of. Only timeout damage is active.
2. Bend and dissolve incoming shots into the singularity. Give spells, automatic attacks and melee hits a visible absorption response too. Absorbed attacks cannot heal the boss, punish the player or farm combat triggers.
3. Expose glowing gold crystals in all four obelisks. Use a short translated dash cue, a visible link to the Heart, distinct shapes and different movement. The player chooses any two different anchors on the first event and any three on the second. Use swept dash contact, including blink and constrained builds, like secret doors. No manual carry or deposit. Restore the anchors for the next event.
4. Loose cores accelerate toward the center on their own. Each consumed crystal gives one internal gold eruption, an audible crack, less pull and more broken shell. Distinguish broken anchors from eligible ones. Count a last successful dash even if its crystal is still flying at the deadline.
5. Give a clear deadline and escalating environmental and sound cues with accessible equivalents. Derive time from traversal with the slowest unupgraded hero and dash recharge. Missing the deadline causes significant damage. Reduce the first failure per encounter, never one-shot a full-health hero, preserve completed anchors and restart a fair timer. Save the first-failure allowance, timer, progress, detached crystals and flight.
6. On success, rupture the Heart and expose it. Test five seconds of +50% incoming damage. Further bursts still respect the next threshold.

## Attacks

- **Cosmic Pulse** contracts the disk, charges for about one second and releases 14–18 slow crystalline shots with walking gaps. Give melee users time to move. Layer an offset wave and later staggered pulses.
- **Gravitational Wells** fracture the floor for about 1.5 s before opening for about 12 s. One at first, then up to two, then up to three. Test a 3.5 m attraction radius, a 0.8 m damage core and combined attraction limited to 30% of base walk speed. Pull is strongest at the center. Dashing briefly breaks attraction. Dust and fragments spiral in. The beam destroys intersected wells.
- **Oblivion Ray** rotates toward the hero. Debris accelerates into a white-violet point. Start with 1.5 s charge, 0.8 s targeting, 0.5 s locked tell, 2 s sustained beam and 2.5 s exposed recovery. Later use a slow limited-angle sweep with clear direction and eventually a wider sweep. Preserve melee escape, bounded damage ticks and a real aim lock. Use a white-hot center, layered rotating violet energy, bent light, moving debris, fading floor scar, and a distinct charge and release sound.
- **Orbital Barrage** gathers columns, rocks and broken stairs into orbit. Indicate the trajectory before each launch. A single volley evolves into successive groups in alternating directions.
- **Accretion Disk** begins after the first rupture. Three slow spiral arms of separated orbs allow walking with the rotation or slipping between gaps. Avoid sudden reversals.

## Scheduling and validation

Use deterministic scheduling that tracks lingering shots, wells, pull and safe movement over time. Never combine the beam with pulse, barrage or spiral. Avoid spiral with multiple wells. Allow pulse or barrage with limited wells only when a walkable corridor is verified. For each proposal check an escape path over time using player radius, collisions, available movement, active wells and upcoming shots. Delay or choose another attack if necessary. Check anchor reach and dash availability across representative positions. No damaging patterns persist into Consumption.

Exercise all heroes, Blade and Gun, passive and automatic hits, burst and delayed damage, first and repeated timeouts, last crystal in flight, both thresholds, death, repeat clears, Void Floor 5, Continue, both languages, controller, normal, low and reduced settings. Keep the simulation independent of graphics and audio. Confirm restored states, profile migration and exactly-once grants. Recheck the old rehearsal seeds and Continue samples honestly with the new boss.

## Payoff and production

Grant on first clear without requiring a pickup. Test a skippable sequence in which hostile shots become harmless, the disk stops, and the ruins tremble and collapse into a point. Briefly quiet the scene before a violet burst. The surviving miniature black hole is absorbed by the hero as a fragment of the Abyss and introduces the Gun form. Shorten repeat victories. Preserve progress on Continue.

Hold effects to the new Vent, Wave, Void and Rune Explosion quality. Use 3D meshes, particles, distortion, rotating debris and restrained floor response. Support low effects and reduced motion. Sound should distinguish heartbeat, gravitational pull, beam charge and release, escalating anchor cracks and rupture. Bake new model motion into VAT. Warm the shipped paths, verify in the exported player and show the owner the boss in motion. No additional paid model jobs are authorized.

Local references on D are `Enemy-review-015/Void-bosses-2.png` (right panel) and `Enemy-review-015/Void-dark-owner-reference.png`. Keep source references, captures and profiles outside the game pack.
