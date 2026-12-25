# Zero Depth · Sound Direction Lab, round 2

Open index.html in Edge or Chrome with bank.js, session.js, session.css and Audio alongside it. The optional Scenes folder contains ready-to-play WAV and MP3 comparisons with music and restrained enemies.

## Listen

1. Open Boss & bomb. Switch from Round 1 to Double + deep. Listen for the blast at 1.58 seconds, the warning at 3.55 seconds and the slam at 4.47 seconds. Another warning and slam follow. Compare the three brass calls on the warning row. Try Swarm to stress the mix.
2. On Magic and Interactions, compare Shipped, A and C. The first cue in each scene is a familiar anchor from the saved mix. No new direction is assumed for these eight sounds.
3. Precision compares the six A choices against gentle edits. The blade swing remains 5 dB below its untrimmed level. The original laser stays fixed.

Adopt this scene selects a whole set. Pick changes one cue. Remake flags a cue for another pass. Click a selected choice again to clear it. My picks previews unresolved boss decisions with double brass and deep impacts, unresolved precision choices with polish, and unresolved magic or interaction choices with shipped sounds. Unresolved decisions export as open. Each scene uses fixed supporting sounds, so changing one scene does not change the comparison in another.

Export feedback saves a round 2 JSON file. The previous lab export was used at build time. Its text notes and the original review are not included. Round 2 does not modify the game, live mixer, earlier labs, door recordings or saved choices.

## Source and verification

The listening sessions are scripted and mono. The default mix uses controlled gain rather than the live engine's bus levels, variation or spatial audio. The redesign combines edited OpenAI Sound recordings, CC0 project Foley, procedural bass harmonics, reflections and material from the first lab. Originals for new studies are level-adjusted. Downloads are before playback trims. The extra tails still need testing against Godot voice limits.

Base 0ba5a804. The build uses the same Python packages as the first lab. Provide the original local session recordings, the rendered first lab folder, its direction export and an empty destination outside the repository. No recordings or user exports are kept in Git.

```text
python build.py <session-recordings> <first-lab> <direction-json> <empty-folder>
node check.cjs <rendered-folder>
```

The source folder needs one session WAV per recording in ii_clarion, ii_horns, ii_hunt, ii_pressure, ii_foundation, ii_ice, ii_field, ii_surge, ii_shards, ii_trade, ii_spring, lab_strike, lab_evade, mass, ritual, steel and liquid. These edits are performance-specific. The check targets the round 1 direction used here. It validates files, scene generation, profile choices and serialization. Optional standalone previews are generated from the default scene arrays. The browser does not need them.
