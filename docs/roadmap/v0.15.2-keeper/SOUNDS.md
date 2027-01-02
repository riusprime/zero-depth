# Keeper combat sound review

The review covers 332 individual WAVs in 139 cue families. Generator v18 revises 177 recordings in 75 families from `44a990d88` and adds 23 recordings in 15 new families. Every previously shipped cue keeps its filename, take count and duration. The two owner recordings stay separate from the 659 generator outputs.

Armor hits now use a short shell impact and leather. Shield Bash and the Warden's crush have a lower, rougher attack. A block stops abruptly and rebounds after 58 ms, with 1.5 dB more playback gain. A damaging hit has a longer thud and breath. Enemy warnings and releases use cloth, wings, stone and wood in place of ringing hardware. Void Bloom retains its three-note chord an octave lower.

The Void projectile combines launch and hum in one take. The new launch keeps a downward scrape over the original bass curve and drops the high harmonic stack. Contact keeps the short low impact and adds a soft downward brush.

## What happens on a killing blow

One lethal shot can play both a contact sound and a defeat sound. For example, the Shield Bearer played its new armor impact followed by the old metal latch and plate. That second sound was also present on critical hits. The second pass covered all three takes of every enemy defeat. Thirty-three families changed. The new elites each get three takes of their own, in place of the generic crush sound.

The Warden lands on a low wooden thud with rubble. The Shield Bearer drops its shield with a short padded impact and breath. The Conduit loses its charge in a burst of air. The Void Bloom folds shut with a wing flutter. Splinters, stone, ice and cloth keep enemies distinct. The Mender's healing melody, reward chimes and dedicated boss cues keep their original recordings.

## Tells to listen for

| Attack | What you hear | Checkpoint |
| --- | --- | --- |
| Broken Crown | A rising breath and three taps, a crack as the pieces leave, an intake of breath on the turn and a low impact on recall | 13 |
| Breaker slam | A rising growl, then a low ground impact with loose debris | 14, after getting close |
| Breaker charge | A heavy foot plant and an intake of breath before the rush | 14, at the starting distance |
| Iron Duelist | Two steps a quarter second apart, then the shield comes up | 15 |
| Rampart | A scrape and foot stamp for each of the two lanes | 16 |
| Standard Bearer | Unfurling cloth before a plant, a broad sweep when alone | 17 |
| Harpooner | The line draws taut, then the hook shoots out and the line uncoils | 18 |

The shoulder has its own caption. The Standard Bearer and Harpooner no longer announce a Breaker slam or the twins' chain. Caption text is available in English and Spanish. The four new elites, including the Duelist's cloth snap and the second Rampart lane, use the same local distance rules as the other enemies.

In the installed fourth preview, the normal English player and the Safe Spanish player gave the same timing on checkpoints 13–18. The check compared the game’s visible captions with the mixer’s actual cue starts. Times below are simulation ticks on those saves, at 60 ticks per second.

| Checkpoint | Cue starts | Caption starts |
| --- | --- | --- |
| 13 | Gap 3,859 · scatter 3,931 · turn 3,991 · return 4,039 | 3,859 and 3,991 |
| 14 | Shoulder 45 | 45 |
| 15 | Brace 72 · sweep 156 | 72 |
| 16 | First stamp 45 · second stamp 124 | 45 |
| 17 | Banner 45 | 45 |
| 18 | Draw 45 · hook 105 | 45 and 105 |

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
| Warden defeat | −21.80 → −21.85 | −38.40 → −42.72 |
| Shield Bearer defeat | −26.58 → −22.77 | −30.22 → −40.24 |
| Breaker defeat | −23.83 → −20.65 | −32.84 → −38.13 |
| Conduit defeat | −33.08 → −22.43 | −18.33 → −33.97 |
| Void Bloom defeat | −32.91 → −21.89 | −24.59 → −29.44 |
| Fault Regent defeat | −28.82 → −19.14 | −21.38 → −38.62 |
| Breaker slam | −18.64 → −18.06 | −34.80 → −42.92 |

Across the 99 revised defeat takes, median low-band energy went from −28.35 to −22.77 dBFS and high-band energy from −25.69 to −32.06 dBFS. These measurements help spot a bright outlier. I also listened to the individual recordings, including the quietest alternate hits. The review script checks for ringing source recordings in attack and defeat recipes and verifies the 40 ms level limit and three distinct takes of equal duration in each of the 62 defeat families.

## Heard at the listener

A private Windows check sent real heal events through `AudioDirector` and the 3D voice pool. A 44.1 kHz stereo tap captured the SFX bus in Godot 4.8 with the dummy output driver. Pitch used the same seed for each repeat. Sources were on the centerline of the listener. The continuous proximity growls were still playing, routed to a separate bus during the check. The initial combined capture included those growls even when a heal was correctly refused.

For each one-shot, the measured amplitude is the square root of the sum of squared samples across both channels, divided by the equivalent amplitude at 10 m. This gives the same answer when one take has an extra silent mixer block. No samples were discarded.

