# Roadmap

> In development · [v0.15.0 · The Long Run](v0.15.0/LONG_RUN.md) · [Progress](v0.15.0/PROGRESS.md) · [Godot 4.8 Boost](../boost/GODOT_4_8.md)

> Last release · [v0.14.1 Boost](../boost/README.md) · [Measurements and limitations](../boost/MEASUREMENTS.md) · [Development handoff](../../AGENTS.md)

This is the development guide for the game: how a session picks the work up, how versions are numbered and
released, what each version must prove, and who checks it. Gates replace dates. A version ends when its exit gate
passes, not on a calendar.

---

## 0. How to pick this up (read first)

1. Read [`../../CLAUDE.md`](../../CLAUDE.md), then this whole file.
2. The v0.14.1 release is complete. Its [Boost guide](../boost/README.md) and [release notes](../patch-notes/v0.14.1.md) serve as its record. Start development from current main and follow the [4.8 setup](../boost/GODOT_4_8.md). The [campaign director](v0.15.0/PLAN.md) and [approved long-run changes](v0.15.0/LONG_RUN.md) share a single version, v0.15.0.
   Find the **active version** in the status line above and in §4. Open `docs/roadmap/vX.Y.Z/`.
   - **No folder yet:** you are that version's lead. Do Phase 0 (§0.2).
   - **Folder exists:** read `PLAN.md`, then `PROGRESS.md`. Take the first step that isn't in the Done table and
     isn't blocked by a gate.
3. For new work, use a session branch cut from `origin/main`. Commit the PLAN first if you wrote it.

### 0.1 Roles

- **One Claude lead per version.** The lead owns the PLAN, the code, the tests, the evidence, the goldens and the
  release.
- **Subagents** are only for read-only investigations (tracing an owner line to code, auditing a family of
  content) and for reviews of a finished diff. They never commit.
- Deathventory's first phase used a 54-task DAG (55 after a remediation task) with exclusive file leases and many worker sessions. It produced
  fabricated playtest and smoke evidence (DV-920, DV-930), and its leases left work unwired (the tooltip in
  CX-30). Deathventory moved to a solo lead from v0.2.0, and that's the model here
  ([`../LESSONS.md`](../LESSONS.md) L1, L2).

### 0.2 The per-version loop

1. **Owner brief or feedback arrives.** Phase 0: audit the **live code** (not the docs) for everything it
   touches.
2. **Read-only investigations** trace each owner line to `file:line`.
3. **Write `vX.Y.Z/PLAN.md` and commit it first** ([`../process/TEMPLATES.md`](../process/TEMPLATES.md) §1). It
   has these sections:
   - Context;
   - Every owner line → where it lands;
   - Steps, each marked *sim + tests + sims* or *presentation only*;
   - Open items;
   - Verification.
4. **Gates before anything that isn't a direct fix** ([`../process/OWNER_GATES.md`](../process/OWNER_GATES.md)):
   - G1 audits, approved row by row;
   - G2 mockups (2–3 per screen; the owner picks);
   - design questions.
5. **Steps, one commit each:** `vX.Y.Z Step N: <player-facing outcome>`. Update `PROGRESS.md` with:
   - the Done table, with SHAs;
   - Goldens changed on purpose;
   - Gates;
   - Open;
   - Blockers.
6. **Evidence** goes in `vX.Y.Z/evidence/*.md`: the question, the build SHA, the exact command, the raw output,
   the target bands and an interpretation.
7. **Release step** (checklist §0.4).
8. **PR, CI green, merge.**
9. **Owner playtest** on the real Windows export from CI. The feedback opens the `.5` pass or the next version.

### 0.3 The playtest rule

**No minor version starts until the owner has playtested the previous one.** Deathventory built v0.3.0 → v0.5.0
back to back and tested at the end. Its planned v0.2.5, v0.3.5 and v0.4.5 balance passes never shipped
([`../LESSONS.md`](../LESSONS.md) L10).

While a playtest is pending, the lead may still do presentation work, art, tooling, tests and docs for the
current version. Those changes ship as patch versions.

### 0.4 Release checklist

- [ ] Every PLAN step is in the Done table, or moved to Open with the owner's agreement.
- [ ] Full suite, export smoke, hitch probe and goldens pass on the release commit (CI green).
- [ ] `tests/MIN_TEST_COUNT` raised to the new passing count.
- [ ] Version bumped in `project.godot` (the single source). The version test confirms `export_presets.cfg`
  matches.
