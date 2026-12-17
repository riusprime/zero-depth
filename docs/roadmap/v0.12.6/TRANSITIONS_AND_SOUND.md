# Floor transitions, summons and sound

## What the probes showed

Windows, Godot 4.7.2, isolated user profile. The numbers below are CPU timings in a headless debug run. Each row is the longest observed frame in the named sequence, measured in milliseconds. Use these to identify spikes. They cannot establish a rendered frame rate. The [world sync measurements](VIEW_SYNC.md) cover sustained gameplay.

| Sequence | Before | Staged warm-up | Shared meshes and textures |
|---|---:|---:|---:|
| Cold new run | 2668.6 | 961.9 | 979.2 |
| Gate to floor two | 349.2 | 110.1 | 67.5 |
| Continue | 339.9 | 116.1 | 59.6 |
| Deep | unavailable | 117.8 | 86.6 |
| Ascension | 300.9 | 124.2 | 121.0 |
| Restart | 298.7 | 116.7 | 59.4 |
| Loop | 334.6 | 119.0 | 56.1 |

Run `godot --headless --path . -s scripts/checks/load_probe.gd -- --idle=1000`. The gate and Continue reached the same floor hash in all three runs. The old probe failed to earn the Deep gate. The updated probe takes it, so subsequent scenarios in the first column are indicative only. Both updated runs followed identical floor hashes. The final gate spent 4.48 s under cover versus 5.16 s originally. The cold run spent 29.02 s versus 28.31 s originally. The first run still has large synchronous asset work. Headless measurements skip the normal rendered menu warm-up.

The old gate spent about 9 ms detaching the scene, with much larger spikes in effect setup and shader preparation. The transition now shares a frame budget between freeing the detached tree and building its replacement. It splits devices, effect pools, shader proxies, crater generation and the final arena into smaller jobs. Keep the shared sheets and immutable slot geometry alive across floors. This trades some retained memory for less repeated work. HUD setup and single large effects remain potential hitches. The covered view becomes visible a frame before control returns. The five portal treatments retain the reduced-motion fade.

### Summoning a boss

The simulation removes threats and emits one dissolve per enemy in the same tick. The view hides batched bodies immediately, then frees their hierarchies nearest first, with a limit of 12 per frame and a target of 850 microseconds. The two MultiMeshes animate the gold rings and motes with a shared clock. A larger wave uploads in up to ten batches.

| Enemies | Extra nodes before / after | Dissolve CPU before / after, ms | Worst frame before / after, ms |
|---:|---:|---:|---:|
| 60 | 660 / 0 | 16.63 / 0.41 | 21.62 / 1.97 |
| 160 | 1760 / 0 | 46.34 / 1.13 | 57.80 / 3.76 |

The isolated probe used mixed Swarmers, Chargers and Needles, native batching, four settling frames and 90 frames of cleanup. Both runs ended with zero retained enemy slots. The 160-enemy simulation step itself cost about 1 ms. The probe excludes the cost of spawning a specific boss and its first rendered shader draws.

The Hollow Arena now uses the existing Starfall parallax art, textured islands, continuous stone terraces, supported overlapping stair flights and a raised threshold. Collision, camera bounds, approach triggers and wall occlusion still use the original layout.

## Sound bank v3

This section records the earlier design. [Sound bank 4](../../audio/README.md) replaced these recipes with layered recordings and alternate takes.

The generator and [offline layers](../../../scripts/audio/sound_layers.py) produce original mono 44.1 kHz PCM. There are 173 manifest entries, including 34 new sounds and 127 updated ones. The five ambience beds, four proximity loops, heat hiss and both owner-supplied boss door recordings are unchanged. Existing overrides still win.

The attack profiles use separate pitch curves, transient spacing and tails. A Seekers volley lasts 129 ms. Wisps last 114 ms. Scatter gets a separate cue from Scatter Blast. A sustained beam uses a periodic one-second loop. Impacts distinguish armor, stone, ice and unarmored targets. The cracked wall sounds different before it breaks. The Stone Thrower and Rock Lurker have distinct sounds. The Colossus, Prism and Nemesis each have their own telegraph and English and Spanish captions.

Mixed crowds share limits of two simultaneous contacts, four enemy deaths and three regular windups. The hero damage cue and boss warnings have independent budgets. Several variants deliberately share a base death cue. See [the lookup table](../../../src/presentation/audio/combat_cues.gd) for the routes.

The sound references were Kenney's CC0 [Impact Sounds](https://kenney.nl/assets/impact-sounds), [RPG Audio](https://kenney.nl/assets/rpg-audio) and [Sci-fi Sounds](https://kenney.nl/assets/sci-fi-sounds), accessed through the [public sound index](https://github.com/Mcamento8/open-game-sfx-index). Measurements on 32 reference clips guided timing and timbre. For example, the mining impact concentrated energy around 89 Hz with 95% of the energy delivered by 119 ms. Light metal peaked around 2.3–2.6 kHz. No reference waveform is included in the game or required for regeneration.

Run `python scripts/audio/generate_sfx.py --check` with NumPy to compare regenerated PCM and the manifest. The content suite checks hashes, duration, imports, sound routes and bilingual captions. Check sound balance in a live run as well. A dry cue reel omits spatial attenuation, ducking and simultaneous gameplay.

## Verification and limits

The final combined headless run passed 102 tests, covering the view queue, combat visuals, summons, breakables, audio routing, portal transition and architecture. The final arena and its complete approach also passed their dedicated tests. Regenerating the bank with the check flag reported zero differences.

In a 960 by 540 Vulkan window on an RTX 3060, the desktop cursor interfered with the synthetic mouse probe. The test driver now uses the viewport and window sizes on desktop and keeps the original headless measurement. All three rendered tests passed after that correction. They covered a new run, the boss room and gate into floor two, menu and blade cues, and the boss warning caption. The animated cover advanced each observed frame. The first run took 19.07 s and the gate 5.98 s under cover. Frame lengths can still vary. The rendered test used fixed steps and muted audio, so it checks events and captions without judging the perceived mix.

An earlier headless audio run and the last headless loading probe logged a null texture in the dummy renderer while building or drawing HUD elements. The full audio rerun, combined headless suite and rendered checks did not reproduce it. Godot also logged outstanding objects, texture handles and resources at process exit. These issues remain open. No full CI run or release performance comparison was performed.

Local review files live under `build/perf126` in the playable checkout. Open `Playtest.html` to compare camera views and play the sound reel. The preview uses a wider camera for the overview and extends the far clip for the revised overview. Gameplay camera settings are unchanged. The local timing logs are `loadBase7.log`, `loadFinal7.log`, `loadCache7.log`, `bossBase7.log`, `bossAfter7.log` and `real12.log`.
