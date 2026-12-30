# v0.15.0 • Door, hall, ending and recap checks

This record covers the interaction checks from section 7 of [The long run](LONG_RUN.md). The card deal and Fortune animation have separate review work. For release-wide evidence, see [Playtest](PLAYTEST.md).

## Secret entrances

The campaign portal currently lists Blade, Gun, Summoner and Engineer. The latter two install their own world drivers, so testing the base Gun world alone would miss their input routing. The roster test enumerates the portal entries and runs each through the same floor builder as the game.

| Input | Ordinary room, seed 40 | Heart approach, seed 52 |
|---|---|---|
| Inward dash | 4 of 4 | 4 of 4 |
| One-tick, four-metre dash | 4 of 4 | 4 of 4 |
| Blink from an owned ability card | 4 of 4 | 4 of 4 |
| Rooted, local dash press | 4 of 4 | 4 of 4 |
| Zero movement distance, local dash press | 4 of 4 | 4 of 4 |

The one-tick and zero-distance cases are synthetic movement configurations. Both exercise the ordinary input buffer and collision path. The local press opens the slab without granting movement or a cooldown. The ordinary room reveals its existing reward. The final approach reveals the Heart pedestal, while the story door beyond it remains sealed. All eight hero and map combinations restore from a post-dash snapshot with the same state hash. A second dash preserves the reward ID and opening tick.

The negative cases cover walking, shoves, primary fire, a reshaped blast, a lunge, parallel sliding with the aim on the crack, nearby exploding barrels, the wrong face, a glancing jamb and intervening cover. The map sample placed 120 cracks when attempted across 200 seeds, including 71 layouts with both a timed room and runes. It had zero invalid placements. Enabling the Heart room on 200 generated approaches only added its own geometry. The existing main-scene tests walk through the ordinary room with keyboard and gamepad input and reach the Heart pedestal from the final approach.

## Return to the hall

The sixteen lit sockets represent Archive finds. A queued return stores actual collectible IDs in chronological order. A profile loaded without this history keeps its existing lit prefix. The Keystone and discoveries made inside the hall light immediately. [Hall return](../../design/HALL_RETURN.md) documents the save fields, skip and timing.

The seven return tests cover an empty visit, ordered batches through the full ring, duplicates and invalid IDs, the loading cover, interruption and reload, skip, reduced motion and a failed profile write. The pending finds survive an interrupted or failed acknowledgement. The hero regains input after a skip. The active socket receives its own note and the shared particle batch stays within 96 instances. A separate main-scene path follows the Blood Coin from a run into the hall and skips the sequence. A new find also caused the Prism test to send its pause command to the reveal. The hall navigation helper now presses E to finish a pending reveal before opening Pause. Continue restores the Prism checkpoint and the final victory still grants the true ending. A renderer capture in Spanish covered arrival, the first strike, subsequent notes, settle and return of the camera.


## Floor 5 and the first attempt

A new profile starts with neither device visible. The test checks the actual view after landing, the inactive triggers, zero portal formation, and the absence of a solid around the Loop device. Defeating the ordinary boss produces one legendary reward. Held movement cannot drift the player into either choice while the reveal owns control. Skipping with E or the controller's X button preserves the item and releases movement without selecting it. Reduced motion skips the wait.

The first-attempt test boots Play on a private profile and uses the developer floor restart to reach Floor 5. It enables invulnerability for the ordinary boss room and uses the developer defeat button there. Both are off before the choice. The test then follows the live scene.

1. Walk through the sole portal with WASD. The profile on disk has no Loop unlock. Visit the hall and main menu, then Continue. Crossing and reloading the approach must still leave the unlock absent.
2. Walk to each pylon, interact and wait through the buildup. Only the first live Colossus combat tick grants access. Read the actual profile file and the phase-zero checkpoint.
3. Continue again. Let the boss land the lethal hit without editing the hero's health. Verify the death recap against accumulated damage, the removal of the run save and the surviving profile unlock.
4. Restart on a new seed, revisit Floor 5, skip with the controller and walk to the second device. The result is Loop 2, Floor 1.
5. On another fresh profile, use reduced motion and the left stick to enter the approach. Restart before combat. Returning to Floor 5 still presents only the final portal.

The supporting access tests restore snapshots before the portal forms, between the choices and after the second appears. The checkpoint tests also exercise the asynchronous save-store codec, with Continue rebuilding the actual floor after the kill, at each available gate announcement and after control returns. The test resumes from each loaded instance before taking the next checkpoint. Hash, simulation clock, item ID and device state agree. Skipping saves the reward and the ready room without an intermediate reveal checkpoint. The device starts 120 ticks after the portal on returning runs. The tests cover the protected entry area, switching to reduced motion on reload, prior encounter and Loop evidence, and an ambiguous legacy profile. Access stays available for an ongoing Loop.