- [ ] Patch notes in `docs/patch-notes/vX.Y.Z.md` (English) and `vX.Y.Z.es.md` (Spanish). README index row added.
  In-game What's New copies rebuilt.
- [ ] Spanish strings for every new key, with the locale coverage test green.
- [ ] Screenshot tour run in en and es; output linked in evidence.
- [ ] §4 row status and the History entry below updated.
- [ ] README status line updated. CLAUDE.md re-read and corrected if anything it says is no longer true.
- [ ] `PLAYTEST.md` written for the owner ([`../process/OWNER_GATES.md`](../process/OWNER_GATES.md) §5).
- [ ] **Public releases only:** the dev panel (F10) removed or locked
  ([`../tools/DEV_PANEL.md`](../tools/DEV_PANEL.md); owner, 2026-10-12: "All builds, hidden key" until then).

### 0.5 Testing before a push

See [`../architecture/TEST_MATRIX.md`](../architecture/TEST_MATRIX.md) §5. In short:
- **docs only:** nothing locally;
- **assets:** the asset tests;
- **code, data, tests or project files:** an agent runs lint, the tests of the folders it touched and their e2e;
  the lead, after merging, runs `bash scripts/ci/seams.sh`. There is no local full suite (CLAUDE.md "Testing before a
  push").

The full suite runs once per version, on GitHub, on the PR into `main`.

### 0.6 Session continuity

- **Hitting a session limit or handing off:**
  1. Commit work in progress with a message starting `WIP:` and push it.
  2. Add a dated line to PROGRESS History saying what's done, what's next, and any blocker.
- Never leave uncommitted work.
- Decisions are written into the PLAN, PROGRESS or LOCKED_DECISIONS the same day. Never leave them only in chat.

---

## 1. Owner brief (2026-10-06)

- **The game:** a real-time action roguelike. The player has smooth movement and aim, a primary attack, a utility
  skill and a dash. Item **engines** (bleed, guard and others) change how a run plays. Threat rises only through
  the player's choices.
- **The look:** low-poly isometric 3D. A white cube with a cyan core is the player, red cubes are enemies, slabs
  and rocks are cover, and there are four biome palettes ([`../art/ART_DIRECTION.md`](../art/ART_DIRECTION.md)).
- **Design source:** *Roguelike Gap Analysis & Initial Development Roadmap v0.1*
  ([`../design/ROGUELIKE_GAP_ANALYSIS_v0.1.md`](../design/ROGUELIKE_GAP_ANALYSIS_v0.1.md); the report is pending)
  and its audit framework, the five design pillars
  ([`../design/ROGUELIKE_AUDIT_FRAMEWORK.md`](../design/ROGUELIKE_AUDIT_FRAMEWORK.md)). Both are organized into
  [`../design/GAME_BLUEPRINT.md`](../design/GAME_BLUEPRINT.md).
- **Owner decisions:**
  - **Engine:** Godot 4 in 3D with a fixed orthographic iso camera. The sim is a flat 2D plane.
  - **Floors:** procedural. Three biomes ship first; more are added during balancing, before the game is content
    complete.
  - **Platform:** Windows, with mouse+keyboard and twin-stick gamepad parity from day one.
  - **Kickoff deliverable:** a starter doc kit (this repo's first commit). The kit:
    - copies Deathventory's process that worked;
    - turns every Deathventory lesson into a rule;
    - rebuilds the architecture as a deterministic real-time sim behind a 3D view.

## 2. Versioning and patch notes

- **Numbering:**
  - A new minor version (`v0.2.0`) adds mechanics or content milestones and ends with an owner playtest.
  - `.5` (`v0.2.5`) is the owner-feedback pass on that minor version.
  - Other patch digits (`v0.2.1`) are presentation, art, fixes and tooling, which may ship while a playtest is
    pending.
- **Single source:** `application/config/version` in `project.godot`, read through `GameVersion`.
  `export_presets.cfg` `file_version`/`product_version` must equal it plus `.0`; a test checks this. The main menu
  shows the version.
- **Patch notes:** `docs/patch-notes/vX.Y.Z.md` and `.es.md`, plus the README index, from v0.0.1. The format is in
  [`../process/TEMPLATES.md`](../process/TEMPLATES.md) §5.

## 3. Authority and superseded rules

The authority order is in [`../../CLAUDE.md`](../../CLAUDE.md). When an owner decision replaces an earlier rule,
add a row here and a change-log row in
[`../architecture/LOCKED_DECISIONS.md`](../architecture/LOCKED_DECISIONS.md):

| Old rule | Source | New rule | Date / version |
|---|---|---|---|
| Exit gates and bands checked by **sims** (bot policies) | §4, SCORECARD | Bot balance sims are not run; balance is checked by the **owner** (owner: "From now on not run bot tests, because they do not represent reality") | 2026-10-08, v0.5.5 |
| Waves of at most 4 agents | v0.3.5 PLAN | At most 3 agents at once | 2026-10-08, v0.5.5 |
| One full suite per wave, by the lead (2026-10-09) | CLAUDE.md | No local full suite: the seams (`scripts/ci/seams.sh`) after a merge; the full suite once per version on the PR into `main`, sharded on GitHub | 2026-10-13, v0.7.5 |
| A run is 3 floors (PD-03) | LOCKED_DECISIONS | A run is 5 floors of about 10, 13, 15, 17, 19 rooms (owner Q24) | 2026-10-22, v0.9.0 |
| No clock or timer of any kind (PD-05) | LOCKED_DECISIONS | Optional local challenge timers are allowed; no run-wide clock or enrage timer (owner Q20) | 2026-10-22, v0.9.0 |

---

## 4. Roadmap overview

Each version maps to a milestone (M0–M6) from the gap analysis (GA: milestones). M4 is split here into M4a and
M4b. Exit gates name who checks each item:
- **test:** automated, in CI;
- **bench / sims:** measured, with an evidence file;
- **owner:** the owner personally;
- **humans:** other players, run by the owner.

| Version | Name | Milestone | Scope | Exit gate (who checks) | Status |
|---|---|---|---|---|---|
| **v0.0.1** | Ground Plane | M0 | Project scaffold and layers. GUT and CI (verify, export smoke, hitch probe, Windows golden and export, lint). Sim kernel: tick, `InputFrame`, entities, collision grid, RNG streams, hasher, event log. `sim_bench`. The player cube moves, aims and dashes with mouse+keyboard and gamepad on an iso stage, with interpolation. Renderer and occlusion proof scenes. `InputMap` and a remap store. Settings store. `tr()` with `strings.csv` en/es and a TTF font. Version single source and patch notes. Credits and license stub. Dev panel stub. `ContentScanner` | CI green, including export smoke (**test**). Replay hash stable over 10k ticks and identical on ubuntu and windows (**test**). Bench within budget (**bench**). Renderer picked (**owner**, on their GPU). The owner moves the cube with both devices on a Windows export (**owner**) | Built; owner gates pending. CI, replay cross-OS: met. Bench: reference met, stress **missed** |
| **v0.1.0** | Combat Lab | M1 | One arena. Primary, utility (guard / mobile skill) and dash. Charger, Warden and Needle with telegraphs. Hit feel: hit-stop as sim freeze ticks, flash, shake toggle. Death and restart. Provenance events. Options screen: audio, display, remap, shake, reduced motion, colour-blind modes. Placeholder SFX hooks with captions. e2e real-input tests | No damage without a readable cause (**test** + **owner**). `sim_bench` with real enemy AI stays within budget (**bench**). **Fun without loot (owner)** | Active |
| **v0.2.0** | Engine Kernel | M2 | Effect queue; data-driven triggers, conditions and payoffs. Statuses: bleed, slow, stagger. Barrier and sustain caps, proc coefficients, the ancestry guard. 8–12 items. Dev panel: forced loadouts, exact stacks, seed, event-chain inspector, replay. Run recorder JSONL. Bot policies and encounter sims | The bleed engine and the guard engine both work (**test**). Chain and resource-loop tests pass (**test**). Both engines clear the reference encounters within bands (**sims**) | — |
| **v0.3.0** | Three Floors | M3+M4a | (Owner-directed 2026-10-07, [`v0.3.0/PLAN.md`](v0.3.0/PLAN.md).) A full run: 3 floors in random biome order (Ruins, Night Rocks, Red Canyon), each ending in a sealed boss room; bosses from per-floor pools (Gatekeeper, Brood Mother, Siege Engine) with stagger and phases; the portal works. Shards economy; 2–3 free altars and 2–3 chests per floor, pick 1 of 3. Engines (burn, shock, bleed, frost, guard) and 8 named combos; 24 items. Wall thickness and blink by range; more generation variety. Pause, run recap. Later in the version: Options (G2), SFX hooks, bench with real AI, readable-cause test | A full run is playable start to finish on Windows (**owner**). Every boss is beatable by two different builds (**test** + **owner**). Generation property tests over 1,000 seeds (**test**) | Built and played by the owner (2026-10-07); feedback → v0.3.5 |
| v0.3.5 | Feedback pass | — | (Done, played 2026-10-08.) The owner's feedback on the v0.3.0 finishing build (F1–F22, [`v0.3.5/PLAN.md`](v0.3.5/PLAN.md)): Vent and Skill buttons, slower dash, smarter bosses and enemies, Arc Caster and Bomb Drone, calmer HUD and cards, minimap fix, portal animations | **Owner** | Active |
| **v0.4.0** | Run Depth | M4a | (Owner-directed 2026-10-07, [`v0.4.0/PLAN.md`](v0.4.0/PLAN.md).) Four ability slots (the starting weapon + abilities such as bombs, a drone, orbit blades, blink), stat cards with crit that compound, enemy scaling and hordes just below the player's growth, crowd performance. More bosses in each pool. 12 enemy behaviours. Saves at every room entry plus save on close: quitting mid-room resumes at that room's entry. Threat T branches (Overrun rooms) | Generation property tests over 1,000 seeds (**test**). Save/resume round trip with equal hashes (**test**). A full run (**owner**) | — |
| **v0.5.0** | Roads Between | M4b | Shops and events, cursed rewards, salvage, optional routes. **A 40–50 card candidate pool** (abilities, stat cards, mods; moved from v0.6.0 by the owner, 2026-10-07). A full run of 30–60 minutes. All scorecard data collected | Every scorecard cell can be filled from reproducible commands (**sims** + **test**) | — |
| **v0.6.0** (planned as v0.5.5) | Feedback + UI | — | (Owner 2026-10-08: "this new version will be v0.6.0 with all the Ui and gameplay feedback together"; the old v0.6.0+ rows shift one minor step later, provisional until the owner confirms.) The owner's feedback on the v0.4.0 + v0.5.0 build ([`v0.5.5/PLAN.md`](v0.6.0/PLAN.md)): difficulty that follows growth up to a cap, harder bosses, economy cuts, sealed Overrun waves, the attack-modifier engine, trade-off curses, new cards and UI style, heat-coloured attacks | **Owner** | Built 2026-10-09; PR into `main` for the owner's playtest ([`v0.6.0/PLAYTEST.md`](v0.6.0/PLAYTEST.md)) |
| v0.5.9 | Embers | art | (Owner-directed 2026-10-08, [`v0.5.9/PLAN.md`](v0.5.9/PLAN.md), DRAFT.) The look pass: biome lighting moods (SSAO, SSIL, warm light sources, AgX, fog), a modular `.glb` kit made by the owner ([`../art/KIT_REQUESTS.md`](../art/KIT_REQUESTS.md)) placed by seeded dressing rules, a G2 look pick (optional pixel filter). Own branch, cut after v0.5.0 merges. Pulls the visual part of v0.8.0 forward | G2 look pick and a verified build (**owner**). Readability contrast ≥ 3:1 lit (**test** + **shots**). Goldens unchanged (**test**) | Draft; starts after v0.5.0 |
| **v0.6.0** | Balance Alpha | M5 | A paired-seed sim program. 8–12 human sessions run by the owner. Revisions. Pruning the 40–50 card pool built in v0.5.0. The slot-cap decision (PD-08). A gap-analysis report ([`../balance/SCORECARD.md`](../balance/SCORECARD.md) §6) | No archetype is excluded, no pickup is universally dominant, no starter is dead (**sims** + **humans**) | — |
| **v0.7.0** (planned as v0.6.5) | The Wand | — | (Owner-directed 2026-10-12, [`v0.7.0/PLAN.md`](v0.7.0/PLAN.md); "yeah go ahead for v0.7 naming".) The owner's v0.6.1 playtest: every pickup modifies the basic attack in a wand read left to right (Blade, Gun and shared pools, triggers that cast child spells, levels 1–5, rearranged on the Build page and the Swap panel, 4 → 6 → 8 slots), the old cards migrated, the legendary tier; the Siege Engine's room 3×3; merged with `claude/keen-volta-ht74pz` (the F10 dev panel, the lighting pass). The old v0.7.0+ rows below are provisional and shift one minor step | Owner playtest (**owner**) | In progress |
| **v0.7.5** | New Ground and the small things | — | (Owner-directed 2026-10-12, [`v0.7.5/PLAN.md`](v0.7.5/PLAN.md).) Biome 4 Frozen Shore and a 5th cosmic biome; the Ascension portal (end the run or loop endlessly); the Codex; local achievements; onboarding and other small launch items; floors up to 20 rooms with bigger rooms; a curse and a shop every two floors; 20 % fewer challenge rooms. No second character | Owner playtest (**owner**) | Built and played by the owner (2026-10-14); feedback → v0.8.0 |
| ~~v0.7.x~~ (moved into v0.7.5) | New Ground | balance | 4th biome, Frozen Shore (water edges and ice props), plus any others the owner picks. Added as balance and variety tests of the generator | No biome shifts a floor's death hazard by more than 10 percentage points (**sims**) | — |
| **v0.8.0** | Fights and feel | — | (Owner-directed 2026-10-14, [`v0.8.0/PLAN.md`](v0.8.0/PLAN.md); "this is going to be V0.8".) The owner's v0.7.5 playtest: enemy colours and models, no red wind-up marks on melee enemies, one signature mechanic per boss, boss animations, 3D attack visuals (stone spikes, 3D orbs), the lag of stacked Gun builds, Blade combinations, Ascension loop scaling (HP far faster than damage). The old provisional v0.8.0+ rows shift one minor step | Owner playtest (**owner**) | Built and played by the owner (2026-10-22); released through PR riusprime/zero-depth#7 (with v0.7.5); feedback → v0.9.0 |
| **v0.9.0** | World and weapons | — | (Owner-directed 2026-10-22, O92: "move into the next version that is coming with feedback and much more to develop"; [`v0.9.0/PLAN.md`](v0.9.0/PLAN.md).) The owner's two v0.8.0 documents: tall floor portals, the arrival altar, the final approach, the door sound; attack forms (Orbs, Laser, Bomb, Void …) with one pattern and element slots, the legendary nerf, VFX, card text; timed doors, lockdowns, rune alignment, destructibles, elite archetypes; the hub and meta progression (scope Q1). Plus UC and the rest of EM carried from v0.8.0 | Owner playtest (**owner**) | Built 2026-10-24; merged through PR riusprime/zero-depth#9 (2026-10-25); played by the owner; feedback → v0.9.5 |
| **v0.9.5** | The v0.9.0 feedback pass | — | (Owner-directed 2026-10-25, [`v0.9.5/PLAN.md`](v0.9.5/PLAN.md).) The owner's v0.9.0 playtest: bosses without stagger and with one hard spell each, the Tidecaller and Hollow Crown reworked, more form × card combinations, Rune Explosion, element levels, card levels trimmed, the trigger cards removed, Stress Mark rebuilt, dash 10 s / blink 15 s, the Blade locked, the Runic Stone, locked rooms vs Overrun, the HUD's ability squares, prompts, backgrounds, a cursor, difficulty to minute 10, heat, performance last | Owner playtest (**owner**) | Built; released in the v0.10.5 PR into `main` |
| **v0.10.0** | The new look of attacks | — | (Owner-directed 2026-10-31, [`v0.10.0/PLAN.md`](v0.10.0/PLAN.md).) The owner's purchased VFX pack replaces the attack effects as G1 [`v0.9.5/VFX_PACK.md`](v0.9.5/VFX_PACK.md) answered (R1–R43, I0–I10), and the gaps are built in the pack's style (N1–N10). The Blade's forms (v0.9.5 Q15) land here too. The Blade's forms are its Q1 | Owner playtest, together with v0.9.5 (**owner**); hitch probe and the 144 fps target on the owner's PC (**test**) | Built; released in the v0.10.5 PR into `main` |
| v0.10.5 | Feedback pass | — | (Owner-directed 2026-10-31.) The owner's feedback from playing v0.9.5 and v0.10.0 together | Owner playtest (**owner**) | Built 2026-11-06; merged through PR riusprime/zero-depth#10; played by the owner; feedback → v0.11.0 |
| **v0.11.0** | Fights worth learning | — | (Owner-directed 2026-11-07, [`v0.11.0/PLAN.md`](v0.11.0/PLAN.md), DRAFT.) The owner's v0.10.5 brief: the Void, Lantern and Siege fixes; the Laser as a 3 s lance with a curved Homing + Pierce path; bosses with learnable mechanics instead of immunity; horde enemies; elemental auto-spells (4 slots); enemy models, new enemies and biome rosters; room messages; rooms with a purpose. Scope: everything (owner, Q1) | Owner playtest (**owner**) | Built 2026-11-08 except the owner-blocked items (the boss brief O6–O8, the Laser sketch); release prepared; merged through PR riusprime/zero-depth#11 with v0.11.1, its version never bumped (still 0.10.5 until v0.12.0) |
| v0.11.1 | Clean and fast | — | (Owner-approved 2026-11-10, [`v0.11.1/PLAN.md`](v0.11.1/PLAN.md), from the code audit [`../audits/CODE_AUDIT_2026-11-10.md`](../audits/CODE_AUDIT_2026-11-10.md).) Faster tests (seam tests only, shared fixtures, 200 seeds locally, e2e without the hub walk); the unused HUD styles, the outline plumbing and other unreferenced code removed, every menu in Astral; measured performance work in the sim, the view and the HUD; aim assist wired in; old run saves refused and their code removed; one deliberate golden reset. A patch version: it runs between v0.11.0's playtest rounds, on the same branch | Seams time and frame time measured before and after (**bench**, owner's PC). Goldens identical except the named reset (**test**). Nothing feels different except aim assist and the menus (**owner**) | Built; merged with v0.11.0 through PR riusprime/zero-depth#11 (under version 0.10.5, never bumped) |
| **v0.12.0** | Bosses you learn | — | (Owner-directed 2026-11-14, [`v0.12.0/PLAN.md`](v0.12.0/PLAN.md), DRAFT.) The owner's boss brief ([`v0.12.0/BOSS_BRIEF.md`](v0.12.0/BOSS_BRIEF.md)): a mechanic per phase and one signature set piece per boss, in the style of the Gatekeeper's pillars. The Clockwork Judge (time), the Tidecaller (the dance) and the Twin Wardens (no chain) from the owner's design; the Warlord, Siege Engine, Foundry, Hive Lens and the Hollow Crown's third body with the lead's proposals. Takes over v0.11.0's O6–O8 | Each boss: a bot that plays the mechanic and one that ignores it (**sims**); "difficult but learnable" per boss, then the playtest (**owner**) | Built 2026-11-23, waiting on the owner's playtest ([`v0.12.0/PLAYTEST.md`](v0.12.0/PLAYTEST.md)): the boss rework (seven bosses and The Fallen's remembered mechanics and card theft), the owner's models (enemies, critters, props, room pieces, boss pieces, the halls' centrepieces, the summoned Blade), the boss style pass, the processor pass and the native batch of every model enemy. Version 0.12.0; the PR into `main` carries it |
| **v0.12.5** | The v0.12.0 feedback pass | — | (Owner feedback 2026-11-23, [`v0.12.5/PLAN.md`](v0.12.5/PLAN.md), [`v0.12.5/FEEDBACK.md`](v0.12.5/FEEDBACK.md).) The owner's and their friends' 36 lines on v0.12.0: the Siege Engine's overlaps, the Needle's shots, the Aegis as a bubble, card roles, the Blade's slash and spin, the Big Lance and Glaive, the minimap and the stat row, wordless cues for dash, vent, heat and danger, a gentler floor 1, proximity sounds, and one big mechanic at a time for every boss | Each boss: no two big beats overlap over 200 seeds (**sims**); the bots that play and ignore each mechanic (**sims**, several `NOT MET` lines kept); the owner's playtest (**owner**) | Built 2026-11-24, waiting on the owner's playtest ([`v0.12.5/PLAYTEST.md`](v0.12.5/PLAYTEST.md)). Version 0.12.5. Placeholder sounds; eight stat icons missing |
| **v0.13.0** | [Four paths, eight regions](v0.13.0/PLAN.md) | — | Four playable heroes and a route of five floors through eight regions. | Tests and owner review | [Progress](v0.13.0/PROGRESS.md) |
| **v0.13.5** | [The first steps](v0.13.5/PLAN.md) | — | Revised audio and onboarding, covered transitions, shader preparation and performance improvements. | Tests and owner review | [Progress](v0.13.5/PROGRESS.md) |
| v0.14.0 | [The Trials and the visual audit](v0.14.0/PLAN.md) | — | The Trials add a separate endless Keeper run. Six visual revisions bring the combat effects, Frozen Shore, the Ruins wreck and the animated title closer to the art studies. | Tests and owner review | [Progress](v0.14.0/PROGRESS.md) |
| **v0.14.1** | [Boost](../boost/README.md) | — | Native and rendering optimizations, staged floor loading and restored wall visibility. Baseline for future versions on main. | [Recorded checks and limits](../boost/MEASUREMENTS.md) | [Release notes](../patch-notes/v0.14.1.md) |
| **v0.15.0** | [The Long Run](v0.15.0/LONG_RUN.md) | — | Regional encounters, Void, ten fusions, twelve new powers, progression, secrets, cards, endings and results. Includes [Living floors](v0.15.0/PLAN.md). | Automated checks, 4.8 Boost comparison, endurance and owner playtest | [Progress](v0.15.0/PROGRESS.md) |
| v0.8.x (planned as v0.8.0) | Content Beta | M6 | 60–80 items if the evidence justifies them. A second kit or character. Meta unlocks (alternatives, information, cosmetics). A journal/codex. The final visual and audio language (the visual look starts in v0.5.9). Full onboarding | New content adds variety without reopening any P0 failure (**sims** + **owner**) | — |
| v0.9.x | Launch line | — | Final credits and licenses, local achievements, an accessibility pass, a Steam build, trailer moments | The owner's launch list (**owner**) | — |

