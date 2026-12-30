# v0.15.0 • Late-run progression

This is the implementation record for section 2 of [The long run](LONG_RUN.md). The [new powers](POWERS.md) use the same timing and card interfaces. The release-wide performance and playtest verdict belongs in PLAYTEST.md.

## Live checks at 60 Hz

The following counts came from 1,800 actual world steps per weapon in test_loop_overflow.gd with no heat, curse or other attack modifiers. The gun and Laser held Shoot. Blade repeated a buffered attack request while holding Primary. The count includes the action on the first frame and uses each form’s recovery and integer rounding.

| Loop | Raw stat contribution limit | Normal rate | Laser rate | Gun casts | Laser casts | Blade swings |
|---|---|---|---|---|---|---|
| 1 | +150% | ×2.00 | ×1.500 | 400 | 15 | 207 |
| 2 | +250% | ×2.25 | ×1.625 | 450 | 17 | 240 |
| 3 | +350% | ×2.50 | ×1.750 | 500 | 18 | 268 |
| 4 | +450% | ×2.75 | ×1.875 | 551 | 19 | 288 |
| 5 | +550% | ×3.00 | ×2.000 | 600 | 20 | 328 |

Loop 1 keeps the original curve. Every subsequent loop admits another 100 points of haste at 25% marginal rate. The allowance includes Fervour before the weapon’s own bonus. Only unused haste converts, at two percentage points of unused haste for one damage point. Cards show the effective change on the equipped weapon, plus a separate line when part or all of a pick goes to damage. The damage bucket stays additive. Minimum gun period is two ticks. The attack-speed stat on its own does not bypass heat, held-charge release or blade recovery.

The low-effects field test in test_laser_view.gd used Loop 5, Twin 7, Rapid Fire, Homing, 31 epic speed cards, 12 targets and six seconds of held fire. All 132 requested casts executed. Of 1,056 requested lanes, 822 were combined and 234 distinct projectile IDs appeared in HeroPulseViews. There were 228 damaging contacts by the end of the sample. Peak was 39 in a rolling second. The hard projectile budgets are 12 per attack and 40 per 60 ticks. The root keeps priority. Excess lanes merge their damage and grow radius up to ×2. Beam and rune attacks have separate paths.

### Aiming Twin

The centre pair straddles the aim in even volleys. Odd volleys preserve the centre ray. Outer lanes fan by at most 45° to each side. Homing distributes reachable targets by angular order and repeats targets evenly when there are fewer enemies than lanes. Without a legal target the rays remain straight. Wall clipping comes before shared-target accounting. Two, three and four coincident beam contacts award 70%, 60% and 55% each. Later ranks divide the improved total between actual contacts. An independent hit gets full beam strength. Echo replays clipped segments and combines shares into one hit per target.

| Loop 5, Laser, Twin 7, Homing | Visible and simulated main lanes | Damage in the controlled target arrangement |
|---|---|---|
| Empty room | 8 | 0 |
| 1 enemy | 8 | 328 |
| 3 enemies | 8 | 474 |
| 8 enemies | 8 | 760 |

The samples depend on target placement. Cover can reduce damage to zero. The low and high effects settings both retained all eight converging tubes. Delayed Echo after a snapshot produced identical outcomes. Distinct lane IDs avoid collisions at two-digit ranks.

### Crit

Loop 1 caps the effective chance at 75%. Loop 2 onward caps it at 200%. One roll selects an ordinary hit, a critical hit or a double critical hit. An effective 150% means 100% critical hits with half of all hits doubled. The second multiplier is the square of the first, capped at ×10. Independent checks of 2,000 rolls each covered 75%, 99%, 100%, 101%, 150%, 200% and 220%. Damage over time skips the roll. The pick, build and pause views show both chances and both live multipliers. Double crits have an ice-white number and impact with two rising facets, retained at low quality. Reduced motion removes the lift.

A permanent ×3.163 base multiplier already yields the maximum double. If every hit also doubles, further crit-damage cards and Rising Edge leave the pool. A temporary Rising Edge chain cannot permanently suppress the next upgrade.

### Health tuning

The controlled test uses a 100 HP Gun runner on Loop 5 floor 5 of the normal route, reward growth of +15 per floor, Laser, Twin, Homing, Rapid Fire, 31 epic speed, 25 epic damage and 20 epic crit chance picks, then five legendary Vitality cards. It reads the strongest ordinary attack among the compiled and scaled non-mimic bosses and applies the actual catch-up multiplier from the door. The baseline boss attack grows to 145 before catch-up. Each case takes a real projectile hit. The final column counts equivalent full blows survived from maximum HP without healing.

| Build | HP | Damage per blow | Survives |
|---|---|---|---|
| Existing save with five ×1.4 picks | 2,474 | 193 | 12 |
| Diminishing rewards with all floor growth multiplied | 1,590 | 193 | 8 |
| Final split with all 360 floor HP retained | 853 | 193 | 4 |
| Final split and one legacy epic Armour | 853 | 174 | 4 |
| Final split and one epic Glass Cannon | 751 | 210 | 3 |

New health cards grow on two tracks. Common, rare and epic cards share the ordinary track. Boss Vitality has its own. Each track keeps its first two full rewards. The next steps give twice the base percentage divided by the pick number and round to the nearest 0.1 percentage point. The first five boss picks therefore give +40, +40, +26.7, +20 and +16 percent, about ×3.46. Each track compounds its own gains. Both add to the same early health pool. Alternating them produces the same HP as grouping the same picks by track.

