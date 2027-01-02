# Zero Depth 0.15.2 — Keeper implementation plan

**Approved Keeper playtest work.** This plan combines both playtests and the follow-up decisions. Original item numbers stay in place for review. New items 35 and 36 cover the hall portal and elite roster.

**Phase 1** covers gameplay, visuals, sound, encounters and the recap. Leave the Void shop as it is. Implement the Fusion Altar independently. **Phase 2** covers the Hollow Crown finale and 15 wand proposals. The owner subsequently selected [Accelerator, Expansion, Shotgun, Burst and Rewind](MODIFIERS.md). Preview 6 includes only those five additions. The final gate mesh is deferred.

### Follow-up decisions for Preview 6

**Models.** The supplied Mender, Iron Duelist, Standard Bearer, Rampart and Harpooner replace their first designs. Use named Skeleton3D hierarchies with weighted meshes and animation baked at 60 Hz. The Duelist alternates a charged chop and forehand with a rising strike and reverse. Add inertia to the Mender’s robe and hood and to the Bearer’s cape and standard. The [art handoff](ART.md) records the live poses.

**Delivery.** Build a private Windows preview. Verify startup, loading and the supplied assets without further playthrough simulations. The owner will judge encounter balance. Keep the existing energy barrier and leave the shop unchanged.

### 01   Keep shard stacks local and reconcile the wallet

**Reported during heavy Void use.** About 20 shards showed after many kills. On leaving the floor the count appeared to jump by 2,000 while showing 3,000 lost. Treat those figures as estimates. The portal collects remaining drops before applying the 50% carry rule.

**Fix the distance rule.** At 24 stacks the current code can merge across the map. Keep the 0.5 m merge radius as the starting point even at capacity. Preserve distant drops at the kill site until pickup or floor exit. Test either side of the radius, 5 m and 7 m apart and across rooms.

**Verify every credit once.** Compare Void and ordinary kills below and above 24 stacks. Trace kill value, merges, visible drops, pickup, spending, HUD and portal totals. Show auto-collected, lost and retained amounts separately if the math is right but unclear.

### 02   Remove legacy projectile visuals from every boss

**Start with Hive Lens phase 3.** Record the long barrage at normal and reduced effects. FireballViews can draw an old core and trail when the pool fills, then retry. Remove that option for bosses. Give each shot a cheap version of its current silhouette from its first frame. Shed particles before the core. No darts, missing shots or mid-flight swaps.

**Check every phase and volley.** Cover Gatekeeper, Brood Mother, Siege Engine, Warlord, Hive Lens, Foundry, Tidecaller, Twin Wardens, Clockwork Judge, Lantern Shade, Graftheart, Tollmaster, Silk Leviathan, Heart of the Abyss and all Hollow Crown forms. Repeat with mixed regular enemies. Verify position and damage timing by shot ID.

### 03   Simplify the basic Fire floor mark

**Keep only the floor texture.** Remove the standing flames and halve the mark’s width and length. Preserve existing burn behavior, duration and the separate Burning Ground spell. Check a second enemy crossing the patch and flag any mismatch with the visible edge. This change applies only to the basic attack’s residue.

## Void firing rate, elemental animation and performance

### 04   Reduce Void attack speed by 25%

**Keep the damage and flight speed.** Set the base firing rate to 75% of its current value. In gun_void.tres, increase the launch interval from 0.60 to 0.80 seconds, or 36 to 48 ticks at 60 Hz. This gives 1.25 launches per second before modifiers. Leave the damage multiplier, 5.4 m/s travel speed, 0.30 s aura tick interval and pull strength intact.

**Protect the single-shot feel.** Compare timestamps for held fire, repeated taps and alternating inputs. No input should bypass the cooldown. Check legitimate speed upgrades separately. Twin and Split can create extra projectiles per launch. Do not count those as extra trigger presses.

### 05   Animate the black hole itself for each element

**Fire is the quality benchmark.** Build a burning black hole. Hot gas stretches as it accelerates around a dark center, folds inward and vanishes. Bright filaments split and reform across the disk. A hit sends a short thermal pulse through the ring. Animate ignition, travel, contact and collapse as one continuous effect.