- A minor version starts only after the previous one's playtest (§0.3).
- A `.5` pass takes priority whenever owner feedback arrives.
- "P0 failure" means a failed exit gate from v0.1.0–v0.6.0, or a scorecard band marked P0 in
  [`../balance/SCORECARD.md`](../balance/SCORECARD.md).

## 5. Scheduled early, because Deathventory added them late

| Feature | Here | In Deathventory |
|---|---|---|
| Localization (`tr()`, en + es, a real font) | v0.0.1 | v0.9.6 |
| Version single source and patch notes | v0.0.1 | v0.2.0 |
| Credits and license notice | v0.0.1 | v0.9.6 |
| Export smoke in CI | v0.0.1 | v0.9.6 |
| Dev panel | v0.0.1 (stub) | v0.5.5 |
| Options and remapping | v0.1.0 (store from v0.0.1) | v0.5.7 |
| Colour-blind modes | v0.1.0 | v0.9.6 |
| Reduced motion | v0.1.0 | v0.8.2 |
| Onboarding hints | v0.3.0 | v0.9.6 |
| App icon | v0.3.0 | v0.9.6 |
| Autosave | v0.4.0 | v0.9.6 |

## 6. Non-goals

- Multiplayer, crafting, persistent stat trees, a mod editor, ten characters (PD-12).
- **An Endless mode before balance alpha.** Deathventory redesigned its Endless scaling three times
  ([`../LESSONS.md`](../LESSONS.md) L8).