The shipped table’s first loop reaches 160 HP. By Loop 5 floor 5 another 300 HP have accrued. New cards increase the first 160. The later 300 come through in full. An earlier pilot applied that rule only to boss picks and produced an inversion. Five ordinary epic picks reached 1,405 HP while five boss picks reached 853. The updated rule covers both tracks. It leaves curses, Glass Cannon, old cards and shrine bonuses on their own rules.

| Epic / boss picks | Max HP | Full 193-damage hits survived |
|---|---|---|
| 5 / 0 | 661 | 3 |
| 2 / 3 | 787 | 4 |
| 0 / 5 | 853 | 4 |
| 5 / 5 | 1,054 | 5 |
| 0 / 10 | 1,203 | 6 |

A floor fills the HP it grants. A health pick heals by the actual increase and previews the before and after totals, effective gain and healing. The pause entry reports actual max HP. Rewards have no hard cap. The tests applied ten mixed cards to a wounded player in both languages and verified each displayed value against both live health numbers.

When an older save lacks the migration fields, the two legacy counts come from recorded cards. Missing history starts at zero. The shop rebuild, a sale of an older common card while a new epic card was held, snapshot reload and floor carry all preserved the other earned rewards. The run table supplies the first-loop floor contribution. Yellow timers, lane IDs and optional stores restore independently from older formats.

## Wand audit

Each card has its own cap. The two numbers below are normal and Loop 5 caps. Later loops grant one additional level each once the floor’s ordinary level allowance reaches the base cap. The engine permits a +15% step per extra rank, doubled by Twin Star. A ×1.30 factor means two ordinary extra ranks on one card. Different weapon factors multiply. Hook and element shares scale only the corresponding effect. Extra width, reach or duration normally gains 5% per rank, doubled by Twin Star. Additional contact counts use integer ranks. The selection view prints the prospective level, explicit count or multiplier and the additional coverage or duration where applicable. Form-specific handling is applied before the relevant pattern is compiled.

