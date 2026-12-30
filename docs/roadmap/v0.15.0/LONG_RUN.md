# Zero Depth · The long run

**Approved for v0.15.0 · 29 December 2026**

Players reaching Loop 5 should have unmistakably different runs. One waits for a single crushing hit, another fills the room with a fast crossfire, and a third changes where the fight happens. Each can become absurdly powerful. The player should be able to see what the last upgrade changed.

*Reference image · Selected purple citadel with hovering sentries and a stair over the abyss · Selected-reference.png*

**Current state** · Approved implementation for v0.15.0 on the production Godot 4.8 Boost merge. Follow [Progress](PROGRESS.md) for what changed after the initial plan, including tuning and validation. The original targets below remain the reference for comparison.

**Owner addendum** · Use the [Heart of the Abyss encounter](ABYSS.md) on every Void floor. The chamber has its own fixed layout and a preexisting broken crater beneath the singularity. Show the rim losing stones at rest and reacting to the attacks in the normal gameplay camera. Keep the [regional enemy changes](REGIONS.md) and [model and animation requirements](ASSETS.md) in the same release.

| Decision | Treatment in this roadmap |
|---|---|
| Confirmed | The 17 feedback topics, the choices made in discussion, the 17 kept powers, the purple Void reference, the blue and purple portal direction and the art requirements are the baseline. |
| Proposed | Numbers, timing, new recipe names and mechanics, art treatments and encounter examples are starting points for approval and playtesting. |
| Deferred | 23 Bounty Hunter is the only Maybe. Keep it out of the initial loot pool, estimates for new art and acceptance count. |
| Excluded | The 12 discarded powers stay out. They must not return under different names or as unrequested fusion effects. |
| Development gate | Begin implementation after owner approval. Do not start heavy Godot work until the 4.8 and loading session has handed off. Confirm the handoff directly before profiling. |

**Review first** · The most consequential design choices are grouped in §9. The 12 standalone powers are in §3, the ten shrine recipes in §4 and the revised Void image and both gates in §6.

## 1. Delivery order and decision log

Use this table to track the work during development. For each stage record the branch, base commit, date, evidence link and any remaining risk before marking it complete. Keep simulation and visual changes independently reviewable.

| Stage | Work | Evidence required to close |
|---|---|---|
| 0 · Review | Confirm the route rules, the five extra Gun recipes, shrine rules and the revised Void treatment. Reconcile the other session's final changes. | Owner decision recorded and accepted engine, content and performance baselines identified. |
| 1 · Inventory | Trace every upgrade, icon lookup, trial variant, enemy pool and model. Capture current cards, the four VFX references, Starfall and a long-run recap. Establish short reproducible encounters. | Before images, actual effect table, icon coverage report, save fixtures and baseline timings. |
| 2 · Decisions the player sees | Fix secret access, card clipping and motion, the Gamble roll, rune reveal, end screen, portal timing and persistent unlock. Begin recording damage before old runs lose that information. | All characters, input methods, old saves, both languages, narrow screens and long routes checked. |
| 3 · Progression | Change real firing speed, Twin, Homing, overlevels, health and yellow timers. Surface actual gains. | Controlled Loop 1, 2, 3 and 5 comparisons. No new ineffective picks. |
| 4 · First playable sample | Implement Bellringer, Crossfire, one spell, one Blade effect and one shrine recipe per weapon. Use Live Rail and Earthbreaker. Test one approved Void room with its native enemies. | Playable short comparison with finished representative effects, cards, fusion save and restore, and a VAT crowd. Check quality and cost before increasing volume. |
| 5 · Complete the pool | Finish all 12 standalone keeps, five kept fusions and approved Gun additions. Finish icon replacements and the reviewed Tripo shrine. | Each power has a positive, negative, stacking and reload check. Every fusion consumes exactly two cards and frees one usable slot. |
| 6 · Complete the world | Finish the Void, Starfall, regional enemy families, shared and regional elites, Rubble Warden, doors, reward and route integration. | Normal and Void transitions, including Floor 5, distinct regional encounters and animated assets in the exported player. |
| 7 · Release candidate | Compare the agreed build and candidate using the same seeds, settings, hardware and representative late fights. Finish the long playtest after the short checks pass. | No blocking regressions. Record exact build, settings, timings, evidence, skips and remaining risks. Deliver a reviewable change set. |

**Working baseline.** The source inspected was local ZeroDepth main at fb3c0d06, game 0.14.1. The 4.8 comparison folders include separate builds. At handoff identify the actual player used for the 80-minute run, preserve the other session's changes, and reconcile them with current main in an isolated worktree. Never overwrite the existing art work or copy a migration tree wholesale. Keep the art archive outside the game repository.

**All original notes are tracked.** 01, 06, 07 and 08 are in §6. 02, 05, 09 and 15–17 are in §7. 03, 04 and 10–14 are in §§2–4. The art and performance requirements apply to every section.

## 2. Make late picks matter

### Attack speed, crit and health