- Time pressure: a global clock or enrage timers (PD-05).
- Balancing only by raising enemy HP.
- Replacing owner playtests or human sessions with sims.
- Godot physics in the sim, or a height axis in gameplay.

## 7. Definition of success

| Version | Success means |
|---|---|
| v0.0.1 | The cube moves, aims and dashes well on both devices on a Windows build. Every CI guard is live. The kernel is deterministic across operating systems and within budget |
| v0.1.0 | One arena with three enemies is fun with no items at all, and every hit taken is readable |
| v0.2.0 | Two opposite engines (bleed, guard) exist in data, chain safely, and win in sims |
| v0.3.0 | One 10–15 minute floor gives a build identity by Room 4, and the production decision says go |
| v0.4.0–v0.5.0 | A full 30–60 minute run is complete, savable and fully measured |
| v0.6.0 | Balance alpha passes its three tests with sims and humans |
| v0.8.0 | Content beta adds variety without breaking v0.6.0's results |

---

## History

- 2026-12-22 · [v0.14.0](v0.14.0/PROGRESS.md) — The Trials add a separate endless Keeper run. Six visual revisions bring the combat effects, Frozen Shore, the Ruins wreck and the animated title closer to the art studies.

- 2026-12-22 · [v0.13.5](v0.13.5/PROGRESS.md) — Revised audio and onboarding, covered transitions, shader preparation and performance improvements.

