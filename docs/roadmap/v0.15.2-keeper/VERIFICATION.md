# Keeper playtest checks

[Player guide and decisions](README.md) · [Approved work](PLAN.md) · [Performance](PERFORMANCE.md) · [Save accounting](SHARDS.md)

## Preview 6 · Windows export

Play `0.15.2-keeper-abyss-6` from the local Playtests folder. Game code is at `e61e0d3d7` on `feature/keeper-abyss`. This is a private Windows x86-64 build from Godot 4.8 stable 6b1d9928d. The [art handoff](ART.md) covers the five supplied rigs and the [modifier guide](MODIFIERS.md) covers the five selected cards.

| File | SHA-256 |
| --- | --- |
| ZeroDepth.exe | `2C461CEFCA467E8604CA371D9D064A0FE28FF167BB4B3AAC987ACC3109CCF257` |
| ZeroDepth.pck | `C3C1DAC20ABA4B9D983435712C7C68914BA9A87735F790582A5C9A30CA8686FF` |
| zd_native.windows.template_release.x86_64.dll | `4AE468E595D14B4C95EA6DBE4781D65F01428AC6976D5415BD8A4E390E4B58E1` |

- Both import passes and the Boost export finished without script errors or warnings. The packer validated 10,950 entries. The export reused 963 recorded Vulkan groups and baked 60 pose tables. The Mender now keeps its weighted skeleton. A first-use shader compilation is possible for the new effects.
- Compared with Preview 5, 10,790 entries matched byte for byte, 89 changed, 71 were added and four were removed. The removed entries were the old Mender crowd table, two compiled prototype records and an earlier local timing report. The executable and native library match Preview 5.
- Both main launch modes and all 29 practice commands passed the installed verification switch. Each practice command produced two independently verified sessions in an isolated folder. No personal campaign data was used for QA.
- The release player ran with a temporary check script in a separate directory. The executable, pack and extension in each check matched the hashes above. Continue opened Accelerator, Iron Duelist and Heart of the Abyss on the normal renderer. Startup loaded all 29 practice saves, all five rank III cards, five icons, 154 bones and 27 clips. The normal renderer emitted Godot’s experimental separate-thread warning. Safe rendering opened the Scrap Hounds and Mender scene without warnings. All four checks exited normally with no script or engine errors.
- Prior focused checks covered 164 tests and 18,604 passing assertions. The 1,280 × 720, 110% English and Spanish card checks passed all 240 layout and highlight checks. A percent sign that could wrap alone now stays with its number.
- The final export pass was limited to startup, content, menus and save loading. The owner will judge actual fight difficulty. The older gameplay and performance measurements below apply to the versions they name. There was no new playthrough or victory simulation in this pass.

**Rollback.** Keep unfinished runs in this preview. In an earlier synthetic rollback test stable refused three of seven saves created in a preview. The shared launcher checks a backup before the first interactive launch. Numbered commands use isolated sessions.

## Preview 5 · Earlier build identity

Private local preview `0.15.2-keeper-abyss-5`, Windows x86-64, Godot 4.8 stable 6b1d9928d. The last game-code commit in this build is `8e51b4bda`. Game source is in the separate `ZeroDepth-Keeper` worktree. No change to native source, the engine patches, the Boost version pairs, any older playtest or the personal profile. No public release or push.

| Installed component | SHA-256 |
| --- | --- |
| ZeroDepth.exe | `2C461CEFCA467E8604CA371D9D064A0FE28FF167BB4B3AAC987ACC3109CCF257` |
| ZeroDepth.pck | `D174DBB2582307A7A08BA8ADD4AD21EBB2CA7D2EB5F190594123CCB187690B97` |
| zd_native.windows.template_release.x86_64.dll | `4AE468E595D14B4C95EA6DBE4781D65F01428AC6976D5415BD8A4E390E4B58E1` |

