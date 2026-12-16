# Source recordings for sound bank 4

These edited sources are inputs for [sound_layers.py](../sound_layers.py). The shipped game plays rendered mixes. The .gdignore file keeps the raw library out of Godot imports. No downloads or additional decoders are required to rebuild the mixes.

## Sources and license

The 72 source clips in this directory come from packs released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

| Creator | Packs | Examples |
| --- | --- | --- |
| Kenney | [Impact Sounds](https://kenney.nl/assets/impact-sounds), [RPG Audio](https://kenney.nl/assets/rpg-audio) | Punches, mining impacts, cloth, leather, metal and coins |
| artisticdude | [RPG Sound Pack](https://opengameart.org/content/rpg-sound-pack), [Battle Sound Effects](https://opengameart.org/content/battle-sound-effects) | Creature voices, armor movement, swishes and glass |
| TinyWorlds | [Different Steps](https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud) | Gravel, stone, mud and leaves |

[sources.json](sources.json) maps each local stem to its original pack, publisher page, path in the [public mirror](https://github.com/Mcamento8/open-game-sfx-index) and SHA-256 of the original encoded download. Those hashes describe the originals before editing. The decoded clips were mixed down to mono, converted to 44.1 kHz, filtered below 38 Hz, trimmed, tapered and peak normalized to 16-bit PCM. The original owner-supplied boss door recordings are separate and have their own manifest entries.

## Mixing

The recipes combine contacts, movement, debris and short room reflections offline. Longer magical sounds sustain the spectrum of an object using overlapping, randomized grains. The generator tapers each one-shot after filtering to avoid a hard edge.

Thirteen rapid or repeated cues each have three prints. They use different source performances or layers with independent deterministic seeds. Their loudest 40 ms windows are matched within the peak ceiling. Change the corresponding takes count in the cue resource and the MULTI set together. The audio bank warms alternates alongside the main clip. Overrides suppress all alternates, and rejected plays do not advance the sequence.