| System | What the local code does | Intended change and check |
|---|---|---|
| Attack speed · 03, 11 | At +150% raw stat bonus the ordinary curve reaches +100% rate. From Loop 2, each further 2 percentage points of stat speed adds 1 point to the damage bonus. Laser takes half the speed bonus. | Keep Loop 1 intact. From Loop 2 let more of the raw stat reach the existing shallow part of the curve. Measure shots or swings per second, including Laser. Do not award the old damage conversion on top of newly gained speed. |
| Critical chance · 10 | Loop 1 limits chance to 75%. From Loop 2 it can reach 200%. At 150%, every eligible direct hit crits and half are double crits. A double applies the crit multiplier twice, limited to ×10. Damage over time does not roll crit. | Keep the current rule. Show effective chance, double-crit chance and actual multipliers in the pick, build and pause views. Use a distinct impact and number treatment. Suppress offers with zero benefit. Test 75, 99, 100, 101, 150, 200 and excess. |
| Max HP · 14 | The +40% boss reward multiplies the current HP stat without a cap. Five copies give about ×5.38 and ten give ×28.93 before other modifiers. | A dedicated tank should survive a few heavy blows on Loop 5. Preserve early gains, then diminish the percentage added by later rewards. Preview HP before and after the pick, including current HP gained. |

**First tuning experiment.** Allow the raw stat bonus contributing to rate to reach +150%, +250%, +350%, +450% and +550% at Loops 1–5. At the existing 25% marginal rate above the knee, these correspond to normal rate ceilings of ×2, ×2.25, ×2.5, ×2.75 and ×3 before weapon modifiers and tick rounding. Keep increasing the allowance in subsequent loops. Test the feel of Laser's half scaling separately. Keep damage conversion only on genuinely unused excess while comparing it with stopping further offers at the effective ceiling. The new card text must state exactly what happens.

The 60 Hz simulation, minimum attack duration, heat, trigger depth, object budgets and the existing 12-projectile volley and 40-projectile-per-second limits all affect the result. A beam follows a separate path. Count attacks requested, executed, combined, drawn and damaging. Test controller hold, release, combo cadence, projectile-heavy rooms and low effects. Do not promise eight hits from eight beams on a single target.

**HP experiment.** Keep the first two legendary health rewards at +40% each. For later rewards test `40% / (1 + 0.5 × (pick number − 2))`. The third gives about +26.7%, the fourth +20%, the fifth +16%. This yields about ×3.46 after five. Keep other HP sources distinct. Compare against floor growth, healing, armor and Glass Cannon. Start with three to five equivalent large boss hits from full HP for a focused tank at Loop 5, then tune against real incoming damage. Avoid a hard HP ceiling and preserve existing saves' earned HP.

### Levels and stacks · 12

The current wand allows one more level per loop after the first. Its default overlevel step is 15% of the relevant base amount and Twin Star doubles that step. A stronger number does not always improve the behaviour the card advertises. Automatic spells have a separate four-slot pool, currently capped at level 3 on Loop 1 and 5 later.

| Card family | Rule for development |
|---|---|
| Twin | Two beams at level 1, three at 2, four at 3 and eight at 7. Add one real lane per level. Space and aim them deliberately, including even counts. Test with 0, 1, 3 and 8 targets, walls, Homing, Echo and fusions. Rebalance shared-target damage using actual hits. Ensure shared and independently targeted beams both benefit. |
| Homing | A single acquisition. No new overlevels from ordinary offers, bosses, shop, jackpots or the shrine. Preserve the value already earned on a legacy run without producing more offers. |
| Other wand upgrades | For each ID log normal cap, overlevel cap, the exact field changed, what is visible, limits and next-pick text. Prefer extra targets, bursts, duration, coverage, ricochets or useful mechanics when appropriate. For a binary effect give it once. If a number reaches a limit, explicitly show the next useful benefit or retire the offer. |
| Stats, passives, automatic spells and yellow cards | Audit separately. Include conditional caps, unused duplicates, ability cooldown floors, interaction with constellations, Trigger chains and disabled cards. Do not apply a blanket Damage reward. Use the same calculation in the forecast and actual effect. |

### Yellow cards · 13

Keep the two cards distinct. **Rising Edge** grants crit damage on a qualifying crit. **Fervour** grants attack speed on a kill. Each card has its own three-second timer. A qualifying event adds the bonus per copy and refreshes only that timer. An expired chain loses the entire accumulated bonus, while owned cards remain. Room clear alone no longer resets them.

Proposed first pass keeps current amounts and per-copy limits. Rising Edge adds 3 percentage points per crit up to 150 per copy. Fervour adds 2 speed points per kill up to 60 per copy. These values are provisional. They supersede the earlier idea of converting both cards into a 1% on-kill effect. Show bonus and time remaining beside each icon. Account for Supernova and speed ceilings. Test two copies, refresh at the 180th tick, pauses, delayed kills, room crossings, load, death and no-kill bosses. A three-second Laser cadence must have a fair refresh on the boundary. Proposed reset on new floor, never during a paused card choice.

## 3. Selected powers

These IDs match the selection sheet. The twelve below and five shrine outcomes in §4 make up the 17 keeps. Effects and identity are selected. Timing, caps and values remain tunable. Each new card gets generated art, a concise English and Spanish description, an exact next-pick forecast and a distinct sound and VFX cue.