- Preview 5 changes the [Heart fight](HEART.md). Relative to Preview 4 at `538baec8b`, pack `34F7F34E1A303C81D2BA4979E6DE4F97005DFFA6FC477D12239F9E87454B0380`, 10,871 entries stayed identical, nine changed, three were added and none went missing. Two additions are the new hunter script and its remap. A 2,057-byte local benchmark report also entered this pack. It contains timings, has no gameplay reader and has been moved out of the source tree for the next export.
- Preview 4 adds the Crown and elite warnings, revised combat sounds and their captions. The comparison with preview 3 at `cfd18461a`, pack `4A366A449FF46E168C93EF92AC0E4C4D9EF935885B5A66E2498C0E6BFCE414BC`, found 10,686 byte-identical entries, 118 changed, 76 added and none missing. The additions are 23 sounds and 15 cue resources, each with its import or remap. The 118 changes are 109 existing samples, four compiled scripts, two translations, the licence resource, UID cache and audio manifest. All earlier Keeper previews remain installed.
- The third preview changes the Beacon receipt, event and phase rows, HUD and read-only world access. SHA-256 matched for 10,799 of 10,804 files compared with preview 2 at `5f03558f3`, pack `8EAB7C215FB9B00FDB51F037194852C3155150D5E0FF34B74F891E968859C769`. All five changes are compiled scripts. Both previous local installs remain intact.
- For preview 2, I compared all 10,804 named payloads with the original Keeper preview at `7f9e4e865`, pack `C7A703EA5F08BE968D24945C05CC9111889DE4DFE641C39FC2C14A41364BC32A`. SHA-256 matched for 10,801 files. Only the compiled floor HUD wiring, HUD and onboarding tips differed, with no added or removed files. The first preview and its fixtures stay in place.
- A fresh checkout needs the 4.8 editor and Boost template, both matching native binaries and extension registration. Follow the [build guide](../../boost/README.md) and [private packaging guide](../../boost/PLAYTESTS.md). The editor, local binaries, test profiles and captures remain outside Git.
- The two shader archives hold 963 groups. Compared with 0.15.2, all 944 prior groups retained their original payloads and 19 groups were added. The export baked 61 enemy pose tables. The packer validated 10,880 entries in Preview 4 and 10,883 in Preview 5.
- The first five exported packs passed all 65 checks in `tests/export/export_smoke.gd` from outside the source tree. Previews 4 and 5 matched the 912-file content manifest, loaded all 343 cue families including their recordings, resolved eight regular door models and loaded Spanish. Test-only content stayed outside the pack. The first three previews had 897 content files and 328 cues.
- Both twenty-seed sweeps of the 600-tick scenario matched, including event counts. The JSON Lines reports from all five installed pack checks have SHA-256 `33ac02cc5f16530aa58ed8b041cb7154bb47dcf4b7614a7e6d895f9543c845c6`. The two sweeps in each pack check used the matching editor project. Separate live-player comparisons are described below.
- The normal, root and Safe launchers all passed `--verify`, which stops before accessing the shared profile. The interactive launcher will create `Backups/Before-0.15.2-keeper-abyss-5-d174dbb2582307a7` under the shared player root on first use. These checks used private substitutes only.

## Review guide

The Preview 5 guide passed the offline browser checks on all six pages at widths of 320, 390, 768 and 1,440 pixels. These exercised the revised frame marks, clip playback, review notes and export, menus, route playback, cover images, captions, sound and practice shortcuts. A separate local link scan checked 371 references across 12 Markdown files and six pages with no missing target, bad anchor or duplicate ID.

## Route generation

The run roll and the presence of a usable site were checked separately. For the probability sample, seeds were `1 + 7919 × n` for 40,000 values of n. Trials stopped at the first successful roll. A decline cannot reopen later rolls. Conditional rates are for runs still eligible on that floor.

| Destination | Eligible | Successful | Measured | Configured |
| --- | ---: | ---: | ---: | ---: |
| Floor 2 | 40,000 | 6,077 | 15.19% | 15% |
| Floor 3 | 33,923 | 11,914 | 35.12% | 35% |
| Floor 4 | 22,009 | 13,170 | 59.84% | 60% |
| No site | 40,000 | 8,839 | 22.10% | 22.1% |

**Full layout sample.** The first 240 seeds generated two five-floor loops each, 2,400 floors in all. The harness placed the hero on the dais and used interact input on selected offers, intentionally skipping about a fifth. It selected the route and finished each floor directly, without simulating the intervening fight. Separate end-to-end tests exercise portal travel.

