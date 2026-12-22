# The Trials spell illustrations

The built-in imagegen tool generated three transparent PNGs from the prompts below. The project keeps the original pixels and alpha channel intact.

| Painting set | Size | Slot count |
| --- | --- | --- |
| [Spells](../../assets/ui/card_icons/icon_trial_spells.png) | 1,268 × 1,241 | 25 |
| [First mutations](../../assets/ui/card_icons/icon_trial_first.png) | 1,254 × 1,254 | 25 |
| [Second mutations](../../assets/ui/card_icons/icon_trial_second.png) | 1,263 × 1,246 | 25 |

## Reading the sheet

| School | First | Second | Third | Fourth | Fifth |
| --- | --- | --- | --- | --- | --- |
| Fire | Fireball | Meteor | Burning Ground | Cinder Wheel | Furnace Wall |
| Ice | Frost Nova | Ice Lances | Blizzard | Hail Volley | Glacier Gate |
| Lightning | Sky Strike | Static Field | Ball Lightning | Arc Lash | Thunderstep |
| Venom | Venom Orb | Toxic Cloud | Spitter Vine | Acid Fan | Blight Bloom |
| Bleed | Blood Thorns | Hemorrhage | Leech | Crescent Blades | Red Thread |

[The reward view](../../src/app/the_trials/rewards/trial_reward_text.gd) reads the textures through the campaign's AstralCardArt loader. It caches one Godot AtlasTexture per illustration. The row and column boundaries follow the transparent gutters and the margins place each painting on a square canvas. Each mutation occupies the same cell as its parent spell on the corresponding sheet. The five school selectors use paintings from the same sheet. Mutation cards retain their constellation frame and the Crown shop pairs each mutation with its spell.

If the sheet changes, inspect its transparent gutters before updating the row and column boundaries in the reward view. Check the names and pictures together in the English and Spanish drafts, shop and pause menu. After all five spells are equipped, the third card shows the illustration for the spell gaining a rank.

## Spell prompt

```text
Use case: stylized-concept
Asset type: one square transparent 5-by-5 sprite atlas for a fantasy roguelike's spell cards in an astral stone arena.
Create exactly 25 separate masterfully hand-painted, faceted, dimensional spell emblems, one centered in each equal square of an invisible 5 column by 5 row grid. Framing is critical. Imaginary centers at x and y 10%, 30%, 50%, 70%, 90%. Fit each painting entirely in the central 74% of its cell, generous transparent padding between all emblems, including the outer rows. Each emblem has a bold unique chunky silhouette readable at 72 pixels. Graphic game-quality jewel-like low-poly brush facets, dark obsidian edges, luminous highlights, bright magical cores and clear material texture, dramatic same lighting from upper left. Colored magic is the subject itself, built out of solid shape and light. Sparse attached sparks or shards only. No glows spreading into adjacent cells.
Each row has a single school color. Exact row contents from left to right:
Row 1 orange, gold, searing fire. Flaming fireball with short curling tail; falling cracked meteor of charcoal rock and orange lava; burning ember ground on a small cracked rock; three burning cinders orbiting a central jewel; tall wall of rising flames in an arc.
Row 2 cyan, icy blue, translucent ice. A spiked snowflake exploding outward; three long sharp ice crystal spears; a miniature snowy blizzard vortex; a tight volley of angular blue hail shards; a jagged glacial ridge of three thick upright ice crystals.
Row 3 electric indigo-blue with white lightning. Single vertical lightning strike hitting shattered stone; storm field of electric sparks over a small floating stone; brilliant orb of ball lightning; jagged whip of lightning jumping across three gems; a swift winged metal boot with an electric trail.
Row 4 acid green, turquoise, glowing venom. Glossy green poison orb with a droplet; billowing compact toxic cloud; curling spitter vine with an open plant mouth; fan-shaped spray of acid droplets; a sinister blooming poison flower.
Row 5 dark crimson and ruby red bleed magic. Twisting thorn bramble; three deep claw cuts through a small jagged dark rock; blood-red draining droplet drawn between two fangs; two sharp crimson returning sickle blades; a single taut red filament connecting two sharp blood crystals.
Background truly transparent alpha. No backdrop, checkerboard, card frames, gridlines, tiles, borders, medals, labels, symbols, typography or watermark. Exactly five rows with five distinct, evenly spaced icons per row.
```

## First mutation prompt

