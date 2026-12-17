# Source recordings for sound bank 6

These edited sources are inputs for [sound_layers.py](../sound_layers.py). The shipped game plays rendered mixes. The .gdignore file keeps the raw library out of Godot imports. No downloads or additional decoders are required to rebuild the mixes.

## Sources and license

The 74 source clips in this directory are released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

| Creator | Packs | Examples |
| --- | --- | --- |
| Kenney | [Impact Sounds](https://kenney.nl/assets/impact-sounds), [RPG Audio](https://kenney.nl/assets/rpg-audio) | Punches, mining impacts, cloth, leather, metal and coins |
| artisticdude | [RPG Sound Pack](https://opengameart.org/content/rpg-sound-pack), [Battle Sound Effects](https://opengameart.org/content/battle-sound-effects) | Creature voices, armor movement, swishes and glass |
| TinyWorlds | [Different Steps](https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud) | Gravel, stone, mud and leaves |
| spookymodem | [Magic Missiles.wav](https://freesound.org/people/spookymodem/sounds/249817/) | Three different projectile passes |
| Assetsmith | [Soft Magic Spell Cast Whoosh](https://freesound.org/people/Assetsmith/sounds/876167/) | Air and resonance on Orb casts and hits |

[sources.json](sources.json) maps each local stem to its original pack, publisher page, path in the [public mirror](https://github.com/Mcamento8/open-game-sfx-index) and SHA-256 of the original encoded download. For the two Freesound clips the original field links directly to the public Ogg preview used. Those hashes describe the encoded downloads before editing. The decoded clips were mixed down to mono, converted to 44.1 kHz, filtered below 38 Hz, trimmed, tapered and peak normalized to 16-bit PCM. The two Freesound excerpts use a 130 Hz roll-off and 20 ms tapers. Magic Missiles uses 0.39 to 1.98 seconds and Soft Magic Spell Cast uses 0.025 to 0.92 seconds. The original owner-supplied boss door recordings are separate and have their own manifest entries.

## Mixing

The recipes combine contacts, movement, debris and short room reflections offline. Longer magical sounds sustain the spectrum of an object using overlapping, randomized grains. The generator tapers each one-shot after filtering to avoid a hard edge.

The bank gives 80 cues at least three takes each. New windups distinguish a charge, a needle shot, heavy armour, a spell and a general attack. The creaking hinge is retired from the mix. Long close-enemy sounds use a loop of two overlapping breaths.

[form_sounds.py](../form_sounds.py) prints the nine equipped gun forms and the Blade. Each shot layers recorded textures, damped resonances and moving noise into one file. The mix keeps material hits for armour, stone and ice. Other targets use the attack's contact under the same shared limit. The Lance's draw is a seamless loop whose gain and pitch follow the charge. The Laser plays its discharge when the shot fires and a quieter loop while held.

Orbs keep their three opening takes. When a cast or contact follows the same cue within 260 ms, the bank draws from a separate set of five softer casts or three quieter contacts. The generator mixes the air, glass and pitched tail offline and rolls off the highs on repeats. During continuous fire the mixer gradually lowers each cue by another 3 dB over the first second. A gap of 260 ms restores the opening take and resets this fade. Keep `ORB_REPEATS` in sync with `repeat_takes` in the cue resource. The total `takes` includes both sets.

The generator caps the loudest 40 ms of each alternate. Keep the resource's take count and the MULTI set in sync. The audio bank warms alternates alongside the main clip and shuffles them without an immediate repeat. Overrides suppress all alternates. Rejected plays do not advance the sequence.