- 2026-12-22 · [v0.13.0](v0.13.0/PROGRESS.md) — Four playable heroes and a route of five floors through eight regions.

- 2026-10-06 — Starter doc kit written from the Deathventory retrospective and the owner's decisions of
  2026-10-06. v0.0.1 is planned and not started.
- 2026-10-06 — v0.0.1 "Ground Plane" built, Steps 0–13 (83 tests). Replay golden identical on Linux and Windows.
  Bench: reference scene 31.2× real time (met); stress scene mean 3.457 ms / p99 5.988 ms against 2 / 4 ms
  (**missed**, reported, not retuned). Waiting on: the renderer, pitch and occlusion picks, the player-kit values,
  O3 (`main`), O4 (credit line) and the owner's Windows playtest. No PR to `main` until O3.
- 2026-10-06 — The owner played v0.0.1 (too bare to judge) and answered v0.1.0's design questions. v0.1.0
  "Combat Lab" is active, fight first.
- 2026-10-22 — The owner played v0.8.0 (O92) and asked to release it and move on: the release step on
  `claude/perf-graphics-v080`, PR riusprime/zero-depth#7 into `main` (v0.7.5 inside it; its PR #6 closed), the
  screenshot tour skipped, UC and the rest of EM moved to v0.9.0. v0.9.0 is next, from the owner's feedback.