```text
Use case: stylized-concept
Asset type: one square transparent 5-by-5 sprite atlas for a fantasy roguelike's spell cards in an astral stone arena.
Create exactly 25 separate masterfully hand-painted, faceted, dimensional spell emblems, one centered in each equal square of an invisible 5 column by 5 row grid. Framing is critical. Imaginary centers at x and y 10%, 30%, 50%, 70%, 90%. Fit each painting entirely in the central 74% of its cell, generous transparent padding between all emblems, including the outer rows. Each emblem has a bold unique chunky silhouette readable at 72 pixels. Graphic game-quality jewel-like low-poly brush facets, dark obsidian edges, luminous highlights, bright magical cores and clear material texture, dramatic same lighting from upper left. Colored magic is the subject itself, built out of solid shape and light. Sparse attached sparks or shards only. No glows spreading into adjacent cells.
Each row has a single school color. Exact row contents from left to right:
Row 1 orange, gold, searing fire. Three fireballs bursting apart from a forked tail; a cracked meteor pulling burning embers into a vortex; a flaming bootprint trailing sparks; a blacksmith’s carved bellows blowing flames; a fiery claw-shaped prison of curved spikes.
Row 2 cyan, icy blue, translucent ice. A layered doubled snowflake echo; two ice spears crossed in an X; the vivid icy eye of a snowstorm; five long ice splinters in a fan; an avalanche of tumbling angular ice boulders.
Row 3 electric indigo-blue with white lightning. A small silver gauntlet gripping a bolt of lightning; a curling tidal wave of electricity; a gleaming electric orb slung from a taut forked sling; a long arc of electricity spanning two distant angular crystals; a silver winged boot stomping a blue shockwave.
Row 4 acid green, turquoise, glowing venom. A spiral green vortex sucking in droplets; a dense green cloud shaped like a skull; a snapping green plant jaw with venomous fangs; acid dripping into a small neon puddle; a cluster of toxic green seeds on a bed of curling leaves.
Row 5 dark crimson and ruby red bleed magic. A glowing ruby heart blooming like a rose; three crimson droplets budding off a larger blood gem; a winding blood droplet trail; a single crescent knife with a curved crimson return trail; two blood gems knotted in a tight braid of red silk.
Background truly transparent alpha. No backdrop, checkerboard, card frames, gridlines, tiles, borders, medals, labels, symbols, typography or watermark. Exactly five rows with five distinct, evenly spaced icons per row.
```

## Second mutation prompt

```text
Use case: stylized-concept
Asset type: one square transparent 5-by-5 sprite atlas for a fantasy roguelike's spell cards in an astral stone arena.
Create exactly 25 separate masterfully hand-painted, faceted, dimensional spell emblems, one centered in each equal square of an invisible 5 column by 5 row grid. Framing is critical. Imaginary centers at x and y 10%, 30%, 50%, 70%, 90%. Fit each painting entirely in the central 74% of its cell, generous transparent padding between all emblems, including the outer rows. Each emblem has a bold unique chunky silhouette readable at 72 pixels. Graphic game-quality jewel-like low-poly brush facets, dark obsidian edges, luminous highlights, bright magical cores and clear material texture, dramatic same lighting from upper left. Colored magic is the subject itself, built out of solid shape and light. Sparse attached sparks or shards only. No glows spreading into adjacent cells.
Each row has a single school color. Exact row contents from left to right:
Row 1 orange, gold, searing fire. A long comet trailing thick ribbons of flame; two cracked meteors falling together; a blazing golden sun with flaring beams; a bright five-point shooting star with a fiery tail; flames exploding in two opposite directions from the middle.
Row 2 cyan, icy blue, translucent ice. A short arched bridge of ice crystals; three ice shards turning back along a curved frosty path; a snowflake frozen inside an ice cube; an angular ice crystal shattering into fragments; a breaking tidal wave of frosty ice shards.
Row 3 electric indigo-blue with white lightning. Three sharp connected lightning bolts; a sparkling halo of electrical arcs jumping toward three gems; a thick lightning tether between two blue orbs; an electric bolt arcing back in a loop; lightning branching in a jagged Y.
Row 4 acid green, turquoise, glowing venom. A fiery explosion of lime-green toxic liquid; a twisting poison cloud trailing like a comet; a flower launching three acid projectiles; green acid spraying in two splashes behind a central emerald; toxic blossom bursting into pointed green petals.
Row 5 dark crimson and ruby red bleed magic. Five upright bloody thorn spikes forming a barricade; a dark ruby gem bursting in two; a silver and crimson shield inlaid with a blood-red drop; two sharp crimson sickles eclipsing a black orb; a cut red silk cord snapping apart at a ruby flash in the center.
Background truly transparent alpha. No backdrop, checkerboard, card frames, gridlines, tiles, borders, medals, labels, symbols, typography or watermark. Exactly five rows with five distinct, evenly spaced icons per row.
```
