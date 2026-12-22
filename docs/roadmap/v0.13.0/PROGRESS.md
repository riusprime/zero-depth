# v0.13.0 · Four paths, eight regions

## Where we are

Four playable heroes and a route of five floors through eight regions. [Scope](PLAN.md) · [Owner playtest](PLAYTEST.md)

## Changes

The portal and hero selection branch is integrated. Regional encounter data, native simulation, art, save compatibility and card icons ship together. The expanded fixture set checks each added biome and guardian, preserves enough health for two damage ticks and places every boss within the test room. The hazard check now validates both authored and procedural meshes.

## Verification

The engine import completed. The game, tests and art tools compiled in a separate project profile. A first portal run exposed a missing actor cache. After moving that dependency into this checkpoint, 55 of 55 portal, roster, Workshop, regional enemy and boss tests passed. A second group covering all four expanded-roster regressions passed 52 of 52. The version, patch notes, regional save compatibility and model manifest passed in the initial group. The portal process reported Godot object cleanup warnings at shutdown.

## Open

Final integration and hosted checks follow in 0.14.0. Playtest feedback is open.