| ID | Normal / L5 | Base behaviour and visible levels | Further benefit and limits |
|---|---|---|---|
| `blade_orbit` | 5 / 9 | 3 s orbit. Blade hit share starts at 40% and gains 7.5 points per rank. | Hook share and +5% orbit time per extra rank. |
| `blade_storm` | 5 / 9 | One more returning blade per rank in a 70° fan. Up to 36 alive. | 45% returning hit share scales. |
| `chain_blast` | 5 / 9 | 1.4 m blast starts at 60% and gains 10 points per rank. | Blast share scales. |
| `chain_cut` | 5 / 9 | Chain count rises by one and the initial 60% share gains 5 points per rank. | Chain hit share scales. |
| `counter` | 5 / 9 | Counter window +0.1 s and counter multiplier +0.1 per rank. | Counter hook share and +5% window. |
| `double_slash` | 5 / 9 | One repeat at 60%, then one more per rank with 0.15 s gaps. | Swing factor and +5% repeat strength. |
| `echo_slash` | 5 / 9 | Adds an echo, 0.1 s life and 10 share points per rank. | Echo hit share scales. |
| `ember_core` | 3 / 7 | Fire shares 75/90/115%. At rank 2 the patch widens 50% and lasts 1 s longer. Rank 3 adds 15% vs burning targets. | Element share before stack falloff. |
| `finisher_plus` | 5 / 9 | Last strike leaves a 1 m burst. +5 share points and another stack per rank. | Finisher hook share scales. |
| `fissure` | 5 / 9 | Line extends from 4 m by 0.5 m per rank. 70% hit +10 points per rank. | Line hit share scales. |
| `flurry` | 5 / 9 | Burst of three faster swings. Base ×1.35 increases by 0.05, burst count grows from rank 3. | Swing factor. |
| `frost_core` | 3 / 7 | Freeze after three stacks. Rank 2 grants 25% against frozen enemies. Rank 3 shatters into three 50% shards. | Element benefit scales. Four shatters/s, 3 m shard range. |
| `gun_backfire` | 1 / 5 | Rear shot. The plain form gains ×1.2 hit strength. | Weapon factor. Rear emission obeys available shot room. |
| `gun_big_shot` | 1 / 5 | Plain orb ×2.2 radius, ×0.75 speed and ×1.8 hit. Forms use their own width. | Weapon factor. |
| `gun_echo` | 1 / 5 | Delayed repeat. Laser uses a single replay hit per target from recorded contacts. | Weapon factor and +5% repeat strength on the ordinary repeat path. |
| `gun_glaive` | 1 / 5 | Returning 0.3 m disc with a 0.7 s base period. | Weapon factor and +5% disc radius. |
| `gun_homing` | 1 / 1 | Steers eligible attacks. Acquisition once per held build. | Retired after acquisition. Old bonus retained. |
| `gun_lance` | 1 / 5 | 1.2 s charge, up to ×11.6 at full release with native piercing. | Weapon factor. Release still required. |
| `gun_laser` | 1 / 5 | 9 m beam at 3 s base cadence and half haste scaling. | Weapon factor and +5% beam radius. |
| `gun_mine` | 1 / 5 | 4 s mine with 1.2 m blast and 120% share on plain bolts. | Mine share scales. Void scales trap radius, Wave hold time, other compatible forms their mine payoff. |
| `gun_pierce` | 1 / 5 | Four additional contacts on plain bolts. | One additional pierce per rank and weapon factor. |
| `gun_rapid_fire` | 1 / 5 | Firing ramp, 0.4 s reset. Plain shots gain 30 speed points plus up to 90 from sustained fire. | Weapon factor. Firing ramp remains bounded. |
| `gun_ricochet` | 1 / 5 | Three rebounds on plain bolts. Form-specific bounce counts otherwise. | One more bounce and weapon factor. |
| `gun_ring` | 1 / 5 | Circular payload, 2 m on plain bolts. Forms remap emitted rings. | Weapon factor. |
| `gun_rune_explosion` | 1 / 5 | 3.5 m rune ignites after 0.35 s and hits a disc. | Weapon factor and +5% radius. Up to 36 live runes with excess power folded. |
| `gun_seekers` | 1 / 5 | Three tracking darts at 0.3 s base cadence. | Weapon factor and +5% dart radius. |
| `gun_spiral` | 1 / 5 | Spinning trajectory at ×1.2 damage on plain orbs. | Weapon factor. |
| `gun_swirl` | 1 / 1 | Swirling trajectory once. | Retired after acquisition. Old bonus retained. |
| `gun_threadline` | 1 / 5 | Leaves a link at 25% hit share. Limit set by remnant table. | Link hit share scales. |
| `gun_twin` | 3 / 7 | Two, three, four lanes. Base shares 70%, 60%, 55%. | One real lane per rank. Redistribute total scaled share. The view and forecast count actual lanes. |
| `gun_void` | 1 / 5 | 1 m aura, 3 m pull, 0.4 s ticks. | Weapon factor and +5% aura radius. |
| `gun_wave` | 1 / 5 | 3 m wave with 0.9 s base period. | Weapon factor and +5% width. |
| `gun_wisps` | 1 / 5 | Three release points. 0.6 s warm-up. | Weapon factor and +5% wisp payload. Visual pool grows to 24. |
| `halo_shot` | 3 / 7 | Plain volley of four, six, eight. Form-specific fans increase by one per rank. | Fan share scales even for form-specific projectiles and beams. |
| `heavy` | 5 / 9 | ×2 damage and +1.5 m knockback. Each rank adds 0.1 and 0.25 m. Penalty softens after rank 2. | Swing factor. |
| `long_shadow` | 5 / 9 | 1.5 s imprint at ×1.1 +0.1 each rank. | Swing factor and +5% imprint duration. |
| `lunge_step` | 5 / 9 | 1 m lunge and ×1.3 damage. Each rank adds 0.05 m and 0.05 to damage factor. | Swing factor. |
| `orbit_rounds` | 1 / 5 | 0.5 s orbit before release. Ordinary shots ×1.2. | Weapon factor. |
| `parry_edge` | 5 / 9 | Parry remains binary. Damage multiplier rises by 0.10 each rank. | Swing factor. |
| `riposte_chain` | 5 / 9 | One chain per rank at 80% of parent damage. | Chain hit share scales. |
| `shared_bleed` | 3 / 7 | Bleed shares 85/95/105%. Rank 2 adds 50% on movement. Rank 3 bursts at five stacks. | Element share before stack falloff. |
| `shared_stress_mark` | 1 / 5 | One side per normal foe, four for bosses. ×2 break within 6 m, side recovers after 8 s. | Weapon factor and 8 s divided by the rank multiplier per spent side. |
| `split_shot` | 3 / 7 | Two, three, four branches per split on plain orbs. New ranks add a branch to form-specific patterns. | Split share scales. Child trees share their parent’s budget. |
| `split_wave` | 5 / 9 | One additional arc per rank. The two variants start at three or two arcs. Both gain 5 share points. | Arc share scales. |
| `storm_core` | 3 / 7 | Lightning shares 80/90/110%. Rank 2 adds a jump and 1.5 m. Rank 3 strikes every sixth hit. | Element share before stack falloff. Four strikes/s. |
| `thrust` | 5 / 9 | Doubles reach. Hit multiplier starts at ×1.3 and gains 0.10. Arc opens after rank 2. | Swing factor. |
| `venom_core` | 3 / 7 | Venom shares 75/90/115%. Rank 2 jumps 2.5 m every 1.5 s. Rank 3 adds 25% per stack. | Element share. Five stacks, four jumps/s. |
| `whirl` | 5 / 9 | Full circle. Reach bonus rises 10 points per rank. | Swing factor. |
| `wide_arc` | 5 / 9 | +60° and +30% reach. Each rank adds 15° and 7.5 reach points. | Swing factor and +5% reach bonus. |

Only cards permitted by the active form and its slot limits can enter ordinary offers. Pruned combinations stay excluded. Stolen cards suspend their bonus until returned. A held Homing never reappears in regular, boss, jackpot or shop pools, including when a legacy level exceeds one. Trigger ancestry rejects recursion, duplicate active hooks and repeats of further trigger casts. Maximum depth is two on Loop 1, three on Loop 2 and four thereafter. Proc rate halves at each level. The wand marks chains beyond that depth as inactive. Retired IDs including the seven vintage Trigger cards remain in data/wand/migration.tres for legacy conversion and stay out of current rewards.

## Character-specific cards

Character forms and modifiers are appended by the character roster. Personal payloads scale only the named effect. Other extra ranks multiply that hero’s attacks. The level descriptions below match the lines on the pick screen.