**Give each supported element its own motion.** Lightning forks through the warped disk and reconnects across the center. Frost grows facets along the rim that shear inward. Venom forms rolling eddies that bubble and collapse. Bleed stretches into red streams that spiral down the lens. Preserve plain Void as the reference.

**Review without the trail.** The element must read from the body alone, even at low speed. Reject sliding photographs, orbiting icons and tint-only variants. Compare each version with its basic attack, then check mixed builds, dark rooms and reduced effects. Keep the black center and damage radius legible.

### 23   Keep extreme Void builds possible later

**Reported on floor 2 of loop 2.** Void with Twin and Split produced roughly 72 simultaneous black holes. The build was fun but overwhelmed enemies too early. Frame rate sometimes dipped to about 70 FPS. Treat those numbers as estimates from play.

**Keep the late-game payoff.** After item 04, compare Void alone, each modifier separately and the full combination at equal build strength. Record when shot counts multiply and how quickly bosses fall. If it peaks too soon, try delaying the strongest multiplier. Leave extreme builds achievable later.

**Profile the same room.** Record frame times, CPU costs for pulls and hits, and GPU costs for lenses and animated elements. Recreate the 72-shot burst. Compare against ordinary fire and reduce decoration before sacrificing visible cores or changing hit behavior.

## Local sound, the Power Beacon and Blink

### 06   Make ordinary sounds fade with distance

**Use player-to-source distance.** Apply one continuous volume curve to ordinary world sounds, including enemy actions, healing and secret-room cues. Keep full volume through 10 m. Reduce it by five percentage points per additional meter, reaching silence at 30 m. Recalculate while a sustained sound is playing.

**Listening checkpoints.** At 10 m expect 100% volume, at 15 m 75%, at 20 m 50%, at 25 m 25% and at 30 m or farther 0%. Use linear gain for these percentages. Walk toward and away from the same cue to check that changes are smooth.

**Mender.** Keep the existing heal sound. Use the healer’s position and restrict it to the player’s room. Apply the distance curve inside that room. Test opposite sides of a wall, entering and leaving mid-heal, and several healers at once.

**Boss exception.** Keep boss attacks audible throughout the arena, including its far corners. Bypass the ordinary cutoff. Try only a mild reduction at extreme range if needed. Keep music and interface cues independent of world distance.

### Restore landing impact and remove metallic sounds

**Spawn.** AudioEvents can select the arrival swell instead of platform_land. Give first-floor foot contact one audible impact, synchronized to landing. Check a fresh start, restart, later platforms and reduced motion for missing or doubled cues.

**Enemy impacts.** Replace metallic clangs throughout the normal hit and attack sounds. Start with the Warden and Shield Bearer, then check armor, shield blocks, critical hits and repeated strikes across the roster. Preserve distinct feedback for a block and a damaging hit.

**Void.** Keep the low scrape. Isolate launch, hum and impact, remove the high ringing layer at its source, then listen again with overlapping shots.

### 07   Show the Power Beacon payout

**Animate the charging altar.** Pulse with charge progress, pause when the player steps out, then flash on completion. Pop up the earned card’s icon and name for about two seconds without pausing play. Use the actual grant in Events.advance, including a fallback reward. Verify one grant and one popup after resuming a partial charge.

### 22   Show Blink’s second recharge

**Keep the corrected charge count.** The HUD now reflects one available Blink correctly. It loses the countdown for the next charge because AbilitySquares clears the time remaining whenever Blink is usable.

**Show readiness and recharge together.** At zero charges, show the normal cooldown. At one of two, keep the icon ready and display a separate timer or filling ring with seconds for the missing charge. At two, clear the timer. Spend one midway through recharge and verify the timer follows the actual ability. Check single-charge builds too.

## Enemy behavior, animation and combat UI

### 08   Give the Scrap Hound a reliable pounce

**Why it can circle forever.** The attack currently requires a rear angle while the player is attacking. A hit can also interrupt the windup or charge. A Keeper facing the pack can deny both opportunities.

**Change the sequence.** Circle briefly, feint away, turn and crouch, then commit to a fast leap down a marked lane. Prefer the flank but allow a timed frontal attempt when the path is clear. Lock direction before takeoff. Give the player time to sidestep or kill it, then let the hound recover before another attempt.