- 2026-10-24 — v0.9.0 "World and weapons" built (Waves 1–5 merged on `claude/world-combat-v090`) and its release
  step done (version 0.9.0, patch notes en/es, [`v0.9.0/PLAYTEST.md`](v0.9.0/PLAYTEST.md)); the PR into `main`
  carries the build to the owner's playtest. Wave 6 (PZ, UC, EM) comes after the playtest, by plan.
- 2026-11-06 — v0.10.5 "Astral Loops" built (waves 1–3, perf waves 2–3 on `claude/v0100-cleanup`) and its
  release step done (version 0.10.5, patch notes en/es for v0.10.0 and v0.10.5, [`v0.10.5/PLAYTEST.md`](v0.10.5/PLAYTEST.md));
  one PR into `main` carries v0.9.5, v0.10.0 and v0.10.5. W10 (the Blade against one target in loops) moves to a
  later version. The screenshot tour is NOT RUN.
- 2026-11-10 — Code audit run (read-only, [`../audits/CODE_AUDIT_2026-11-10.md`](../audits/CODE_AUDIT_2026-11-10.md)) and v0.11.1
  "Clean and fast" planned from it ([`v0.11.1/PLAN.md`](v0.11.1/PLAN.md)); the owner answered its decisions the same day.
  Nothing built yet. v0.11.0 stays the active version; its playtest feedback goes first.