| Source → destination | Eligible | Won roll | Site present | Activated | Entered |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 → 2 | 480 | 63 | 63 | 50 | 50 |
| 2 → 3 | 417 | 154 | 154 | 127 | 127 |
| 3 → 4 | 263 | 157 | 157 | 126 | 126 |
| 4 → 5 | 0 | 0 | 0 | 0 | 0 |

An early version lost 38 successful rolls in this sample when a layout had no legal side room. Fresh floors now retry only the layout stream, up to eight layouts, keeping the run and offer seeds fixed. After the change, **374 out of 374** wins placed a site. Of these, 337 used the first layout and 37 used another. All 161 sampled saves, including every alternate layout, restored matching world hashes. If a custom map has no legal site on any attempt, the game keeps the last playable floor.

**Access.** All 909 pillar sites in the accepted detours were reachable without completing optional rooms. Each reserved circle passed 32 perimeter collision probes and a solids check. No regular or explosive barrels appeared there. A second sweep generated 1,200 Void layouts across 400 seeds and all three destinations. Before the fix, eight sites sat behind a closed Overrun. Afterwards, zero forced that detour, every map had all three pillars and the smallest eligible pool had five rooms.

**Other events.** Fusion succeeded on 19,967 of 40,000 eligible rolls. In the 240-run layout sample, 122 altars appeared at 122 distinct positions across all five first-loop floors. Their counts by floor were 19, 24, 35, 24 and 20. No duplicate appeared in the second loop. In 480 loops with eligible prices, 391 had one pact and 89 had two. No pair was closer than three floors within a loop, and no adjacent offers crossed a loop boundary. The sample included all eight elite types.

Repeatable regressions include `test_keeper_exploration.gd`, `test_purple_rooms.gd`, `test_void_floor.gd`, `test_fusion_floor.gd` and `test_abyss_saves.gd`. The expanded local sweeps are `keeper_sites4.gd` and `gate_access.gd`, with output under `sites4` and `access2` in the private QA folder.

## Save compatibility

| Direction | Result |
| --- | --- |
| Original 0.15.2 → preview | All six synthetic worlds matched their original hashes. These included three Void floor positions, an in-progress Heart fight and two ordinary floors. |
| Preview → preview | The fresh five-floor chain matched at every stop. The fusion location and pact history persisted. Existing active floors retain their old layout, with future eligible floors using the new rules. |
| Preview → original 0.15.2 | Four of seven synthetic saves loaded. Stable refused one ordinary first floor and two Void saves because the floor walls differed. Finish in the preview before returning to stable. |

For the final audio build, a fresh import repeated the forward test. All 36 printed world, rule and progression records matched the earlier probe. The six old save files, two migrated results, five new floors and two Void checkpoints were identical byte for byte to the files in the prior test, including all seven used for the downgrade check.

The probe used isolated copies and direct save decoders, so the downgrade test never presented a personal run to the older build. The practice kit contains 24 synthetic saves and two matching first-clear profiles for 02 and 24. Each passed a world round trip before packaging. The launch tests made 48 disposable copies, using each command twice. A deliberate change to the first copy did not affect the second one or its source. All 51 files, including the commands and guide, matched their staging hashes and all 24 installed commands passed verification.

## Encounter evidence

