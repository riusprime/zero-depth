# Fusion Shrine

The safe arrival hall on Floor 3 of each loop has one free fusion. Walk up, interact, choose either ingredient, choose its partner, then confirm. The panel only shows combinations in your current wand, ordered by readiness. A new combination shows both ingredients and the slot change. The shrine hides the result, effect, artwork and upgrades until the merge succeeds. Escape, B or the secondary mouse button steps back one choice. The last back action leaves the shrine available. The interaction does not run a timer or take payment.

## Ownership and offers

A successful merge keeps the primary card in its relative position, removes the partner's wand slot, and keeps every other card in order. The preview names the two invested levels, original slot number, category, retained form, spell count, pair count, trigger count and, for discovered recipes, the next upgrade. Blade cards free a wand slot even when their category has no numerical limit.

The recipe needs two active, owned, compatible cards. A stolen card, disabled item, hidden ingredient or existing fusion cannot enter the recipe. A partner to the right of a trigger must first move back into the primary attack. The Gun always compiles its form first. Blade recipes require both ingredients before the first trigger.

The partner remains in item ownership. Its element keeps counting once for eligible spells, pairs and elemental stacks. The compiler folds that element into the host. A fused trait instead contributes its recipe action and scaling. For example, a Harvest Moon disc scatters mines without becoming a stationary Mine projectile itself.

Only the primary code remains eligible for an upgrade, and its visible identity is the result. Obsolete partner codes already reserved in a shop, reward, event, pickup or core are retargeted on confirmation. When the same choice already contains the primary, a spare legal card fills the duplicate if available. The result has four upgrade steps plus the run's ordinary overlevel allowance. The stage ceiling applies to steps above the invested primary level. Swapping the result away removes both investments, their embedded element and any matching live fusion effects.

## Tuning

All times below use the 60 Hz simulation. Secondary scaling refers to the ingredient's stored level above one. The final column describes each new upgrade after forging.

| Recipe and ingredients | Interaction and baseline | Upgrade |
| --- | --- | --- |
| Live Rail · Laser + Lightning | A 1.8 s base recovery and 60% beam damage preserve the unmodified beam's sustained output. Each real beam leaves a conductor for 2 s. A later overlapping or crossing beam shocks up to two visible targets within 2.25 m. A shared origin alone cannot trigger a crossing. Secondary levels increase the discharge. | One more target per rail |
| Harvest Moon · Glaive + Mine | Each outward disc plants two staggered mines. Steer its return through them to ignite a traveling chain at four ticks per link. Missed mines become pressure-sensitive after 0.9 s and expire at 6 s. Secondary levels increase blast damage and reach. | One more mine per disc |
| Event Horizon · Void + Split | A moving well swallows up to eight ordinary enemy shots. On collapse it fires three base shards, one more per secondary level above one, plus one against the incoming heading of each swallowed shot. Boss attacks, boss-owned rounds and projectiles of unknown origin pass through. | Two more shards per collapse |
| Earthbreaker · Heavy + Fissure | Each real heavy swing opens a crack lasting 5 s. A finisher erupts the current set. Cracks that actually intersect repeat eight ticks later and retest the bodies still inside. Fissure investment increases length and damage. | 0.1 m more reach per side |
| Ice Mill · Blade Storm + Frost | Flying blades lodge in frozen bodies or frost-chilled bosses. They grind every 12 ticks while the host stays icy. The next swing recalls them through the pack after a four-tick lift. A dead host leaves a brief recall window. | A 0.2 m wider return path |
| Return Stroke · Lance + Echo | A fully charged shot plants a spike at its actual endpoint. After 22 ticks it sweeps back to the hero's new position. A moving crest hits each body once. Echo investment increases the return damage. | A 0.2 m wider crest |
| Calving Tide · Wave + Frost | Staggered fins left by the lip melt after 208 ticks. A later cast can take two into its moving crest. Fresh Twin lanes cannot lift their own ice. The fins never add collision. Frost investment increases surge damage. | One more carried fin |
| Seal of Ruin · Rune Explosion + Mine | Each full burst sets five seals on the actual outer front. Crossing one launches a smaller eruption inward. The next cast gathers nearby unused seals for 8% more front damage each, up to 50%. Mine investment increases inward damage. | One more seal per burst |
| Storm Roost · Seekers + Lightning | Darts plant one feather per enemy, with multiple feathers on a boss. A later volley striking a marked body calls a strike and jumps through up to three marks, five ticks apart. Secondary levels increase bolt damage. | One more feather in the chain |
| Furnace Choir · Wisps + Big Shot | Holding fire diverts the circling wisps into one growing orb. Release along the current aim or hold through three stages to launch automatically. More wisps and faster fire shorten the beat. Big Shot investment increases each contribution. Pulse Gun’s extra copies add their damage to the same aimed orb. | One more visible charge stage |
| Sunwheel · Glaive + Fire | Catch a returning disc to send it around you once in 40 ticks at a radius of 1.68 m. Each foe takes one hit per orbit for 64.5% of the disc's damage. Walls clip the sweep. | A 0.16 m wider trail |
| Briar Tide · Wave + Venom | The wave plants a row of buds every 1.85 m along its path. Thorns spring up after 24 ticks for 51.5% of the wave's damage. Both wings check walls again when they bloom. | A 0.3 m longer row |
| Thunderhead · Whirl + Lightning | Spins charge one storm at the first swing's position. Moving 1.3 m away or waiting 84 ticks releases the combined charge in a 2.45 m radius for 48.5% of each spin's damage. | A 0.18 m larger radius |
| Glass Lance · Thrust + Frost | Stab to launch a 5.4 m lance for 44.5% of the swing's damage. The first contact, wall or end of range releases five shards traveling another 3.4 m. Each shard deals 55% of the lance's damage and skips its first victim. | A 0.08 m wider lance and shards |

