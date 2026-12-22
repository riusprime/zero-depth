# v0.14.0 · The Trials and the visual audit

## Where we are

The Trials add a separate endless Keeper run. Six visual revisions bring the combat effects, Frozen Shore, the Ruins wreck and the animated title closer to the art studies. [Scope](PLAN.md) · [Owner playtest](PLAYTEST.md)

## Changes

[The Trials](../../design/THE_TRIALS.md) begin at the Aligned Key pedestal or the standalone launcher. Choose one relic, survive to the bell and defeat any marked elite or champion. Each reward belongs to that session. The campaign save remains separate.

[Compare the six revisions](../../art/hall/v014/index.html) with the recaptured audit. Ice Lances split at the point of contact. The two edges of Blood Thorns remain visible as the hooks move. Sky Strike, Burning Ground and Static Field surround the original Laser. Broad slate planes and sparse cracks replace busy snow on the walking surface. The Ruins wreck keeps the same cover. The animated title sits on black and respects reduced motion.

The [Art Direction Hall](../../art/hall/index.html) keeps the 282 visual scores from before the pass and 924 unique recaptures. The Warlord, Graftheart, Tidecaller and Foundry models remain unchanged.

## Verification

### Play and presentation

- The English and Spanish screenshot tours each ran from a fresh title to the roster, first floor, movement, pause and options. All 14 captures were inspected at 1600 × 900. Spanish at 960 × 540 and the 1800 × 756 layout are also in the gallery. Two reduced-motion captures at different times matched exactly.
- The [matched frames](../../art/hall/v014/README.md#ground-and-combat-comparisons) cover twelve Frozen Shore views and seventeen spell frames. They measure contrast and highlight area in the recorded scenes. The four Laser renderer files retain their pre-pass contents.
- A two-target regression captured a lethal Ice Lance ending at two metres although the final hit was at four. The tip now stays on the defeated enemy. All 28 roster and geometry tests passed, with 19,625 assertions.
- The offline browser check exercised the six comparisons and six videos at desktop and mobile widths. All 25 individual Trial casts, 75 card entries and 25 arena studies link to the current register. All 72 Trial stills matched the source captures. Run the [Hall checks](../../art/hall/README.md#for-future-sessions) after changing an indexed asset.
- A fresh desktop exit during startup now collects outstanding effect reads. The ordinary and verbose shutdown checks passed. The two campaign-to-Trials tests exercise the pedestal, the five-slot cap, a saved Duelist run and Continue after playing as Keeper.

### Windows and exported resources

- The Windows debug and release native fixture checks passed. The pose bake verified 38 enemy rigs. The Windows shader recorder ran 18 transitions across all four playable heroes, eight biomes and the final arena, then drew six actual casts in The Trials. The recorder packed 368 Vulkan groups. The five gameplay processes reported no rendering errors.
- The pack smoke test ran outside the project. All 65 checks passed, including the 708-file content manifest, the 600-tick replay, Trial atlases and scene, shaders, wreck, title and audio. The tests and Hall stay out of the game pack.

### Integration

Godot loaded 2,148 scripts, including all runtime code, tests, art tools and the other 19 changed capture, content and balance tools. All compiled. Both package runs produced identical 65-check results.

The combined campaign and Trial run passed all 407 tests from 39 scripts with 1,811,316 assertions. It covered the shared effects, rooms, pickups, stage and model geometry, localization, sound, HUD, progression, hall and save paths. That run reported no errors or shutdown warnings.

After the champion loading change, 173 follow-up tests passed with 20,744 assertions across 17 scripts. The same hidden model reached the arena and a fresh model was ready for the next fight. The [staged comparison](../../design/THE_TRIALS_PLAYTEST.md#the-gatekeeper-and-the-first-rockfall) records the entrance frame at 59.3 ms before and 24.0 ms afterward. The 95th percentile still exceeded the 16.67 ms target on that machine.

The first integration run caught a stale attribution for the replaced car material. Regenerating the credits from the licence sources fixed it. The pre-merge suite now includes the real hall and campaign save tests for The Trials.

The Windows run of `bash scripts/ci/seams.sh` on `609905c6` passed 980 of 980 tests across 159 scripts with 179,000 assertions. Formatting and lint passed on 2,332 scripts. The partition check placed 840 test files in 14 groups. The pause and resume test that failed once during an earlier concurrent graphics run passed alone, in the focused groups and in this integration run.

### Eight-biome regression checks

The [first full run](https://github.com/riusprime/zero-depth/actions/runs/51064768732) found eight failing checks. Reproducing them on Windows showed which assumptions changed. The fixes below affect tests only.

- On Wispwood floor 2 of seed 1, the chest is 3 m east of the fountain. The route from the door stopped in reach of both and offered the chest first. Approaching from the north showed the fountain prompt and restored 46 HP, from 24 to 70. A second press restored nothing.
- The lock test now checks the entire Keeper condition shown on the Duelist's card and exercises picking before and after the unlock.
- The default floor now puts a pillar across the homing shot's turn. The Ruins altar on seed 10 leaves room for the original target offsets. The tests check clearance, send the click at the target, and check the aim. Both side dummies moved 0.80 m in 150 frames. Homing damaged all four off-axis dummies.
- The three original hall measurements still match the five-biome draw. On the expanded draw, seed 1 uses Wispwood's room geometry. For both hall palettes, the new wall hashes and 300-tick play hashes matched independently on Linux and Windows.
- The tests check the three guardians' separate pressure rules and all twelve new enemy payouts. The City Heart check uses a Charger with 162 HP. The first entry in the new roster was an Acorn Beetle with only 29 HP, too little to measure the full 60 damage.

The full Windows rerun of the affected end-to-end group passed all 170 tests and 7,863 assertions. The release guard now requires 6,134 passing tests across all groups, covering the 6,142 tests in the PR apart from eight separate balance reports.

The eight checks are in `scripts/ci/seams.sh` for future integrations. The two horde tests in `test_hit_grid.gd` alone reproduced the 10,992 objects and 85 resources reported at shutdown. Keeping the helper local breaks its reference cycle with the world. The same 29 assertions passed without the warning. The combined simulation and horde run passed all 49 tests and 1,542 assertions.

## Open

The first run also reported eight unmet bot balance targets in existing boss fights. The project's test policy records them separately. This visual pass leaves those fights unchanged.

The standalone `scripts/content/print_manifest.gd` process reported 42 content scripts still loaded at shutdown in a verbose Windows check. It validated all 708 files and returned success. The separate pack run reproduced the hash and ended without that warning.

[Owner playtest observations](PLAYTEST.md) remain open.