- **Robes.** The [art handoff](ART.md#campaign-cloth) describes the 1,920 synchronized close-up frames and 64 unzoomed captures of the four heroes in Wispwood and the Void. The earlier studio study and the live campaign comparison are both in the offline guide.
- **Preview 5 Heart.** The new pacing checks and 450-frame opening recording are in the [encounter report](HEART.md). Changing the squad schedule invalidates the previous clear rates. The player will judge difficulty directly.
- **Earlier Heart.** The Keeper took real damage in 60 scripted fights on floors 2–4, using three seeds and input updates every six or ten ticks. The driver cleared 14 of 20 on floor two, 15 of 20 on three and 11 of 20 on four. Twin I and Echo I won 4/15. Twin I and Big Shot I won 7/15. Twin II, Big Shot I and Echo I won 14/15. Void I, Twin I and Big Shot I won 15/15. These compare builds and leave human difficulty open for review. Tests cover continuing at 44 seconds, timed replacements, failed defense, crossing retries, the permanent third opening and a single victory grant.
- **Breaker.** The 1,250, 1,500 and 1,750 HP trials combined three loadouts, two floors and seven distances per setting. Across each HP value the strong build allowed 14/14 completed specials and the extreme build allowed 6/14. Chose 1,500. A geometry test caught the fist stopping at 2.12 m on the damage frame for a 2.3 m melee reach. The corrected pose reaches 2.36 m. Follow-up contact checks also aligned the new sword and staff sweeps with their marked arcs.
- **Graftheart.** In 24 controlled windows of 1,650 ticks, escorts reduced quiet spans of at least 45 ticks outside pin opportunities from 68 to 36. Both sets of 12 scripted pins succeeded. The comparison isolates the escorts and excludes generic phase adds in both sets.
- **Crown.** In a 300-frame capture, the hero walked from the threatened lane to the open sector and took no damage on either pass. The tests separately cover contact in a marked lane, return and recovery. See [the timings](CROWN.md).
- **Traversing the Void.** For the six input-only walks in [the shard report](SHARDS.md), the Keeper walked from the arrival pad to the sealed boss arena in 75.20–96.20 seconds. Each order of the three pillars worked. Damage, attacks and pickups stayed active. Twenty-four mid-activity saves matched. The `Paths.html` map in the local guide links time, paths, HP, completed pillars and the shard wallet.
- **Loot and shots.** [The shard accounting](SHARDS.md) covers earned, collected, spent, retained and lost counts on normal and Void routes. [The projectile review](PROJECTILES.md) includes the sustained Hive Lens phase-three case with a mixed caster and up to 197 visible heads.

## Windows release checks through Preview 4

Preview 5 repeated the launch checks, save exercises, main export contracts and both languages for 06, 07, 08 and 24. Its [new combat checks](HEART.md) cover the double arrival and crossings. The longer runs below predate that pacing change.

The game directory stayed untouched. Each playback copied the three matching files into a separate test folder and verified their hashes. A QA-only autoload drove the normal UI, real simulation and renderer with private app data. Godot used Forward+ and an RTX 3060. These scripted checks cannot measure the subjective feel of a human playthrough.

- **Normal.** A fresh profile started at zero fragments with Continue disabled. The driver selected the Keeper and took the actual boss portals to floors two and three, then dealt lethal damage and used Restart twice. For fast travel the probe staged the end of each floor. In Wispwood, the Belfry, the Hanging Market and two new Wispwood starts, a solid wall was present at the checked corner in simulation and in the captured frame. The final restart used reduced motion.
- **Sound.** The player produced one platform contact on each arrival. UI and master bus recordings contained no discarded samples. On the first floor the swell played on tick 35 and the impact on tick 173 of 240, as the hero appeared. Both portal arrivals played the impact at tick 32 of 48. The two restarts used 173 of 240 and 6 of 18 respectively. The [full mix at contact](SOUNDS.md) rose by 12.15 to 17.12 dB across these five arrivals in preview 4. The review’s first clip plays the isolated cues, then the same recording with music at 4.5 s. The audio driver was Dummy. Captures read the mix directly, without testing speakers or headphones.
- **Safe.** The original 0.15.2 player created a synthetic profile with 123 fragments and checkpoint seed 12151695. The installed preview in Safe rendering mode enabled Continue and resumed with 123 fragments and 100 HP. It then passed the death, restart and corner-wall checks.
- **Determinism.** The editor’s native fixtures passed. Two runs of 20 seeds, 600 ticks each, gave identical JSON lines. Both also matched the first preview output byte for byte. The release executable with the native release DLL reproduced all eight recorded kernel checks, the 600-tick horde hash and all 20 final world hashes and event counts. No expected hash was regenerated. The pinned pre-Keeper floor uses the existing-save path to preserve the original geometry. A separate 250 ms editor stall triggered four catch-up ticks and one dash, matching the limit.

**Fixture notes.** An initial attempt to execute a test script directly through a headless Windows release template timed out. A second headless harness finished the comparisons but did not exit cleanly when asked to quit during boot. The regular Safe run performed those comparisons after the title screen initialized. The dedicated checks in previews 3 and 4 used a simple QA scene to avoid loading the title concurrently with shutdown. Both passed all eight native kernel checks, the 600-tick horde hash and all 20 state hashes and event counts. Both processes exited with status 0. The external copies of the test helpers used explicit preload paths because the game pack excludes test code. The copies read the same recorded reference files. The project still uses the original runners under the editor.

The first Safe resume check for preview 4 stopped at the QA content check before attempting Continue. The temporary driver still pointed to the first preview’s 897-file manifest. The fourth preview’s 912-file manifest from the editor matched the installed pack, including all 15 new cue resources. I updated that one reference in the external driver and kept the original 20 recorded scenarios. The repeat passed all 20, loaded the old save and restarted after death. See `packageWalk4`, `packageResume4b` and `arrival-review.json` in the private QA folder for the seven wall checks and captures.

### Practice checkpoints

All 24 checkpoints passed in the installed fourth preview with the normal renderer at 2560 × 1440. Each started with Continue and a private copy of its practice save. The probes recorded 103 screenshots and 104 distinct cue names. The driver took control once the cover cleared. It sent gameplay inputs through the regular latch. [Twelve cue starts and eight caption starts](SOUNDS.md) in six encounters matched the Spanish Safe run described below. The private logs are in `practiceBoot10` and `rewardES4`.

- **01–05.** Spent a Blink after leaving the portal. One remained available and the second had a nonzero timer. Watched the third charge open the gate. Completed the Beacon’s 1,200 charging ticks, accepted the Vent prompt with F, and observed one Bellringer icon and title at age 22. At age 137 the card was still owned once and the popup had gone. In Spanish, Láser and Rayo produced one Riel eléctrico. In a room starting with 32 enemies, preview 4 showed 70 total projectiles on tick 180 with held fire beginning from the tick 38 checkpoint view. An earlier capture began from tick 39 and had 72 at tick 180. The dedicated recording below separately counts the black holes.
- **06–08.** Started the defense, reached the first gold crossing and triggered the final opening. A Spanish-language test dashed through three different crystals, then stopped firing. After 586 ticks exposed the Heart was still vulnerable. No hostile actor or projectile remained. The HUD said “Coraza rota · Acaba con el Corazón” without the old countdown.
- **09–11.** Triggered the phase-two Gatekeeper brace and watched its warning and release. Fired through the phase-three Hive Lens split, dive and spiral with a peak of 105 live boss shots. Checked Graftheart’s phase-three escort pair alongside the petal fan.
- **12–13.** Ascended the front stairs to 0.11 m on each axis from the center. A diagonal push from the top stopped at a radius of 2.23 m. The Keeper returned down the stairs, lit both pylons and survived the leap, boulders and eruption at 130/160 HP. Starting in the third form, the driver moved into the open quarter and took no damage during either pass.
- **14–19.** Rotated the starting line through the Ruins court to keep a short pedestal clear of the player. The Standard Bearer begins at 5 m to keep both Chargers within its first guard. Both allies were protected while the flag was planted. The other elite tests cover the Breaker charge, Iron Duelist lunge, Rampart bank and Harpooner reel. In 19 the Scrap Hounds pounced on a stationary hero and dealt damage.
- **20.** An unchanged target position baited the remembered dash through a pillar. It broke 98 ticks after the saved state. Incoming damage went to 150% for exactly 180 ticks, then back to 100%. A burst fired from ticks 106 to 170 reduced the Crown from 803 to 324 HP. A separate control that moved out before lock saw no stagger.
- **21–22.** Opened each trade with E and accepted the default action with Enter. The Unstable Core raised Power from 100% to 125% for 25 HP. The pact awarded Overkill and Blood Price. A Q press then cost 2 HP. Both event panels fit the display. Neither trade reopened.
- **23.** Thirty local piles worth 94 and 166 already collected left exactly 130 in the wallet after the transition. Holding W and A in the player reached the blue gate after 17 ticks. Loop three, floor four in Starfall showed all three figures on the floor card, then hid the receipt.
- **24.** Continued with three lit pillars and a prior Heart victory. Both rounds of E, 1, Enter worked. The extra count dropped from 1 to 0 on the first pick. The altar remained until the second choice and disappeared after it. Another E opened nothing. Separate save tests restored each post-purchase state.

### Bilingual card layout

The private `costSurveyReal.gd` check loaded the Keeper from save 05 and used `PickPanel.card_face`, `CurseLook.down_line` and `PickSlot.show_card` in the real UI. It measured 200 non-curse faces against all 14 prices, plus the eight tradeoffs with their own costs. This deliberately includes combinations that ordinary rolls may never offer. English and Spanish at 0.8, 0.92 (Shop), 1.0, 1.2 (Pick) and 1.45 produced 28,080 layouts.

All titles were populated and all lines fit. Of those layouts, 11,198 benefits used at least three lines, 7,000 included a form line and 3,360 included a replacement ribbon. The smallest measured gap from the benefit to the divider was 5 pixels. The smallest clearance below the price before the ribbon or rarity gem was 7.4 pixels. A first pass through every decoded row also found six intentionally empty legacy ability indices. `Abilities.can_take` excludes them via `retired`. The final check omits those six rows and treats a visible empty label as a failure. The separate regression in `test_card_frames.gd` covers an even longer custom trade at both regular and Astral sizes.

The first preview still had a separate problem at 1280 × 720, with the interface set to 110%. On checkpoint 24, the Codex tip could cover the reward controls, and the gate or phase label could show through the heading. The three changed HUD scripts pause the active tip and hide unrelated prompts until the pick closes, including the card flight. A required Vent lesson still takes priority.

The original behavior failed five assertions. The focused run on the fix passed 45 tests with 1,624 assertions. In previews 2 and 3, the Spanish Safe player at the same size and reduced motion passed checkpoints 10, 20, 21, 22, 23 and 24. Checkpoint 20 used high effects. The other five used low effects. Both sets of reward cards stayed clear. The Codex timer held at 0.733 s while the first panel was open and 1.567 s during the second panel. It resumed on each return to play. A third interaction could not open the altar again.

The final Spanish release check covered 13 checkpoints at 1280 × 720, 110% interface scale and reduced motion. All passed. It recorded 63 screenshots and 60 distinct cue names. The Breaker, Iron Duelist, Rampart, Standard Bearer, Harpooner and Crown each showed their intended captions. The Harpooner's two messages ran at ticks 45 and 105. The Crown called out the gap at 3,859 and the inward turn at 3,991. Its return started 48 ticks later. The probe checked the game’s visible caption layer and the mixer log. Screenshots confirmed the lines fit above the heat bar.

### Power Beacon and ordinary pickups

The first recording of practice 03 showed a faint phase label behind Bellringer, a second phase banner and a duplicate pickup notice. Preview 3 reserves the whole animated card area before laying out the phase. The regular notice row suppresses only the reward from the same pedestal on the same tick. The other pickups, including a separate copy of the exact same power, still appear.

A second issue affected Three of a Kind. Time spent considering a swap could consume the receipt. The game now waits for acceptance and starts a two-second receipt on the play clock. Canceling a swap shows no reward. The tests cover a 156-tick delay, both swap outcomes, fresh and rebuilt HUDs, multiple simultaneous pickups, motion and reduced motion. Before the fix, 13 assertions failed. The focused run passed 52 tests and 1,197 assertions.

The card panel also hides ordinary notices until the card finishes flying to the HUD. A gamepad check still started the notice clock behind the outgoing card and failed. The revised check limits the wait to the existing outro duration plus two frames and verifies a full hold at full opacity, a half-faded line and its complete removal. The six related gamepad tests passed all 121 assertions.

The Safe player repeated the trial in Spanish at 1,280 × 720, with 110% UI scale, low effects and reduced motion. Campanero had a 19-unit gap above El enjambre across all 120 playing ticks, with neither a second copy nor a clipped title. The late card choices at the Heart repeated the tip timing above.

### Four short recordings in preview 4

The Practice page plays four uncut segments from the Safe Windows player. Each starts when the loading cover lifts. With the game running at a fixed 60 ticks per second, the offline movie writer sampled the actual renderer at 1,600 × 900. Each frame has 800 stereo samples at 48 kHz. A short audio fade protects the cut edges. These recordings show the action and sound. Use the [separate Windows measurements](PERFORMANCE.md) for real-time cost.

| Practice | Frames | Duration | Observed in the recording |
| --- | ---: | ---: | --- |
| 02 · Last pillar | 332 | 5.53 s | The last charge lit at tick 450. The 118-tick reveal held the Keeper at (67.02, −6.74) with 192 HP while the gate opened. |
| 03 · Power Beacon | 1,416 | 23.60 s | The vent lesson fired at charge 758. After all 1,200 ticks and 36 kills, Bellringer appeared once with its icon. The popup spanned all 120 playing ticks, 1,239 through 1,358, across 124 captured frames. The smallest gap to the phase was six layout pixels. Enemies continued attacking. |
| 05 · Fire Void | 382 | 6.37 s | At tick 161 there were 71 Void shots out of 86 projectiles. After 18 kills the wallet held six shards and 11 piles held 34. This is a different run from the fixed-density and late Ruins tests. |
| 24 · Repeat Heart | 514 | 8.57 s | The first pick took Fire from I to II. The second showed Fire II to III and a different third card, Vent Mend. The tip paused for both sets and the altar disappeared after the second pick. |

Each file passed a full FFmpeg decode with the expected frame count, two chapters, no duplicate or dropped frames, and less than 1 ms of audio/video length difference. All 98 recorded gameplay and display checks matched the previous recordings after accounting for the difference in loading time. I listened to each mix. The loudest decoded sample in the four clips was −4.44 dBFS, with no clipped samples. The guide uses the new files and matching posters. See `featureFilm3/NN/probe.log`, `filmNNr4/delivery.json`, `trace-agreement.json` and `reviewed-audio-practice.json` under the private QA folder for the source checks and SHA-256 values.

### One complete fight in the Preview 4 player

The full fight was recorded again in preview 4. All eight phase observations, twelve wave compositions and four logged gravity cues matched the first preview after loading. From checkpoint 06, a scripted Keeper used the regular input latch at six-tick intervals with normal movement, damage and cooldowns. The build had Twin II, Big Shot I and Echo I. The original seed and loadout came from the practice save. The driver steered and attacked from the start of the encounter. It did not inject damage, skip time or refill health.

| Event | Recording | Keeper HP | Heart HP |
| --- | ---: | ---: | ---: |
| First defense starts | 0:00 | 130 | 3,791 |
| First crossing | 0:45 | 86 | 3,791 |
| First exposure | 0:49 | 86 | 3,791 |
| Second defense | 0:58 | 86 | 1,561 |
| Second crossing | 1:43 | 27 | 1,561 |
| Second exposure | 1:49 | 27 | 1,561 |
| Victory | 1:55 | 27 | 0 |

Each defense lasted 2,700 active ticks with six waves. The Keeper crossed two gold pillars, then three. All 879 exposed ticks were free of enemies and hostile shots. The victory at simulation tick 7,590 matched the separate headless run, with state hash `f35199e885984b40`. The reward appeared once and the exit opened. This is a repeatable demonstration, separate from the 60 balance trials.

The offline guide includes `Heart-run.mp4`, recorded from the Safe player at 1,600 × 900 with the game's stereo mix. It lasts 121.33 seconds at 60 fps, with 7,280 frames and eight chapters. FFmpeg decoded the complete audio and video without error. Every chapter begins within 1 ms of its recorded cue. The loudest decoded sample was −4.71 dBFS. The file's SHA-256 is `421616E81D905E85F5EC39E6155B81AD1A2D8265AE7C4F9B952DA02C0225E948`. See `fullMovie4/06/probe.log`, `longCut4/probe.json` and `reviewed-audio-heart.json` in the local QA folder.

### Hive Lens in the Windows player

Checkpoint 10 reached the phase-three spiral after the split and dive. At peak there were 105 boss orbs, 17 drone shots and three Arc Caster bolts. The normal and Safe passes both followed 108 distinct boss IDs for 11,961 observations over 209 ticks on Low. Seventy-seven IDs used the compact renderer. Neither run showed mismatched positions, missing heads, old cores, old trails or switches of renderer. The three orbs that hit the player disappeared on the same ticks as their hits. That was 275, 286 and 324 ticks after the driver took control in both runs. The normal player began at tick 211 and the Safe player at tick 210.

During probe development, checking after the asynchronous render thread completed compared different game ticks. Changing the stored detail option alone also left the active setting on High. The validated probe applies the regular Options callback, verifies Low in the renderer and reads each position on the main thread after the views synchronize. That probe needed no game change. The earlier isolated tests in [the projectile review](PROJECTILES.md) independently check rendered transforms.

## Automated suite for Preview 4

The final Windows pass ran all 14 GUT groups against a freshly imported copy of the project, using Godot 4.8 and the matching debug extension. Each group used its own profile. The private evidence is in `proof5-*`, `ci-proof5/checks.txt` and `ci-proof5/totals.json`. The isolated project started with 12,225 checked files. The only pre-existing file in its Godot cache was the native extension registration. After the run all 12,225 files still matched the original checksums, and the only differences with the active checkout were guide edits. The comparison found no extra source files. See `ci-proof5/byte-confirm.json`. The partition check found 950 distinct test scripts. Both end-to-end groups completed separately. The official per-group log validator and aggregate validator accepted all results. The only transformation for Git Bash was a lossless conversion of Windows line endings in temporary log copies.

| Area | Scripts | Cases | Passed | Balance targets missed | Failed |
| --- | ---: | ---: | ---: | ---: | ---: |
| End-to-end | 162 | 308 | 308 | 0 | 0 |
| Presentation | 339 | 2,673 | 2,673 | 0 | 0 |
| Simulation | 307 | 3,171 | 3,163 | 8 | 0 |
| Other | 142 | 881 | 881 | 0 | 0 |
| **Total** | **950** | **7,033** | **7,025** | **8** | **0** |

The suite recorded 5,426,886 assertions. All 2,672 GDScript files under `src`, `scripts` and `tests` passed both `gdformat --check` and `gdlint`. The GUT checks count missed balance targets separately. None of the eight counts toward the 7,025 passes. The log checks accepted all 14 groups and the aggregate, with a minimum of 6,134 passes. The refused grid query, invalid content, stale saves, migration and editor write errors in negative tests occurred at their expected failure paths.

### Balance comparisons

Eight `NOT MET` cases had the same test names on unmodified 0.15.2 and this preview. Six also had the same reports. They concern Brood Mother attack coverage, the Fallen card theft, the Foundry forge, Hive Lens lattice and drones, Tidecaller’s dance and Warlord counterplay. Two results moved.

- **Gatekeeper.** The bots missed 16 attack observations across the paired fights, down from 19. Some fights still ended before all attacks appeared. Separate contact tests confirm that the phase-two warning begins at tick 61 and the punch releases at tick 205 relative to the transition, hitting immediately at 3 m or 26 ticks later at 15 m.
- **Hollow Crown.** These automated trials refill HP every tick across seeds 5, 6 and 7. The Blade bot that attempted counters accumulated 3,672 damage in 15,537 ticks. The one that ignored them accumulated 3,042 in 12,938 ticks. The original totals were 3,345 in 14,881 and 3,321 in 13,027. The Blade took 14.18 and 14.11 damage per second respectively. Its time spent moving to counters did not pay off in these trials. The gun bot took 20,162 ticks when playing the mechanics and 22,961 when ignoring them, a 13.9% penalty for ignoring them. The target requires both weapons to show at least 10% more time or 30% more damage when ignoring counters. Neither bot dodges the Crown’s own attacks. The direct pillar counter, double-pass dodge and vulnerability window passed their separate tests.

### Test limitations

- An earlier attempt to run both end-to-end groups alongside multiple players and simulation jobs exhausted memory. The affected cases passed in a targeted rerun. I staggered the two end-to-end groups for the final checks. The earlier failures are excluded from the final table.
- GUT reported five mixed integer/float comparisons and three uses of a deprecated frame wait. These are in unchanged tests. Individual tests also logged temporary orphan counts. An earlier presentation run reported objects at shutdown. The focused verbose rerun of 424 cases and the final full presentation log had no ObjectDB leak warning.
- The regular Windows player warns about experimental separate rendering. The Safe launcher uses the other rendering mode. No hosted CI, Linux native build, public release, or human difficulty assessment was performed.
