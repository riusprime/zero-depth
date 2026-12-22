# Every sound in the game, and what it plays on

This is the list to work from when replacing sounds. It was read from the code on `claude/v0120` at `f2eb4b73`
(`assets/audio/manifest.json`, `data/audio/cues/`, `src/presentation/audio/`). It replaces
[`SFX_NEEDS.md`](SFX_NEEDS.md), whose 24-cue list is from v0.1.0.

- **136 sound files:** 129 effects and 5 biome ambience loops in the game, plus the 2 raw door recordings you sent
  in `unprocessed_images/audio_v080/` (already in the game as `boss_door_opening` and `boss_door_impact`).
- **Everything except the two doors was synthesised by `scripts/audio/generate_sfx.py`.** Every one can be
  replaced.
- **There is no music.** The `Music` bus exists, but nothing plays on it.
- The VFX pack scenes (`assets/BinbunVFX/`) have empty audio players with no sound in them. They play nothing.

## How to replace one

Name the file after the **id** in the first column (`.wav` or `.ogg`) and drop it in one of these folders:

- `%APPDATA%\Godot\app_userdata\Zero Depth\audio_override\<id>.wav`: no rebuild needed. The game picks it up the
  next time it starts. Good for trying sounds out.
- `assets/audio/override/<id>.wav` (create the folder): inside the project, so it ships with the build.

To make it permanent, the lead moves the file to `assets/audio/sfx/<id>.wav` (or `ambience/`), updates the
manifest, and removes the synthesised version from the generator. Volume, pitch variation, voice limits and
cooldowns are set per sound in `data/audio/cues/<id>.tres`, so a new file can be levelled without editing it.

**One file plays in many places.** Many sounds are reused at a different pitch (the "Also plays on" column and
the list of borrowed sounds further down). If you replace `boss_slam`, for example, you change about 15 moments at once.
Any borrowed moment can get its own sound if you want one. Tell the lead which ones.

Length is the length of the current file. ⟳ means the sound loops.

## Player: the Blade

| id | Length | Plays on | Also plays on |
|---|---|---|---|
| `blade_slash_1` | 0.21 s | First slash of the combo (right to left) | |
| `blade_slash_2` | 0.21 s | Backhand slash (left to right) | |
| `blade_slash_3` | 0.25 s | Third and later slashes of the combo | Twin Arc's echo swing |
| `blade_thrust` | 0.18 s | Thrust | |
| `blade_spin` | 0.40 s | Spinning finisher | |
| `enemy_hit` | 0.20 s | A melee hit on an enemy (pitched up on crits, down on bosses) | Scrap Hound's yelp |

## Player: the Gun and its forms

| id | Length | Plays on | Also plays on |
|---|---|---|---|
| `bolt_fire` | 0.38 s | Gun shot (the plain bolt) | |
| `bolt_hit` | 0.22 s | A projectile hitting an enemy (pitched up on crits, down on bosses) | |
| `wave_fire` | 0.75 s | Wave form shot | |
| `glaive_throw` | 0.38 s | Glaive form throw | Warlord's duel cast |
| `seekers_fire` | 0.20 s | Seekers form volley | |
| `bomb_throw` | 0.26 s | Bomb form toss | |
| `void_hum` | 0.42 s | Void form shot | |
| `lance_charge` | 1.37 s | Lance charging up (starts after a short hold) | Hive Lens lattice cast |
| `lance_release` | 0.52 s | Lance released | Warlord's recall |
| `laser_loop` | 0.50 s ⟳ | The beam's hum, held while it fires | |
| `wisp_fire` | 0.14 s | A wisp's shot | |

## Player: movement, skills, abilities

| id | Length | Plays on | Also plays on |
|---|---|---|---|
| `dash` | 0.35 s | Dash | Nemesis dash, Warden dash |
| `blink_out` | 0.54 s | Blink, leaving | Judge's return, Warden enters the rift, a teleport event |
| `blink_in` | 0.52 s | Blink, arriving | Judge's rewind, Warden leaves the rift |
| `skill_lunge_cleave` | 0.85 s | Lunge Cleave skill | |
| `skill_scatter_blast` | 0.44 s | Scatter Blast skill | Scatter form shot (no sound of its own yet) |
| `rune_burst` | 0.53 s | Rune Explosion bursting from the hero | Fallen and Warden ward going up |
| `arc_field` | 0.34 s | Arc Field hit | Overcharge strike, Hive Lens lattice ending |
| `frost_nova` | 0.90 s | Frost Nova hit | Frost Shatter |
| `flame_trail` | 0.18 s | Flame Trail hit | Foundry scald burn, Hive Lens glass laid |
| `stress_break` | 0.30 s | Stress Mark's weak side broken | Lens Drone cut, Fallen and Warden ward breaking |
| `guard_block` | 0.65 s | A guarded or blocked hit | Foundry plate forged, Warden reflect, Warlord fence touch |
| `combo_unlock` | 1.65 s | A combo unlocks | Two other reward chimes (pitched down for one) |

