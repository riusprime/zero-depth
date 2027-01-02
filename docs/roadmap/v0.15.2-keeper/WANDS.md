# Fifteen choices for the Keeper

**Research only.** No new modifier, replacement, spell, change to socket limits or draw-weight adjustment from this list went into the game. Your choices are the next design input.

**I would start with Parallax, Tether and Inlay.** Parallax makes movement matter on a boss, Tether lets a player set up a chase, and Inlay gives wand order a visible purpose. For the specific five-of-eight experience, I would test Parallax and Tether together first.

## Why this mix

A controlled survey at loop 2, floor 2 reproduced a problem with the pool. Pick Void first and the available slots have room for **six compatible new cards including Void**. Keeping the default Orbs reaches seven. The other eight forms each need both Free cards to reach eight by the same route. Prism, cards kept from another form and special rules can change that ceiling. The [full catalog and form-by-form survey](CATALOG.md) separate compatibility, held-only cards, passives, automatic spells and the 38 existing fusions.

- **01–09** are new Free modifiers. Each takes one wand slot and avoids the Pattern, Secondary and Element caps. Some require a particular spell or trigger.
- **10–12** change a limited choice. Rudder would replace Swirl in fresh picks. Relay Post uses a Secondary slot. Aperture uses the Pattern slot.
- **13–15** are new automatic spells. Their four-slot inventory is separate. They broaden builds without filling the wand.

## What informed the designs