| ID | Name | Normal / L5 | Visible change at ranks 2 and 3 | Extra ranks |
|---|---|---|---|---|
| `summoner_00` | Hunters | 1 / 5 | Changes the equipped form. | Weapon factor |
| `summoner_01` | Stampede | 1 / 5 | Changes the equipped form. | Weapon factor |
| `summoner_02` | Moonwheel | 1 / 5 | Changes the equipped form. | Weapon factor |
| `summoner_03` | Wardens | 1 / 5 | Changes the equipped form. | Weapon factor |
| `summoner_04` | Ambush | 1 / 5 | Changes the equipped form. | Weapon factor |
| `summoner_05` | Procession | 1 / 5 | Changes the equipped form. | Weapon factor |
| `summoner_06` | Soul thread | 3 / 7 | Thread bends through nearby prey. Crossed threads snap in a burst. | Personal payload |
| `summoner_07` | Ghost trail | 3 / 7 | Ghost fire lasts 1.5 s. Recall reignites your trail. | Personal payload |
| `summoner_08` | Echo pack | 3 / 7 | Echoes follow a longer path. Recall releases the delayed attack. | Personal payload |
| `summoner_09` | Reins | 3 / 7 | Wider cutting tethers. Swapping sweeps both tethers. | Personal payload |
| `summoner_10` | Lanterns | 3 / 7 | Lanterns orbit farther out. Send a lantern out and back. | Personal payload |
| `summoner_11` | Wide formation | 3 / 7 | Increase the formation spread. Tighten formation on release. | Weapon factor |
| `summoner_12` | Brood | 3 / 7 | Spiderlings live longer. A kill extends their hunt. | Personal payload |
| `summoner_13` | Blood Scent | 3 / 7 | Marks last longer. Marks jump to one more prey. | Weapon factor |
| `engineer_00` | Pulse Sigil | 1 / 5 | Changes the equipped form. | Weapon factor |
| `engineer_01` | Astral Orb | 1 / 5 | Changes the equipped form. | Weapon factor |
| `engineer_02` | Prism | 1 / 5 | Changes the equipped form. | Weapon factor |
| `engineer_03` | Star Mortar | 1 / 5 | Changes the equipped form. | Weapon factor |
| `engineer_04` | Rune Mine | 1 / 5 | Changes the equipped form. | Weapon factor |
| `engineer_05` | Seeker Stone | 1 / 5 | Changes the equipped form. | Weapon factor |
| `engineer_06` | Gravity Well | 3 / 7 | The well pulls from farther away. Pull a second time after impact. | Weapon factor |
| `engineer_07` | Impact Rune | 3 / 7 | Wider crushing centre. Centred hits shorten the cycle. | Personal payload |
| `engineer_08` | Aftershock | 3 / 7 | Wider second impact. Ram a machine to trigger its echo early. | Personal payload |
| `engineer_09` | Frost Rune | 3 / 7 | Chill lasts longer. Leave a short-lived cold patch. | Weapon factor |
| `engineer_10` | Shatter | 3 / 7 | Larger shatter burst. Break another chilled enemy. | Personal payload |
| `engineer_11` | Rune Link | 3 / 7 | Extend the link to 10.5 m. Connect a third machine. | Personal payload |
| `engineer_12` | Surge | 3 / 7 | Power lasts five seconds. Power a nearby machine too. | Weapon factor |
| `engineer_13` | Third Machine | 3 / 7 | Attacks lose only 10% width. Restore full attack width. | Weapon factor |
| `engineer_14` | Salvage | 3 / 7 | Larger demolition blast. Blast along the old link. | Personal payload |
| `engineer_15` | Junction | 3 / 7 | Turn more easily at crossings. Route through a second junction. | Weapon factor |
| `engineer_16` | Splitter | 3 / 7 | Fork over a wider area. Reversing refreshes the split orb. | Personal payload |
| `engineer_17` | Bolt Glyph | 3 / 7 | A second bolt glyph joins the wing. A third bolt glyph joins the wing. | Personal payload |
| `engineer_18` | Mender Glyph | 3 / 7 | Each rescue heals 6 HP. Each rescue heals 8 HP. | Weapon factor |
| `engineer_19` | Blast Glyph | 3 / 7 | Blast radius grows from 1.6 m to 2.1 m. A second blast glyph alternates drops with the first. | Personal payload |

## Stats and passives

The three numbers for each stat are common, rare and epic percentages. Retired or zero-weight cards can still affect old runs. The current pick forecast clamps the actual gain to remaining room. Abilities and stat cards retain their previous numeric IDs.