## Player: heat

| id | Length | Plays on |
|---|---|---|
| `heat_threshold` | 0.40 s | Heat crosses a threshold |
| `heat_overheat` | 1.00 s | Overheat alarm |
| `heat_vent` | 0.80 s | Vent |
| `vent_cold` | 0.07 s | Vent pressed with nothing to vent (a dull click). Also plays on: Foundry slab cooled, overpressure end and scald end; Hive Lens glass gone; The Fallen's soft fall |

## Player: hurt, low health, death

| id | Length | Plays on |
|---|---|---|
| `hit_taken` | 0.55 s | The hero takes damage (the loudest cue) |
| `low_hp_heartbeat` | 0.43 s | Heartbeat under 30 % HP |
| `player_death` | 1.90 s | The hero dies |

## Enemies: attacks

| id | Length | Plays on | Also plays on |
|---|---|---|---|
| `enemy_windup` | 0.50 s | Every normal enemy's windup (the shared telegraph) | Elites' plain windups |
| `enemy_fire` | 0.42 s | Any hostile projectile fired | |
| `bomb_lob` | 0.45 s | Bomb Drone windup | |
| `bomb_blast` | 1.10 s | Bomb Drone fireball landing | Siege shell, Warden charge burst |
| `arc_bolt` | 0.37 s | Arc Caster bolt | Conduit orb fan, Hive Lens lattice strand hit |
| `rune_erupt` | 0.75 s | Arc Caster rune erupting | |
| `sniper_shot` | 0.85 s | Sniper shot | |
| `shield_bash` | 0.55 s | Shield Bearer bash | Elites' punch, Foundry forge cast, Warden block |
| `mine_arm` | 0.33 s | Mine Layer mine arming | Warden charge burst armed |
| `mine_blast` | 0.95 s | Mine going off | Siege doom shell |
| `mender_heal` | 0.38 s | Mender healing an enemy | |

## Enemies: elites

| id | Length | Plays on | Also plays on |
|---|---|---|---|
| `elite_arrive` | 1.12 s | An elite arrives | |
| `elite_slam` | 0.85 s | Breaker's ground slam | |
| `elite_rift` | 0.85 s | Rift Hunter's rift mark | |
| `elite_slash` | 0.37 s | Rift Hunter reappears and slashes | Warden sword cut |
| `elite_charge` | 1.40 s | Conduit charging its beam | Siege cart arrived |
| `elite_beam` | 0.65 s | Conduit beam firing | |

## Enemies: deaths

| id | Length | Plays on |
|---|---|---|
| `enemy_death_charger` | 0.80 s | Charger, Ember Charger, Frost Charger |
| `enemy_death_warden` | 0.95 s | Warden, Rubble Warden |
| `enemy_death_needle` | 0.70 s | Needle, Dim Needle |
| `enemy_death_hatchling` | 0.33 s | Hatchling, Splitling |
| `enemy_death_arc_caster` | 0.80 s | Arc Caster |
| `enemy_death_bomb_drone` | 0.80 s | Bomb Drone |
| `enemy_death_swarmer` | 0.24 s | Swarmer; also every horde critter, pitched up (Dust Mite, Cave Bat, Ember Flea, Ice Crab, Star Mote) |
| `enemy_death_splitter` | 0.65 s | Splitter |
| `enemy_death_shield_bearer` | 0.95 s | Shield Bearer |
| `enemy_death_mender` | 0.80 s | Mender |
| `enemy_death_mine_layer` | 0.85 s | Mine Layer |
| `enemy_death_sniper` | 0.75 s | Sniper, Split Sniper |
| `enemy_death_lens_drone` | 0.75 s | Lens Drone |

**Enemies with no death sound** (from the death table in `audio_events.gd`. Not checked in play): Cinder Priest,
Kiln Beetle, Frost Spitter, Glacier Turtle, Gravity Node, Star Warper, Wire Weaver, Scrap Hound, Rock Lurker,
Stone Thrower, and the three elites (Breaker, Rift Hunter, Conduit). These are candidates for new sounds, not
replacements.

**The 2026-11 enemies borrow sounds:** Wire Weaver's posts going in = `pylon_lock`; Rock Lurker bursting out =
`wall_break`, its waiting rumble = `boss_floor_burst`; Stone Thrower's rock landing = `boss_slam`; Scrap Hound's
yelp = `enemy_hit`. All their windups use `enemy_windup`.

## Bosses: warnings (one per boss)

Each boss windup plays the shared alarm **and** that boss's own warning.

