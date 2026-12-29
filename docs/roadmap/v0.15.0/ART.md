# Painted cards and quick slots

This inventory covers **251 individual paintings** and **75 retained Trials spell and mutation cells**. Every row below is a lookup that can be inspected on a card or in the relevant HUD. The retired Bulwark and ten alternate spell roots are identified separately. Retired entries and zero-weight stats keep their old offer rules.

## Production record

- The individual paintings come from sixteen original transparent 4 × 4 sheets. The references were the game's Wave, Void, Rune Explosion, Vent Mend and adjacent icons. The replacement tools and curses sheet has cleaner edges. Five alternate gold studies were set aside. Starbound uses the exact prefixed IDs in the ledger.
- Each final file has a transparent 256 × 256 canvas. The split preserves the proportions and edge alpha. The Trials sheet keeps the original measured irregular cells. A mutation keeps its own picture at the same slot number on the second or third sheet.
- Each listed cell passed the dark and light card review at 86 px and the HUD review at 32 px. No pixel with alpha ≥ 0.5 touches a cell edge. The native game test also downsamples each direct painting to 28 px, rejects empty textures and checks the exact resolved path, transparency margin and duplicate files.
- The in-game lookup uses `AstralCardArt.icon`. The unrecognized-data fallback remains `icon_unknown.png`. Both serial and threaded warmers read the same directory. Gameplay builds, the shop and the Codex share the loaded textures. Trial spell slots can take an override supplied by `TrialRewardText`.
- Check `test_card_inventory.gd`, `test_astral_cards.gd`, `test_power_display.gd`, `test_power_card_view.gd`, `test_fusion_panel.gd`, `test_gamble_views.gd` and `test_trial_rewards.gd`. The source sheets and review boards belong outside the game export. No generator or additional source pack is needed for an import.

### Alias and collision checks

The dash symbol uses `kinetic_dash`. Gun skill resolves to `scatter_blast` and Blade to `lunge_cleave`. The Engineer's Ram, Drop and Detonate windows and the Summoner's Swap and Recall each have a separate painting. The `pair_` prefix distinguishes the combined effects from similarly named curses. The recap uses `pair_brittle` for the reaction and `brittle` for the curse. The Forge book uses the painted shrine, with a matching simplified two-socket shape on maps. Lucky Red uses its own red die, a cracked heart for no stat and a separate clawed die for a charm gain.

## Views

The last column of each table names the display group or groups. A display group can include more views than a particular character or rarity can reach. The gameplay and mode restrictions still apply.

- **spells** — Campaign altar, shop, spell clocks, build, Codex and recap.
- **utilities** — Utility card, button strip and Codex.
- **power** — Altar, shop, counters, pause, Codex and recap.
- **skill** — Skill strip and character actions.
- **relics** — City’s Heart reward, Codex and recap.
- **forge** — Recipe book heading. The map uses the matching twin-socket silhouette.
- **fusion** — Shrine, upgrades, shop, Codex and recap.
- **stat_cards** — Stat picks, shop, Codex and recap. Disabled stats remain disabled.
- **fortune** — Shrine display, reel, result and stat panel.
- **combos** — Legacy combo card and historical build.
- **spell reference** — Direct lookup for the Trials spell when no sheet is available.
- **pair** — Combined element in the recap. The offer shows its two ingredients.
- **items** — Altar, shop, element and weapon slots, Codex, fusion ingredients and recap.
- **abilities** — Equipped abilities, Codex and quick slots.
- **character** — Hero upgrades, character trials and recap.
- **starbound** — Loop reward, timers, Codex and recap.
- **Trials** — Trials reward, build or rate cards.
- **retired** — Retired item preserved for indexed historical content. No current drop.
- **constellation** — Constellation reward, Codex and recap.
- **curses** — Event penalty or curse and recap.
- **Trials atlas** — Trials offer, mutation and active spell slots.

### spells-atlas-01

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `spell_ball_lightning` | [icon_spell_ball_lightning.png](../../../assets/ui/card_icons/icon_spell_ball_lightning.png) | spells |
| A2 | `spell_blizzard` | [icon_spell_blizzard.png](../../../assets/ui/card_icons/icon_spell_blizzard.png) | spells |
| A3 | `spell_blood_thorns` | [icon_spell_blood_thorns.png](../../../assets/ui/card_icons/icon_spell_blood_thorns.png) | spells |
| A4 | `spell_burning_ground` | [icon_spell_burning_ground.png](../../../assets/ui/card_icons/icon_spell_burning_ground.png) | spells |
| B1 | `spell_fireball` | [icon_spell_fireball.png](../../../assets/ui/card_icons/icon_spell_fireball.png) | spells |
| B2 | `spell_frost_nova` | [icon_spell_frost_nova.png](../../../assets/ui/card_icons/icon_spell_frost_nova.png) | spells |
| B3 | `spell_hemorrhage` | [icon_spell_hemorrhage.png](../../../assets/ui/card_icons/icon_spell_hemorrhage.png) | spells |
| B4 | `spell_ice_lances` | [icon_spell_ice_lances.png](../../../assets/ui/card_icons/icon_spell_ice_lances.png) | spells |
| C1 | `spell_leech` | [icon_spell_leech.png](../../../assets/ui/card_icons/icon_spell_leech.png) | spells |
| C2 | `spell_meteor` | [icon_spell_meteor.png](../../../assets/ui/card_icons/icon_spell_meteor.png) | spells |
| C3 | `spell_sky_strike` | [icon_spell_sky_strike.png](../../../assets/ui/card_icons/icon_spell_sky_strike.png) | spells |
| C4 | `spell_spitter_vine` | [icon_spell_spitter_vine.png](../../../assets/ui/card_icons/icon_spell_spitter_vine.png) | spells |
| D1 | `spell_static_field` | [icon_spell_static_field.png](../../../assets/ui/card_icons/icon_spell_static_field.png) | spells |
| D2 | `spell_toxic_cloud` | [icon_spell_toxic_cloud.png](../../../assets/ui/card_icons/icon_spell_toxic_cloud.png) | spells |
| D3 | `spell_venom_orb` | [icon_spell_venom_orb.png](../../../assets/ui/card_icons/icon_spell_venom_orb.png) | spells |
| D4 | `bubble` | [icon_bubble.png](../../../assets/ui/card_icons/icon_bubble.png) | utilities |

