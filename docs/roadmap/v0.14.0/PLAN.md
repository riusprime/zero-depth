# v0.14.0 · The Trials and the visual audit

[Progress](PROGRESS.md) · Owner brief of 22 December 2026

## Context

The owner selected six studies from the ten visual outliers and requested a black animated title. The four boss models and the Laser are outside this pass. Use the actual game for timing, collision and accessibility. The release branch starts at GitHub main `020514b5` after PR #14.

## Every owner line and where it lands

| Request | Scope |
| --- | --- |
| Piercing ice and Blood Thorns | Ice Lances use a short fan of shards beyond each contact. Eight clusters of hooks join a continuous ruby band between the two combat radii. |
| Keep Laser as it is. Work on Sky Strike and the fire | Leave the Laser renderer alone. Give lightning a clean angular path and move fire toward the perimeter. Check simultaneous impacts against enemy warnings. |
| Use the Frozen Shore ground concept | Quiet slate ice, broad planes, occasional cracks and snow around rocks and walls. Keep the room layout, hazards and warm braziers. |
| Update the car wreck | Dent the roof, lift the hood and simplify the dark window opening. Keep the barricade footprint. |
| Animate the title over black | Recreate the stepped approach to a faceted portal, one red keystone and a vertical shaft. Keep the interface and reduced-motion behavior. |
| Include the other session’s new trial rooms | Integrate the verified playable Trials implementation. Document access and test session boundaries and rewards. |
| Commit and merge to GitHub main | Use a release branch off current main, preserve the earlier version checkpoints, review the final diff and verify the merged commit. |

## Steps

1. Implement the selected spell and environment studies as presentation changes. Capture matching casts, rooms and title states in Godot.
2. Incorporate the playable Trials after checking for concurrent changes. Test the actual access route, play and return.
3. Update the art library, localized release notes, single version source and project documentation. Run the integration checks and the pull request workflow.

## Open items

Owner playtest responses belong to the owner. The three checkpoints share one integration branch.

## Verification

Use the pinned GDScript tooling, content and project checks, focused unit and end-to-end coverage, and the pre-merge integration checks. Record actual runs and unresolved issues in the progress notes.