| ID and power | Play and growth | Visual and acceptance target |
|---|---|---|
| 06 Bellringer | After 1.5 s without a weapon attack, the next hit sends out a shockwave. Charging and Laser recovery count. Each copy adds a delayed wave. | A bronze pressure crest rises from the first impact. A Twin volley cannot ring once per beam. |
| 07 Crossfire | Eight weapon attacks less than one second apart summon a side barrel for 2 s. Each copy adds a new firing angle. | Articulated barrels recoil in rhythm. Their shots never refill their own counter. Count primary actions once. |
| 08 Wall of Needles | Missed Gun shots embed up to four needles in solid walls. The next enemy hit recalls them through the target. Each copy stores four more. | Glowing lodged metal tips, extraction dust and tapered flights. Test cover, fast volleys, valid collision paths and floor cleanup. |
| 09 Passing Sentence | Hit different enemies within 2 s to link them. A quarter of direct damage to the latest also hits the previous target. Each copy remembers one more previous enemy. | Matched seals on the victims and a travelling pulse of shaped fragments. No flat connecting line, loops or repeated sharing. |
| 10 Pressure Valve | Vent just before overheating. The next attack releases a wide pushing steam blast. Each copy stores one more blast, spent once per attack. | Use the Vent pressure front and jets. Give the timing window a visible cue. Verify boss displacement immunity and only offer with heat. |
| 11 Rune Beetle | Every 12 s a rolling stone beetle rams enemies. The first element applied to a foe coats its shell. More levels add targets then a second element. | Animated shell plates and visible elemental grooves. Retain the physical ram before coating. Use the VAT pipeline and clean up on transitions. |
| 14 Fault Line | Every 10 s a travelling crack seeks the densest pack. At cover it races along the edge and erupts. Higher levels branch around more corners. | Lifted rock teeth, subsurface light and settling debris. Resolve corners deterministically. Keep hits within accessible geometry. |
| 15 Second Hand | Every 14 s record 3 s of weapon impact positions. A spectral hand strikes them in reverse. Levels extend the sequence. | Distinct raised imprints and a sculpted descending hand. Merge repeated positions into one impact with preserved value. Never record its own echoes. |
| 17 Field Hospital | An unclaimed healing orb blocks one ordinary bullet per second inside a sanctuary while you stand in it. Taking the heal closes the shelter. Each copy blocks one more per second. | A shallow translucent shell with facets that break on interception. Preserve orb earning, full-HP behaviour and boss attack readability. |
| 19 Draw Cut | Sidestep a melee swing at the last moment. Slash within 1 s to pass the attacker and cut from behind. Each copy adds a following spectral slash. | A strong blade silhouette and delayed crescent cuts. Never teleport through cover. Test a genuine near miss, actual hit and expired opportunity. |
| 21 Treasure Fleet | A chest banks three rockets per copy, held until the next enemy hit, including across rooms. Ten copies mean thirty rockets. | Folded launch pods open into a staggered salvo. Verify thirty launches and useful impacts without an instant cap loss. Prevent recursive firing. |
| 22 Bad Luck Charm | Failed Fortune Shrine gambles bank one die per copy. The next elite or boss hit rolls each for one to six strikes. A win leaves banked dice intact. | Faceted dice visibly land on the result. Roll once from a saved simulation stream. Reloading must not reroll. |

**Offer rules proposed for testing.** Put Rune Beetle, Fault Line and Second Hand in the auto-spell pool. They are neutral so they need an explicit eligibility rule independent of element ownership. Keep four spell slots. Put the remaining nine in the appropriate passive or weapon pools. Only offer a card when its trigger can occur. Start with one copy and several copies for each, then test extreme stacks. Check that genuinely different builds are available without drowning out existing cards.

**Selection record.** 23 Bounty Hunter remains a possible later elite mechanic. Discarded are 01 Reversal, 02 Undertow, 03 Runaway Wheel, 04 Shrapnel, 05 Half Moon, 12 Switchyard, 13 The Orrery, 16 Borrowed Time, 18 Kiln Armor, 20 Last Rites, 24 Clockwork Purse and 25 Void Dividend.

## 4. Fusion shrine

**Confirmed interaction.** Approach a physical shrine, choose two owned compatible cards, inspect one result and free one usable slot by accepting the merge. A recipe changes how the weapon plays. It must remain distinct from simply holding its ingredients or activating an existing elemental pair.

**Proposed starting rules.** Use handcrafted recipes. During the first balance pass, guarantee one accessible shrine per loop from Floor 3 onward, in a safe room on the chosen route. Allow one free fusion per shrine. No time pressure, payment or consumption until confirmation. A shrine with no match shows its recipe book and can be revisited before leaving the floor.

1. Show all held eligible cards, compatible partners, gray unavailable partners and their requirements. Support controller, keyboard and mouse with consistent back and cancel.
2. Preview both levels, the result, retained weapon form, the exact freed slot, and what happens to active spells, elemental pairs and attack chains. Reject a choice that would silently disable an unrelated card.
3. On confirmation, replace the pair atomically, retaining the primary ingredient's place, both invested levels and the existing order of other cards. Record the recipe ID, ingredient IDs and levels. The consumed partner's category is actually available. A Blade fusion still frees a wand slot.
4. An embedded element retains spell eligibility and elemental behaviour once. It does not duplicate pair bonuses when a new element is fitted. Suppress duplicate ingredient offers while fused. Upgrade the fusion under its own name with one explicit next benefit. First pass excludes fusing a fusion. If a form swap would remove a fusion, preview the loss before accepting.
5. Animate the two emblems sinking into opposing sockets. Converging metal leaves frame a single floating emblem and the freed slot lights up. A cancel or interrupted save must leave either the original pair or the complete result, never half a transaction.

### Five selected recipes

| ID · result | Ingredients | What changes | Opens |
|---|---|---|---|
| 26 Live Rail | Laser + Lightning | Each beam leaves a charged rail for 2 s. A new beam striking it discharges it into nearby targets. Twin leaves a rail per beam. Render raised conductive segments with local arcs and an impact pulse. | Element |
| 27 Harvest Moon | Glaive + Mine | Scatter mines on the outward flight. Move to steer the return through them for a chain reaction. Missed mines remain armed. Use planted rotating teeth and a travelling detonation. | Trait |
| 28 Event Horizon | Void + Split | Capture ordinary enemy shots in the moving well. Its collapse converts them into outward friendly shards. Split levels also supply shards against melee packs. Never absorb protected boss mechanics. | Trait |
| 29 Earthbreaker | Heavy + Fissure | Slow swings carve cracks. The finisher detonates all of them and intersecting cracks erupt twice. Show layered displaced stone with a readable centre. | Wand |
| 30 Ice Mill | Blade Storm + Frost | Flying blades grind inside frozen enemies. Swing again to recall them through the pack. Chilled bosses can hold blades without freezing. Use rotating ice teeth and a deliberate release. | Element |