### powers-atlas-02

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `bellringer` | [icon_bellringer.png](../../../assets/ui/card_icons/icon_bellringer.png) | power |
| A2 | `crossfire` | [icon_crossfire.png](../../../assets/ui/card_icons/icon_crossfire.png) | power |
| A3 | `wall_of_needles` | [icon_wall_of_needles.png](../../../assets/ui/card_icons/icon_wall_of_needles.png) | power |
| A4 | `passing_sentence` | [icon_passing_sentence.png](../../../assets/ui/card_icons/icon_passing_sentence.png) | power |
| B1 | `pressure_valve` | [icon_pressure_valve.png](../../../assets/ui/card_icons/icon_pressure_valve.png) | power |
| B2 | `spell_rune_beetle` | [icon_spell_rune_beetle.png](../../../assets/ui/card_icons/icon_spell_rune_beetle.png) | spells |
| B3 | `spell_fault_line` | [icon_spell_fault_line.png](../../../assets/ui/card_icons/icon_spell_fault_line.png) | spells |
| B4 | `spell_second_hand` | [icon_spell_second_hand.png](../../../assets/ui/card_icons/icon_spell_second_hand.png) | spells |
| C1 | `field_hospital` | [icon_field_hospital.png](../../../assets/ui/card_icons/icon_field_hospital.png) | power |
| C2 | `draw_cut` | [icon_draw_cut.png](../../../assets/ui/card_icons/icon_draw_cut.png) | power |
| C3 | `treasure_fleet` | [icon_treasure_fleet.png](../../../assets/ui/card_icons/icon_treasure_fleet.png) | power |
| C4 | `bad_luck_charm` | [icon_bad_luck_charm.png](../../../assets/ui/card_icons/icon_bad_luck_charm.png) | power |
| D1 | `scatter_blast` | [icon_scatter_blast.png](../../../assets/ui/card_icons/icon_scatter_blast.png) | skill |
| D2 | `lunge_cleave` | [icon_lunge_cleave.png](../../../assets/ui/card_icons/icon_lunge_cleave.png) | skill |
| D3 | `city_heart` | [icon_city_heart.png](../../../assets/ui/card_icons/icon_city_heart.png) | relics |
| D4 | `shrine_fusion` | [icon_shrine_fusion.png](../../../assets/ui/card_icons/icon_shrine_fusion.png) | forge |

### fusion-atlas-03

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `fusion_live_rail` | [icon_fusion_live_rail.png](../../../assets/ui/card_icons/icon_fusion_live_rail.png) | fusion |
| A2 | `fusion_harvest_moon` | [icon_fusion_harvest_moon.png](../../../assets/ui/card_icons/icon_fusion_harvest_moon.png) | fusion |
| A3 | `fusion_event_horizon` | [icon_fusion_event_horizon.png](../../../assets/ui/card_icons/icon_fusion_event_horizon.png) | fusion |
| A4 | `fusion_earthbreaker` | [icon_fusion_earthbreaker.png](../../../assets/ui/card_icons/icon_fusion_earthbreaker.png) | fusion |
| B1 | `fusion_ice_mill` | [icon_fusion_ice_mill.png](../../../assets/ui/card_icons/icon_fusion_ice_mill.png) | fusion |
| B2 | `fusion_return_stroke` | [icon_fusion_return_stroke.png](../../../assets/ui/card_icons/icon_fusion_return_stroke.png) | fusion |
| B3 | `fusion_calving_tide` | [icon_fusion_calving_tide.png](../../../assets/ui/card_icons/icon_fusion_calving_tide.png) | fusion |
| B4 | `fusion_seal_of_ruin` | [icon_fusion_seal_of_ruin.png](../../../assets/ui/card_icons/icon_fusion_seal_of_ruin.png) | fusion |
| C1 | `fusion_storm_roost` | [icon_fusion_storm_roost.png](../../../assets/ui/card_icons/icon_fusion_storm_roost.png) | fusion |
| C2 | `fusion_furnace_choir` | [icon_fusion_furnace_choir.png](../../../assets/ui/card_icons/icon_fusion_furnace_choir.png) | fusion |
| C3 | `area` | [icon_area.png](../../../assets/ui/card_icons/icon_area.png) | stat_cards, Trials |
| C4 | `armour` | [icon_armour.png](../../../assets/ui/card_icons/icon_armour.png) | stat_cards, Trials |
| D1 | `cooldowns` | [icon_cooldowns.png](../../../assets/ui/card_icons/icon_cooldowns.png) | stat_cards |
| D2 | `crit_damage` | [icon_crit_damage.png](../../../assets/ui/card_icons/icon_crit_damage.png) | stat_cards, Trials |
| D3 | `move_speed` | [icon_move_speed.png](../../../assets/ui/card_icons/icon_move_speed.png) | stat_cards, Trials, fortune |
| D4 | `pickup_range` | [icon_pickup_range.png](../../../assets/ui/card_icons/icon_pickup_range.png) | stat_cards |