| ID | Offer | Common / rare / epic | Effective rule |
|---|---|---|---|
| `adrenaline` | Enabled | 15/25/40 | Move bonus after a kill within 3 m for 1.5 s. +60% cap. |
| `area` | Disabled | 8/15/25 | Area multiplier up to ×2.5. |
| `armour` | Disabled | 4/7/10 | Damage taken multiplies down to ×0.40. |
| `attack_speed` | Enabled | 6/12/18 | Raw additive. Loop allowances and excess conversion above. |
| `close_quarters` | Enabled | 15/25/40 | Damage inside 2 m up to +80%. |
| `cooldowns` | Disabled | 5/9/14 | Movement and utility periods down to ×0.40, one-tick minimum. |
| `crit_chance` | Enabled | 3/5/8 | 75% in Loop 1 and 200% later, including base and external chances. |
| `crit_damage` | Disabled | 10/20/35 | Permanent ×4 / ×6 / ×8. Stop at guaranteed capped double crits. |
| `damage` | Enabled | 8/15/25 | Additive to the damage bucket. No card cap. |
| `fast_hands` | Enabled | 8/14/20 | Automatic spell periods down to ×0.40. Trials keep their 3 s floor. Drone cadence also uses this stat. |
| `glass_cannon` | Enabled | 15/25/40 | Additive damage multiplier up to ×3. Spends 8/10/12% health, never below ×0.4 of HP stat. |
| `heat_shield` | Enabled | 15/25/35 | Heat required. Hot incoming damage down to ×0.50. |
| `hoarder` | Enabled | 4/6/10 | Up to 20% per 100 held shards, up to 1,000 counted. +10/15/25% shards. |
| `lifesprout` | Disabled | 10/10/10 | First 10%, extras +5 points, capped at 30%. |
| `max_hp` | Enabled | 8/15/25 | Ordinary and legendary health each diminish after two picks. Live HP preview above. |
| `move_speed` | Disabled | 4/7/10 | Move multiplier up to ×1.60. |
| `onrush` | Enabled | 10/18/30 | Moving damage up to +90%. |
| `overkill` | Enabled | 40/70/100 | Excess damage to nearest target within 3 m. Up to 150%. |
| `pickup_range` | Disabled | 15/30/45 | Pickup reach multiplier. No card cap. |
| `reflex` | Enabled | 10/15/25 | Kill during dash recovery cuts up to 50% of full cooldown, once per root. |
| `regen` | Disabled | 0.3/0.6/1 | HP per second during combat. No card cap. |
| `scavenger` | Enabled | 25/50/80 | Critical kills pay up to +150% shards. |
| `shard_gain` | Disabled | 10/20/30 | Shard multiplier. No card cap. |
| `third_strike` | Enabled | 30/50/75 | Every third attack within 1 s intervals. Up to +150% damage. |
| `vent_mend` | Enabled | 2/3.5/5 | Heat and a successful Vent required. Heal up to 10% max HP per vent. |

Ordinary non-wand passives are single acquisitions. Heat, equipment and player utility checks still apply. The selected new passive family has its own stacking rules in section 3.

| ID | Single acquisition |
|---|---|
| `cold_snap` | Two frost stacks, four to freeze. Bonuses against chilled and frozen targets. |
| `executioner` | Targets at or below 30% health take 50% extra. |
| `heat_sink` | Heat only. +50% vent damage, +30% radius. |
| `kinetic_dash` | 12 damage on a dash hit. |
| `meltdown` | Heat only. Overheat burst. |
| `momentum` | Blade, 1 s chain window, 60% bonus. |
| `phase_strike` | 12 damage in 1.5 m with 2 s guard window. |
| `swift_feet` | +15% move and −20% dash cooldown. |
| `thermal_edge` | Heat only. Hot threshold becomes 30. |
| `thorn_mantle` | Retaliate with six 4-damage bolts. |
| `vampiric_core` | Heal 3 on kill, at most 15 per 5 s window. |
| `wildfire` | Fire stacks and spread at 2.5 m. Five stacks maximum. |

## Utility and weapon abilities

All four use the base cap of five, including later loops. The matching weapon is granted at run start. Only one utility can be equipped. Pulse Gun stays excluded from repeat picks. The utility forecast reads the equipped cooldown stat and rounds it to ticks.

| ID | Progression |
|---|---|
| `aegis` | 30/40/50/60/70 HP absorbed. Base cooldown 10 s. |
| `blink` | 15/14/13/12/11 s base. Two charges from rank 3 and ×1.4 shock radius at rank 5. |
| `combo_sword` | 100/112/124/136/148% attack. +15% reach from rank 3 and finisher bonus at rank 5. |
| `pulse_gun` | Held starting ability. Disabled as a reward. Legacy levels grant the same damage sequence and later piercing and second shot. |

## Automatic spells

Four automatic slots. Loop 1 stops at level 3 and subsequent loops stop at level 5. Existing elemental spells require their core. Matching affinity doubles draw weight. Base periods below are before automatic cooldown modifiers. Fast Hands now shortens the actual ordinary spell period, and the card and slot display that period. The character trial retains its separate three-second minimum. The existing elemental roster is recorded below. The new neutral spell timings belong to section 3.