### Five additional Gun recipes proposed for approval

These cover the other five named Gun forms. Together with the three kept Gun recipes there is a starting recipe for each of the eight named forms, plus two Blade recipes. Each pair is legal in the inspected compatibility table. Gameplay, art and interaction with the new progression still need validation.

| ID · result | Ingredients | Play pattern and upgrade | Opens |
|---|---|---|---|
| G1 Return Stroke | Lance + Echo | A charged lance plants a spike at its endpoint. The echo fires from the spike back toward your new position. Move to sweep a second lane. More levels widen the return crest. | Trait |
| G2 Calving Tide | Wave + Frost | The lip leaves a staggered row of ice fins. The next wave lifts them into a travelling surge of ice. Missed fins melt. Higher levels carry more fins per crest. Fins never block movement. | Element |
| G3 Seal of Ruin | Rune Explosion + Mine | The burst sets raised seals at its outer edge. Enemies crossing a seal trigger a smaller inward eruption. The next cast collects unused seals into the new front. Levels add seals. | Trait |
| G4 Storm Roost | Seekers + Lightning | Darts lodge charged feathers in different targets. Strike a marked enemy to call a bolt that jumps to the remaining marks. Multiple feathers on a lone boss discharge in sequence. Levels extend the sequence. | Element |
| G5 Furnace Choir | Wisps + Big Shot | Wisps take turns feeding a single slow, growing orb. Releasing fire sends it toward the aimed target. Holding to full launches automatically. Levels add visible charge stages. | Trait |

**Structural tests.** Exercise a full wand, full category, reordered trigger chain, hidden or disabled card, duplicate input, incompatible character, save inside the room, continue after fusion, next floor and next loop. Test a new element after Live Rail, an extra trait after Harvest Moon, a new wand card after Earthbreaker and an element after Ice Mill. Confirm the result in pause, Codex, shop and final build. An embedded ingredient must not consume its old slot invisibly.

## 5. Production art and performance

### The visual bar for every effect

The approved references are the newer **Vent, Wave, Void and Rune Explosion**. Use them side by side at gameplay zoom. No new combat effect passes as a thin screen-space line, flat circle, sliding sprite, unshaded primitive or bright flash standing in for an impact. Lightweight accents can support a shaped core. Every new effect, including shrine activation, world reveals and enemy attacks, needs a legible silhouette, timed motion, light response and a clean end.

| Reference | Carry forward | Check |
|---|---|---|
| Vent | Rolling pressure crest, floor response, attached valve jets, particles that fall away. | The radius and direction still read with particles reduced. |
| Wave | A mesh sheet that rises from the wake, rolls over its lip and throws spray. | The body moves with the actual collision band. No floating strip above the floor. |
| Void attack | Dark core, tilted accretion, local distortion and dust in orbit. | A moving anomaly has depth. Scale back refraction first when several overlap. |
| Rune Explosion | A shaped expanding band, readable glyphs and hit flashes aligned with the live front. | Check Twin, triggered bursts and reduced motion. The harmful edge stays visible. |

Capture anticipation, contact and decay at normal speed and paused, against both light and dark floors. Compare a single cast, five overlapping casts and a high-density Loop 5 build. Check occlusion, hostile telegraphs, screen shake, flash intensity, reduced motion and low effects. Pool repeated effects, share materials and geometry, and bound transparency and lights. Lower cosmetic density before sacrificing hit information. Camera, culling and cosmetic settings never alter damage, timing or random draws.

### Replace the black egg and complete the icon family

The inspected fallback is **icon_unknown.png**, a dark faceted oval. AstralCardArt looks for a dedicated PNG matching the exact card ID. The separate spell HUD can also draw placeholder shapes. A file on disk alone does not establish that the correct texture reaches every view.

| Static finding on main | Work required |
|---|---|
| All 15 campaign spell IDs lack their own direct card PNGs. | Generate a distinct painted icon per spell and map the exact ID across the card medallion and spell HUD. Verify any existing sheet or alias before replacing a good image. |
| The 61 item IDs, four ability IDs and five Starbound IDs match filenames. | Inspect all rendered passives and upgrades, including character-specific picks. Resolve wrong IDs, empty textures, duplicated art and fallbacks. Generate a matching image for every passive ability and each new card. Preserve a correct existing image until its new version passes review. |
| Eight stat IDs lack direct art and have zero ordinary offer weight. | Cover area, armor, cooldowns, crit damage, movement, pickup, regen and shard gain for legacy and alternate views. Do not change their drop weights. Check utility bubble and City’s Heart mapping separately. |
| Trial and character artwork can come from atlases. | Check crops, indices, default unknown entries and localized labels. Verify every passive, ability, spell, mutation, stat, curse, combo, shrine result and reward type actually presented. |
| 12 new standalone keeps and five selected fusion results, plus five proposed Gun results. | Produce original illustrated art for every approved new card and shrine result. Give every fusion a single new silhouette combining its ingredients. Give the shrine a separate map symbol. |