### fortune-atlas-04

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `regen` | [icon_regen.png](../../../assets/ui/card_icons/icon_regen.png) | stat_cards, Trials, fortune |
| A2 | `shard_gain` | [icon_shard_gain.png](../../../assets/ui/card_icons/icon_shard_gain.png) | stat_cards, fortune |
| A3 | `melee_damage` | [icon_melee_damage.png](../../../assets/ui/card_icons/icon_melee_damage.png) | fortune |
| A4 | `shot_damage` | [icon_shot_damage.png](../../../assets/ui/card_icons/icon_shot_damage.png) | fortune |
| B1 | `dash_cooldown` | [icon_dash_cooldown.png](../../../assets/ui/card_icons/icon_dash_cooldown.png) | fortune, Trials |
| B2 | `heat_capacity` | [icon_heat_capacity.png](../../../assets/ui/card_icons/icon_heat_capacity.png) | fortune |
| B3 | `fortune_broken` | [icon_fortune_broken.png](../../../assets/ui/card_icons/icon_fortune_broken.png) | fortune |
| B4 | `lucky_red` | [icon_lucky_red.png](../../../assets/ui/card_icons/icon_lucky_red.png) | fortune |
| C1 | `blood_harvest` | [icon_blood_harvest.png](../../../assets/ui/card_icons/icon_blood_harvest.png) | combos |
| C2 | `shatter_dash` | [icon_shatter_dash.png](../../../assets/ui/card_icons/icon_shatter_dash.png) | combos |
| C3 | `slipstream` | [icon_slipstream.png](../../../assets/ui/card_icons/icon_slipstream.png) | combos |
| C4 | `spiked_phase` | [icon_spiked_phase.png](../../../assets/ui/card_icons/icon_spiked_phase.png) | combos |
| D1 | `spell_cinder_wheel` | [icon_spell_cinder_wheel.png](../../../assets/ui/card_icons/icon_spell_cinder_wheel.png) | spell reference |
| D2 | `spell_furnace_wall` | [icon_spell_furnace_wall.png](../../../assets/ui/card_icons/icon_spell_furnace_wall.png) | spell reference |
| D3 | `spell_hail_volley` | [icon_spell_hail_volley.png](../../../assets/ui/card_icons/icon_spell_hail_volley.png) | spell reference |
| D4 | `spell_glacier_gate` | [icon_spell_glacier_gate.png](../../../assets/ui/card_icons/icon_spell_glacier_gate.png) | spell reference |

### pairs-atlas-05

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `spell_arc_lash` | [icon_spell_arc_lash.png](../../../assets/ui/card_icons/icon_spell_arc_lash.png) | spell reference |
| A2 | `spell_thunderstep` | [icon_spell_thunderstep.png](../../../assets/ui/card_icons/icon_spell_thunderstep.png) | spell reference |
| A3 | `spell_acid_fan` | [icon_spell_acid_fan.png](../../../assets/ui/card_icons/icon_spell_acid_fan.png) | spell reference |
| A4 | `spell_blight_bloom` | [icon_spell_blight_bloom.png](../../../assets/ui/card_icons/icon_spell_blight_bloom.png) | spell reference |
| B1 | `spell_crescent_blades` | [icon_spell_crescent_blades.png](../../../assets/ui/card_icons/icon_spell_crescent_blades.png) | spell reference |
| B2 | `spell_red_thread` | [icon_spell_red_thread.png](../../../assets/ui/card_icons/icon_spell_red_thread.png) | spell reference |
| B3 | `pair_thermal_shock` | [icon_pair_thermal_shock.png](../../../assets/ui/card_icons/icon_pair_thermal_shock.png) | pair |
| B4 | `pair_toxic_fumes` | [icon_pair_toxic_fumes.png](../../../assets/ui/card_icons/icon_pair_toxic_fumes.png) | pair |
| C1 | `pair_ignition_arc` | [icon_pair_ignition_arc.png](../../../assets/ui/card_icons/icon_pair_ignition_arc.png) | pair |
| C2 | `pair_boiling_blood` | [icon_pair_boiling_blood.png](../../../assets/ui/card_icons/icon_pair_boiling_blood.png) | pair |
| C3 | `pair_cold_circuit` | [icon_pair_cold_circuit.png](../../../assets/ui/card_icons/icon_pair_cold_circuit.png) | pair |
| C4 | `pair_black_ice` | [icon_pair_black_ice.png](../../../assets/ui/card_icons/icon_pair_black_ice.png) | pair |
| D1 | `pair_brittle` | [icon_pair_brittle.png](../../../assets/ui/card_icons/icon_pair_brittle.png) | pair |
| D2 | `pair_neurotoxin` | [icon_pair_neurotoxin.png](../../../assets/ui/card_icons/icon_pair_neurotoxin.png) | pair |
| D3 | `pair_arterial_arc` | [icon_pair_arterial_arc.png](../../../assets/ui/card_icons/icon_pair_arterial_arc.png) | pair |
| D4 | `pair_sepsis` | [icon_pair_sepsis.png](../../../assets/ui/card_icons/icon_pair_sepsis.png) | pair |

