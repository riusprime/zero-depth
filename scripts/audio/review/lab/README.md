# Sound Direction Lab

Open the generated index.html locally in Edge or Chrome. Switch between 0 (shipped cues), 1 (Precision), 2 (Weight) and 3 (Space) at the same point in a 12-second mock fight. Set a starting direction, then override any cue, change its bass, brightness or gain and audition the result in context. The Rethink checkbox marks a cue for another design pass. Export picks saves the full direction as JSON. The lab has its own local storage key, independent of Sound Room. The two Rius tower recordings are outside this experiment.

The three references are listening prompts. Compare light and heavy attacks in the [Hades II showcase](https://www.youtube.com/watch?v=-4KwXB9tm_4&t=21s), the crowd in [Diablo IV](https://www.youtube.com/watch?v=0S0JkyPCNB8&t=94s) and warning gaps in [Hollow Knight](https://www.youtube.com/watch?v=rwZmf4u366o&t=1360s). Chapter metadata guides the links. No game audio was taken from the references. [Blizzard's audio diary](https://news.blizzard.com/en-us/article/23731236/diablo-iv-quarterly-updateoctober-2021) describes its approach to limiting simultaneous instances.

Each lane uses the same event list and crowd policy. Original means shipped source cues at matched levels, not the live Godot mix. Each quartet targets equal peak-window energy after frequency weighting over up to 130 ms. This reduces loudness bias without guaranteeing identical perceived loudness. Comparisons use mono 44.1 kHz PCM. The original Void glide remains in all three treatments. The quarter-second blade experiment and longer impact tails still need in-game timing and voice-limit tests. Switching changes the mix at the current position. Only the My mix lane reflects per-cue edits. The direct audio downloads are the untuned audition sources.

## Build and check

Base commit 0ba5a80499af5b84ae689fce2642774d7d8d141c. Use Python 3.12, NumPy 2.3.5, SciPy 1.18.1, imageio-ffmpeg 0.8.2 and Node 22 or later. Run from scripts/audio/review/lab.

```text
python render.py <session-recordings> <empty-destination-outside-repo>
node check.cjs <destination>
```

The renderer reads local Sound recordings, CC0 project Foley and existing Zero Depth sources. The session folder needs the original WAV in each subdirectory named lab_cut, lab_strike, lab_bolt, lab_gravity, lab_beam, lab_detonate, lab_evade, lab_coffer, lab_tell, lab_quake, edge, ritual, mass, arc and foley. The cuts depend on these particular performances. Keep all recordings and renders outside Git. The portable package also includes four optional offline fight previews rendered from the default scene data. The lab itself does not depend on them.

The build checks master levels, uniqueness and decoded MP3 lengths. The Node test exercises scene generation, audio coverage, tuning and session serialization. Browser output, live game spatialization, controller latency and in-engine crowd behavior need a listening pass. This tool changes no game state or settings.