**Campaign spell manifest.** Ball Lightning, Blizzard, Blood Thorns, Burning Ground, Fireball, Frost Nova, Hemorrhage, Ice Lances, Leech, Meteor, Sky Strike, Spitter Vine, Static Field, Toxic Cloud and Venom Orb. Include every other passive discovered during the runtime audit. Expand this starting inventory as the audit uncovers missing or misleading art.

**Generation and review.** Make a contact sheet of approved Wave, Void, Rune Explosion, Vent Mend and adjacent card icons. Generate all passive, new and replacement images with transparent backgrounds, consistent optical scale, clear faceted forms, directional highlights, a strong rim and minimal particles. No baked card frame, text, black ground or arbitrary recolours. Check silhouette and contrast on dark and light backgrounds at actual card size and at the smallest HUD size. Trim without clipping the glow. Match the existing import and alpha conventions.

Keep an ID-to-image ledger showing source, lookup ID, output, visual review and every consuming view. Check rewards, shop, Gamble, active build, passive list, quick slots, Codex, trial panels, fusion preview and end screen. A test must fail on an empty or fallback texture for any known entry. Keep the unknown asset only for genuinely unknown data. Preserve threaded icon warming and measure cold-load impact.

### Shrine, enemies and Tripo

**Fusion shrine art brief.** Match Blood, Chaos, Fortune and the fountain at the real isometric camera. A low slate plinth supports twin opposing metal and carved stone arms, each with a recessed card socket. One luminous suspended shard sits where the two halves meet. Show one base, two clearly distinct inputs and one output. Keep the feet, front face and interaction point readable. A muted bronze and moon-white treatment separates it from the purple gate and red Gamble cues.

1. After approval, gather current shrine screenshots and proportions. Generate a clean isolated 2D reference first. Keep effects, translucent aura, background scenery and UI separate from the mesh reference. Generate alternatives or revisions and compare them at gameplay scale.
2. **Self-review before upload.** Inspect the full image and silhouette for malformed sockets, unsupported shapes, fused surfaces, stray text, impossible perspective, clipped feet, duplicated ornament, broken symmetry and ambiguous moving joints. Check other angles if needed. Reject and regenerate until clean. Record the approved image and reasons. Never upload an unchecked first result.
3. Use the existing authenticated Tripo CLI. Check version, account readiness and credit balance without exposing credentials. Dry-run the exact image-to-model request, record input, model, steps, destinations and estimated costs, then use the agreed paid batch. Start with the shrine, inspect its preview and mesh before spending on more models. Track task IDs, actual charges and remaining balance. Do not silently substitute a paid retry or use website credits.
4. If CLI credits run out, provide each approved source image, clean views, scale, facing, import format and rig notes for manual website generation. Use a simple temporary body matching the footprint, hitbox, pivot and animation contract. Swap the finished mesh behind the same ID. Track temporary models explicitly until replaced.
5. Inspect triangle count, topology, missing faces, textures, normals, contact shadows, origin, pivot, real-world scale, material count and collision. Separate moving parts. Keep the game’s attack timing authoritative. Do not bake light beams or environmental effects into the mesh.
6. Animate **every added model**, including the shrine's approach, activation, merge and spent states, new enemies, summons, temporary bodies and doors. For creatures include idle, travel, turn, anticipation, strike, recovery, stagger and death as applicable. Rig or articulate faithfully. Align feet and contact frames before baking.
7. Convert animation to the existing vertex animation texture system. Follow the Charger rig, pose drives and baked grids. Use grouped instances for crowds and the project's solo path for suitable one-offs. Check attachment points, baked bounds, phase variation, facing, hit flash, hit stop, culling and death. Keep separate light and particle cues synced. Warm the relevant tables behind the existing loading cover. No new animated model is complete until its VAT path is verified in the exported player.

## 6. The Void, portals and regional identity

### The selected Void · 01

**The purple inverted citadel in the owner's attached image is the art direction.** It appeared third during review and is filed as The Fold in the concept archive. Use the actual image at the start of this document as the reference if names or ordering differ. Keep the high isometric camera, suspended violet architecture, gravity-defying stairs, diamond sentries, masked floating-fist knights, strong exterior silhouettes and quiet combat plane. The new direction adds natural rock and a visible force pulling the world apart.

*Reference image · The Fold with broken basalt, airborne fragments and energy rising from the abyss · The-Fold-refinement.png*

*Revised concept for discussion. The selected architecture remains the reference. The amount of rock, energy and glow can be adjusted independently.*

- **Ground and cover.** Mix chipped basalt, faceted obsidian, tilted slabs and small fractured clusters into the sharp cut masonry. Let rock wrap the bases of cover and hang under broken ledges. Tie solid pieces to actual collision. Avoid clutter over the central combat lanes.
- **Depth and energy.** Stage distant inverted towers, suspended rock masses and near fragments at different depths. An abyss beneath the causeway slowly draws rocks into a near-black centre. Add drifting violet vapor, bent highlights, pale refracted edges, light leaking through rock seams and sparse ascending dust. Let the glow ebb so dark space retains depth. Keep combat information in front of this motion.
- **Sound and movement.** Give the gate and the floor the same low gravitational pull, stone ticks and distant choral texture. Ease the effect back during combat. Respect reduced motion, photosensitivity settings and audio preferences. No scenery displacement can move the player.
- **Travel.** Ordinary pre-final floors retain their normal gate. Awakening the purple runes earns the option to enter the Void. The player chooses by entering either open gate, even after activation. Simply activating the runes, approaching a gate or looking at it never commits the choice. If runes are awakened after a boss dies, unlock the purple option then.
- **Progress.** Choosing purple sends the next scheduled floor to a dedicated biome with its own floor art, scenery, room dressing, encounter pools, native enemies and ambience. Return to the normal floor schedule on the next blue choice. Preserve the Deep route's existing risk, extra chest, curse-free epic altar, event and threat rules exactly once. Keep the old route value readable for saves, label the new destination Void in player-facing text, and keep it separate from the Gun's Void attack. Do not silently add an extra floor or randomize the Void into normal draws.
- **Edge cases.** Preserve floor number, seed, floor reward budget, loop rules and route history. A Void destination on Floor 5 still uses the Floor 5 boss and ending rules. Test consecutive earned Void entries, Continue, restart, return to a normal floor and a saved legacy Deep destination. Keep already-built legacy floors consistent through their exit.