| id | Length | Plays on | Also plays on |
|---|---|---|---|
| `boss_telegraph` | 0.88 s | The shared two-tone alarm on every boss windup | |
| `boss_telegraph_gatekeeper` | 1.15 s | Gatekeeper | Colossus; The Fallen's Gatekeeper moves |
| `boss_telegraph_brood_mother` | 1.10 s | Brood Mother | |
| `boss_telegraph_siege_engine` | 1.15 s | Siege Engine | |
| `boss_telegraph_warlord` | 1.33 s | Warlord | Nemesis; Warlord's banner cast |
| `boss_telegraph_hive_lens` | 1.20 s | Hive Lens | Prism |
| `boss_telegraph_foundry` | 1.20 s | Foundry | Foundry overpressure cast |
| `boss_telegraph_tidecaller` | 1.45 s | Tidecaller (its bell) | Judge's bell, riptide cast, high tide; The Fallen's Tidecaller moves |
| `boss_telegraph_twin_wardens` | 1.53 s | Twin Wardens (both colours) | The Fallen's shade charge and its Warden moves |
| `boss_telegraph_clockwork_judge` | 1.50 s | Clockwork Judge (its clock) | The Fallen's Judge moves |
| `boss_telegraph_lantern_shade` | 1.70 s | Lantern Shade (its lantern) | |

## Bosses: attacks and mechanics

| id | Length | Plays on |
|---|---|---|
| `boss_slam` | 1.30 s | Slam ring, leap, burrow, charge, tracked marks, kneel, the Judge's verdict pendulum. Also: Judge bell verdict, Tidecaller maelstrom throw, Warlord banner planted, Stone Thrower's rock |
| `boss_laser` | 1.25 s | Sweep, rail, lanes, row lanes, gaze, the Prism's cross and lances. Also: Hive Lens lattice start |
| `boss_mortar` | 0.90 s | Barrage, bolt fan, deploy, brood, pattern, grid, the Wardens' crossfire. Also: Foundry slag drop |
| `boss_floor_burst` | 1.10 s | Floods, row floods, melt (spears or molten floor bursting up). Also: Foundry overpressure, Siege boulder, Warlord duel start, Rock Lurker rumble |
| `boss_tide_pull` | 1.60 s | Tidecaller's Pull. Also: each tide wave (pitched up), riptide wave, high tide cast, maelstrom |
| `boss_twin_chain` | 1.10 s | Twin Wardens' burning chain sweep; a Warden turning angry |
| `boss_judge_echo` | 1.10 s | Clockwork Judge's echo replaying, an echo's ghost strike. Also: time wave |
| `boss_shade_snuff` | 1.25 s | Lantern Shade putting a light out |
| `boss_shade_relight` | 1.10 s | A lantern relighting |
| `boss_stagger` | 1.00 s | Siege Engine's armour stripped (the only place it plays now) |
| `boss_phase` | 1.40 s | A boss changes phase; any Fallen cast without its own sound |
| `boss_death` | 2.60 s | A boss dies |

## Rooms, doors, portals

| id | Length | Plays on | Also plays on |
|---|---|---|---|
| `floor_enter` | 1.85 s | Entering a floor | |
| `arrival_altar` | 2.80 s | Floor 1's arrival altar (your model, my placeholder sound) | |
| `final_altar` | 2.90 s | The purple altar building up before the Colossus rises | |
| `boss_door_opening` | 2.71 s | Boss door grinding open (**your recording**) | Rune door, timed door |
| `boss_door_impact` | 2.95 s | Boss door thudding down (**your recording**) | |
| `boss_door_seal` | 1.02 s | Boss door slamming shut behind you | |
| `portal_open` | 2.00 s | Exit portal opening | Warden rift opening |
| `deep_portal_open` | 2.50 s | The Deep gate opening | |
| `lockdown_close` | 1.07 s | Lockdown bars slamming shut | |
| `lockdown_open` | 1.35 s | Lockdown bars grinding open | |
| `pylon_lock` | 1.26 s | A rune pylon locking in | Approach pylons, Siege lock, Warlord recall warning, Wire Weaver posts |
| `timer_beep` | 0.09 s | Timed door beeps (they speed up) | Warden rift mark |
| `pillar_turn` | 0.45 s | Turning a rune pillar | |
| `purple_runes` | 2.00 s | The purple runes awakening | |
| `wall_break` | 0.90 s | A cracked wall breaking | Foundry plate blown, slab shattered; Siege boulder down; Rock Lurker; The Fallen's hard fall |
| `container_break` | 0.30 s | Crate or urn smashing; a Skill hit on a cracked wall; a lockdown hazard landing | Foundry slab crumbled |
| `barrel_fuse` | 1.00 s | Explosive barrel's fuse lit | Siege cart |
| `barrel_blast` | 1.00 s | Explosive barrel blowing up | Siege turret and cart destroyed |

## Events, shrines, rewards, shop