| ID | Base seconds | Base hit by rank | Rank 2 | Rank 3 | Rank 4 | Rank 5 |
|---|---|---|---|---|---|---|
| `spell_ball_lightning` | 12 | 5/5/5/5/5 | Zap range 3 m. | Zaps 2 enemies. | Zap range 3.5 m. | It bursts at the end. |
| `spell_blizzard` | 12 | 2/2/2/3/3 | Radius 4.5 m, 4.5 s. | Radius 5 m, 5 s. | Radius 5.5 m, 6 s. | Enemies still inside at the end freeze for 1 s. |
| `spell_blood_thorns` | 12 | 20/24/15/18/18 | More damage. | A second ring a beat later. | More damage. | The thorns stay 2 s as a wall. |
| `spell_burning_ground` | 10 | 2/2/2/3/3 | Radius 3.5 m. | Lasts 6.5 s. | Radius 4 m, 8 s. | The patch follows you at half speed. |
| `spell_fireball` | 12 | 20/20/14/14/15 | Burst 3.5 m. | Two balls at two packs. | Burst 4 m. | The burst leaves Burning Ground for 3 s. |
| `spell_frost_nova` | 12 | 20/21/22/23/24 | Radius 4 m, freeze 1.25 s. | Radius 4.5 m. | Radius 5 m, freeze 1.5 s. | A frozen enemy you hit shatters for bonus damage. |
| `spell_hemorrhage` | 12 | 40/44/48/52/50 | Spreads 3.5 m. | Spreads 4 m. | Spreads 4.5 m. | Marks 2 enemies. |
| `spell_ice_lances` | 12 | 13/13/13/14/14 | 4 shards. | 5 shards. | 6 shards, more damage. | A shard that kills splits into 2 more. |
| `spell_leech` | 12 | 3/3/4/4/5 | Heals up to 13 HP. | Heals up to 16 HP, more damage. | Heals up to 20 HP. | Also drains enemies that are not bleeding (at half). |
| `spell_meteor` | 16 | 16/17/18/20/20 | Radius 5.5 m, more damage. | Radius 6 m, more damage. | Radius 6.5 m, more damage. | The crater burns for 4 s. |
| `spell_sky_strike` | 12 | 10/10/11/11/12 | 4 bolts. | More damage. | 5 bolts. | 6 bolts stun for 0.3 s each. |
| `spell_spitter_vine` | 12 | 5/5/3/3/3 | Lasts 10 s. | Two heads. | Lasts 12 s. | Its shots pass through. |
| `spell_static_field` | 12 | 4/4/4/4/4 | Radius 3 m. | Lasts 5 s. | Radius 3.5 m, 6 s. | Your dash discharges it in a 4 m burst. |
| `spell_toxic_cloud` | 12 | 3/3/4/4/4 | Puffs 2.2 m. | Puffs 2.4 m, more damage. | Puffs 2.6 m. | The cloud also slows. |
| `spell_venom_orb` | 12 | 2/2/3/3/4 | Radius 3.5 m. | Lasts 6 s. | Radius 4 m, 7 s. | Enemies that die in it leave a small pool. |

## Starbound cards

Starbound cards become available from Loop 2. Supernova doubles effective stacks, leaving ownership counts unchanged. The card line previews the actual cap after the pick. A first Rising Edge with Supernova grants +6% per crit up to +90%. A second brings it to +12% per crit up to +180%. Fervour starts at +4% per kill up to +120% with Supernova. The HUD shows the actual event counter, live bonus and time remaining.

| ID | Trigger and growth | Bound |
|---|---|---|
| `arc_jump` | First eligible direct hit per root adds one 4 m jump per stack at 70% of the previous jump. | No repeated targets. Stops at zero damage or no target. |
| `detonation` | A kill releases 20% of target max HP per stack in 2 m. Half damage to bosses and elites. | 24 bursts per tick. |
| `echo_cast` | 25 points of repeat chance per stack. Further complete 100-point groups award a guaranteed repeat. | Three repeats. Retire when guaranteed, typically 12 copies or 6 with Supernova. |
| `fervour` | A kill adds 2 haste points per stack. Its own kill timer refreshes. | 60 points per stack. Unused haste follows the damage conversion. |
| `rising_edge` | A critical hit adds 3 crit damage points per stack. Its own critical timer refreshes. | 45 points per stack after 15 crits. Permanent ×10 doubles retire the offer. |

Rising Edge and Fervour expire independently after 180 active frames. Contacts resolve before expiry, including a 3 s Laser shot on frame 180. Paused card selection and hitstop preserve the chains. Clearing or crossing a room does not reset them. Death and a new floor do. Owned cards remain. Loading an older active chain gives it a fresh window because earlier saves contain no timer.

## Equal-budget combat checks

The release table now multiplies ordinary HP by 3.5 and boss HP by 1.85 for each additional loop. Both stop at ×100. Boss HP progresses through ×1, ×1.85, ×3.422, ×6.330 and ×11.710 in the first five loops. Both damage factors remain ×1.2. The route multiplier, first-floor easing, catch-up calculation and each encounter’s own mechanics still apply. The three-floor and five-floor definitions use the same factors.

The original Loop 5 Clockwork Judge pilot on seed 891 reached 4.40–7.36 million HP. Strike needed 158 s and Tank 337 s. Volley and Delayed still had 33% and 37% of the boss to clear at 720 s. This passive pilot ignored time orbs. A second trial at ×2 growth isolated the fight mechanic. Collecting all three orbs after the 75% time cut raised Volley from 7,671 to 16,450 DPS and Delayed from 4,812 to 9,633. Their 881 volleys and 76 rune casts all fired. Armour absorbed no direct hits. Phase transitions clipped 699 of 1,059,379 damage for Volley and 1,055 of 703,422 for Delayed.

A separate ×2 pilot tested the importance of Rising Edge. Four copies originally granted up to +600% crit damage. Giving the same copies to all four builds produced 12.65–22.65 s against the Judge. Removing them from all four produced 64.42–99.58 s. The revised +45% limit keeps the +3% event and 3 s refresh. At ×1.85 the two groups measured 16.48–48.43 s and 47.60–83.78 s. A sustained crit chain still rewards investment. Builds without it can now finish the encounter within the test window.

### Method

Godot 4.8 headless, seeds 31, 891 and 1239528712, normal route on floor 5 of each loop. Each loop supplied 25 legal rewards per build, including one Blink rank and 13 stat choices with the same rarity split. Equipment and the other 11 choices followed the build. An unavailable stat became damage of the same rarity. No fusions, constellations, optional curses, route-specific hazards, director reinforcements or meta upgrades were forced into this comparison.