### Two distinct invitations to travel

| Moment | Blue · normal route | Purple · Void route |
|---|---|---|
| Opens | Preserve the familiar vertical oval, animated inner swirl, two counter-rotating layers, three arms and bright rim. Refine the shaping edge and the way light reaches the floor. | Bring shadows inward first. Lift chips of rock, fold light behind the aperture and tear open a deep violet rim around a dark, receding core. A hint of inverted architecture inside previews the destination. |
| Idle | Clear blue current with a polished water-like depth, controlled white-blue highlights, fine particles drifting off the rim and soft reflected light. Keep it attractive and immediately identifiable. | A visibly deeper distortion bends nearby scenery. Multiple layers of gas and luminous grit spiral inward at different rates. Fragments orbit, stretch and disappear. Use quieter moments between strong energy pulses. |
| Approach | Tighten the existing swirl slightly, brighten nearby surfaces and add a soft confirmation sound. | Increase local lensing and particle acceleration. Show the spatial pull in the rim, debris and sound. Keep the hero, HUD and the other portal undistorted. |
| Entry | Preserve the recognizable swirl through step-in, collapse and arrival. Retain the current handoff to loading. | Collapse toward a point, drawing trailing rocks and dust with it. Match the first beat of the Void arrival. Collapse the unused gate without selecting it. |

**Acceptance.** In a side-by-side shot the blue gate remains familiar and inviting, and the purple gate is the immediate point of curiosity. An observer should tell them apart in grayscale and on low effects by silhouette, depth and particle motion. Watch the original and updated blue animation at the same camera and speed. Verify the purple bend does not smear actors or UI. Test edges, camera occlusion, overlapping effects, re-entry and both gates forming with active loot. Neither receives an invisible collider or forced pull. Measure distortion and transparent overdraw on the target player.

### Encounter design · 07

Use the existing Charger family as the model. The same readable base enemy can live in several places. Each ordinary roster must present a local palette, silhouette or armor treatment and meaningful regional variants. Retain signature creatures, give them opportunities early in a floor and avoid long sequences of generic packs. Record normal, signature, variant, swarm, elite and boss-add spawns separately. Audit special event rooms and late waves for accidental overrides.

| Biome | Existing anchor creatures | Identity and proposed encounter work |
|---|---|---|
| Ruins | Wire Weaver, Scrap Hound, Rubble Warden | Reclaimed masonry and bronze. Mix lane blockers with flankers. Show where the Warden's crust will drop. |
| Night Rocks | Rock Lurker, Stone Thrower, Dim Needle | Cold blue silhouettes and amber accents. Use stone cover and delayed ambushes without hiding hostile shots. |
| Red Canyon | Kiln Beetle, Cinder Priest, Ember Charger | Fired clay and embers. Use the short burning trail to make the charge alter movement. |
| Frozen Shore | Frost Spitter, Glacier Turtle, Frost Charger | Ice plates, pale edges and deep teal recesses. Keep the slide trail readable on the frozen floor. |
| Starfall | Star Warper, Gravity Node, Split Sniper | Pink-violet crystalline bodies and nebula light. Use displacement and split firing lanes. |
| Wispwood | Rootbinder, Thornback, Briar Charger | Green canopy and thorn silhouettes. Keep the wall-snag opportunity clear. |
| Silent Belfry | Bell Keeper, Chain Wraith, Echo Warden | Bell metal and hanging weights. Alternate heavy attacks with delayed echoes. |
| Hanging Market | Carpet Rider, Glassblower, Sling Needle | Woven cloth, glass and asymmetric packs. Use moving flankers and angled volleys. |
| Void | New native family from the selected reference | A small obsidian stalker, a split-diamond sentry and a floating-fist knight. Their attacks use the same visual language as the gate. |

**Void prototypes.** The stalker telegraphs its landing and pounces between pieces of cover. The sentry parts its two halves before releasing a narrow volley. The knight detaches and plants each fist before a delayed slam, leaving a lane to escape. Test one at a time, then in combinations. Avoid simply repainting existing enemies purple. The first regular combat room should identify the biome without the floor title.

**Elites.** Keep Breaker, Rift Hunter and Conduit shared. Prototype a regional Void elite that rotates two slabs around itself, exposing a gap before a collapse. A second possible test is a Starfall elite that splits a single falling star into two clearly marked landing areas. These are candidates for the owner’s suggestion, not a requirement for an elite in every biome. No elite grants Bounty Hunter while that card remains deferred.

### Starfall and Rubble Warden · 06, 08

Restore Starfall's pink and violet atmosphere while retaining the modern art style, current camera and materials. Bring back illuminated crystal detail, lavender highlights, brighter ground separation, magenta nebula layers and the silhouette of drifting islands. Compare against Wispwood and the new Void at equal exposure. Starfall reads as open, luminous and celestial. The Void reads as dense, dark and gravitational. Test red danger signs, pink critical hit text, cyan hero accents and shadow visibility.

