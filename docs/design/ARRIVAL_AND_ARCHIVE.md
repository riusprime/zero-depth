# The doorstep and the Rune Archive

## The first room

Three cuts beneath the arrival altar show how to move, dash and use the equipped weapon. These are the three marks the mason describes in the first ledger entry. They appear on the opening floor of each run, including a return to a saved first floor. A later loop starts without them.

The floor shader takes a depth mask from `GroundControls`. It keeps each biome’s ground texture and shades the inside edges of the cuts. The mask changes with active input, bindings and language. The cuts have no collision. The **Show hints** setting controls their visibility.

## A perfect Vent

On the first opportunity to prevent a stall with a perfect Vent, play pauses at the start of the refund window. The meter lights up. The player uses their bound Vent control. The ordinary combat event clears heat, restores the dash and plays the original chime. Only a successful refund finishes the lesson. **Reset hints** makes it available again.

The warning on the meter remains useful after the lesson. Reduced motion keeps it steady. A build that replaces the stall with Meltdown skips this warning.

## What survives a run

The mason carved sounds into stone so that a lost street could be found again. The opening marks, the three knocks and the final discovery at the altar belong to the same story.

- A death or victory reveals one of ten ledger entries in order on the recap. The player can restart immediately. **Rune Archive → Lore** keeps the recovered entries.
- Each of the sixteen distinct secrets lights a rune in the hall. Twelve still open the north gate to the Keystone.
- After taking the Keystone, press Interact three times at the empty pedestal. Each knock lights a mark. Leaving clears an unfinished sequence. The last knock earns the Aligned Key and a reply in the Runic Stone’s alphabet. While the key is missing the awakened stone also offers a clue. These messages leave the stone’s ten original challenges intact.
- Lighting all sixteen awards **The City Remembers** and brings **Little Echo** home. The little spirit wears a red scarf and a rounded hood in the hero’s robe colors. Little Echo floats alongside the hero and has no combat effect. **Rune Archive → Collectibles** holds the closing line and the option to hide or show the companion.
- A returning collector with all sixteen gets the same reward. Reading the entire ledger is optional.

The ledger sequence lives in `CodexStore.LEDGER`. English and Spanish copy lives in `locale/strings.csv`, including the closing line under `ARCHIVE_ECHO_LINE`.