**Check contact.** Test a stationary player, constant fire, kiting, walls and several hounds. A surviving hound with a clear lane must try to attack. A connected leap damages once. A clean dodge takes no damage.

### 09   Make the Breaker the signature heavyweight

**Rebuild the walk frame by frame.** Key heel contact, weight settling, passing foot, push-off and opposite contact. Let the hips lead the shoulders and heavy arms follow. Inspect both sides in slow motion. Plant feet without sliding as speed changes or the giant turns.

**Sell the weight of each blow.** Animate the basic strike, shoulder charge and hammer impact frame by frame. Drop the hips, plant the rear foot, drive through the target and let momentum carry the arms into recovery. Match footfalls, impact sound, shockwaves and first damage to the contact frames. Review in slow motion and at game speed.

**Raise effective HP.** The base is 1,250 before scaling. Trial 1,500 and 1,750 after the Void adjustment. Compare encounters by floor with average, strong and extreme builds. Choose the smallest increase that regularly lets the Breaker threaten a strong build with a full attack. An exceptional build can still melt it.

### 10   Let the white damage strip catch up

**Use a 0.1 s hold.** Start it only on the first hit of a burst. EliteBar currently restarts a 0.4 s hold on every hit. Try a 0.2 s drain that keeps moving under continuous fire. Test rapid Void ticks, one large hit, healing and death. Keep the true fill immediate and other bars unchanged.

### 11   Reserve space for curse drawbacks

**Keep the downside inside the card.** Measure the wrapped benefit and give the drawback its own bottom region with a gap. Check PickPanel and StoneCard with two, three and four-plus lines, long costs, English and Spanish, small screens and larger text. All lines must remain legible without overlap or clipping.

## Elite roster — four existing and four proposed

### 36   Bring the roster to eight

**Scope.** The project has four elites and nine biome definitions, including the Void. Eight matches the number of regular biomes. Elites can appear across compatible biomes. Use room size and available escape space when choosing an encounter.

**Keep the existing roles distinct.** The Breaker supplies weight and close-range pressure. The Rift Hunter ambushes like an assassin. The Conduit controls sightlines with its beam. The Fault Regent drops paired slabs that force a precise sidestep.

### Four additions to prototype

**5   The Iron Duelist, a warrior.** A tall fighter with a split shield and a short sword takes two measured steps, raises its guard and lunges. Its follow-up sweeps to the shield side. Step behind its sword arm to punish the exposed back. Use a cloth snap and a low thud for impact.

**6   The Rampart, an elite Charger.** Give it a low, broad silhouette, a heavy forehead plate and four powerful legs. It paws the ground, commits to a lane and banks once toward a second marked lane. Bait a wall impact to expose its flank. Its threat comes from speed and steering. The Breaker keeps the hammer and shockwaves.

**7   The Standard Bearer, a support elite.** It plants a banner that gives nearby allies a temporary guard. Break the banner to stagger the bearer, or lure the group outside its radius. When isolated, it pulls the standard free for a wide, clearly signaled staff sweep.

**8   The Harpooner, a ranged hunter.** A long hooked arm fires a tether along a marked line. A visible tautening motion precedes the pull. Step behind cover or dash across the slack line to escape. A missed hook leaves the hunter braced and vulnerable while it reels in.

### Art handoff and encounter checks

**Prototype first.** Build simple placeholders with clear silhouettes, correct reach and readable windups. Try each in open and confined rooms, alone and with ordinary enemies. Confirm that each changes the player’s movement and leaves a reliable counter.

**After the designs settle,** prepare 2D reference images for the four additions. You’ll create the final models in Tripo AI. Match the placeholder scale, attack origin and floor contact when replacing them. Keep these names and abilities provisional until review.

## Character art and room visibility

### 12   Match the Divine Hollow Crown robe

**Use the same shot for all comparisons.** Capture the Keeper in Divine Hollow Crown beside the Summoner, Engineer and Duelist. Match camera, pose, exposure and room light. Compare the wardrobe with live play in a bright room and a dim Void room.

**Isolate the cause before changing the art.** Compare texture resolution and filtering, normal detail, roughness, cloth highlights, shadow response and rim light one at a time. Check EpicRobeView and each character’s material overrides. Transfer the settings that improve fabric depth while keeping each class’s colors and silhouette.