- 2026-11-23 — v0.12.0 "Bosses you learn" built on `claude/v0120` and its release text written: the Clockwork Judge,
  Tidecaller, Twin Wardens, Siege Engine, Foundry, Warlord and Hive Lens reworked, The Fallen's remembered mechanics
  and card theft, the owner's models (enemies, critters, props, room pieces, boss pieces, the halls' centrepieces, the
  summoned Blade), the boss style pass, two rounds of the owner's playtest feedback, the processor pass and every model
  enemy in the native batch ([`v0.12.0/evidence/HEAVY_ALL_KINDS.md`](v0.12.0/evidence/HEAVY_ALL_KINDS.md)). Version
  0.12.0 (0.11.x was never bumped), patch notes en/es and their What's New copy, README rewritten. Seams on `4303ab2c`
  (owner's PC): 759 of 760, the one failure `test_final_pace.gd`, red on purpose. Bot targets missed for several
  bosses, nothing retuned ([`v0.12.0/PROGRESS.md`](v0.12.0/PROGRESS.md)). The screenshot tour is NOT RUN. Waiting on
  the owner's playtest; the PR into `main` carries the build.
- 2026-11-24 — v0.12.5 "The v0.12.0 feedback pass" built on `v0125-rel` (from `claude/v0125` at `1cdfe4d5`) and its release text written: the owner's 36 feedback lines, the boss rhythm for every boss on one scheduler, every boss 12 % shorter, the Aegis bubble, card roles, the Blade's slash wave, the new minimap, wordless cues, a gentler floor 1 and proximity sounds. Version 0.12.5, patch notes en/es and their What's New copy, README status line, [`v0.12.5/PLAYTEST.md`](v0.12.5/PLAYTEST.md). The screenshot tour is NOT YET RUN; seams are the lead's. Waiting on the owner's playtest ([`v0.12.5/PROGRESS.md`](v0.12.5/PROGRESS.md)).
