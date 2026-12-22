# v0.13.0 · Characters and biomes

[Progress](PROGRESS.md) · Owner brief of 22 December 2026

## Context

The portal roster and ability forms are in the local character branch. The current playable folder also contains four revised rigs and three new regions. Keep the roster and campaign compatible with existing players. The release branch starts at GitHub main `020514b5` after PR #14.

## Every owner line and where it lands

| Request | Scope |
| --- | --- |
| Publish the new characters | Duelist, Keeper, Summoner and Engineer, with the Glyph Mason Workshop, character selection, combat animations and ability cards. |
| Publish the new biomes | Wispwood, Belfry and Hanging Market, with their encounters, terrain, native behavior, campaign selection and saved order. |

## Steps

1. Bring in the existing character work. Review the portal, the idle and cast poses, the shared cyan sword and the equipment in a real run.
2. Integrate the biome data and native changes. Check campaign reachability, encounters and a saved run across a floor change.
3. Set the version and build both editions of the patch notes. Record the playable checkpoint before the systems pass.

## Open items

Owner playtest responses belong to the owner. The three checkpoints share one integration branch.

## Verification

Use the pinned GDScript tooling, content and project checks, focused unit and end-to-end coverage, and the pre-merge integration checks. Record actual runs and unresolved issues in the progress notes.