**Review in motion.** Check folds, seams, trim and readable highlights at gameplay zoom while idle, turning and attacking. Reject flat cloth, blown highlights and flickering edges.

### 13   Replace the Mender model

**Create the 2D concept first.** Show the Mender from the front, side and gameplay camera, with a clear healing pose and beam origin. Use the approved image for the Tripo AI model. Preserve support colors, scale and healing readability. Verify rigging, crowds, shadows and the Codex preview.

### 14   Try a subtle glow on decorative crystals

**Keep the biome colors.** Add a faint emissive edge and a little reflected light at the base. Compare bright and dark rooms, including busy fights. Keep this change easy to revert if crystals compete with pickups, gold objectives or attack warnings.

### 15   Keep every wall opaque

**Exclude interior and perimeter walls from fading.** Only large freestanding props in the middle of rooms may fade when they actually hide the character. Restore them immediately when the view clears. Walk the bottom edge, corners, inner walls and doorways. Test tall props against low objects and mere contact.

### 16   Stop the Hollow Crown beam clipping at walls

**Reproduce from the top left and top right.** Move through the positions where the beam sometimes stops at wall height. Use the usually correct bottom corners as controls. Inspect the beam’s bounds, depth, camera clipping and masks. Keep the base anchored and the full column visible above the wall from every angle. Recheck after portals and restarts.

### 35   Remove the violet circle around the hall portal

**Leave the portal by itself.** Remove the flat 2D circle rotating around it. Keep the portal surface, beam and interaction intact. Verify idle, activation and return visits. This change is separate from the floor circles used to charge the three Void pillars.

## The Void floor and the Fusion Altar

**Chosen objective.** Find and charge three pillars to remove the barrier guarding the Heart. Each charge should change something visible at the gate. Preserve the Void gun unlock and epic end reward, and give repeat visitors another reason to risk the hard path.

### 17   Replace the ordinary door with a Void barrier

**Remove barrels throughout the Void.** Check layout generation, breakable objects and decorative props. Verify that no room objective or reward relies on a missing barrel. Keep other biomes unchanged.

**Make the gate a field of energy.** Suspended stone fragments frame a moving veil of darkness. Three luminous strands bind it across the passage. Each charge breaks one strand. On the third charge the field dissolves and the way opens. You can make the frame in Tripo AI. Animate the energy and collision separately from the model.

### 18   Charge one pillar in each of three dedicated rooms

**Placement.** Put a Tripo AI pillar at the center of each of three distinct reachable rooms. Reserve a clear circle around each one. The rooms must be accessible in any order before the gate opens. Mark discovered pillars and distinguish completed ones on the map.

**Player guidance.** Show “Find and charge the pillars” with a counter from 0/3 to 3/3. Fill the circle while the player stands inside. Proposed behavior on exit is to pause progress. A completed pillar stays lit and counts once. Save charge progress and the barrier state.

**Show the payoff.** On the last charge, briefly pan to the gate if the player is safe. Use an on-screen opening cue in combat or with reduced motion. Never leave the player exposed while the camera is away.

### 19   Excluded from this playtest

Retain the existing shop. Revisit the replacement event with the owner later.

### 20   Roll Fusion Altar once per run

**Replace the fixed third-floor spawn.** For eligible characters, roll 50% once per run. On success choose a random eligible floor, room and safe location. Save the outcome and placement. Test many seeds for roughly equal presence and absence, varied locations, no blocked exits, no reroll on Continue and no duplicate in later loops.

## Heart of the Abyss — the signature fight

### 21   Combine defense, gravity and active combat

**Keep the current projectiles and attack patterns as the foundation.** The Heart should rival the Hollow Crown. Make the fight demanding and learnable. A modest damage build should have a path to victory over three phases. A strong build should earn a faster finish through its damage windows.

**Updated after the next playtest.** Start waves every 5–8 seconds, cap enemies at 12 and send larger threats from different directions. Let two groups enter at once and bring in fresh enemies after kills. Keep Motes as support. The player will judge difficulty in practice. See the [timing and roster](HEART.md).

### How each phase plays