The slowing rock golem is the **Rubble Warden**. Recess the stones into its back and shoulders, vary their size and overlap, continue the body's material language and make the weight visible in motion. At the existing shed event, release from the true attachment points and land in the actual slow zone. Show the exposed body afterward. Check the idle, wind-up, shed, hit and death poses in the VAT crowd. Preserve the existing slow and damage rules.

## 7. Interactions, rewards and ending

### Secret doors · 02

One deliberate dash into the visible crack opens the wall for every character. Retire the three-LT-hit requirement and update hints in both languages. Detect the swept dash path and approach direction, including a fast roll, blink or replacement movement skill on characters without the standard dash. A character without a compatible movement action needs the same contextual dash input at the crack. Normal walking, sliding parallel, enemy shoves, stray shots and nearby explosions must leave it closed.

Redesign the 3D door as broken local masonry. A hand-authored fracture, recessed stones and a thin leak of light reward inspection without marking the room from afar. On impact, give the crack depth, knock the pieces inward and reveal a clear passage. Persist discovery and rewards once. Test ordinary secret rooms and the cracked wall on the final approach. The separate sealed Heart door keeps its story conditions.

### Cards and Lucky Red · 05, 09

Retain the base frame. Rework the deal, settle, focus lift, flip, confirm and flight so the card has a stable pivot, controlled acceleration and one clear landing. Clip the animated shine with the actual frame silhouette, including beveled corners, focus variants, tilted cards, rare tiers and gold Starbound cards. Keep focus lighting distinct from interior shine. Check repeated controller focus, mouse changes, rapid confirmations, skipped transitions and reduced motion.

Refresh the Fortune Shrine's Lucky Red sequence. Replace the old rolling symbols with the corresponding painted card art. Give the spin a clear build, controlled deceleration, exact winning icon, impact, resulting stat change and clean return. Separate failure, insufficient funds, spent shrine and a Bad Luck Charm die. Verify the displayed symbol matches the simulated reward and that the animation cannot pay twice.

### Return to the hall · 15

Store the actual newly discovered rune IDs for the run. On return, pause at the rune ring only when that list is nonempty. Hold a readable view and light them in order around the centre with a soft distinct note, localized shimmer and a short settle. Previously known runes remain subdued. Keep the sequence short even for a large batch and allow skip. Reveal everything on skip, persist progress once, then return input and camera. Test no new runes, one, many, duplicates, interruption and reload.

### Floor 5 and the first attempt · 16

1. On room entry both the final boss portal and loop device are absent from view. No invisible obstruction, active trigger, icon, prompt, particles or idle sound gives them away.
2. On boss defeat finish the reward presentation cleanly. Pan away from the character and move in on the spawn points. Form the final boss portal first. Prevent accidental entry while the camera owns input.
3. On a first visit show only the final boss portal. Persist the profile unlock when the actual final encounter starts after the approach sequence. Crossing the portal or quitting before combat does not count. A loss after combat starts does count.
4. On later visits form the loop device roughly two seconds after the final portal, hold both choices in frame, then return control and camera. Skipping and reduced motion reach the same available choices without dead time.
5. Preserve previously earned access for profiles with evidence of a past loop or boss attempt. Define a safe legacy rule for ambiguous records before release. Never relock an ongoing loop. Test a new profile, first loss, first win, restart before combat, reloading during the reveal, and crossing either choice on the following run.

### Run recap · 17

Use a summary with kills, damage dealt, damage taken, time, loop and floor. Retain rewards, records, cause of death, ending, active loop rules and relevant stats. Display the complete final build as grouped illustrated icons with levels, stack counts and fused ingredients. Focus and hover reveal names and values. Make every row navigable with the controller.

Replace the endless arrow sentence with one row per loop and a cell per floor, showing biome and route. Mark the current or incomplete floor and distinguish Void with shape and text. Collapse consecutive identical loops only if the player can expand all of them. Preserve the full ordered history with vertical scrolling or paging, including partial loops and legacy routes. Check one floor, 5 loops, 25 loops and a synthetic 100-loop history at narrow and wide aspect ratios in English and Spanish.

Proposed damage accounting uses actual HP removed after mitigation, excluding overkill, blocked damage and healing. Include player-owned spells, summons, delayed effects and fusions exactly once. Accumulate across floors, loops, Continue and the final fight with wide counters. Keep economic HP sacrifices separate. If a legacy save has incomplete counters, label the tracked period instead of inventing earlier values.

## 8. Verification and release

### What to protect during development

Keep gameplay in the deterministic simulation. Resolve damage, target selection, banked charges, timers, enemy attacks and recipe transactions on simulation ticks. Use seeded streams for gameplay and separate cosmetic randomness. Give each derived hit an owner and source so it can award damage once and cannot start its own trigger chain. Check the same input sequence at different render rates and effect settings against the same simulation outcome.

Version new state explicitly. Keep profile unlocks separate from run data. Save the selected route, floor history, new rewards, recipe state, timers, health-pick count, banked attacks, pending rune reveals and damage counters where applicable. Use copies of old and new profiles. Preserve existing rewards and unlocks. Never infer a history of HP picks from max HP alone. If the old save lacks that count, start tracking future picks at migration and record the exception.

### Regression checklist

