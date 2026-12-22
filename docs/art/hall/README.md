# Zero Depth · Art Direction Hall

[Open the visual library](index.html) locally in a browser. It works offline. The project keeps this folder under the existing `docs/.gdignore`. The library indexes the 0.14 working set. Its visual scores describe the recaptured audit just before the six revisions. The older 18-outlier review mixed incompatible captures and has been superseded.

## Six revisions in 0.14

[Compare all six on GitHub](v014/README.md#six-comparisons) or [open the interactive comparisons locally](v014/index.html). The release gallery includes live Godot footage of Ice Lances, Blood Thorns, the five-attack overlap and the black title, plus the revised Frozen Shore and Ruins wreck. [Capture notes](v014/README.md) identify the staging, ticks and limits. Retain the review scores until a new full pass covers the same subjects. An implemented change is not an automatic new rating.

## Current playable cast and Workshop

[Review the four live hero rigs, Needle volley, Duelist sword and Glyph Mason equipment](heroes/index.html). The [cast notes](heroes/README.md) include source paths and a freshness check. These plates supersede the corresponding player, Workshop and Needle images in the original audit. The original measurements below remain a record of that earlier build. The searchable register now includes 564 texture files, with current cards for all 24 Workshop entries. Open an affected record and use its **Current look** link to see the revision.

## The Trials

[Individual casts](index.html#casts) · [Spell and mutation cards](index.html#trials) · [Arena studies](index.html#arena)

The spell view uses the real Keeper in a fresh arena for each of the 25 base spells. Pick a spell to compare it with its icon. The card view also includes the 50 mutation icons from the reward atlas. Each entry links to the combinations that include it. For example, [Heartbloom](index.html#entry/Trials/trials/heartbloom) leads to a fight with Blood Thorns, Red Thread and Crescent Blades.

The arena has 25 records. Compare the warning with the strike for each of the four seals. Inspect five phase events, three Crown curses and the [champion fight](index.html#entry/Trial%20arena/court/duel) in phase 30. The reward studies show the [last free slot](index.html#entry/Trial%20arena/court/last), a complete loadout and the [next reward](index.html#entry/Trial%20arena/court/draft). The nine spell groups show each school in motion at several ticks. Both mutations for each equipped spell are enabled in these groups. A group view establishes context for the cards. It does not isolate a particular mutation or show that a loadout occurs naturally.

Use the link below a record’s title to save a permanent path. For example, [Shifting Lanes](index.html#entry/Trial%20arena/court/seal/lanes) opens the two states of that seal. These links use the collection and source ID and survive resorting the index.

### Updating the Trial studies

The Godot tools use a staged session. Run them with an isolated user profile from the project root. [trial_casts.gd](../../../scripts/shots/trial_casts.gd) photographs each spell without mutations and replaces the first opponent with five identical targets and holds them in recovery to avoid enemy warnings. Thunderstep needs a dash, so the script triggers it five ticks after charging. [trial-casts.json](trial-casts.json) records the chosen number of simulation steps after the cast. The three-spell views use the sample indices in [court-shots.json](court-shots.json) from [trials_court.gd](../../../scripts/shots/trials_court.gd). Start a new process for each group so a previous cast leaves no marks on the stage.

```sh
godot --path . --fixed-fps 60 --disable-vsync --audio-driver Dummy --resolution 1280x720 -s scripts/shots/trial_casts.gd
court() {
  godot --path . --fixed-fps 60 --disable-vsync --audio-driver Dummy --resolution 1600x900 -s scripts/shots/trials_court.gd -- "$@"
}
court events seals
court draft last
court draft full
court crowd duel
for group in fire blood ice storm venom meteor blizzard vine leech
do
  court impacts "$group"
done
node docs/art/hall/trial-media.cjs build --write
node docs/art/hall/register.cjs
```

These example commands use Bash and the project's Godot version. The media step requires Node and `sharp`. Omit `--write` to compare against the existing WebP files. Inspect the results, then follow the [source check instructions](v014/README.md#maintenance). The browser needs only the repository files.

## The direction worth keeping

**A dark isometric world of faceted figures, quiet ground and luminous magic.** The Keeper is the best reference for bodies. A light hood, black opening and cyan visor remain legible as three pieces when the entire figure is tiny. The Fallen repeats the construction in dark cloth and red. The Bell Keeper and Tollmaster make a second good pair. One or two bell shapes carry their identity through large changes in scale.

The [original brief](../ART_DIRECTION.md) establishes the flat planes, orthographic camera, crisp shadows and graphic accents. The [regional art](../REGIONAL_FLOORS_090.md) and [combat studies](../COMBAT_090.md) add surface wear, painted distance and moving light. Those choices can coexist. A tree can have an intricate canopy if it still frames a clear opening and leaves a calm place to fight. The largest areas of quiet color should generally be where the smallest enemies stand.

**Keep Void and Wave as visual references.** [Void](../../../src/presentation/world_view/attack_forms/void_view.gd) has a black center and a thin violet perimeter. Its [lens](../../../src/presentation/world_view/attack_forms/void_lens.gdshader) bends the scene locally. The current pack body and pack sparks are disabled. The low-density path preserves the center, lens and ring. [Wave](../../../src/presentation/world_view/attack_forms/wave_view.gd) has a single legible curl, a bright lip and a transparent wake. Its 21 profile points, 44 segments and two triangles per cell give a 1,760-triangle sheet. The [surface shader](../../../src/presentation/world_view/attack_forms/wave_surface.gdshader) carries the foam and flow. Spray is additional. These effects earn their detail by showing where something is moving. The current Rune Explosion uses Eclipse. Its quiet center follows the same idea. Sealbreak, Riftglass and Stormcall are comparison looks in the captures. In the recaptured study, the Laser shares one white center with lightning, fire and a static field. The revision changes the spells around the Laser.

## Inventory and verdict

The unit is one reviewed look. These rows deliberately count different things. A whole room, one prop and one effect treatment can all be examined. Counts describe the review list. They do not measure screen time or the proportion of assets that need changes.

| Review unit | Core | Inside rim | Outside | Total |
|---|---:|---:|---:|---:|
| Ordinary enemy definitions | 44 | 2 | 0 | 46 |
| Elites | 3 | 0 | 0 | 3 |
| Boss bodies | 11 | 2 | 4 | 17 |
| Scenery, doors, devices, hub, shop, arena and attack meshes | 146 | 15 | 1 | 162 |
| Biomes | 4 | 3 | 1 | 8 |
| Heroes and companion families | 8 | 0 | 0 | 8 |
| Other places and world treatments | 5 | 1 | 0 | 6 |
| Effects and combinations | 10 | 1 | 1 | 12 |
| Individual spells | 13 | 0 | 2 | 15 |
| Interface families | 4 | 0 | 1 | 5 |
| **Total** | **248** | **24** | **10** | **282** |

See [review.json](review.json) for each coordinate, observation and study source. The offline index adds the measured triangle counts, display names, definitions, linked textures, captures and attack records.

### The ten reviewed outliers

1. **Ice Lances and Blood Thorns.** Evaluate the first contact and the later pulse individually. A row of hits should still show the target count. The blood ring needs an open center and a distinct edge.
2. **The Red Canyon overlap.** Compare five simultaneous casts with the ordinary Laser. It is the interaction of those effects that was scored outside. The beam itself is a reference to preserve.
3. **Frozen Shore, Car Wreck and the title.** The ice needed calmer ground, the wreck a simpler profile, and the title a clearer separation between the character and the portal.
4. **The Warlord, Graftheart, Tidecaller and Foundry.** These four models were left in place for a higher-detail boss pass. Preserve their size and distinctive props. Revisit the hierarchy of surface marks at playing distance.

### Room-by-room reading

| Floor | Call | Look for |
|---|---|---|
| Ruins | Core | Broad amber shadows and broken stone. Industrial objects tell a second story. |
| Night Rocks | Core | Blue stone and amber pools. Blue armor needs the dark frame and team marks. |
| Red Canyon | Core | Large warm blocks belong. Fire and orange telegraphs can merge with the same warm field. |
| Frozen Shore | Outside | Pale noise runs under the hood and breaks the snow into small highlights. |
| Starfall | Core | The strongest reference for combining luminous distance with simple playable forms. |
| Wispwood | Rim | Dappled ground, fine foliage and the guardian’s living silhouette compete at the same scale. |
| Silent Belfry | Rim | Brass and light shafts over calm slate work well. Clock ornament approaches warning-ring scale. |
| Hanging Market | Rim | The open tile field holds. Detailed merchandise is concentrated around its edge. |
| Hub and Hollow Crown | Core | Shared radial stone, one dominant portal or altar, then a different accent color. These are separate places outside the eight-floor pool. |

### Two maps, two questions

The **visual fit** map answers which things read as if they belong together. Each axis uses quarter-step art judgments on a 0–10 scale. The horizontal axis goes from one simple sign through a few distinct parts to many small competing marks. The vertical axis goes from graphic shapes through simplified physical planes to richly modeled materials and naturalistic detail. For UI and VFX the ratings describe visible marks and surface treatment. An intentional difference can be useful.

The proposed center (4, 3.5) sits among the Bell Keeper, Warden and Glacier Turtle. Distance is Euclidean. Through 2 is core, above 2 through 2.5 is the inner rim, above 2.5 is outside. The smaller radius flags 34 subjects. At radius 3, seven remain outside, including the car, the title and two of the bosses. Equal positions share one mark. Choose a subject by name to disambiguate.

The **triangle count** map answers how far the actual source geometry lies from a typical ordinary actor. It covers all 218 GLBs under `assets/models`. It counts indexed triangles per primitive across each unique mesh in a file, with 1,003,126 triangles in total and a median of 2,999. This is a library total. The 39 enemy and elite files have median 4,908, the 17 bosses 14,299. The second map uses 5,000 as a rounded actor reference with 2,000 triangles per horizontal step and the same vertical center and radius. Bosses, props and scenes have different geometry needs. This circle provides a shared point of comparison.

32 models fall beyond the geometry circle. Five of those also had an outside rating at the time of the audit. The map uses the replacement car’s current geometry and the pre-change visual assessment, which describe different versions. Even the grass tuft uses 10,419 triangles, more than the Gatekeeper’s 9,627. Triangle count alone misses the surface problem. Runtime mesh simplification, instancing, generated actors, occlusion, multiple copies and draw calls are outside the measurement.

### Independent frame check

[frames.csv](frames.csv) records 59 first-floor and 40 later-floor archived combat thumbnails with room, tick, seed and source. For each 384 × 216 JPEG, inspect the middle 192 × 108 pixels. Compute luma from the 8-bit channels as 0.213 R + 0.715 G + 0.072 B. Count a pixel when its luma differs by more than 8 from the average two pixels north, south, east and west. Report that share as a percent and use the median across each group of frames. This is a small-scale contrast check independent of both ratings. Actors, wall edges, compression and lighting affect it. The threshold is descriptive.

The four Frozen Shore captures from room 6 range from 51.5% to 54.2%. They are a warning from one room. Wispwood varies from 19.2% to 46.0% on the first floor. Its later-floor median is 39.2%, against 25.3% for the Belfry and 21.7% for the Market. The highest-contrast areas can be desirable if they are the actors. For example, Starfall has a higher first-floor median than Wispwood but still separates the actors by shape and color. The selected shots, repeated ticks and controlled staging cannot establish player response or how frequently an issue occurs.

### References and limits

[Riot’s clarity discussion](https://www.leagueoflegends.com/en-us/news/dev/clarity-in-league/) informs the checks for silhouette, facing, relative effect importance and stacked noise. [Valve’s illustrative rendering paper](https://cdn.steamstatic.com/apps/valve/2007/NPAR07_IllustrativeRenderingInTeamFortress2.pdf) informs the distinction between large shape organization and fine surface detail. The scoring system and circle are specific to this review.

The evidence combines the working tree, existing engine captures from multiple passes, neutral model views, materials, region data and presentation code. The audit uses seeded scenes in Godot. The later 0.14 gallery has its own capture notes. Development scenes, controlled lighting, training cubes, comparison panels, earlier revisions and character playtest content are represented. Some older captures predate the current shader or costume. Use sources to resolve differences. The atlas normalizes size and light and uses the rest mesh and base color. It does not reproduce gameplay scale, dynamic role tint, runtime replacement materials, normal maps, bone animation, post-processing or glow.

## For future sessions

- Start at [index.html](index.html). In the library, use **Everything** for a global search. Each region links its named enemies, palette, key textures, dressing pool, arena kit and door. Connections come from explicit definitions and regional mappings. Shared or generated placements may also appear elsewhere. Early bosses use floor pools. The three dedicated regional guardians have direct biome links.
- Use [review.json](review.json) as the human-authored assessment ledger, [captures.json](captures.json) for the frame families and [catalog.js](catalog.js) for the offline register. Each model key is its file stem. Exceptions include `stone_sentinel` → Gatekeeper, `crawler_queen` → Brood Mother, `fortress_turret` → Siege Engine and `final_boss_nemesis` → The Fallen. The 46 enemies include 36 dedicated files, eight regional variants, the procedural Charger and the Splitling using the Splitter body. Three elites are separate.
- The register contains 13 ordinary and regional boss definitions, three final forms, 144 boss attacks, 37 ordinary attack rows, 11 contact or behavior-only entries, six elite actions and 45 bullet patterns. There are also 129 player attack, spell, modifier, skill and form entries. A separate Trials collection links 25 spells to their 50 mutations. [trial-cards.cjs](trial-cards.cjs) reads the school order, localized names and actual atlas cut points from the reward scripts and locale table. Keep the three card sheets under assets/ui/card_icons alongside this library. These are definition records. They include shared actions and alternate versions, so do not sum them as unique animations. Action links include the source path and line where available. Of the 198 hostile records, 92 have filename-matched examples, 65 have related views and 41 have no assigned frame. A name match is not a frame-by-frame verification. Source-only items stay visible.
- The 218 models, 564 PNG/JPEG files including UI and maps, 263 installed VFX scene files and additional resource and presentation sources have entries. The FX registry maps 242 identifiers to 133 scene paths. There are 259 matching lab strips. The four scenes without a strip still have source links. Packed textures and shader resources are listed under Resources. Raw source dumps, unopened packs, audio, generated Godot imports and every possible card combination are outside the visual library. Source links refer to the original files, so the game retains one canonical asset per path.
- [plates.json](plates.json) maps each preview to its WebP sheet, column, row, sheet columns, sheet rows, cell width and height. The [recapture ledger](evidence.json) adds 924 unique images for 191 scored subjects. The Hall also preserves 434 older frame previews plus the lab strips, texture plates and model renders. Reused captures can appear in several collections. Original paths under `build/` are provenance. The preview sheets work without those ignored files.
- For a machine-readable query, run the following from the repository root with Node 22 or newer.

```sh
node -e "require('./docs/art/hall/catalog.js'); console.table(globalThis.HALL.rows.filter(r=>r.tier==='Outside').map(r=>[r.key,r.name,r.tris,r.x,r.y]))"
node docs/art/hall/register.cjs --check
node docs/art/hall/heroes/check.cjs
node docs/art/hall/v014/check.cjs
```

[register.cjs](register.cjs) rebuilds the index without dependencies when run without `--check`. It reads the local data, presentation paths, source meshes and ledgers. The check compares a rebuilt index to the saved one and validates paths, geometry, keys and preview references. Texture associations use the longest matching model filename stem. The generator assumes current Godot text-resource conventions. Recheck new schemas, aliases and regional mappings by hand. A changed texture with an unchanged filename can leave a stale preview.

When art changes, update the review and capture ledger, then regenerate the appropriate sheets with [plates.cjs](plates.cjs) using Node and `sharp` (tested with 0.35.5). Pass `models`, `textures` or `frames` to refresh a group. The optional `audit <original-media-directory>` pass repacks the recaptures listed in the evidence ledger. The other passes retain the bundled audit sheets. The frames pass needs the original files listed in the capture ledger. Retain the bundled sheets if they are unavailable. The mesh renderer supports the current static or rest-pose GLB layout. It deliberately stops on unsupported transforms. Run the register builder afterward and update the narrative counts and sample table if the underlying material changes. No game launch, import, package install or network connection is needed to browse.