### blade-passives-06

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `blade_orbit` | [icon_blade_orbit.png](../../../assets/ui/card_icons/icon_blade_orbit.png) | items |
| A2 | `blade_storm` | [icon_blade_storm.png](../../../assets/ui/card_icons/icon_blade_storm.png) | items |
| A3 | `chain_blast` | [icon_chain_blast.png](../../../assets/ui/card_icons/icon_chain_blast.png) | items |
| A4 | `chain_cut` | [icon_chain_cut.png](../../../assets/ui/card_icons/icon_chain_cut.png) | items |
| B1 | `counter` | [icon_counter.png](../../../assets/ui/card_icons/icon_counter.png) | items |
| B2 | `echo_slash` | [icon_echo_slash.png](../../../assets/ui/card_icons/icon_echo_slash.png) | items |
| B3 | `finisher_plus` | [icon_finisher_plus.png](../../../assets/ui/card_icons/icon_finisher_plus.png) | items |
| B4 | `fissure` | [icon_fissure.png](../../../assets/ui/card_icons/icon_fissure.png) | items |
| C1 | `flurry` | [icon_flurry.png](../../../assets/ui/card_icons/icon_flurry.png) | items |
| C2 | `heavy` | [icon_heavy.png](../../../assets/ui/card_icons/icon_heavy.png) | items |
| C3 | `long_shadow` | [icon_long_shadow.png](../../../assets/ui/card_icons/icon_long_shadow.png) | items |
| C4 | `lunge_step` | [icon_lunge_step.png](../../../assets/ui/card_icons/icon_lunge_step.png) | items |
| D1 | `parry_edge` | [icon_parry_edge.png](../../../assets/ui/card_icons/icon_parry_edge.png) | items |
| D2 | `riposte_chain` | [icon_riposte_chain.png](../../../assets/ui/card_icons/icon_riposte_chain.png) | items |
| D3 | `shared_stress_mark` | [icon_shared_stress_mark.png](../../../assets/ui/card_icons/icon_shared_stress_mark.png) | items |
| D4 | `split_wave` | [icon_split_wave.png](../../../assets/ui/card_icons/icon_split_wave.png) | items |

### item-passives-07

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `cold_snap` | [icon_cold_snap.png](../../../assets/ui/card_icons/icon_cold_snap.png) | items |
| A2 | `executioner` | [icon_executioner.png](../../../assets/ui/card_icons/icon_executioner.png) | items |
| A3 | `heat_sink` | [icon_heat_sink.png](../../../assets/ui/card_icons/icon_heat_sink.png) | items |
| A4 | `kinetic_dash` | [icon_kinetic_dash.png](../../../assets/ui/card_icons/icon_kinetic_dash.png) | items |
| B1 | `meltdown` | [icon_meltdown.png](../../../assets/ui/card_icons/icon_meltdown.png) | items |
| B2 | `momentum` | [icon_momentum.png](../../../assets/ui/card_icons/icon_momentum.png) | items |
| B3 | `phase_strike` | [icon_phase_strike.png](../../../assets/ui/card_icons/icon_phase_strike.png) | items |
| B4 | `swift_feet` | [icon_swift_feet.png](../../../assets/ui/card_icons/icon_swift_feet.png) | items |
| C1 | `thermal_edge` | [icon_thermal_edge.png](../../../assets/ui/card_icons/icon_thermal_edge.png) | items |
| C2 | `thorn_mantle` | [icon_thorn_mantle.png](../../../assets/ui/card_icons/icon_thorn_mantle.png) | items |
| C3 | `vampiric_core` | [icon_vampiric_core.png](../../../assets/ui/card_icons/icon_vampiric_core.png) | items |
| C4 | `wildfire` | [icon_wildfire.png](../../../assets/ui/card_icons/icon_wildfire.png) | items |
| D1 | `aegis` | [icon_aegis.png](../../../assets/ui/card_icons/icon_aegis.png) | abilities |
| D2 | `blink` | [icon_blink.png](../../../assets/ui/card_icons/icon_blink.png) | abilities |
| D3 | `combo_sword` | [icon_combo_sword.png](../../../assets/ui/card_icons/icon_combo_sword.png) | abilities |
| D4 | `pulse_gun` | [icon_pulse_gun.png](../../../assets/ui/card_icons/icon_pulse_gun.png) | abilities |