| Run | Evidence to keep | Pass condition |
|---|---|---|
| Focused checks | Existing automated suite plus targeted tests for forecasts, eligibility, timing, damage, stacking, routes, unlocks, shrine transactions and save migration. | Predicted and applied values agree. No duplicate damage, rewards, permanent lockouts, recursive attacks or phantom slots. |
| Build comparison | Same budget and comparable encounters for a heavy strike, a rapid volley, a spell or delayed-effect build and a tank. Compare Loop 1, 2, 3 and 5. Capture real firing intervals, time to clear a pack and a boss, number of large hits survived and late offers declined. | Early progression stays familiar. Several builds remain viable and demand different actions. A late upgrade changes something the player can observe. Record exact differences before retuning. |
| World and gate checks | New and returning profiles, blue only, purple earned before and after the kill, both destinations, consecutive Void, Floor 5, final loss, final win and Continue. Include every hero at a secret. | Stable route, visible walls, valid collision, one reward set, persistent unlocks, no accidental portal choices or inaccessible secrets. |
| Presentation | Before and after footage at gameplay zoom, contact sheets of every passive and new card, both portal openings side by side, crowded fights and shrine close-ups. Check normal and reduced effects. | Reference quality holds in motion. No placeholder icons, clipped shine, outdated roll symbols, unreadable hazard or unbaked model. |
| Accessibility and UI | English and Spanish, keyboard and mouse, controller, narrow and wide resolutions, reduced motion and long histories. Test skipping and re-entering each sequence. | Readable labels and routes. Clear choices using shape as well as color. No lost focus, stuck camera or unintended input. |
| Engine and loading | After handoff, compare the accepted build and candidate on identical hardware, settings, seeds and save copies. Test cold launch, warm restart, first cast, arena entry, both portals and repeated loops in the exported player. | No missing wall sections, placeholder frames, exposed loading transitions or unexpected first-use stalls. Investigate any regression against the accepted baseline. |
| Endurance | A fresh run matching or exceeding the original 80 minutes, plus accelerated late-loop saves and synthetic histories. Check the first and last busy encounters and the return to the hall. | No escalating memory or frame-time problem, truncated recap, stale triggers or repeated reward. Capture the final build and identify any offers that have lost their value. |

Record hardware, build, renderer, seed, load times, median and 95th/99th percentile frame times, CPU and GPU cost where available, memory, draw calls, effect counts and dropped or combined shots. Compare at the same camera and encounter density. Set performance budgets from the other session's accepted measurements before scaling up. Preserve simulation results when reducing visual cost. Record failures and skipped checks separately from passes.

### Where work starts in the project

These are entry points under the game root. Recheck them against the handoff commit before editing.

| Area | Starting points |
|---|---|
| Balance and progression | `src/sim/combat/player_build.gd`, `damage.gd`, `wand_compile.gd` and `wand_casts.gd`. Check `src/sim/abilities/card_levels.gd`, `card_forecast.gd`, `wand_forecast.gd` and the spell rules together. |
| Content and selection | `data/items`, `data/abilities`, `data/spells`, `data/legendary`, `data/starbound`, `data/stat_cards`, `data/shrines` and `src/sim/items`. Keep gameplay definitions, forecasts and both locales aligned. |
| World and saves | `src/sim/world` for purple runes, secrets and shrines. `src/sim/run` for floor cadence, carry and state. `src/sim/map` for generation, reachability and gate clearance. |
| Rosters and presentation | `data/biomes`, `data/enemies`, `data/encounters`, `data/elites` and `src/sim/ai/biome_attacks.gd`. Start in `src/presentation/world_view` for portal gates, transit, rune ring, avatars, Charger VAT and attack forms. |
| Cards and menus | `src/presentation/hud` for Astral card art, spell squares, selection motion, Gamble and shrine UI. Trace the same IDs into menus, the hall, results and `locale`. |

For each stage keep a dated row with its commit, changed content, proof, test results, outstanding risks and next step. For each model record the approved reference, cost, animation clips and VAT verification. Keep unapproved options out of the default pool. Before delivery include a clean change list, reproducible test steps, visual comparisons, a list of any temporary assets and a way to revert each independent stage.

## 9. Review and approval

The purple citadel, the 17 keeps and the design decisions in the discussion are recorded. The following are the proposed defaults for the first playable version. Approval permits implementation and testing. Balance values can then be tuned against the agreed goals.

| Decision | Recommended starting point |
|---|---|
| Void route | Replace the next scheduled floor when purple is chosen. Keep blue available, preserve Deep risk and rewards once, and keep the Floor 5 ending intact. Use the revised rock and abyss treatment from §6. |
| Fusion access | One reachable shrine per loop starting on Floor 3, one free confirmed merge, both investments retained and no second fusion of a fused result. |
| Recipe scope | Keep 26–30. Add G1–G5 for eight Gun recipes and two Blade recipes in total. |
| Progression | Test the §2 real firing-rate curve, diminishing boss HP gains after two picks and three-to-five heavy hits for a Loop 5 tank. Keep existing double crit and the starting yellow card amounts with independent three-second timers. |
| New powers and elites | Three new auto-spells and nine other standalone powers. Prototype the Void elite first. Evaluate the Starfall elite after the ordinary rosters read distinctly. Leave Bounty Hunter deferred. |
| First implementation review | Examine the short playable sample in stage 4, including a fused attack, the shrine transaction, one native enemy, both portals and a crowded encounter. Use that comparison to tune the remaining content. |

**Approval record** · Approved 29 December 2026 for development. The migration tests finished. The production merge landed as `5e927f65`. Keep development, profiles, downloads, caches and builds on D: and record questions in the morning handoff.

### Reference archive

See the accompanying local Zero-Depth-Feedback review package for the original 80-minute notes, all four studies and generation prompts.
