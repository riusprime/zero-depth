# v0.13.5 · The first steps

## Where we are

Revised audio and onboarding, covered transitions, shader preparation and performance improvements. [Scope](PLAN.md) · [Owner playtest](PLAYTEST.md)

## Changes

The arrival teaches movement and heat. The audio library and its attribution now include the regional and room cues. The transition cover, warmup and export tools carry the work from the 0.12.6 performance branch.

## Verification

All 68 focused tests passed across 12 scripts. The first run exposed one stale credit entry. Regenerating the resource from the licence sources brought all nine version, credits and patch-note checks to green. The tests covered the opening, heat, collectibles, captions, menu and combat sound, loading and shader preparation.

## Open

Godot reports resources still live on process exit in short headless test runs. Check cold and warm starts on a second Windows machine and record the owner playtest separately.