### stat-passives-08

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `adrenaline` | [icon_adrenaline.png](../../../assets/ui/card_icons/icon_adrenaline.png) | stat_cards |
| A2 | `close_quarters` | [icon_close_quarters.png](../../../assets/ui/card_icons/icon_close_quarters.png) | stat_cards |
| A3 | `fast_hands` | [icon_fast_hands.png](../../../assets/ui/card_icons/icon_fast_hands.png) | stat_cards |
| A4 | `glass_cannon` | [icon_glass_cannon.png](../../../assets/ui/card_icons/icon_glass_cannon.png) | stat_cards |
| B1 | `heat_shield` | [icon_heat_shield.png](../../../assets/ui/card_icons/icon_heat_shield.png) | stat_cards |
| B2 | `hoarder` | [icon_hoarder.png](../../../assets/ui/card_icons/icon_hoarder.png) | stat_cards |
| B3 | `lifesprout` | [icon_lifesprout.png](../../../assets/ui/card_icons/icon_lifesprout.png) | stat_cards |
| B4 | `onrush` | [icon_onrush.png](../../../assets/ui/card_icons/icon_onrush.png) | stat_cards |
| C1 | `overkill` | [icon_overkill.png](../../../assets/ui/card_icons/icon_overkill.png) | stat_cards |
| C2 | `reflex` | [icon_reflex.png](../../../assets/ui/card_icons/icon_reflex.png) | stat_cards |
| C3 | `scavenger` | [icon_scavenger.png](../../../assets/ui/card_icons/icon_scavenger.png) | stat_cards |
| C4 | `third_strike` | [icon_third_strike.png](../../../assets/ui/card_icons/icon_third_strike.png) | stat_cards |
| D1 | `vent_mend` | [icon_vent_mend.png](../../../assets/ui/card_icons/icon_vent_mend.png) | stat_cards |

### core-passives-09

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A3 | `attack_speed` | [icon_attack_speed.png](../../../assets/ui/card_icons/icon_attack_speed.png) | stat_cards, Trials |
| A4 | `crit_chance` | [icon_crit_chance.png](../../../assets/ui/card_icons/icon_crit_chance.png) | stat_cards, Trials |
| B1 | `damage` | [icon_damage.png](../../../assets/ui/card_icons/icon_damage.png) | stat_cards, Trials |
| B2 | `max_hp` | [icon_max_hp.png](../../../assets/ui/card_icons/icon_max_hp.png) | stat_cards, Trials, fortune |
| B3 | `ember_core` | [icon_ember_core.png](../../../assets/ui/card_icons/icon_ember_core.png) | items |
| B4 | `frost_core` | [icon_frost_core.png](../../../assets/ui/card_icons/icon_frost_core.png) | items |
| C1 | `shared_bleed` | [icon_shared_bleed.png](../../../assets/ui/card_icons/icon_shared_bleed.png) | items |
| C2 | `storm_core` | [icon_storm_core.png](../../../assets/ui/card_icons/icon_storm_core.png) | items |
| C3 | `venom_core` | [icon_venom_core.png](../../../assets/ui/card_icons/icon_venom_core.png) | items |
| C4 | `double_slash` | [icon_double_slash.png](../../../assets/ui/card_icons/icon_double_slash.png) | items |
| D1 | `gun_backfire` | [icon_gun_backfire.png](../../../assets/ui/card_icons/icon_gun_backfire.png) | items |
| D2 | `gun_ring` | [icon_gun_ring.png](../../../assets/ui/card_icons/icon_gun_ring.png) | items |
| D3 | `gun_twin` | [icon_gun_twin.png](../../../assets/ui/card_icons/icon_gun_twin.png) | items |
| D4 | `halo_shot` | [icon_halo_shot.png](../../../assets/ui/card_icons/icon_halo_shot.png) | items |

### modifiers-10

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `thrust` | [icon_thrust.png](../../../assets/ui/card_icons/icon_thrust.png) | items |
| A2 | `whirl` | [icon_whirl.png](../../../assets/ui/card_icons/icon_whirl.png) | items |
| A3 | `wide_arc` | [icon_wide_arc.png](../../../assets/ui/card_icons/icon_wide_arc.png) | items |
| A4 | `gun_big_shot` | [icon_gun_big_shot.png](../../../assets/ui/card_icons/icon_gun_big_shot.png) | items |
| B1 | `gun_echo` | [icon_gun_echo.png](../../../assets/ui/card_icons/icon_gun_echo.png) | items |
| B2 | `gun_homing` | [icon_gun_homing.png](../../../assets/ui/card_icons/icon_gun_homing.png) | items |
| B3 | `gun_mine` | [icon_gun_mine.png](../../../assets/ui/card_icons/icon_gun_mine.png) | items |
| B4 | `gun_pierce` | [icon_gun_pierce.png](../../../assets/ui/card_icons/icon_gun_pierce.png) | items |
| C1 | `gun_rapid_fire` | [icon_gun_rapid_fire.png](../../../assets/ui/card_icons/icon_gun_rapid_fire.png) | items |
| C2 | `gun_ricochet` | [icon_gun_ricochet.png](../../../assets/ui/card_icons/icon_gun_ricochet.png) | items |
| C3 | `gun_spiral` | [icon_gun_spiral.png](../../../assets/ui/card_icons/icon_gun_spiral.png) | items |
| C4 | `gun_swirl` | [icon_gun_swirl.png](../../../assets/ui/card_icons/icon_gun_swirl.png) | items |
| D1 | `gun_threadline` | [icon_gun_threadline.png](../../../assets/ui/card_icons/icon_gun_threadline.png) | items |
| D2 | `orbit_rounds` | [icon_orbit_rounds.png](../../../assets/ui/card_icons/icon_orbit_rounds.png) | items |
| D3 | `split_shot` | [icon_split_shot.png](../../../assets/ui/card_icons/icon_split_shot.png) | items |
| D4 | `gun_glaive` | [icon_gun_glaive.png](../../../assets/ui/card_icons/icon_gun_glaive.png) | items |

