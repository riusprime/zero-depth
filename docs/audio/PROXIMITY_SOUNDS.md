# Looping sounds: proximity and held (placeholders)

Looping sounds play on their own voices as the hero comes near their source. Loudness follows `(1 - d / range)^2`
within each cue's range. At most five sound at once. The timed door guide takes precedence, then the nearest
sources play, up to two of a kind.
The files below are synthesised placeholders (`scripts/audio/generate_sfx.py`). To replace one, drop a `.wav` or
`.ogg` of the same name in `res://assets/audio/override/` (or `user://audio_override/`); it is looped over its whole
length, so make it seamless, mono, and about 2 s. Level is set per cue in `data/audio/cues/<id>.tres` (`volume_db`,
`max_dist`).

| Cue | Source | Placeholder file | Wanted |
|---|---|---|---|
| `prox_item` | an item on the ground | `assets/audio/sfx/prox_item.wav` | a soft glimmer, small chimes |
| `prox_chest` | a chest, altar or legendary reward | `assets/audio/sfx/prox_chest.wav` | a low, warm hum |
| `prox_crack` | the cracked wall, until it breaks | `assets/audio/sfx/prox_crack.wav` | a stone rumble, a slow grind |
| `prox_enemy` | a living enemy | `assets/audio/sfx/prox_enemy.wav` | a low growl |
| `prox_timed_door` | the two-switch door, until the hero enters or the timer runs out | `assets/audio/sfx/prox_timed_door.wav` | a high pair of pulses at the doorway, within range of both switches |

## Held loops

Not heard by distance: one voice that plays while a state holds.

| Cue | Source | Placeholder file | Wanted |
|---|---|---|---|
| `heat_hiss` | the hero's heat above 90 % (stops at overheat and at a vent) | `assets/audio/sfx/heat_hiss.wav` | a soft, airy steam hiss; quiet under the mix. The game raises its volume (14 dB range) and pitch (0.85 to 1.35) from 90 % to 100 % heat |