| Source | Separation | Intended gain | Recorded amplitude |
| --- | ---: | ---: | ---: |
| Mender in the same room | 3 m | 100% | 100% |
| Mender in the same room | 10 m | 100% | 100% |
| Mender in the same room | 15 m | 75% | 75.016% |
| Mender in the same room | 20 m | 50% | 50.023% |
| Mender in the same room | 25 m | 25% | 25.019% |
| Mender in the same room | 30 m | 0% | 0% |
| Mender across a wall | 3 m | 0% | 0% |
| Boss warning | 10 m and 40 m | 100% | 100% at both positions |
| Same warning as an ordinary source | 40 m | 0% | 0% |

Use **How far does it carry?** in the local guide for the ten captured intervals. The 12-second file adds silence between samples and converts the stereo floats to 16-bit PCM without changing playback gain. The private probe and raw recordings live in `measured_mix2.gd` and `soundMeter2/` under the QA folder. The committed tests in `tests/unit/presentation/test_sound_distance.gd` also exercise walking away and back mid-sound, entry and exit during healing, overlapping beams, boss exceptions and voice budgets.

## Does the landing cut through the music?

On the first platform the Keeper appeared at tick 173 of 240. The impact started on tick 173. I recorded the UI bus and the master bus together in preview 4. Each column compares 1,024 stereo frames at 44.1 kHz, about 23 ms. Levels are RMS in dBFS. The rise compares the first master block with the impact against the immediately preceding block.

| Arrival | Impact tick | UI at contact | Full mix before | Full mix at contact | Rise |
| --- | ---: | ---: | ---: | ---: | ---: |
| First platform | 173 | −13.49 | −27.93 | −15.78 | 12.15 dB |
| Belfry | 32 | −13.42 | −32.78 | −15.66 | 17.12 dB |
| Hanging Market | 32 | −13.42 | −28.57 | −15.23 | 13.34 dB |
| Restart | 173 | −13.42 | −31.45 | −16.15 | 15.30 dB |
| Restart with reduced motion | 6 | −13.42 | −30.82 | −15.30 | 15.52 dB |

All five impacts reached the master mix. Neither capture bus discarded samples. These measurements include the changing music and ambience. They describe the recorded game mix. They cannot establish loudness on the player’s speakers. The guide plays the complete first arrival twice, first from the UI bus and then from the master bus at 4.5 seconds, in stereo at the recorded gain. The 12 ms fades at cut edges avoid clicks. See `first-step-levels.mjs`, `packageWalk4/arrival-levels.json` and the raw stereo recordings under `packageWalk4/Shots` in the private QA folder.

## Reproduce

Use the project's audio generation environment with NumPy. Point the baseline at an unmodified checkout with its cue data.

```sh
python scripts/audio/generate_sfx.py --check
python scripts/audio/keeper_review.py --baseline ../previous/assets/audio --out ../review
```

As a control, reuse the current `assets/audio` as the baseline. All 332 selected takes should compare equal. The comparison checks the previous manifest for each take, including the 23 recordings first added here. The control reported zero differences. Rerunning against 0.15.2 produced the same CSV and three byte-identical samples after this check was added.

Read `combat.csv` for individual takes. Listen to `guard-comparison.wav` for blocks, repeated armor strikes, a critical hit at 1.13× pitch and +3.5 dB, a shield break and damage. Listen to `void-comparison.wav` for five overlapping shots with two contacts each. Listen to `defeats-comparison.wav` for the Warden, Shield Bearer, Breaker, Conduit, Bell Keeper, Echo Warden, Void Sentry, Void Bloom and Fault Regent in that order. Each comparison uses five seconds of the baseline followed by five seconds of Keeper, with one shared gain. These offline mixes include cue levels and fixed pitch changes. Spatial attenuation, bus processing and voice limits are outside this comparison.

## Motion studies

The two elite movies in the offline guide use the studio camera and the in-game sound mixer. I replayed the eight original input sequences through `AudioDirector`, excluding music, ambience and UI. Two captures produced the same 31 groups of sound events at the same ticks. The 51 state and hit records matched the original footage, including positions, targets and damage. Slates at both ends of each take set the audio boundaries. Each cut uses a 2.5 ms fade at the edges to avoid clicks.

The 543 Breaker frames and 994 prototype frames are the original H.264 video streams. Stream hashes matched after adding stereo audio at 48 kHz. Both files decoded successfully. The maximum difference between audio and video durations is under a millisecond. The two takes are intended for animation review. The live player checks cover the camera and interface used in a real run.

The [Broken Crown](CROWN.md) and Heart of the Abyss clips have their own captures with the boss, player and combat sounds. Music and ambience were off. The sixteen position, health and shot summaries matched the original footage. The 300-frame Crown and 420-frame Heart video streams stayed byte-identical after adding their five- and seven-second stereo tracks. The source recordings and sync checks are in `bossStudio1` and `bossTracks1` under the private QA folder.