### machines-13

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `engineer_00` | [icon_engineer_00.png](../../../assets/ui/card_icons/icon_engineer_00.png) | character |
| A2 | `engineer_01` | [icon_engineer_01.png](../../../assets/ui/card_icons/icon_engineer_01.png) | character |
| A3 | `engineer_02` | [icon_engineer_02.png](../../../assets/ui/card_icons/icon_engineer_02.png) | character |
| A4 | `engineer_03` | [icon_engineer_03.png](../../../assets/ui/card_icons/icon_engineer_03.png) | character |
| B1 | `engineer_04` | [icon_engineer_04.png](../../../assets/ui/card_icons/icon_engineer_04.png) | character |
| B2 | `engineer_05` | [icon_engineer_05.png](../../../assets/ui/card_icons/icon_engineer_05.png) | character |
| B3 | `engineer_06` | [icon_engineer_06.png](../../../assets/ui/card_icons/icon_engineer_06.png) | character |
| B4 | `engineer_07` | [icon_engineer_07.png](../../../assets/ui/card_icons/icon_engineer_07.png) | character |
| C1 | `engineer_08` | [icon_engineer_08.png](../../../assets/ui/card_icons/icon_engineer_08.png) | character |
| C2 | `engineer_09` | [icon_engineer_09.png](../../../assets/ui/card_icons/icon_engineer_09.png) | character |
| C3 | `engineer_10` | [icon_engineer_10.png](../../../assets/ui/card_icons/icon_engineer_10.png) | character |
| C4 | `engineer_11` | [icon_engineer_11.png](../../../assets/ui/card_icons/icon_engineer_11.png) | character |
| D1 | `engineer_12` | [icon_engineer_12.png](../../../assets/ui/card_icons/icon_engineer_12.png) | character |
| D2 | `engineer_13` | [icon_engineer_13.png](../../../assets/ui/card_icons/icon_engineer_13.png) | character |
| D3 | `engineer_14` | [icon_engineer_14.png](../../../assets/ui/card_icons/icon_engineer_14.png) | character |
| D4 | `engineer_15` | [icon_engineer_15.png](../../../assets/ui/card_icons/icon_engineer_15.png) | character |

### forms-11

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `gun_lance` | [icon_gun_lance.png](../../../assets/ui/card_icons/icon_gun_lance.png) | items |
| A2 | `gun_laser` | [icon_gun_laser.png](../../../assets/ui/card_icons/icon_gun_laser.png) | items |
| A3 | `gun_rune_explosion` | [icon_gun_rune_explosion.png](../../../assets/ui/card_icons/icon_gun_rune_explosion.png) | items |
| A4 | `gun_seekers` | [icon_gun_seekers.png](../../../assets/ui/card_icons/icon_gun_seekers.png) | items |
| B1 | `gun_void` | [icon_gun_void.png](../../../assets/ui/card_icons/icon_gun_void.png) | items |
| B2 | `gun_wave` | [icon_gun_wave.png](../../../assets/ui/card_icons/icon_gun_wave.png) | items |
| B3 | `gun_wisps` | [icon_gun_wisps.png](../../../assets/ui/card_icons/icon_gun_wisps.png) | items |
| B4 | `decoy` | [icon_decoy.png](../../../assets/ui/card_icons/icon_decoy.png) | skill |
| C1 | `starbound_arc_jump` | [icon_starbound_arc_jump.png](../../../assets/ui/card_icons/icon_starbound_arc_jump.png) | starbound |
| C2 | `starbound_detonation` | [icon_starbound_detonation.png](../../../assets/ui/card_icons/icon_starbound_detonation.png) | starbound |
| C3 | `starbound_echo_cast` | [icon_starbound_echo_cast.png](../../../assets/ui/card_icons/icon_starbound_echo_cast.png) | starbound |
| C4 | `starbound_fervour` | [icon_starbound_fervour.png](../../../assets/ui/card_icons/icon_starbound_fervour.png) | starbound |
| D1 | `starbound_rising_edge` | [icon_starbound_rising_edge.png](../../../assets/ui/card_icons/icon_starbound_rising_edge.png) | starbound |
| D2 | `recall` | [icon_recall.png](../../../assets/ui/card_icons/icon_recall.png) | skill |
| D3 | `engineer_barrier` | [icon_engineer_barrier.png](../../../assets/ui/card_icons/icon_engineer_barrier.png) | skill |
| D4 | `engineer_bomb` | [icon_engineer_bomb.png](../../../assets/ui/card_icons/icon_engineer_bomb.png) | skill |