**Magicraft** · The developers describe Connect spells that let a cast on the left trigger a spell on the right, and Boundary Stone changing the job of the following slots. Inlay takes one readable relationship from that idea. A visible pointer selects an existing Element for a fan. No extra spell chain is needed. [Magicraft 1.0 update](https://store.steampowered.com/news/app/2103140/view/4476108195413098718)

**Magicraft builds** · A community analysis of Volley shows how simultaneous casting, grouping and nested payloads can turn a cost benefit into a multiplier. The danger here is counting Twin, Split, Echo and every damage tick as new opportunities. Parallax, Inlay and Vault spend one charge for the whole attack. [Magicraft spell mechanics and Volley](https://steamcommunity.com/sharedfiles/filedetails/?id=3477176826)

**Noita** · The community reference distinguishes an impact, a timer and the end of a projectile’s life as different moments to release a payload. Dead Letter listens to one missed attack finishing. A returning Glaive has to finish both legs, and an individual missed pellet does not qualify. [Noita Wiki on trigger payloads](https://noita.wiki.gg/wiki/Trigger_payload)

**Spell Disk** · Sunpeak Games describes a disk condition that activates a linked spell, including a fire-triggered example. Guiding Star links weapon targeting to a scheduled spell. Double Toll reverses that relationship by letting a spell set the timing for a weapon hit. [Spell Disk developer press kit](https://sunpeakgames.itch.io/spelldisk-presskit)

## How to read the numbers

All values are first-pass hypotheses. Three values mean modifier ranks I–III. Five values mean automatic spell levels I–V. A percentage hit uses the weapon’s base hit with the player’s damage bonus, before duplicate shot counts, repeated ticks or critical rolls. An attack means one legal firing action and all its descendants. Effects caused by these cards do not trigger each other unless a specific interaction is listed. The cost label estimates implementation and performance risk. Nothing here has been benchmarked as an actual card.

## Combinations to compare

- **A full Void wand · 01 + 02**  Void, Twin, Split, Big Shot, Frost, Bleed, Parallax and Tether. Keep the four-shot fantasy and add positioning decisions in both empty slots. Check whether a pin actually triggers before the pull holds a target still.
- **Cold front · 03 + 04**  Wave, Frost and Inlay prime the fan at the front of a pack. Eddy buys time to escape fire from the back line.
- **Close-range control · 02 + 05**  Hot Ring hits set Pressure Brand. A well-timed Vent can push a pursuer beyond the tether and pull it back.
- **Aimed artillery · 06 + 11**  Set a Relay Post with Laser. Fire across a lane to catch an enemy wind-up with Counterseal.
- **Escape and return · 07 + 08**  Use a Glaive and dash toward a missed attack’s spark. Movement arms Vault for the next hit. The recovery blast cannot trigger Vault.
- **Moving storm · 09 + 13**  Guide Blizzard onto a retreating enemy. Aim a shot through Glass Garden as the group crosses the flowers.
- **Steering practice · 10 + 12**  Shape a Wave by moving, then bend it toward the far edge. The two effects use different sockets. Taking Aperture gives up Twin.
- **Beat the heat · 14 + 15**  Run the fox’s path to line up a Glaive, then time the return with the bell. The fox pauses primary heat gain without triggering Vent.

## The fifteen candidates

### 01 · Parallax

**Free · Add · Footwork**

> Hit a foe, move 2 m sideways, then hit it again to cut a line through the pack.

**Example**  Tag the Breaker from the doorway. Strafe left and hit him from the new angle. A 4 m cut passes through him and the two hounds beside him.

**Upgrades**  The cut deals 40/55/70% of a reference hit. The sight line lasts 3 s. The cut runs across the original line of fire.

**Synergy**  Twin can tag the target while you escape. With Void, the origin is your position at launch. Old aura ticks cannot fake movement.

**Overlap check**  Stress Mark rewards a weak face. Parallax rewards a change in your firing position and can cut neighboring enemies.

**Abuse case**  Keep one target and the original shot direction. Require two different attacks and a 1 s recovery. A dash counts once. Pulls and teleports forced by a boss do not count.

**Performance risk · Low**  One stored line. Test enemies against a short segment only on a successful cut.

**Eligibility**  All ten forms. Count the Keeper’s own shot on Wisps. Continuous fire compares distinct launches, never repeated ticks of the same attack.

### 02 · Tether

**Free · Add · Control**

> Pin a foe to its spot. If it moves 2 m, snap it back. Against a heavy foe, move 2 m yourself to trigger the hit.

**Example**  Shoot a hound as it turns away. The tether catches its leap, giving you time to get out of the landing lane.

**Upgrades**  One pin for 2.5/3/3.5 s. A snap deals 45/60/75%. On an immovable target, reach the same threshold yourself for a damage-only snap.

**Synergy**  Bleed rewards the initial run. Pressure Brand can force a snap on a movable enemy.

**Overlap check**  A Harpoon reels toward the hero. This pins a foe to a location and rewards predicting where it will go.

**Abuse case**  Three seconds between pins. Respect walls, elite control resistance, boss immunity, sealed doors and scripted moves. No extra damage on a second crossing.

**Performance risk · Low**  One short-lived target ID and anchor. Check actual movement. Sweep the return against solid geometry once.

**Eligibility**  All ten forms. Forbids moving a boss, objective or scripted enemy.

### 03 · Eddy

**Free · Add · Defense**

> Hit an enemy within 4 m to slow ordinary bullets around the impact for 1.4 s.

**Example**  Hit the front hound while Needles fire from behind. Their shots slow as they cross the patch, leaving an exit through the volley.

**Upgrades**  The 2 m patch slows bullets by 25/35/45%. One patch every 4 s. Bullets recover their original speed on leaving.

**Synergy**  Ring catches close threats. Wisps can buy breathing room while you aim elsewhere.

**Overlap check**  Event Horizon captures shots. Field Hospital blocks them. These bullets remain dangerous, and you still have to dodge.

**Abuse case**  No boss patterns, beams or scripted shots. No stacked slow, extended lifetime, permanent drift or combat rewards from slowing bullets.

**Performance risk · Medium**  Keep one circle and one per-tick speed factor. Compare a 200-shot volley with and without it. Preserve swept collision.

**Eligibility**  All ten forms. Mist stays below attack telegraphs and projectile outlines.

### 04 · Inlay

**Free · Add · Wand order**

> Hit two enemies with one attack. Your next hit fans out the next Element on your wand.

**Example**  Place Inlay before Frost. Pass Wave through two enemies. The next cast releases a cold fan at the first contact. Move Inlay before Fire to change the fan.

**Upgrades**  The fan reaches 2/2.5/3 m, up to 3/4/5 targets. Apply one base status per target. Lightning deals one small shock to each.

**Synergy**  Pierce can arm this with Orbs. Venom in the next Element slot spreads a first stack before the pack has time to separate.

**Overlap check**  A normal Element affects the weapon. Inlay lets the player choose one element for a separate, aimed fan by rearranging cards.

**Abuse case**  Scan right to the next active Element, wrapping once. Only one charge. A fan cannot rearm itself, start a chain or double a fusion. Disarm if the selected Element changes.

**Performance risk · Medium**  Resolve the chosen element on loadout changes. Track only two unique enemies per attack. Cap target checks and share the normal status budget.

**Eligibility**  Require a compatible Element and a way to hit two targets in one cast. Show the selected element on the card. Hide if either requirement is missing.

### 05 · Pressure Brand

**Free · Add · Heat**

> Hit enemies while Hot to brand them. Vent to blast branded foes away from you.

**Example**  Brand three pursuers with a hot Wave. Face them from the open doorway and Vent. Enemies caught against the wall take a second impact.

**Upgrades**  Up to 2/3/4 brands last 3 s. The branded shove replaces the standard push with up to 2.4 m. Deal a 40% blast and up to 40% more on wall contact. An immovable target takes one 60% hit.

**Synergy**  Thermal Edge starts the setup earlier. Tether turns a shove into a snap.

**Overlap check**  Pressure Valve banks a future jet. Heat Sink scales Vent. Pressure Brand selects targets with your weapon before you Vent.

**Abuse case**  Spend the marks once on a successful Vent within the normal radius and line of sight. A snap ends the shove. Resolve at most one wall impact. Scripted and protected actors never move.

**Performance risk · Medium**  Store at most four IDs, clear on room change and use short wall sweeps when Vent resolves.

**Eligibility**  All ten forms with an active heat system. No offer when Vent is disabled. See how immobilized targets read.

### 06 · Counterseal

**Free · Add · Timing**

> Strike a foe during its wind-up to break a normal attack. Bosses take a bonus hit instead.

**Example**  Watch for a Needle’s tell and interrupt the shot. During a Gatekeeper wind-up, score the bonus while still needing to avoid the punch.

**Upgrades**  One seal every 6/5/4 s. On immune enemies and bosses it deals 60% without interrupting. A miss does not spend the seal.

**Synergy**  Lance can be released at the right moment. A quick Orbs build can switch to a new target as soon as its warning appears.

**Overlap check**  Parry Edge removes a projectile at contact. Counterseal rewards aiming at the source before it fires.

**Abuse case**  Only the first direct contact from an attack started during an eligible tell counts. Exclude hazards, invulnerability, phase transitions and automated descendants. Keep every boss cue.

**Performance risk · Medium**  Use a small explicit list of interruptible states. Cancellation must clear the corresponding warning, hit and sound together.

**Eligibility**  All ten forms. Wisps keeps the manually aimed Orbs. Only those direct shots can spend the seal, never the automated shots.

### 07 · Vault

**Free · Add · Mobility**

> Travel 6 m, then land a hit to launch a foe and slam it down in a small circle.

**Example**  Loop around a pillar while firing Seekers. The charged hit drops the lead enemy into a knot of pursuers.

**Upgrades**  The slam hits a 1.6/1.9/2.2 m circle for 55%. Against a heavy target the impact stays on the ground.

**Synergy**  Onrush pays for moving. Void gathers targets under the landing point.

**Overlap check**  Kinetic Dash deals contact damage. Vault lets you bank movement and decide where the next ground impact happens.

**Abuse case**  Count voluntary travel during combat only. No credit for spawn travel, forced pulls or idle running into walls. One stored slam. Keep the physics body grounded and apply normal resistance.

**Performance risk · Low**  Accumulate accepted movement and apply one area query. Use a short visual lift with a stable shadow and a motion-reduced pose.

**Eligibility**  All ten forms. One stored token per hero, even when 72 shots are live.

### 08 · Dead Letter

**Free · Add · Recovery**

> A missed attack leaves a spark for 4 s. Step near it to fire a wide blast along your aim.

**Example**  A Glaive misses on both legs. The spark appears at its farthest point. Dash to that spot, then aim the blast at the pursuers.

**Upgrades**  A 60/80/100% fan reaches 4 m. Collect within 1.25 m. A spark can appear once every 3 s.

**Synergy**  Ricochet gives a missed shot a distant destination. A dash or Blink can collect the spark.

**Overlap check**  Wall of Needles sends missed shots back on a later hit. Here the player chooses whether to move for a single directed payoff.

**Abuse case**  Require zero direct hits across the entire attack. Store a Glaive’s outbound turning point. Only entering from outside the collection radius counts. No reward from a single missed pellet or while out of combat. Use reachable ground.

**Performance risk · Medium**  Track one eligible attack until it finishes. Always discard on room exit. At most one spark. No per-pellet tracking list.

**Eligibility**  Only attacks with a clear end and a reachable endpoint. Test Orbs, Glaive, Lance, Wave and Seekers first. Suppress unsupported cases.

### 09 · Guiding Star

**Free · Add · Spell pairing**

> Your first hit marks a foe for your next area spell. Its center follows that foe briefly.

**Example**  Mark a retreating Mender before Blizzard fires. The storm follows it out of the doorway, chilling the reinforcements.

**Upgrades**  The chosen spell follows for 1/1.5/2 s, then settles. Tracking speed caps at 4 m/s. Range and spell damage are unchanged.

**Synergy**  Blizzard stays on a retreating group. Venom Orb can track a charging enemy after the pool lands.

**Overlap check**  Homing bends a projectile. This moves the center of one timed spell and changes which enemy the player chooses to hit first.

**Abuse case**  Only one live mark. Keep it for 4 s. If the target dies, vanishes or crosses cover, keep the last valid point or fall back to normal targeting. No spell-to-spell recursion.

**Performance risk · Medium**  Attach one existing spell center to one target with bounded motion. Preserve all original damage ticks.

**Eligibility**  Any Keeper form, but require Blizzard or Venom Orb initially. Do not silently relocate self-centered spells, Meteor warnings or summons.

### 10 · Rudder

**Secondary · Replace Swirl · Steering**

> Turn your aim to bend a shot once during its flight.

**Example**  Fire along the left edge of an obstacle. Rotate your aim right to curve the shot toward the archer behind it.

**Upgrades**  Allow up to 25/40/55° of manual turn during the first 0.6 s. Keep actual speed, spread and lifetime.

**Synergy**  Steer a Glaive on the outward leg and move to line up its natural return. Split children inherit the final direction.

**Overlap check**  Swirl adds randomness. Rudder trades that for steering. Homing chooses enemies automatically. This replacement is worth testing for control, with no claim that Swirl is weak.

**Abuse case**  Limit the turn to one shared budget per cast. Clamp sharp input changes. Do not combine with automatic Homing. Keep old Swirl on existing saves.

**Performance risk · Medium**  Sample the stick once per tick, then rotate the eligible group. Check sweep accuracy and aim costs with a full screen of Void shots.

**Eligibility**  Begin with Orbs, outward Glaive, Wave and Void. Exclude beams, mines while parked and autonomous forms. Keep the legacy ID readable.

### 11 · Relay Post

**Secondary · Add · Origin**

> Hit with Vent, then shoot a foe to plant a post. Your next two attacks fire from there.

**Example**  Vent near a pack and shoot the far side of the room. Sidestep while your next two attacks come from the impact point.

**Upgrades**  The next direct hit within 5 s places the post. It lasts for 2/2/3 launches, expiring after 4/5/6 s without a launch. Each launch refreshes that timer. Your aim still chooses the direction.

**Synergy**  A posted Laser can rake a lane as you move to safety. With Twin the entire pattern uses the same post.

**Overlap check**  Dodge Imprint uses an earlier hero position. Engineer devices attack independently. Here you choose a new launch point by landing a shot.

**Abuse case**  Post and target must remain visible and in the current room. Fall back to the hero on loss of sight. One post, no post-to-post recursion and no wall bypass.

**Performance risk · Medium**  One anchor and line-of-sight check per attack. Give it a distinct launch flash. Expire it on a door seal or form change.

**Eligibility**  Start with Orbs, Laser, Lance, Void, Seekers and Wave. Keep Ring, Rune Explosion, Glaive and Wisps hero-bound until separately designed.

### 12 · Aperture

**Pattern · Add · Stance**

> Stand still to focus a narrow hit. Move to open it into a broad, lighter attack.

**Example**  Stand for half a second and send a concentrated Wave at an elite. Start running to sweep a wider group while you escape.

**Upgrades**  After 0.5 s still, use 70% width and 120/130/140% damage. In motion use 150/165/180% width and 80% damage.

**Synergy**  Big Shot makes both stances stronger. Switch from clearing a doorway to concentrating on the last enemy.

**Overlap check**  Big Shot changes size and speed together. Aperture switches the trade with movement, costs the Pattern slot and competes with Twin and Halo.

**Abuse case**  Sample voluntary movement at attack start, with a stick dead zone. Never multiply damage twice for the same beam, return or lingering aura. Cap final area.

**Performance risk · Low**  One stance per cast and two reticle widths. Change the same hit shape the art represents.

**Eligibility**  All forms with adjustable width or radius. Exclude Wisps initially. For Void, alter the damage aura only, with unchanged pull radius.

### 13 · Glass Garden

**Auto spell · Add · Terrain**

> Every 14 s, grow three glass flowers ahead of you. Shoot one to burst it into a fan of petals.

**Example**  Plant a row across a doorway. Fire through the middle bloom as enemies enter, then save an outer bloom for the next group.

**Upgrades**  Across five levels the fan deals 30/38/46/55/65 damage. Flowers last 6 s. The last two levels add a fourth flower.

**Synergy**  A Laser or Wave can wake a whole row. Put a Void through the first flower to draw the pack closer to the next.

**Overlap check**  Calving Tide requires its second Wave. These are independent, passable spell targets that react to different weapons.

**Abuse case**  Flowers cannot block movement, consume a shot, attract aim assist or trigger other flowers. One activation per bloom. A missed row fades without reward.

**Performance risk · Medium**  At most four points, each with a small trigger. Use one cone test and decorative petals per bloom, with no physical shard projectiles.

**Eligibility**  Separate spell slots. Require an attack that can deliberately cross a flower. Place only on reachable ground with room for the objective.

### 14 · Lantern Fox

**Auto spell · Add · Pursuit**

> Every 16 s, a fox runs toward an open flank. Cross its path to fire without building heat for 1.5 s.

**Example**  Follow the fox through a gap while your heat is high. Turn toward the pack and keep firing through the short window.

**Upgrades**  A 4 s path grants 1.5/1.8/2.1/2.4/2.7 s of firing protection. After you cross, the timer runs even if you stop shooting.

**Synergy**  Rapid Fire can make full use of the window. Lance suppresses only the charge ticks that overlap it when heat is settled at release.

**Overlap check**  Fast Hands shortens a cooldown. The fox creates a moving choice between a new firing lane and holding your ground.

**Abuse case**  Protect primary firing ticks only. No heat refund, free Vent, skill discount or effect on an existing stall. Overlap never grants more time because of Twin or Split.

**Performance risk · Medium**  Use one path from prevalidated room points and at most two short segments. Show the path in reduced motion without a moving camera.

**Eligibility**  Require heat. Respect closed doors and pits. Never route through the boss barrier. If no valid flank exists, retry later without consuming the spell.

### 15 · Double Toll

**Auto spell · Add · Rhythm**

> Every 12 s, a bell marks two beats. Land a weapon hit on either beat to strike the target with thunder.

**Example**  The first chime approaches while a Glaive flies out. The return hits on the second beat. With practiced timing you can score both.

**Upgrades**  Two beats 1 s apart after a 0.8 s warning. Each strike deals 24/31/38/46/55 damage. A visible ring and a 0.4 s window support silent play.

**Synergy**  A returning Glaive can catch both beats. Counterseal rewards aiming at a wind-up at the same time.

**Overlap check**  Bellringer rewards resting. Third Strike counts attacks. Double Toll rewards timing on a visible clock that keeps running between hits.

**Abuse case**  One strike per beat across all targets. Require a direct hit. Aura ticks, extra thunder and automatic spell hits cannot retrigger it. Pause the cue with the game.

**Performance risk · Low**  Two scheduled windows and a single target lookup. Use a soft sound and a small HUD pulse. No screen flash.

**Eligibility**  All ten forms. Allow aimed Orbs on Wisps, with direct first contact only on persistent casts. Cooldown reductions change the next pair, never the gap between beats.

## After you choose

1. **Write a compatibility table for each pick.** Cover Orbs, Laser, Void, Lance, Rune Explosion, Glaive, Seekers, Wave, Wisps and Ring. Test every Pattern, Secondary, Element, Free card, relevant fusion and Starbound repeat. State the origin, trigger, timing, damage, exclusions and held-card behavior for both pick orders. Scope Duelist, Summoner and Engineer separately.
2. **Make the rules visible.** Show the selected element, attack state or time window without requiring audio. Keep boss warnings readable. Hide an offer when its prerequisite is missing. Decide how changes of form, a fusion, a locked socket and a mid-trigger Continue should behave.
3. **Measure the first two loops.** On matched seeds, compare compatible open slots, time to seven and eight filled, forced replacements, duplicates, skip rate and useful choices. Compare against keeping Swirl before removing any card. Do not treat a filled but inactive socket as progress.
4. **Stress the strongest builds.** Test each supported level, overtuned late loops, the 72-shot scene and a single armored boss. Keep damage and repeat ownership deterministic, test simultaneous triggers and verify CPU, GPU and telegraph visibility. Any replacement must preserve saved builds and replay identifiers.

## Review questions

- Which numbers are worth building first? A pair of Free cards provides the cleanest test of whether Void can fill the wand without sacrificing Twin or Split.
- Should Rudder compete alongside Swirl for one playtest before a replacement decision?
- Would you want the new spells to be Keeper-only during testing or open to other heroes after compatibility checks?
