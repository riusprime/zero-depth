# Audio: how the sounds are made, played and replaced

Sound bank 10 mixes CC0 recordings and the project's original Sound Room recordings offline. See the [source credits and
mixing notes](../../scripts/audio/foley/README.md). Biome ambience and accessibility loops remain
procedural. Rius supplied the two boss door recordings. See [SFX_NEEDS.md](SFX_NEEDS.md) for cue rules.

## Where things are

| What | Where |
|---|---|
| Historical v0.12 cue inventory | [`SOUND_LIST.md`](SOUND_LIST.md) |
| Hostile sound layers and their source credits | [Encounter recipes](../../scripts/audio/encounter_layers.py), [source edits](../../scripts/audio/foley/encounter_sources.json) |
| The generator (NumPy) | `scripts/audio/generate_sfx.py` |
| Sound effects | `assets/audio/sfx/<id>.wav` (mono, 44.1 kHz, 16-bit, peak at most −1 dBFS) |
| Alternate takes | `assets/audio/takes/<id>_<number>.wav` |
| Biome ambience (seamless loops) | `assets/audio/ambience/<biome id>.wav` (10 s, peak −6 dBFS) |
| The manifest (id, path, sha256, length, peak, generator version, licence) | `assets/audio/manifest.json` |
| One cue per sound: bus, volume, pitch jitter, voices (alone or shared by a `voice_group`), cooldown, ducking, caption | `data/audio/cues/<id>.tres` (`AudioCueDefinition`) |
| Playback | `src/presentation/audio/` (`AudioDirector`, `AudioEvents`, `SfxMixer`) |

## Regenerate

```bash
pip install numpy                                   # once
python3 scripts/audio/generate_sfx.py               # rewrites generated WAVs and manifest.json
python3 scripts/audio/generate_sfx.py --check       # renders in memory; exits 1 if any file differs
godot --headless --path . --editor --import --quit  # re-import
```

Each mix uses a seed derived from its cue and take. Run the check after changing recipes. It compares
the shipped files and manifest against regenerated audio. Include the generator, outputs and manifest
together. The content suite verifies hashes, import lengths and which cue owns each take.

## Replace a sound with your own file

Drop a file named like the cue id (`.wav` or `.ogg`) in either folder:

- `user://audio_override/<id>.wav` — no rebuild needed; on Windows that's
  `%APPDATA%\Godot\app_userdata\<game name>\audio_override\`. The game reads it the next time it starts.
- `res://assets/audio/override/<id>.wav` — inside the project, so it ships with the build.

A single override replaces every take of a cue. Ambience overrides are named by biome and looped
over their full length. For a permanent change, edit the recipe in `scripts/audio/sound_layers.py`
or its encounter and form modules and regenerate. The two door files are preserved by the generator.

## Hostile sounds

`combat_cues.gd` holds enemy attack and defeat mappings. Hazard cues follow the actual eruption, landing and pull edges. `boss_impacts.gd` uses each boss's strike index or the visible sword and card hit flags. `regional_boss_cues.gd` separates cancelled attacks from successful releases. Repeated projectiles use one release per owner per tick, with a single nearest generic shot for the remaining shooters.

The shared two-note brass call shifts by boss, from four semitones lower on the Colossus to three higher on the Prism and Hive Lens. The call recedes by up to 6 dB for attacks chained within 1.95 seconds. Each boss's own warning keeps its authored level. The warning ducks the world for up to 250 ms, then releases over 150 ms. Overlapping defeat sounds recede by 3.5 dB per additional body across species, with the original four-voice cap. Nearby enemy strikes share two voices. These policies use the presentation clock and read state only.

## The blade

The five swings layer movement through air, cloth and a quiet metal edge. They keep the existing
volume trim and share the `blade_swing` voice group so at most two can overlap.

## Buses and settings

`Master` ← `Music`, `Effects`, `Ambience`; `Effects` ← `SFX` (world sounds, ducked −9 dB under boss telegraphs),
`UI` (menus and alerts, never ducked). Settings keys in the profile: `volume_master`, `volume_effects`,
`volume_ambience` (0–100) and `captions` (`on`/`off`, default off).