- **Strike** held Lance for Bellringer, with Twin, Homing, Big Shot, Ember and Rising Edge.
- **Volley** ran Rapid Fire with Twin, Pierce, Storm, Crossfire, Pressure Valve and Fervour.
- **Delayed** used Rune Explosion, Twin, Homing, Frost, Passing Sentence and all three neutral auto-spells.
- **Tank** used Blade, Flurry, Double Slash, Bleed, Pressure Valve, Draw Cut, Rising Edge and boss Vitality.

A 30 s stationary target 2.45 m from the player measured mean intervals between actual primary actions, including charge, recovery, Vent and hitstop. The pack contained a Charger, Arc Caster, Shield Bearer, Needle, Swarmer and Splitter in a 24 m square. Separate encounters ran each live boss from 7 m. The bot used Blink and dash against visible threats, followed the nearest recovery orb during time cuts and aimed at the active boss or nearest pack member. Heat, simulations, movement, invulnerability and phase changes remained active.

### Results

Each interval or time is the median across three seeds. **Hits** counts full scaled Judge gavel slams survived at max HP, without healing. **Passes** counts trios with only swaps or situational support among 300 offers. **Fatal** counts the six boss attempts per row where the bot would have died. A training floor of 1 HP allowed damage measurement to continue. Those times are estimates of required output. All 60 pack fights finished above the safety floor.

| Loop | Build | Interval ms | Pack s | Judge s | Shade s | Hits | Passes | Fatal |
|---|---|---|---|---|---|---|---|---|
| 1 | Strike | 1867 | 6.83 | 27.32 | 20.32 | 2 | 5 | 0 |
| 1 | Volley | 72 | 3.4 | 35.92 | 19.47 | 2 | 2 | 3 |
| 1 | Delayed | 1009 | 3.28 | 22.95 | 16.75 | 2 | 2 | 0 |
| 1 | Tank | 264 | 5.07 | 11 | 11.6 | 4 | 0 | 0 |
| 2 | Strike | 1839 | 7.42 | 29.35 | 19.18 | 3 | 4 | 0 |
| 2 | Volley | 68 | 3.03 | 25.98 | 18.85 | 3 | 2 | 1 |
| 2 | Delayed | 932 | 2.8 | 19.32 | 13.98 | 3 | 1 | 0 |
| 2 | Tank | 243 | 3.55 | 14.13 | 15.87 | 6 | 0 | 0 |
| 3 | Strike | 1817 | 6.73 | 23.68 | 19.65 | 4 | 1 | 1 |
| 3 | Volley | 63 | 3.58 | 36.27 | 19.13 | 4 | 1 | 1 |
| 3 | Delayed | 873 | 3.67 | 24.32 | 19.75 | 4 | 0 | 0 |
| 3 | Tank | 231 | 4.08 | 21.13 | 20.42 | 6 | 1 | 0 |
| 4 | Strike | 1864 | 9.38 | 37.1 | 28.85 | 3 | 3 | 2 |
| 4 | Volley | 60 | 3.7 | 37.38 | 20.03 | 3 | 0 | 2 |
| 4 | Delayed | 843 | 5.43 | 44.25 | 19.85 | 4 | 1 | 0 |
| 4 | Tank | 217 | 5.45 | 27.83 | 25.02 | 6 | 1 | 0 |
| 5 | Strike | 1796 | 8.1 | 27.87 | 22.83 | 3 | 7 | 0 |
| 5 | Volley | 56 | 4.55 | 46.3 | 24.65 | 3 | 5 | 3 |
| 5 | Delayed | 814 | 8.62 | 46.13 | 25.48 | 3 | 1 | 0 |
| 5 | Tank | 209 | 6.7 | 33.98 | 28.88 | 5 | 0 | 0 |

The 120 boss runs used Blink 193 times. All ended within 180 s. Twelve Judge attempts and one Shade attempt hit the safety floor, always after multiple hits. No tracked primary failed to produce a shot or rune, no derived hit started a disallowed proc and no limit event fired. The peak was 28 damage events on a single simulation tick. The Judge’s gates and time cut account for part of its wider spread. At Loop 5 the median Volley cadence moved from 56 ms on the stationary target to 70 ms during the Judge, and Delayed moved from 814 to 903 ms. Approximate DPS against the Judge was 27,666 for Strike, 16,737 for Volley, 10,845 for Delayed and 24,665 for Tank.

The final arena keeps its separate damage meter. Colossus and Prism use the floor and loop fallback before measuring. Nemesis follows its own build rule. Once paced, all three use the meter, remaining health fraction and final-fight easing. Tests covered each body on Loops 1, 2, 5 and 9.

### Controls and defense

A matched run restored only the old ×3.5 boss step and +150% Rising Edge cap, keeping Blink and the orb strategy identical. All 12 Loop 1 attempts produced exactly the same elapsed ticks, primary counts, DPS and final HP as the revised values. Eleven of 12 old Loop 5 attempts still had boss HP left after 120 seconds. With the new data all 12 finished within 49 seconds under the measurement setup.