Each of these four attacks gains another 3.5 percentage points of damage per invested elemental level above one. The base elemental proc still runs on the original weapon attack.

## Twin at the projectile limit

Seekers and Storm Roost budget each trigger in thousandths of a damage point. Work out one dart from the current root attack, multiply by all requested darts, then divide that total across the physical projectiles. Each projectile gets the difference between adjacent cumulative shares, so no fractional work vanishes at either limit. The existing carry moves the final fraction into the next trigger. Ring and Split inherit the same assigned shares. Armor, critical hits and proc opportunities still apply to actual contacts.

At Loop 5, a level 4 Seekers with Twin 7 in the regression build requests 16 darts. The per-attack limit allows 12, and the rolling window can allow fewer. A capped card preview shows the maximum physical count and the total dart equivalent. The forecast divides the exact total by the attack period. The controlled one-slot, three-slot, seven-slot and twelve-slot checks and a held-fire rolling-window check live in `tests/unit/sim/test_roost_budget.gd`.

## Storage and simulation

`FusionRecipes.ROWS` is append-only. A saved recipe uses the row index. Its stable text ID is also the art, Codex and combat-effect key.

`World.fusions` stores six integers per result in order. They are the recipe index, primary code, partner code, invested primary level, invested partner level and upgrades. A floor carry transfers these records and preserves the actual free slot. `World.forge` stores the floor interaction and temporary marks. Only a snapshot within the same floor restores marks. An older save defaults to no fusions and a fresh forge state.

The only mutating menu command is a validated final answer. A save taken during browsing still has the original pair. A confirmed merge requests a checkpoint on that tick. A repeated answer cannot consume another pair. Live effects use stable actor and projectile IDs. Each effect is hashed with its timer, positions and hit history. Derived attacks have a named effect, the ability tag and a zero proc coefficient. They cannot start another primary weapon release.

## Sound and presentation

The shrine plays two socket clicks, a metal impact and a resolving note at ticks 12, 23, 40 and 44 of its 1.38 s animation. Combat adds positional accents for planted objects and their releases. A grouped onset, per-action cooldown and limit of two new accents per tick keep dense Twin casts from obscuring enemy warnings. Resuming a floor initializes the active marks silently.

The result uses its own icon and title in paused builds, upgrade previews, shops and the Codex. Its formula and next benefit remain available after forging. Codex → Cards groups discovered recipes with their original ingredients, effect and upgrade. Gun and Blade achievements keep counting their respective recipes. The personal profile records successful pickups and held levels. Seeing an offer or cancelling the shrine leaves a recipe undiscovered. Continue can recover a held fusion from the wand without counting the pickup twice.

## Review and regression

- `tests/unit/sim/test_fusion_shrine.gd` covers both ingredient orders, category release, swaps, expiry, transfers, retired offers and snapshot replay.
- `tests/unit/sim/test_fusion_flight.gd`, `test_fusion_fields.gd` and `test_fusion_arsenal.gd` cover actual weapon inputs, wall clipping, protected boss rounds, shifting targets, activation and returns.
- `tests/unit/sim/test_fusion_weave.gd` checks the four elemental attacks, upgrade handling, wall clipping and mid-attack snapshots. `scripts/shots/fusion_film.gd` checks the live casts for all fourteen combinations.
- `tests/unit/app/test_fusion_floor.gd` exercises generated halls and a complete save and continue cycle.
- `tests/unit/presentation/test_fusion_panel.gd` checks the three input paths and visible card identities. `test_fusion_fx.gd` checks geometry, prewarmed pools and full and reduced settings.
- `tests/unit/presentation/test_fusion_audio.gd` checks socket timing, source clips, shared onsets and silent reattachment.
- `scripts/shots/fusion_review.gd` renders the recipe book and arena reviews. Pass `-- out=<folder> only=book` for the English and Spanish UI, `only=pair` for the clean test stage or `only=terrain` for all weapons in generated rooms. `only=gun` and `only=blade` isolate the relevant generated floor.
