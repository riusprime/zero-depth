# Keeper combat sound review

Audited 128 takes across 59 cue families against 44a990d88. Generator v16 changes 69 WAVs in 33 families. Durations, take counts and file names stay fixed.

Armor hits now use a short shell impact and leather. Shield Bash and the Warden's crush have a lower, rougher attack. A block stops abruptly and rebounds after 58 ms, with 1.5 dB more playback gain. A damaging hit has a longer thud and breath. Enemy warnings and releases use cloth, wings, stone and wood in place of ringing hardware. Void Bloom retains its three-note chord an octave lower.

The Void projectile combines launch and hum in one take. The new launch keeps a downward scrape over the original bass curve and drops the high harmonic stack. Contact keeps the short low impact and adds a soft downward brush.

## Measurements

Median band RMS across each cue's takes, in dBFS, before playback gain. Each FFT covers the entire mono WAV, including silence. A high-band value includes noisy transients as well as tonal ringing.

| Cue | 45–350 Hz before → after | 1.8–6 kHz before → after |
| --- | ---: | ---: |
| Armor hit | −20.66 → −16.70 | −23.62 → −39.12 |
| Guard windup | −23.07 → −19.70 | −22.81 → −29.88 |
| Shield Bash | −19.96 → −19.72 | −26.93 → −41.68 |
| Crush | −20.10 → −22.02 | −34.87 → −42.20 |
| Guard block | −18.30 → −17.66 | −35.19 → −34.99 |
| Damage taken | −18.25 → −19.02 | −29.40 → −35.89 |
| Void launch and hum | −17.07 → −17.00 | −32.26 → −105.10 |
| Void impact | −17.22 → −17.13 | −92.31 → −91.69 |

## Reproduce

Use the project's audio generation environment with NumPy. Point the baseline at an unmodified checkout with its cue data.

```sh
python scripts/audio/generate_sfx.py --check
python scripts/audio/keeper_review.py --baseline ../previous/assets/audio --out ../review
```

Read `combat.csv` for individual takes. Listen to `guard-comparison.wav` for blocks, repeated armor strikes, a critical hit at 1.13× pitch and +3.5 dB, a shield break and damage. Listen to `void-comparison.wav` for five overlapping shots with two contacts each. Each pair uses five seconds of the baseline followed by five seconds of Keeper, with one shared gain. These offline mixes include cue levels and fixed pitch changes. Spatial attenuation, bus processing and voice limits are outside this comparison.