### spirits-12

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `summoner_00` | [icon_summoner_00.png](../../../assets/ui/card_icons/icon_summoner_00.png) | character |
| A2 | `summoner_01` | [icon_summoner_01.png](../../../assets/ui/card_icons/icon_summoner_01.png) | character |
| A3 | `summoner_02` | [icon_summoner_02.png](../../../assets/ui/card_icons/icon_summoner_02.png) | character |
| A4 | `summoner_03` | [icon_summoner_03.png](../../../assets/ui/card_icons/icon_summoner_03.png) | character |
| B1 | `summoner_04` | [icon_summoner_04.png](../../../assets/ui/card_icons/icon_summoner_04.png) | character |
| B2 | `summoner_05` | [icon_summoner_05.png](../../../assets/ui/card_icons/icon_summoner_05.png) | character |
| B3 | `summoner_06` | [icon_summoner_06.png](../../../assets/ui/card_icons/icon_summoner_06.png) | character |
| B4 | `summoner_07` | [icon_summoner_07.png](../../../assets/ui/card_icons/icon_summoner_07.png) | character |
| C1 | `summoner_08` | [icon_summoner_08.png](../../../assets/ui/card_icons/icon_summoner_08.png) | character |
| C2 | `summoner_09` | [icon_summoner_09.png](../../../assets/ui/card_icons/icon_summoner_09.png) | character |
| C3 | `summoner_10` | [icon_summoner_10.png](../../../assets/ui/card_icons/icon_summoner_10.png) | character |
| C4 | `summoner_11` | [icon_summoner_11.png](../../../assets/ui/card_icons/icon_summoner_11.png) | character |
| D1 | `summoner_12` | [icon_summoner_12.png](../../../assets/ui/card_icons/icon_summoner_12.png) | character |
| D2 | `summoner_13` | [icon_summoner_13.png](../../../assets/ui/card_icons/icon_summoner_13.png) | character |
| D3 | `spirit_swap` | [icon_spirit_swap.png](../../../assets/ui/card_icons/icon_spirit_swap.png) | skill |
| D4 | `summoner` | [icon_summoner.png](../../../assets/ui/card_icons/icon_summoner.png) | skill |

### trials-15

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `thorn_guard` | [icon_thorn_guard.png](../../../assets/ui/card_icons/icon_thorn_guard.png) | Trials |
| A2 | `pilgrims_thread` | [icon_pilgrims_thread.png](../../../assets/ui/card_icons/icon_pilgrims_thread.png) | Trials |
| A3 | `storm_quill` | [icon_storm_quill.png](../../../assets/ui/card_icons/icon_storm_quill.png) | Trials |
| A4 | `first_light` | [icon_first_light.png](../../../assets/ui/card_icons/icon_first_light.png) | Trials |
| B1 | `dusk_mirror` | [icon_dusk_mirror.png](../../../assets/ui/card_icons/icon_dusk_mirror.png) | Trials |
| B2 | `ruby_heart` | [icon_ruby_heart.png](../../../assets/ui/card_icons/icon_ruby_heart.png) | Trials |
| B3 | `glass_star` | [icon_glass_star.png](../../../assets/ui/card_icons/icon_glass_star.png) | Trials |
| B4 | `storm_dial` | [icon_storm_dial.png](../../../assets/ui/card_icons/icon_storm_dial.png) | Trials |
| C1 | `void_boots` | [icon_void_boots.png](../../../assets/ui/card_icons/icon_void_boots.png) | Trials |
| C2 | `iron_vow` | [icon_iron_vow.png](../../../assets/ui/card_icons/icon_iron_vow.png) | Trials |
| C3 | `spark_engine` | [icon_spark_engine.png](../../../assets/ui/card_icons/icon_spark_engine.png) | Trials |
| C4 | `choir_bell` | [icon_choir_bell.png](../../../assets/ui/card_icons/icon_choir_bell.png) | Trials |
| D1 | `extra_projectile` | [icon_extra_projectile.png](../../../assets/ui/card_icons/icon_extra_projectile.png) | Trials |
| D2 | `spell_cooldown` | [icon_spell_cooldown.png](../../../assets/ui/card_icons/icon_spell_cooldown.png) | Trials |
| D3 | `spell_damage` | [icon_spell_damage.png](../../../assets/ui/card_icons/icon_spell_damage.png) | Trials |
| D4 | `luck` | [icon_luck.png](../../../assets/ui/card_icons/icon_luck.png) | Trials |

### constellations-16

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `starfire` | [icon_starfire.png](../../../assets/ui/card_icons/icon_starfire.png) | Trials |
| A2 | `royal_edge` | [icon_royal_edge.png](../../../assets/ui/card_icons/icon_royal_edge.png) | Trials |
| A3 | `equinox` | [icon_equinox.png](../../../assets/ui/card_icons/icon_equinox.png) | Trials |
| A4 | `ironheart` | [icon_ironheart.png](../../../assets/ui/card_icons/icon_ironheart.png) | Trials |
| B1 | `twin_fangs` | [icon_twin_fangs.png](../../../assets/ui/card_icons/icon_twin_fangs.png) | Trials |
| B2 | `hunters_eye` | [icon_hunters_eye.png](../../../assets/ui/card_icons/icon_hunters_eye.png) | Trials |
| B3 | `timeweaver` | [icon_timeweaver.png](../../../assets/ui/card_icons/icon_timeweaver.png) | Trials |
| B4 | `bulwark` | [icon_bulwark.png](../../../assets/ui/card_icons/icon_bulwark.png) | retired |
| C1 | `const_deep_wounds` | [icon_const_deep_wounds.png](../../../assets/ui/card_icons/icon_const_deep_wounds.png) | constellation |
| C2 | `const_glass_sky` | [icon_const_glass_sky.png](../../../assets/ui/card_icons/icon_const_glass_sky.png) | constellation |
| C3 | `const_hunters_sky` | [icon_const_hunters_sky.png](../../../assets/ui/card_icons/icon_const_hunters_sky.png) | constellation |
| C4 | `const_meteor` | [icon_const_meteor.png](../../../assets/ui/card_icons/icon_const_meteor.png) | constellation |
| D1 | `const_prism` | [icon_const_prism.png](../../../assets/ui/card_icons/icon_const_prism.png) | constellation |
| D2 | `const_starfall` | [icon_const_starfall.png](../../../assets/ui/card_icons/icon_const_starfall.png) | constellation |
| D3 | `const_supernova` | [icon_const_supernova.png](../../../assets/ui/card_icons/icon_const_supernova.png) | constellation |
| D4 | `const_twin_star` | [icon_const_twin_star.png](../../../assets/ui/card_icons/icon_const_twin_star.png) | constellation |

