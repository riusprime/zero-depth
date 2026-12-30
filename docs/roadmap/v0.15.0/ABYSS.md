# Heart of the Abyss

Updated 30 December 2026 after the five-loop playtest. New visits use the repeating defense encounter below. A Continue from the 29 December build retains the original threshold encounter on its current floor. This adds to [The long run](LONG_RUN.md). Treat timings, damage and percentages below as initial values for playtesting. Keep the chosen interaction, continuous health, gradual escalation, boss identity and access rules.

## What players see

Every visit to a Void floor ends at the Heart, including Floor 5. Preserve all normal biome boss selection, one Deep reward set, the Floor 5 decision and the separate final encounter. The first Void clear unlocks the existing Gun Void form. Preserve access already earned. Repeat clears must never duplicate unlocks or rewards.

The Heart is the stationary singularity on the right of the approved image. The body is a black core and a brilliant tilted lavender accretion disk with gravitational lensing. Fragments of basalt shell, steps, pillars and broken arches orbit it. Four ancient rune obelisks stand at even intervals around a broad, roughly circular platform. The dark obsidian tiles have flowing violet fissures, pink crystal clusters and a swirling abyss beyond the island. Preserve open firing and walking space, a reachable melee target and clear danger cues. Keep the body recognizable from the gameplay camera even as a Blade user fights beside it.

## The broken court

Use the same handcrafted arena on every visit. The first tuning target is an 18 m combat radius inside a 44 m square buildable interior, up from 13 m. Scale the visual Heart by roughly 1.5 to 1.7 and keep the playable edge stable for melee. The four obelisks rise from the remains of processional bridges. Broken stairs, floating architecture and distant lensing carry their lines into the abyss.

The Heart has already eaten through the floor before the player arrives. Show a jagged gap wider than the floating black core, with a different silhouette on each side, missing sections, tilted slabs, broken stone faces and visible depth. Leave the gap open between animation cycles. Remove the red circle entirely. The outside paving is dark and scored by violet light. Moving inward, the paving separates into blocks. At the fractured rim, stones lift out of their sockets, curve inward, accelerate, shrink and disappear. Replace them discreetly from below. The effect continues during idle to a deep heartbeat. Keep the debris cosmetic.

As pull builds, brighten the fissures and detach more stone. Line debris up briefly with the beam before throwing it aside. During Consumption the core swells, the disk spins faster and the rim sheds bigger pieces at greater height. Drop suspended blocks on rupture with heavy impacts. At death, collapse the remaining fragments into the center before the beat of silence and the final implosion.

Check melee footing, projectile gaps, warnings and ray locks at all camera angles the player can reach. Test the slowest unupgraded hero, dash recharge, anchor routes, crystal flight time and frame cost again at this size. Show the idle loop and the reactions at gameplay zoom.

## Repeating encounter

Keep one continuous health bar. The Heart absorbs every attack while it casts and while the hero defends the pillars. The first cycle teaches the pulse, wells and beam separately. Later cycles introduce the barrage, spirals, denser volleys and a wider beam sweep. Wait for residual danger to clear between patterns.

The opening instruction asks the player to defend the pillars and wait for gold before dashing. During defense one rift opens toward one marked pillar at a time. Two staggered Void Stalkers attack the same pillar. Stop both to move the fight to the adjacent pillar. A fresh countdown starts at each handoff. The screen position in the instruction, a highlighted compass facet and a double chevron over the pillar point to the same target. Two luminous facets over a pillar indicate its remaining integrity. A broken pillar collapses and loses its dash target. If too few cores survive, the singularity accelerates, pulls the hero over the broken rim and swallows them.

A successful defense ends with the remaining cores available for dash contact. The Heart falls silent after the last arrival. Gold fragments hold the disk apart and a bright fracture reveals the damage window. Preserve lost boss health if the player needs a third or later opening. Rebuild all four obelisks before the next cycle.

## Consumption and the broken anchors

