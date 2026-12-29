# Patch notes

The permanent history of the game, newest first. Each version has an English file (`vX.Y.Z.md`) and a Spanish one
(`vX.Y.Z.es.md`). Each is short and direct (sections and bullets), so it reads in a couple of minutes. The policy
is in [`../roadmap/ROADMAP.md`](../roadmap/ROADMAP.md) §2:

- A version that adds new mechanics or a milestone bumps the minor number (`v0.2.0`) and ends with an owner
  playtest.
- The owner-feedback pass on it uses `.5` (`v0.2.5`).
- Presentation, art, fixes and tooling use the other patch digits (`v0.2.1`).

The in-game What's New panel reads copies of these notes from `data/patch_notes/`. Exports leave out `*.md`, so
those copies are built by `godot --headless --path . -s scripts/content/build_patch_notes.gd`.

| Version | Name | Date |
|---|---|---|
| [v0.15.0](v0.15.0.md) ([es](v0.15.0.es.md)) | The Long Run | 2026-12-29 |
| [v0.14.1](v0.14.1.md) ([es](v0.14.1.es.md)) | Boost | 2026-12-25 |
| [v0.14.0](v0.14.0.md) ([es](v0.14.0.es.md)) | The Trials and the visual audit | 2026-12-22 |
| [v0.13.5](v0.13.5.md) ([es](v0.13.5.es.md)) | The first steps | 2026-12-22 |
| [v0.13.0](v0.13.0.md) ([es](v0.13.0.es.md)) | Four paths, eight regions | 2026-12-22 |
| [v0.12.5](v0.12.5.md) ([es](v0.12.5.es.md)) | The v0.12.0 Feedback Pass | 2026-11-24 |
| [v0.12.0](v0.12.0.md) ([es](v0.12.0.es.md)) | Bosses You Learn | 2026-11-23 |
| [v0.11.0](v0.11.0.md) ([es](v0.11.0.es.md)) | Fights Worth Learning | 2026-11-08 |
| [v0.10.5](v0.10.5.md) ([es](v0.10.5.es.md)) | Astral Loops | 2026-11-06 |
| [v0.10.0](v0.10.0.md) ([es](v0.10.0.es.md)) | A New Look for Attacks | 2026-10-31 |
| [v0.9.5](v0.9.5.md) ([es](v0.9.5.es.md)) | Harder Bosses, Deeper Guns | 2026-10-26 |
| [v0.9.0](v0.9.0.md) ([es](v0.9.0.es.md)) | World and Weapons | 2026-10-24 |
| [v0.8.0](v0.8.0.md) ([es](v0.8.0.es.md)) | Fights and Feel | 2026-10-22 |
| [v0.0.1](v0.0.1.md) ([es](v0.0.1.es.md)) | Ground Plane | 2026-10-06 |

## Template

The full template is in [`../process/TEMPLATES.md`](../process/TEMPLATES.md) §5:

```markdown
# Zero Depth vX.Y.Z — <Update name>
_<date>_ · <one-sentence summary>

## New Features
### <Feature>
<2–4 sentences: what it is and why it matters.>
- <short bullet>

## Items
<one framing sentence>
- **<Item>:** <old> → <new>.

## Enemies
## Combat
## Floors
## User Interface
## Bug Fixes
```