### tools-curses-14-b

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `engineer_16` | [icon_engineer_16.png](../../../assets/ui/card_icons/icon_engineer_16.png) | character |
| A2 | `engineer_17` | [icon_engineer_17.png](../../../assets/ui/card_icons/icon_engineer_17.png) | character |
| A3 | `engineer_18` | [icon_engineer_18.png](../../../assets/ui/card_icons/icon_engineer_18.png) | character |
| A4 | `engineer_19` | [icon_engineer_19.png](../../../assets/ui/card_icons/icon_engineer_19.png) | character |
| B1 | `engineer` | [icon_engineer.png](../../../assets/ui/card_icons/icon_engineer.png) | skill |
| B2 | `engineer_tether` | [icon_engineer_tether.png](../../../assets/ui/card_icons/icon_engineer_tether.png) | skill |
| B3 | `engineer_ram` | [icon_engineer_ram.png](../../../assets/ui/card_icons/icon_engineer_ram.png) | skill |
| B4 | `engineer_detonate` | [icon_engineer_detonate.png](../../../assets/ui/card_icons/icon_engineer_detonate.png) | skill |
| C1 | `engineer_drop` | [icon_engineer_drop.png](../../../assets/ui/card_icons/icon_engineer_drop.png) | skill |
| C2 | `blood_price` | [icon_blood_price.png](../../../assets/ui/card_icons/icon_blood_price.png) | curses |
| C3 | `brittle` | [icon_brittle.png](../../../assets/ui/card_icons/icon_brittle.png) | curses |
| C4 | `fevered` | [icon_fevered.png](../../../assets/ui/card_icons/icon_fevered.png) | curses |
| D1 | `glass_heart` | [icon_glass_heart.png](../../../assets/ui/card_icons/icon_glass_heart.png) | curses |
| D2 | `heavy_hands` | [icon_heavy_hands.png](../../../assets/ui/card_icons/icon_heavy_hands.png) | curses |
| D3 | `rooted` | [icon_rooted.png](../../../assets/ui/card_icons/icon_rooted.png) | curses |
| D4 | `tunnel_vision` | [icon_tunnel_vision.png](../../../assets/ui/card_icons/icon_tunnel_vision.png) | curses |

### trial_spells

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `fireball` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| A2 | `meteor` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| A3 | `burning_ground` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| A4 | `cinder_wheel` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| A5 | `furnace_wall` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| B1 | `frost_nova` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| B2 | `ice_lances` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| B3 | `blizzard` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| B4 | `hail_volley` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| B5 | `glacier_gate` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| C1 | `sky_strike` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| C2 | `static_field` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| C3 | `ball_lightning` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| C4 | `arc_lash` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| C5 | `thunderstep` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| D1 | `venom_orb` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| D2 | `toxic_cloud` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| D3 | `spitter_vine` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| D4 | `acid_fan` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| D5 | `blight_bloom` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| E1 | `blood_thorns` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| E2 | `hemorrhage` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| E3 | `leech` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| E4 | `crescent_blades` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |
| E5 | `red_thread` | [icon_trial_spells.png](../../../assets/ui/card_icons/icon_trial_spells.png) | Trials atlas |

### trial_first

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `fork` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| A2 | `bait` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| A3 | `firewalk` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| A4 | `bellows` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| A5 | `fire_cage` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| B1 | `still_image` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| B2 | `crosscut` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| B3 | `storm_eye` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| B4 | `broadside` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| B5 | `avalanche` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| C1 | `rapid_conduit` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| C2 | `static_tide` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| C3 | `slingshot` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| C4 | `long_arc` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| C5 | `aftershock` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| D1 | `corrosive_pull` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| D2 | `miasma` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| D3 | `acid_bite` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| D4 | `runoff` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| D5 | `seedbed` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| E1 | `heartbloom` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| E2 | `contagion` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| E3 | `blood_trail` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| E4 | `homing_moon` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |
| E5 | `close_knit` | [icon_trial_first.png](../../../assets/ui/card_icons/icon_trial_first.png) | Trials atlas |

### trial_second

| Cell | Runtime ID | Output | Views |
|---|---|---|---|
| A1 | `afterburn` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| A2 | `second_sky` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| A3 | `solar_flare` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| A4 | `shooting_star` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| A5 | `backdraft` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| B1 | `ice_bridge` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| B2 | `ice_return` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| B3 | `deep_freeze` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| B4 | `shatter` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| B5 | `icefall` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| C1 | `storm_chain` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| C2 | `chain_field` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| C3 | `live_wire` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| C4 | `feedback` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| C5 | `forked_path` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| D1 | `toxic_burst` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| D2 | `slipstream` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| D3 | `bloom_shot` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| D4 | `splashback` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| D5 | `early_bloom` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| E1 | `thorn_fence` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| E2 | `rupture` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| E3 | `crimson_ward` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| E4 | `eclipse` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
| E5 | `sever` | [icon_trial_second.png](../../../assets/ui/card_icons/icon_trial_second.png) | Trials atlas |
