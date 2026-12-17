# Character card art

[Summoner sheet](summoner-icons.png) · [Engineer sheet](engineer-icons.png) · [Runtime PNGs](../../../../assets/ui/card_icons)

Each of the two original transparent sheets has 16 painted symbols. Read left to right, then top to bottom. The first six symbols are the form cards. Summoner has six runes followed by Spirit command, Recall, Decoy and Swap. Engineer has nine parts followed by Sentry. Each form and modifier uses its own file, with zero-based numbering. Skill icons use their individual IDs.

The style references were `icon_gun_wisps.png`, `icon_gun_mine.png`, `icon_combo_sword.png`, `icon_ember_core.png`, `icon_gun_glaive.png`. Both prompts mention six references. The generation tool accepted five. The PNGs were split into individual textures for Godot and resized to 256 × 256 with alpha.

## Summoner prompt

```text
Use the six reference PNGs ONLY as style references for a matching expansion of this exact game's card icon set. Generate one square 4 by 4 sprite sheet of 16 distinct isolated high-end painted RPG ability icons with true transparent alpha. Exact 4 columns and 4 rows on an invisible equal grid, icon centers at 12.5%, 37.5%, 62.5%, 87.5% of both axes. Each compact sprite occupies 73% of its cell width and height, leaving ample transparent gutters on all sides for automatic cutting. No icon touches its neighbors. No frames, no tiles or circles behind them, no scenery, no lettering or numbers, no UI, no lines separating icons, no cast shadows. Match the examples closely: individual floating magical objects, strong iconic silhouette and chunky clean faceted low-poly shapes with soft painterly brush shading and crisp edge highlights, bright vivid 2-3 color palette per icon, small luminous white-hot details, tight subtle colored glow over transparent pixels. Bold and simple, very legible at 48 px. No hairline details. Each item must be distinct and unmistakable. Exactly one illustration per cell. In reading order left to right:
Summoner spell sheet. Row 1: a snarling teal spectral wolf head with swept ears; a charging violet horned ram head trailing speed streaks; a silver and blue crescent moon moth with curved wings; a floating gold stone guardian mask with a jade central eye.
Row 2: purple shadow panther head emerging between twin curved claws; three pale blue ghost skull wisps trailing one another in a procession; two cyan soul gems joined by a violet lightning thread; a flaming orange ghost paw print.
Row 3: mirrored lilac wolf spirits one echo behind the other; a golden loop of magical reins with two glowing ends; a warm orange spirit lantern suspended around a flame; two mint green outward winged arrows spreading apart from a pearl.
Row 4: two friendly turquoise wisp spirits swirling together; a golden summoning portal pulling a blue star inward; a violet hooded spirit decoy with two glowing eyes; two opposing aqua curved arrows exchanging places.
```

## Engineer prompt

```text
Use the six reference PNGs ONLY as style references for a matching expansion of this exact game's card icon set. Generate one square 4 by 4 sprite sheet of 16 distinct isolated high-end painted RPG ability icons with true transparent alpha. Exact 4 columns and 4 rows on an invisible equal grid, icon centers at 12.5%, 37.5%, 62.5%, 87.5% of both axes. Each compact sprite occupies 73% of its cell width and height, leaving ample transparent gutters on all sides for automatic cutting. No icon touches its neighbors. No frames, no tiles or circles behind them, no scenery, no lettering or numbers, no UI, no lines separating icons, no cast shadows. Match the examples closely: individual floating magical objects, strong iconic silhouette and chunky clean faceted low-poly shapes with soft painterly brush shading and crisp edge highlights, bright vivid 2-3 color palette per icon, small luminous white-hot details, tight subtle colored glow over transparent pixels. Bold and simple, very legible at 48 px. No hairline details. Each item must be distinct and unmistakable. Exactly one illustration per cell. In reading order left to right:
Engineer machine sheet. Metallic copper bronze, gunmetal, glowing energy crystal accents. Row 1: heavy copper piston stamp hammer striking downwards; a bright violet toothed round saw blade on one short diagonal steel rail; a triangular amethyst prism emitting three mint rays; a chunky black and bronze short mortar tube angled upward launching an orange shell.
Row 2: round copper landmine with red trigger light and short spikes; a little bronze tracked robot with a large silver spiral drill nose; classic horseshoe magnet with purple field; an extended heavy steel hydraulic piston with orange cap.
Row 3: twin bright orange concentric shockwaves breaking stone; a glass vial of icy blue coolant with ice shards; a turquoise frost crystal bursting into shards; two small metal pylons joined by a vivid electric blue arc.
Row 4: a chunky gold coil spinning with lightning; three bronze cogs joined in a triangle; silver wrench across a broken orange gear; a short bronze automatic sentry turret on a squat stand firing a glowing gold bolt.
```

## Combo expansion

The [additional sheet](combo-icons.png) was generated with the built-in image generation tool. The four transparent cells are exported at 256 × 256 into [the runtime icon directory](../../../../assets/ui/card_icons). The top row contains Brood and Blood Scent (summoner 12 and 13). The bottom row contains Junction and Splitter (engineer 15 and 16).

```text
Create a single square 2 by 2 texture atlas for Zero Depth with true alpha. Four isolated polished hand painted fantasy roguelite item icons on fully transparent empty space. Precisely one centered in each equal square quadrant, each icon occupies 80% of its cell and never crosses the middle. No labels, frames or backgrounds. Strong punchy shapes readable at 48px, crisp faceted planes, luminous colored rim highlights, deep indigo in the shadows, subtle magical energy bloom. Match the game's existing art with saturated gem colors and chunky beveled silhouettes. Top left Brood, a large amethyst and teal spectral spider with two tiny glowing blue spiderlings dangling from silk. Top right Blood Scent, an angular howling scarlet spirit hound's head in profile, red wisps and a luminous gold eye. Bottom left Junction, two crossed steel rails on a chunky bronze mechanical switch with a glowing turquoise directional arrow and bolts. Bottom right Splitter, a faceted brass and purple optical prism taking a golden ray and dividing it into two fiery golden rays diverging upwards.
```
