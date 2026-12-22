# v0.13.5 · Sound, loading and the first run

[Progress](PROGRESS.md) · Owner brief of 22 December 2026

## Context

This checkpoint groups the systems improvements already in the playable build. The owner assigned these to 0.13.5 separately from the roster and the art pass. The release branch starts at GitHub main `020514b5` after PR #14.

## Every owner line and where it lands

| Request | Scope |
| --- | --- |
| Keep the audio work | Use the current cue library and its attribution, buses and live mix. |
| Keep the loading and performance work | Retain the covered transitions, native and view updates, shader preparation and export support. |
| Keep the tutorial work | Include the arrival, first-run lessons and associated settings and saves. |

## Steps

1. Review the integrated changes against 0.13.0. Keep native and presentation dependencies with their first consumers.
2. Exercise boot, room changes, existing saves, the tutorial, paid and free asset attributions and sound dispatch.
3. Record the version and English and Spanish patch notes before bringing in the Trials and the visual pass.

## Open items

Owner playtest responses belong to the owner. The three checkpoints share one integration branch.

## Verification

Use the pinned GDScript tooling, content and project checks, focused unit and end-to-end coverage, and the pre-merge integration checks. Record actual runs and unresolved issues in the progress notes.