| id | Length | Plays on |
|---|---|---|
| `event_open` | 1.25 s | An event pedestal waking |
| `event_done` | 1.21 s | An event paying out |
| `curse_gain` | 1.50 s | Taking a curse |
| `ambush_start` | 0.85 s | Ambush Cache seal breaking; a horde surge (pitched down) |
| `overrun_enter` | 1.00 s | Walking into the Overrun room |
| `overrun_clear` | 1.05 s | Overrun room cleared |
| `shrine_blood` | 1.00 s | Blood Shrine taking its price |
| `shrine_chaos` | 1.20 s | Chaos Shrine waking its challenge |
| `fountain_heal` | 1.09 s | Healing fountain |
| `gamble_win` | 0.60 s | Fortune shrine paying out |
| `gamble_fail` | 0.70 s | Fortune shrine failing |
| `altar_open` | 1.30 s | Opening an altar |
| `chest_open` | 1.05 s | Opening a chest |
| `chest_refuse` | 0.36 s | A chest or altar that can't be opened yet |
| `item_pickup` | 0.64 s | Picking up an item; taking a Judge orb |
| `shard_collect` | 0.14 s | Collecting a shard (plays very often, keep it tiny) |
| `shop_open` | 0.51 s | Opening the shop |
| `shop_buy` | 0.81 s | Buying in the shop |
| `shop_sell` | 0.56 s | **Not played anywhere** (nothing in the code calls it) |

## Menus

| id | Length | Plays on |
|---|---|---|
| `ui_move` | 0.09 s | Focus moving between menu buttons |
| `ui_confirm` | 0.25 s | Pressing a button (confirm, pick, start) |
| `ui_back` | 0.22 s | Back, cancel, close |

## Ambience (10 s loops, one per biome)

Replace these with a seamless loop of any length. The game loops the whole file.

| id | Biome |
|---|---|
| `ruins` | Ruins |
| `night_rocks` | Night Rocks |
| `red_canyon` | Red Canyon |
| `frozen_shore` | Frozen Shore |
| `starfall` | Starfall |

## Borrowed sounds: boss moments with no sound of their own

These moments have no file. Each plays another sound at a different pitch (the files are
`src/presentation/audio/*_cues.gd`). Each could get its own sound.

| Boss | Moment → sound it borrows |
|---|---|
| Clockwork Judge | time wave → `boss_judge_echo`; bell → `boss_telegraph_tidecaller`; rewind → `blink_in`; return → `blink_out`; bell verdict → `boss_slam` |
| Tidecaller | riptide cast → `boss_telegraph_tidecaller`; riptide wave → `boss_tide_pull`; high tide cast → `boss_tide_pull`; high tide → `boss_telegraph_tidecaller`; maelstrom → `boss_tide_pull`; maelstrom throw → `boss_slam` |
| Twin Wardens | charge burst armed → `mine_arm`; charge burst → `bomb_blast`; dash → `dash`; ward up → `rune_burst`; ward break → `stress_break`; reflect → `guard_block`; block → `shield_bash`; sword cut → `elite_slash`; rift open → `portal_open`; rift enter → `blink_out`; rift mark → `timer_beep`; rift exit → `blink_in` |
| Siege Engine | lock → `pylon_lock`; shell → `bomb_blast`; boulder → `boss_floor_burst`; boulder down → `wall_break`; turret destroyed → `barrel_blast`; cart → `barrel_fuse`; cart arrived → `elite_charge`; doom shell → `mine_blast`; cart destroyed → `barrel_blast`; armour stripped → `boss_stagger` |
| Foundry | forge cast → `shield_bash`; plate forged → `guard_block`; plate blown → `wall_break`; slab cooled → `vent_cold`; slab crumbled → `container_break`; slab shattered → `wall_break`; slag drop → `boss_mortar`; overpressure cast → `boss_telegraph_foundry`; overpressure → `boss_floor_burst`; overpressure end → `vent_cold`; scald burn → `flame_trail`; scald burn end → `vent_cold` |
| Warlord | banner cast → `boss_telegraph_warlord`; banner planted → `boss_slam`; duel cast → `glaive_throw`; duel start → `boss_floor_burst`; fence touch → `guard_block`; recall warning → `pylon_lock`; recall → `lance_release` |
| Hive Lens | drone cut → `stress_break`; lattice cast → `lance_charge`; lattice start → `boss_laser`; lattice end → `arc_field`; strand hit → `arc_bolt`; glass laid → `flame_trail`; glass gone → `vent_cold` |
| The Fallen | ward up → `rune_burst`; ward break → `stress_break`; shade charge → `boss_telegraph_twin_wardens`; soft fall → `vent_cold`; hard fall → `wall_break`; each remembered boss's move → that boss's warning |
| Colossus, Prism, Nemesis | warnings borrowed from the Gatekeeper, Hive Lens and Warlord |