**Fight and defend for 45 seconds.** Start 2,700 active ticks when control returns. The Heart fires while hunters attack the player and portal attackers threaten gold crystals. Show the next threatened lane and how many crystals must survive. Keep enemies arriving throughout boss animations. Pause the clock during menus and hit-stop.

**Dash through the crystals.** At 45 seconds, successful defense opens the surviving targets. Slow boss fire and keep about two enemies fighting. Leave a reachable dash route. Preserve failure and retry rules without another defense timer.

**Give the player a completely quiet damage window.** When the Heart opens, stop all hostile fire, spawns, pulls and enemy attacks. Clear remaining hazards and attackers without awarding duplicate drops. Let the player unload uninterrupted. Resume only if the Heart survives and another phase is needed.

### Four rotating Void squads

**Show where each wave comes from.** A dark tear opens, debris lifts and silhouettes form before enemies step out. The gold rift sends a crystal attacker. The hunter rifts use these rotations. Reserve a place for the gold attacker within the cap.

| Main group | Extra flank on a double arrival | Reserve pair after kills |
| --- | --- | --- |
| Abyssal Knight, Obsidian Stalker, Abyss Mote | Rift Ray, Rift Sentry | Hollow Bloom, Obsidian Stalker |
| Hollow Bloom, Obsidian Stalker, Rift Sentry | Abyssal Knight, Abyss Mote | Rift Ray, Gloam Weaver |
| Rift Ray, Gloam Weaver, Obsidian Stalker | Hollow Bloom, Abyss Mote | Abyssal Knight, Abyss Mote |
| Abyssal Knight, Gloam Weaver, Obsidian Stalker | Obsidian Stalker, Rift Sentry | Rift Ray, Rift Sentry |

### Make the pull visible before it moves the player

**Warn, pull, release.** Contract the rim and lift loose debris before acceleration. During the pull, draw debris inward faster, speed up swallowed objects and add a subtle vibration. Keep firing. Ease off visibly. Retain the debris cue with camera shake disabled.

**Escalate with care.** Alternate portal sides and increase flanking pressure across phases. Try a curved fan or delayed ring with a gap if needed. Verify escape lanes, failed defense, dash timeout, Continue at 44 seconds, death and victory. Save the clock, enemies and crystals.

## Run events, Void access and the end screen

### 25   Replace the Unstable Core model

**Give the event a new, consistent model.** The old model still appears in play. Check first entry, return visits, Continue and lower effects settings. Use a matching simpler mesh when needed. Make the Core distinct from the Power Beacon and the pact altar. Keep its health trade and interaction readable.

### 26   Make Hollow Crown’s Pact feel rare

**Count offers, even if declined.** Aim for one pact per five-floor loop and an occasional second. Never exceed two. Allow more in later loops.

**Proposed spacing.** Pick an eligible floor. Make a second appearance less likely and space it roughly three floors later, such as 1 and 4 or 2 and 5. Avoid adjacent offers across loops. Exact odds remain open.

**Check across seeds.** Count all events labeled Hollow Crown’s Pact together. Keep the Unstable Core trade separate. Test room revisits, Continue, floor transitions and a second loop. Avoid empty prompts.

### 27   Vary the chance of entering the Void

**Roll for destination floors 2, 3 and 4.** Give floor 2 a small chance, increase it on floor 3 and again on floor 4. Remove the guaranteed roll. A loop can have no Void offer. Preserve the choice to decline. Keep floor 5 for a normal boss followed by the Hollow Crown or another loop.

**Confirmed odds.** Use a 15% chance on floor 1 to offer entry to floor 2. If no site has appeared, try 35% on floor 2 for floor 3, then 60% on floor 3 for floor 4. Keep one site at most per loop. Save the outcome.

**Test the route end to end.** Replace the existing 0%, 50%, 100% sequence on the source floors. Track the roll, placement, activation, player choice and actual destination separately. Test early, middle, late, declined and absent offers across loops. Never offer the Void from floor 4.

### 28   Turn “Your route” into a visual journey

**Redesign the end screen.** Replace the crowded route text with a connected sequence of biome icons, floor numbers and short names. Mark a taken Void detour with a distinct symbol and a return to the main path. Show the real route only. Keep weapons, pickups and the complete build easy to scan below.

**Check short and long histories.** Compare early defeat, a normal clear, all three Void positions and several loops. Label each loop, preserve navigation and test small screens. The route should be understandable without relying on color alone.