1. Wind down every attack and neutralize outstanding hostile shots, wells and damaging ground before traversal. Open the shell, increase the disk and pull debris inward. Apply mild central attraction that an unupgraded hero can walk out of. Only timeout damage is active.
2. Bend and dissolve incoming shots into the singularity. Give spells, automatic attacks and melee hits a visible absorption response too. Absorbed attacks cannot heal the boss, punish the player or farm combat triggers.
3. Expose glowing gold crystals in the surviving obelisks. Use a short translated dash cue, a visible link to the Heart, distinct shapes and different movement. The player chooses any two different anchors on the first event and any three on all later cycles. Use swept dash contact, including blink and constrained builds, like secret doors. No manual carry or deposit. Restore the anchors for the next event.
4. Loose cores accelerate toward the center on their own. Each consumed crystal gives one internal gold eruption, an audible crack, less pull and more broken shell. Distinguish broken anchors from eligible ones. Count a last successful dash even if its crystal is still flying at the deadline.
5. Give a clear deadline and escalating environmental and sound cues with accessible equivalents. Derive time from traversal with the slowest unupgraded hero and dash recharge. Missing the deadline causes significant damage. Reduce the first failure per encounter, never one-shot a full-health hero, preserve completed anchors and restart a fair timer. Save the first-failure allowance, timer, progress, detached crystals and flight.
6. On success, rupture the Heart and expose it. Allow nine seconds of +50% incoming damage. Close the first opening early at 35% health. The Heart can die during any subsequent opening.

## Attacks

- **Cosmic Pulse** contracts the disk, charges for about one second and releases 14–18 slow crystalline shots with walking gaps. Give melee users time to move. Layer an offset wave and later staggered pulses.
- **Gravitational Wells** fracture the floor for about 1.5 s before opening for about 2.5 s. One at first, then up to two, then up to three. Test a 3.5 m attraction radius, a 0.8 m damage core and combined attraction limited to 30% of base walk speed. Pull is strongest at the center. Dashing briefly breaks attraction. Dust and fragments spiral in. Disperse all wells before charging the beam.
- **Oblivion Ray** rotates toward the hero. Debris accelerates into a white-violet point. Start with 1.5 s charge, 0.8 s targeting, 0.5 s locked tell, 2 s sustained beam and 2.5 s recovery with continued absorption. Later use a slow limited-angle sweep with clear direction and eventually a wider sweep. Preserve melee escape, bounded damage ticks and a real aim lock. Use a white-hot center, layered rotating violet energy, bent light, moving debris, fading floor scar, and a distinct charge and release sound.
- **Orbital Barrage** gathers columns, rocks and broken stairs into orbit. Indicate the trajectory before each launch. A single volley evolves into successive groups in alternating directions.
- **Accretion Disk** begins after the first rupture. Three slow spiral arms of separated orbs allow walking with the rotation or slipping between gaps. Avoid sudden reversals.

## Scheduling and validation

Use deterministic scheduling that tracks lingering shots, wells, pull and safe movement over time. Never overlap attacks during new visits. For each proposal check an escape path over time using player radius, collisions, available movement, active wells and upcoming shots. Delay or choose another attack if necessary. Check anchor reach and dash availability across representative positions. No damaging patterns persist into Consumption.

Exercise all heroes, Blade and Gun, passive and automatic hits, burst and delayed damage, first and repeated timeouts, last crystal in flight, interrupted strikes, core loss, a third opening, death, repeat clears, Void Floor 5, Continue, both languages, controller, normal, low and reduced settings. Keep the simulation independent of graphics and audio. Confirm restored states, profile migration and exactly-once grants. Recheck the old rehearsal seeds and Continue samples honestly with the new boss.

## Payoff and production

Grant on first clear without requiring a pickup. Test a skippable sequence in which hostile shots become harmless, the disk stops, and the ruins tremble and collapse into a point. Briefly quiet the scene before a violet burst. The surviving miniature black hole is absorbed by the hero as a fragment of the Abyss and introduces the Gun form. Shorten repeat victories. Preserve progress on Continue.

Hold effects to the new Vent, Wave, Void and Rune Explosion quality. Use 3D meshes, particles, distortion, rotating debris and restrained floor response. Support low effects and reduced motion. Sound should distinguish heartbeat, gravitational pull, beam charge and release, escalating anchor cracks and rupture. Bake new model motion into VAT. Warm the shipped paths, verify in the exported player and show the owner the boss in motion. No additional paid model jobs are authorized.

Local references on D are `Enemy-review-015/Void-bosses-2.png` (right panel) and `Enemy-review-015/Void-dark-owner-reference.png`. Keep source references, captures and profiles outside the game pack.
