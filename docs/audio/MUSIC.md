# Zero Depth score

The game ships thirteen stereo Vorbis loops in `assets/audio/music` (19 minutes 10 seconds, 15.65 MB). The nine environmental loops play through Ambience. Options → Audio → Music changes just the score. It defaults to 65%.

| Location | File | Length | Arrangement |
| --- | --- | --- | --- |
| Menu and hub | menu.ogg | 1:41 | Soft upright piano, harp and bowed strings |
| Ruins | ruins.ogg | 1:47 | Flute over broken harp chords |
| Night Rocks | night_rocks.ogg | 1:53 | Low clarinet, horn, piano and long reflections |
| Red Canyon | red_canyon.ogg | 1:47 | Cello, plucked strings and a five-beat drum pulse |
| Frozen Shore | frozen_shore.ogg | 1:30 | High strings and widely spaced piano notes |
| Starfall | starfall.ogg | 1:33 | Harp melody over rolling piano triplets |
| Ruins and Red Canyon bosses | iron.ogg | 1:16 | 152 BPM in 4/4, double drum strikes, chains and low brass |
| Night Rocks and Frozen Shore bosses | tempest.ogg | 1:21 | 166 BPM in 7/8, staggered timpani and descending tremolo strings |
| Starfall bosses | eclipse.ogg | 1:17 | 150 BPM in 6/8, falling clarinet and string lines against rapid drums |
| Heart of the Abyss | heart.ogg | 1:12 | Low strings, stopped pipes, choir, a bronze figure and a D pedal |
| Heart after the first rupture | heart_orbit.ogg | 1:12 | Plucked 3 + 3 + 2 figure and uneven drum strokes |
| Heart after the second rupture | heart_unbound.ogg | 1:12 | High wire tremolo, choral responses and a second pulse |
| Final encounter | final.ogg | 1:29 | 172 BPM in 4/4, split brass calls, low string runs and drum rolls |

The battle charts use quarter-note BPM throughout. Each has a sustained low note under shifting dissonances. The Heart changes arrangement at each rupture. The other battle tracks follow the written score independently of boss health.

## Playback

`src/presentation/audio/music_director.gd` runs under AudioDirector. A separate AudioStreamBank loads the region and its battle music on background threads. At most two players run. The old player carries the music through loading covers and slow reads. A same-region floor change preserves the current player.

A successful boss door press fades every playing music track to silence in 180 ms. The score stays off until room entry, including when a run loads with the door already open. While the hero waits, ambience drops by 18 dB and world sounds by 4.5 dB. The opening and impact play across both speakers through BossDoor on the Effects slider. Their separate EQ and limiter leave the same recordings on timed and rune doors unchanged. The boom still starts 18 ticks before the slab lands.

The boss theme fades in over 0.95 seconds when the player enters the arena. Exploration returns over 2.4 seconds from the position saved when its fade ended. Both Wardens must fall before the music changes. The final theme continues through shatters until victory. Pausing softens the score by 7 dB. A boss warning reduces it by up to 3.6 dB.

## Orbital Lament

The Heart's three arrangements share 24 measures at 80 BPM in 4/4. The theme starts in D minor. The suspended dominant and flat second return at each loop. The music director starts the next arrangement at the previous deck’s playhead. It uses a linear crossfade while both decks share the same foundation. Traversal lowers the score by another 6 dB so the gold motif and final three seconds of warnings stand out. The score fades to silence for the collapse and returns to the regional theme after the gift.

The beam charge, heartbeat and pull are held effect voices with independent release conditions. A dash raises the pitch of the next gold chime, regardless of which obelisk you choose. Continuing a run restores the counts of broken and swallowed crystals independently. The [encounter sound bank](README.md) includes English and Spanish captions.

The arrangements use the local stage recordings listed in [the recording ledger](../../scripts/audio/foley/encounter_sources.json), synthesized instruments and a circular stereo reverb. Rebuild them with NumPy and FFmpeg with libvorbis. The check compares the decoded audio, including the loop boundary.

```sh
python scripts/audio/heart_score.py
python scripts/audio/heart_score.py --check
```

## Rebuilding the original ten tracks

Run from the project root. Godot only needs the Ogg files and import metadata. The offline render uses Python, NumPy, SciPy, SoundFile with Vorbis encoding, and curl. The first render used Python 3.14, NumPy 2.5.4, SciPy 1.18.1 and SoundFile 0.14.0.

```sh
python scripts/audio/fetch_score.py
python scripts/audio/render_score.py
```

Pass track names to rerender selected pieces, for example `python scripts/audio/render_score.py menu final`. The renderer contains the chord charts, melodies, voicings, timing, dynamics, room reflections and mix. It folds releases and reverb across each boundary, then decodes each export to check sample count, peak and the transition between the last and first samples. Godot enables looping when it assigns the stream to a player.

The original ten compositions use recordings from [Versilian Studios Chamber Orchestra 2 Community Edition](https://versilian-studios.com/vsco-community/), released under [CC0 1.0](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e). The fetch script checks 165 recordings against the Git blob hashes in `scripts/audio/score_sources.json`. The local cache in `build/score` is excluded from version control.