## Run recap

The screen test uses English and Spanish at 1024 × 768 and 2560 × 1080. The ordered histories contain 1, 2, 12, 23, 123 and 498 floors, including incomplete last rows, a legacy Deep route and Void routes. A complete 500-floor victory includes all five Loop rules, an inscription and the true ending. Each page exposes its own Loop numbers, biome labels, route, empty cells, current stop and completion state. The summary checks records and the fragment, shard and Loop rewards. The current-floor caption adjusts its type size to fit the translated text and leave the Void diamond visible. Tests measure the caption against its cell in both languages. The inscription returns to the intact build.

The navigation fixture deliberately distributes 67 painted entries across five groups of 12, 4, 33, 12 and 6. The uneven rows exposed 27 links where automatic controller focus could skip the adjacent row. Explicit neighbors now keep the same column when available and use the final icon of a shorter row. D-pad traversal visits every icon and checks the full focus rectangle against the scroll clip. Mouse movement over an initially hidden icon must show its details. The keyboard can return to the hall button and back to the first icon. The page controls redirect focus when the current button becomes disabled.

On the last page, a missing route row gives 71 design pixels back to the build. The page buttons stay anchored. Mouse checks click back and forth at fixed screen coordinates on one-, two- and three-row final pages. The test also changes the page while the last icon holds focus. Godot sets new scrollbar limits when it sorts the container, so the build scrolls the focused icon into view after that sort.

A separate live build fuses Laser and a level-three Storm Core into Live Rail and takes Bellringer three times. Each language shows the two ingredient names and levels on the single fused entry and the stack count on the single passive. Neither ingredient remains as a duplicate card.

## Damage accounting

The comparison uses actual changes in actor HP. It covers armor, a shield, hurt immunity, a minimum HP floor, lethal overkill, a Blood shrine purchase and a Fountain heal. Source and owner are deliberately separated on direct hits, damage over time and shared damage. Only player-owned damage to enemies enters the dealt total. Spell damage from Fault Line, delayed Second Hand damage, the two-stage Storm Roost fusion, an Engineer gun drone and its bomber reconcile with the HP removed.

The carry fixture starts above the exact integer range of a double at 9,007,199,254,740,993. It crosses a floor boundary, the Loop transition, five more floors and the final approach. At several points it serializes the run with the game save codec, decodes it and rebuilds the continued floor. The Colossus contributes only the HP it actually loses. The totals reach the recap without rounding or a repeated route entry. A legacy fixture drops the counter fields before loading. It tracks new damage, preserves the partial-history flag over another save and floor change, and shows the localized qualifier.


## Focused test evidence

These checks used Godot 4.8.stable.official.6b1d9928d on Windows x64, GUT 9.7.1, the native library and private user profiles on D. The game clock ran at 60 Hz. The device and menu tests send Godot input events for the keyboard and controller. The recap checks use the real controls in a SubViewport and route pointer events through hit testing. The histories, hero movement extremes and large starting totals are deliberate fixtures. These counts do not measure release performance or a continuous 80-minute run.

| Coverage | Scripts | Tests passed | Assertions |
|---|---:|---:|---:|
| Secret inputs, layouts, breakables, Heart path, access rules and three main-scene paths | 9 | 51/51 | 12,300 |
| Fresh attempts, both ascension choices, Loop 2 and the final approach | 3 | 6/6 | 556 |
| Prism Continue and victory, Hall return and the collectible paths | 3 | 15/15 | 453 |
| Damage journey, full build and history traversal, regular recaps and four power effect groups | 6 | 41/41 | 26,073 |
| Serialized reveal checkpoints and repeat of every secret input combination | 2 | 6/6 | 1,042 |

The rows describe separate focused runs. The final row repeats the secret-input fixture. The fresh-attempt and victory scripts accelerate the trip to Floor 5 and use developer controls for the ordinary boss. The victory path also ends the three final bodies with the developer command. The first loss comes from live combat. Controller navigation here uses generated input events. A physical-controller playthrough remains a separate check.

To repeat the new coverage through GUT, run the following scripts together with the existing access, ascension, collectible and final-boss tests.

- [Secret inputs](../../../tests/unit/application/test_secret_inputs.gd) and [Hall return](../../../tests/unit/app/test_hall_runes.gd)
- [First attempt](../../../tests/e2e/test_e2e_first_encounter.gd) and [reveal checkpoints](../../../tests/unit/application/test_reveal_saves.gd)
- [Damage journey](../../../tests/unit/application/test_damage_journey.gd) and [recap navigation](../../../tests/unit/presentation/test_recap_navigation.gd)

The [long-run review](../../../scripts/shots/long_run_review.gd) renders the layouts in both languages. The [Hall review](../../../scripts/shots/hall_return_review.gd) renders the ring and return.