## Boss pacing and the Hollow Crown

### 29   Bring the Gatekeeper’s punch forward

**Shorten the wait after phase 2 starts.** Time the transition, first windup and actual fist contact separately. Check whether an intervening attack, idle time or a long pose causes the delay. Trim dead time first. Keep a readable dodge cue and align damage with impact at close and long range.

### 30   Bring the Wispwood fight to life

**Focus on Graftheart’s supporting enemies.** Retain the thorn lance, seed pods, roots, petal attacks and the window for pinning the boss. Make it lean into attacks and recoil when pinned. Use enemy movement to fill inactive stretches.

**Proposed encounter pass.** Start with a Thornback approaching from one side during the petal fan. Later, let a Rootbinder mark a lane before a Briar Charger crosses it. Stagger the warnings and leave one pod approach open. Delay the next group while the boss is pinned. Keep enough room to use the thorn counter.

**Judge by movement and choices.** Compare the original fight with the new enemy groups. Count long stretches without pressure and failed pin attempts caused by blocked lanes. Only revisit individual spells if enemy timing and movement leave the encounter empty.

### 31   Make the final altar solid and the stairs usable

**Block passage through the Hollow Crown altar.** Align collision to the base and sides while keeping the stair approach walkable. Verify that walking up reaches the top, side approaches cannot pass through, and a dash or a return from Continue cannot trap the player or bypass the encounter trigger.

### 32   Replace the first-phase eruption spike model

**High priority. Preserve the animation.** Give the Hollow Crown its own dark, crown-shaped shards rising from shadow, with facets inspired by the Prism. Replace the shared Gatekeeper geometry in every quality setting. Preserve the warning, timing and damage footprint. Compare both bosses at gameplay distance.

### 33   Fix the Gatekeeper attack borrowed by the Crown

**Make the counter reliable and visible.** FallenQuake already describes a dash that breaks pillars and briefly exposes the boss. Verify pillar placement, dash targeting, collision and the damage bonus. Let a player bait the dash into a pillar. Show it shatter and the Crown stagger. Make the short vulnerability readable without stacking a second bonus.

**Keep the dark arena circle near its current timing.** Leave it unchanged for the first test. If players still struggle to reach safety, compare an extra 0.5 seconds before damage. The new final-phase move is reserved for item 34 in phase 2.

## Phase 2 — Design review and wand integration

Implement the Hollow Crown finale and research 15 wand candidates. The follow-up selection approved the five named cards only.

### 34   Design and implement one signature move for the finale

**Goal.** The Hollow Crown’s third phase should be the hardest and have one memorable move of its own beyond faster attacks and copied enemy abilities. Preserve what works about the existing fight.

**Review before building.** Sketch the warning, action, escape route and recovery. Show how a player can read it on the first attempt and master it later. Check its timing against borrowed attacks and the safe circle. No specific move is selected.

### 24   Present 15 original wand proposals before coding

**Start from the run experience.** The Keeper reached loop 2 with five of eight wand slots filled. The request is for more ways to build a wand. Focus on meaningful spells and base-attack modifiers, including replacements for weak or redundant cards.

**Research in phase 2.** Catalog existing spells, forms, modifiers, passives, abilities and fusions. Study how Magicraft and comparable games vary base attacks. Cite the examples used and explain which interactions could inspire original Zero Depth mechanics. Check for overlap with Twin, Split, Echo, Pierce, Ricochet, Homing and the rest of the catalog.

**Deliver exactly 15 candidates.** For each, include a name, player-facing card text, a concrete combat example, upgrade behavior, one useful synergy, one abuse case, performance risk and whether it adds a card or replaces an existing one. Highlight combinations that support different builds.

### Integration criteria for the selected five

**Map every interaction.** For each selected candidate, document behavior for every available attack form and existing modifier. Include the basic shot, Void, beams, returning shots, area effects, persistent forms and relevant fusions. Specify deliberate exclusions and prevent incompatible offers.

**Verify in play.** Test combinations at base and upgraded levels, especially recursive hits, repeated triggers and the 72-Void case. Check damage, cadence, visibility, performance, save compatibility and build variety across loops. Preserve the ability to reach extreme builds late.
