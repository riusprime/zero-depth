# Shared enemies by region

The reviewed lineup has fourteen common bodies. Eight ordinary biomes give each family one local attack rule, for **112 family and biome combinations**. The Void uses its own cast. Its studio lineup at review time was Stalker, Knight, Sentry, Mote and Fault Regent. Later Void additions use separate IDs and never inherit this table.

## Roster audit

The lineup is a comparison sheet. Roles enter play through different sources.

| Source | Ordinary families |
| --- | --- |
| Base mix, opening tier | Charger, Needle |
| Base mix, tier 1 | Warden, Arc Caster, Swarmer, Splitter |
| Base mix, tier 2 | Bomb Drone, Shield Bearer, Mine Layer, Sniper |
| Base mix, tier 3 | Mender |
| Splitter death | Two Splitlings |
| Brood Mother and Hive Lens | Hatchling and Lens Drone respectively |

These are the initial rows in `data/spawning/floor_1.tres`. The floor curve, local roster and encounter still decide which rows are legal. A local variant replaces its base slot when it opens. The ordinary attack rule uses the actual actor ID so the Charger family never adds a second trail to a Frost or Ember Charger. Shared elites Breaker, Rift Hunter and Conduit keep their own rules.

| Biome | Pair | Variant | Swarm |
| --- | --- | --- | --- |
| Frozen Shore | Frost Spitter, Glacier Turtle | Frost Charger | Ice Crab |
| Red Canyon | Kiln Beetle, Cinder Priest | Ember Charger | Ember Flea |
| Ruins | Wire Weaver, Scrap Hound | Rubble Warden | Dust Mite |
| Night Rocks | Rock Lurker, Stone Thrower | Dim Needle | Cave Bat |
| Starfall | Star Warper, Gravity Node | Split Sniper | Star Mote |
| Wispwood | Rootbinder, Thornback | Briar Charger | Acorn Beetle |
| Belfry | Bell Keeper, Chain Wraith | Echo Warden | Brass Tick |
| Hanging Market | Carpet Rider, Glassblower | Sling Needle | Clay Scarab |

## What changes in combat

`BiomeDefinition.ordinary_motion` selects the local rule. The native windup and strike read the same locks as the full attack forecast. Each cue also carries `regional_motion` for the body tell. The actor ID, body radius, armor, primary hit damage, base shot count and elite logic stay intact.

| Region and data key | Attack rule | Mine Layer | Mender |
| --- | --- | --- | --- |
| Frozen Shore · `ice` | One 0.68 m slick for 66 ticks | Slick just beyond the mine | Slick under healed ally |
| Red Canyon · `cinder` | One 0.60 m ember, visible for 30 ticks before a single 3 damage burn scaled by danger | Ember beyond the mine | Ember under healed ally |
| Ruins · `rubble` | One 0.76 m patch for 72 ticks, 73% walking speed | Loose stones beyond the mine | Stones under healed ally |
| Night Rocks · `shade` | Lock early, hold 12 ticks, cancel if the hero slips behind the attack | 1.1 m to the rear | Farthest wounded ally from the hero |
| Starfall · `orbit` | Open on one shoulder, with a curling rush and rotated orb gaps | 1.3 m sideways | Pass the beam to another wounded ally after a heal |
| Wispwood · `briar` | Extend rush 0.8 m, reach forward on swipes and bash, anticipate movement on casts | 1.4 m ahead | Closest wounded ally to the hero |
| Belfry · `toll` | Release on a 15-tick beat after the full warning plus at least 4 ticks | Synchronize drop and arm the full fuse to the beat | Synchronize first heal to the beat |
| Hanging Market · `glass` | Mirror the angle by actor ID and game second, with an extra 8-tick hold on one hand | Offset 0.9 m by side and existing count | Largest raw HP deficit |

A terrain patch starts on commitment. Charger, Swarmer and Hatchling leave it on their opening stride. Warden, Splitter and Splitling use their locked disc, and Shield Bearer uses the middle of its bash. Needle, Sniper, Lens Drone and Arc Caster use the opening ray, up to 3 m from the caster. A rune uses its disc and a bomb waits for the lob to land. Occupied or blocked paths skip placement. One patch per owner and a shared 16-patch cutoff protect the longer signature trails. Fires share the established cooldown.

A blocked mine offset falls back to the layer's feet. Its idle circle and armed warning still use the real blast center. A Mender keeps a single visible target and heals one ally per pulse. The dash, contact and shot collision paths still run through the native kernels.

## Save and checks

The optional `attack_revision` on a run payload follows the active floor. A save without the field keeps the original attacks until a fresh floor, including after a second save or live balance edits. Regional metadata belongs to the compiled tables. No actor is renumbered and no random stream is added.

Godot 4.8 headless passed 75 tests with 14,526 assertions across nine scripts on 29 December 2026. `tests/unit/sim/test_regional_attacks.gd` runs all 112 combinations, including actual releases, support beams, mine positions, cover, burn delay and patch caps. `tests/unit/app/test_regional_attack_saves.gd` restores active fights twice in every ordinary biome and checks new and legacy campaign saves. The other seven scripts cover native AI, existing variants, ground tells, local enemies, hostile fireballs, regional save compatibility and run saves. These checks cover gameplay and reader data. The earlier seed 42 campaign predates these changes.
