# Zero Depth Sound Room

This offline listening tool targets v0.14.1 at `0ba5a80499af5b84ae689fce2642774d7d8d141c`. It reads game assets and writes to a separate review folder. The director, runtime mix, simulation and exported game are unchanged.

## Listen

Open the generated `index.html` in Edge or Chrome. Keep the adjacent files and folders together. The original side covers 199 effects, 184 alternate takes, eight environments and ten score tracks. The proposal has 399 recordings grouped into 215 decisions. Rius's tower opening and impact are locked. The Gatekeeper attack and arena seal are independent cues.

Start with Gatekeeper rush and Held fire, then check Arsenal circuit and Reward room. A and B play the same scripted requests with different recordings and mix rules. These scenes use approximate gain, group limits and ducking. They do not model Godot spatialization, full repeat attenuation, bus effects or random jitter. Solo playback bypasses cue and bus trim. Match levels uses filtered short-window RMS for effects or integrated RMS for longer clips. It attenuates only the louder side. Waveform heights are relative to each recording's own peak.

Use A and B to listen, Space to stop, arrow keys to browse and 1, 2 or 3 for Keep, Replace or Remake. Each decision covers all takes. Put take-specific exceptions in the notes. Export the review JSON before changing browser or moving the folder. Import merges saved entries with the current review. Nothing applies decisions to the game.

## Audit

- `audio_events.gd` sends ordinary warnings and boss attack cues. Check `regional_boss_cues.gd` for regional overrides. Some enemy sounds also have boss roles. Future priority changes should use the event context.
- `combat_cues.gd` resolves material hits before form hits. The hit group commonly permits two overlapping voices. `bolt_hit` starts at −18 dB and sustained shots recede. The proposed scenes lift quiet contacts by up to 6 dB.
- `audio_director.gd` drops SFX by up to 9 dB during a warning. A shared boss warning and a boss-specific sound can play together. In B, attacks and interactions dip 2 dB and contacts dip 3 dB. The shared warning loses 4 dB to make room for the specific tell.
- `sfx_mixer.gd` tracks cooldowns by cue and active voices by group. The shared defeat budget can permit four overlapping sounds even with per-cue cooldowns. In both scripted swarms A plays 81 of 90 requests. B uses one voice with a 320 ms group gap and a 7 dB cut, playing 23. Other enemy actions in these scenes drop 5 dB. Real results depend on room density, distance, attack speed and player settings.
- Both altar proposals retain the authored animation peaks. The door files are exact copies on A only. `shop_sell` has a definition but no direct event reference in the audited source.
- New mono effects use layered edits from original OpenAI Sound recordings. Music and ambience are stereo loops with crossfades. The proposed score loops are shorter than the shipped tracks. Existing asset credits are in `assets/audio/manifest.json` and `scripts/audio/foley/README.md`.

## Local rebuild

Use Python 3.12 with NumPy 2.3.5, SciPy 1.18.1 and imageio-ffmpeg 0.8.2. Run from the repository root with the private session recordings and an empty destination outside the checkout.

```powershell
python scripts/audio/review/build.py <recording-folder> <empty-review-folder>
```

The recording folder needs one stereo WAV in each of `steel`, `arc`, `foley`, `mass`, `omen`, `wild`, `ritual`, `edge`, `bow`, `chain`, `crush`, `coil`, `flame` and `liquid`, plus `bed_<biome>` and `score_<key>` for each entry in tracks.json. The cuts in build.py are specific to those 32 recordings. A new performance will need new cuts. The generated library and session recordings stay outside Git. A checkout alone cannot reproduce those recordings.

The build checks unique masters, levels, protected exclusions, altar peaks, original WAV hashes, catalog coverage and MP3 decode lengths. The review files use 44.1 kHz PCM16 WAV and MP3 listening copies. Keep the lossless masters for later integration. Approval, final mix tuning, engine playback and export checks remain separate steps.