A final Loop 5 Volley test removed the training safety floor. The damage-first build died on the three seeds at 31.38, 35.03 and 35.67 seconds. Replacing two epic damage picks with Vent Mend, taking two later boss Vitality rewards in place of speed, and staying near enough to land Vent raised HP from 661 to 815. At the same pick budget it finished all three fights in 39.30, 42.88 and 44.60 seconds with 395, 35 and 1 HP left. Staying close alone and adding Vent Mend alone each still reached the safety floor on all three seeds. Keep the trade available. The final health totals show how much positioning still matters.

### Reward quality

Across 6,000 independent regular altar rolls, 14,331 of the 18,000 cards were direct choices for these builds. Another 2,315 required a swap. The remaining 1,354 depended on a different combat pattern, healing, misses, loot, gambling or an economy setup. This conservative classification treated Bellringer as support for continuously firing weapons and a Glass Cannon trade as support for Tank. The 37 trios without a direct upgrade most often included Hoarder (11), Ring (8), Glaive (7) or Treasure Fleet (7). Nothing failed the eligibility and unchanged-forecast checks. These are scripted preferences, with no inference about human acceptance rates.

Blink was offered most frequently through Loop 4 with 1,232 appearances overall. The builds deliberately bought a rank every loop. It dropped out at rank 5. The most frequent Loop 5 choices were attack speed (104), damage (102), crit chance (96), max HP (93) and Rising Edge (92), in 3,600 cards. The three-seed output shares below use damage applied to the boss after gates, overkill and mitigation.

| Build | New interaction at Loop 5 | Controlled next pick |
|---|---|---|
| Strike | Bellringer dealt 9.1% against the Judge. | Rank 5 → 6 added a sixth wave, 1,830 → 2,196 damage. |
| Volley | Crossfire dealt 6.1%. Pressure Valve rarely reached the boss at range. | Rank 5 → 6 added eight side shots over eight primaries. Three-target damage went from 1,876 to 2,318. The same small lone target still took 32 hits. |
| Delayed | Second Hand dealt 14.2%, Fault Line 2.9% and Rune Beetle 0.5%. Passing Sentence contributed 22.0% on the pack. | Second Hand 4 → 5 retained 12 marks instead of 10, 2,210 → 2,880 damage. |
| Tank | Pressure Valve dealt 0.6%. The bot didn’t trigger Draw Cut against the Judge in these three runs. | Pressure Valve 4 → 5 stored a fifth blast, 564 → 660 damage. |

Crowd control, protection and new angles do not show up in the single-target shares. Pressure Valve and Rune Beetle are worth watching in the next mixed-room playtest. Second Hand is a strong early choice on delayed attacks. Strike clears bosses quickly but gives up pack speed. Tank has the largest margin for mistakes. Rapid Fire clears crowds efficiently and needs deliberate defense against a prolonged time cut.

### Past Loop 5

A separate live run of the same four recipes on seed 891 replaced each capped weapon, power, spell or utility pick with common damage and kept 25 picks per loop. The numbers below are fresh fights on each later floor 5. Damage can still take the player down before the time shown.

| Loop | Boss HP factor | Judge seconds, Strike / Volley / Delayed / Tank | Gavel hits survived, same order |
|---|---|---|---|
| 6 | ×21.663 | 19.65 / 38.42 / 65.68 / 29.92 | 3 / 3 / 3 / 5 |
| 7 | ×40.076 | 14.98 / 35.83 / 76.82 / 28.05 | 2 / 2 / 3 / 4 |
| 8 | ×74.140 | 14.72 / 37.60 / 70.05 / 25.27 | 2 / 2 / 2 / 4 |
| 9 | ×100 | 13.70 / 24.55 / 66.98 / 24.13 | 2 / 2 / 2 / 3 |
| 10 | ×100 | 13.28 / 20.13 / 48.10 / 17.92 | 1 / 1 / 1 / 3 |

Strike and Tank survived all ten later Judge trials. Volley and Delayed each crossed the safety floor five times. None of the 20 pack fights did. All 2,000 additional trios passed eligibility checks. Damage pressure continues after HP growth caps, and slow builds take more attacks before the boss falls.

**Follow-up for very long runs.** A separate sample applied 120 gavel hits to fresh heroes at full HP, all four builds and three seeds on Loops 11–20. All nine ordinary builds still survived on Loop 14, with 1,553 HP against 1,349–1,536 damage. On Loop 15 the same builds took 1,668–1,905 against 1,647 HP. Tank survived one on Loop 18 at 2,678 HP against 2,486–2,593 and none on Loop 19 at 2,812 HP against 3,065–3,307. These are isolated, undodged heavy attacks, and the threshold depends on the route and selected defenses. Review the ×1.2 damage step with a player at these extremes before increasing late damage or reducing health further.

## Evidence and remaining checks

The focused 4.8 tuning suite passed 135 tests with 11,732 assertions. A second 43-test run included resuming an old ×3.5 Loop 5 Judge during the first gate. Both health numbers survived and the second gate opened normally. All 12 archived v0.14.1 runs from the 4.7 and 4.8 migration checks restored their health and prior loadout, then replayed through tick 660 with matching hashes after adding the new powers and spells.

The focused tests are in tests/unit/sim/test_loop_overflow.gd, test_stats.gd, test_stress_marks.gd, test_overlevels.gd, test_laser_mods.gd, test_starbound.gd, test_spells.gd and the matching presentation tests. The controlled measurements above verify cadence, limits and damage on 4.8. The full integrated run should still check late-build readability, ordinary play speed, the feel of the health curve across routes, and combinations of the new powers and fusions in moving crowds.
