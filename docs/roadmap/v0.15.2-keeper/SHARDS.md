# Shard accounting • Keeper 0.15.2

The wallet counts pickups. A normal kill outside pickup range leaves value on the floor. The portal gathers the remaining stacks once, then splits the unspent total. **Wallet before exit + gathered = lost + kept.** The player keeps half rounded down. The extra shard of an odd total stays behind.

## Reproduction on seed 42, floor 2

`tests/unit/presentation/test_shard_receipt.gd` runs the same Blade fixture on both routes. Spawn Chargers on a one-metre grid at clear sites in two rooms, kill them through damage and normal tick cleanup, then repeat for eight waves. Each kill pays two shards. The first 16 kills leave 16 stacks and a zero wallet. After 1,536 kills, each site holds 16 shards. All 192 stacks have distinct local matches within 0.5 m, with 96 drawn in the approached room. The other room survives culling.

| Route | Earned | Picked up | Chest | Wallet after Continue | Gathered at portal | Lost | Kept |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Ordinary | 3,072 | 288 | 60 | 228 | 2,784 | 1,506 | 1,506 |
| Void | 3,072 | 336 | 60 | 276 | 2,736 | 1,506 | 1,506 |

The fixture places one paid chest and uses the floor's price and reward choice. Repeating pickup at the same spot pays zero. Save and Continue preserve stack IDs, amounts and wallet. The next floor's HUD shows the retained value. A second collection after exit returns zero.

A separate 1280×720 Vulkan render visited both rooms and picked up in a different order. On the Void route 352 shards were picked up, 60 spent and 2,720 gathered on exit. The English and Spanish receipts each report 1,506 lost and 1,506 kept. The larger figures on arrival account for uncollected ground drops.

## Live Fire Void check

The Keeper fired Fire Void at moving enemies and vented normally in two seed-42 fights. No direct damage calls or fabricated drops. The check used each kill's actor ID, reward rate and modifiers. It reconciled pickup events with the wallet every tick and included 26 kills with a recorded fire effect. Both saves matched the original simulation hash after Continue.

| Start | Kills | Earned | Wallet | Still on floor | Most piles | Lost | Kept |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 01 · Void sentries | 30 | 88 | 5 | 83 | 25 | 44 | 44 |
| 05 · Ruins swarm | 51 | 143 | 43 | 100 | 33 | 72 | 71 |

The first setup placed 32 sentries in a Void room. The second started with the practice room's 32 live enemies and later added Needles at clear positions. Before those additions, the first 20 kills had put 19 shards in the wallet and left 28 in 11 piles. The ordinary gun controls paid 18 shards for six kills and four for four kills respectively. Different targets and kill counts make these controls useful for checking the accounting only.

These two checks used the actual floor completion function directly. They skip portal travel and rendering. Repeatable attack waves summoned by the Heart intentionally have no payout. Killing a normal enemy with Void does not suppress its drops.

## Walking every pillar order with a Fire Void Keeper

Start from the isolated checkpoint 01 save on floor three. The Keeper has 172 HP, Void II, Twin I and Fire I. The same six-tick steering routine aims at visible enemies and walks between rooms. These are simulation inputs on seed 42. There is no teleport, damage override, injected wave, store visit or manual HP change. The gate seals when the Keeper walks into the Heart arena. All six approaches triggered the ordinary 51 HP entry heal, after the HP recorded below.

The table uses A, B and C for pillar rooms 11, 8 and 5 in this layout. Compare the walks using `Paths.html` in the offline guide. The map uses the same rotation and 0.72 vertical scale as the minimap.

| Order | Seconds | Metres | HP at door | Kills | Wallet | On floor | Earned |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A → B → C | 96.20 | 510.5 | 70 | 86 | 52 | 185 | 237 |
| A → C → B | 87.38 | 458.2 | 92 | 59 | 63 | 138 | 201 |
| B → A → C | 77.07 | 396.0 | 112 | 57 | 66 | 125 | 191 |
| B → C → A | 75.20 | 386.6 | 95 | 51 | 74 | 92 | 166 |
| C → A → B | 87.67 | 460.3 | 105 | 65 | 61 | 147 | 208 |
| C → B → A | 93.57 | 495.3 | 42 | 95 | 68 | 200 | 268 |

The check priced each eligible enemy at death and reconciled the wallet and remaining stacks on **every one of 31,025 ticks**. All 413 kills paid. Together they yielded 1,271 shards, of which 384 reached the wallet before the boss and 887 remained in the rooms. No portal collection has happened at this point. This explains how the Keeper can have a low wallet while killing enemies at a distance. Different pillar orders change both time and the enemies encountered.

I replayed each input file from the original checkpoint, encoding and restoring a run at 75 of 150 ticks on each pillar and 59 of 118 ticks into the gate opening. The 24 restores had matching state hashes. The 5,418 sampled positions, health, kill counts, wallet, pillar and door states matched the uninterrupted walks. All six final hashes matched their recorded prefixes. See `all-pillars.gd`, `repeat-pillars.gd`, `pillartrail3` and `pillartrail5` under the private QA folder.

For the controller check, `route-controls.gd` inverted the camera rotation and the stick’s rounding, then passed all 31,025 recorded commands back through the normal input latch. Its 275 distinct stick positions reproduced every movement, aim, distance, held button and press transition.

### Inside the Windows player

The Safe player loaded 01 with Continue at 2560 × 1440. I marked the one-time Vent lesson as learned on this disposable profile to keep the inputs identical. The player ran the first arrival tick while the cover cleared. The script then sent the 5,771 remaining inputs for A → B → C through the normal latch. All 1,441 comparison points matched the original simulation. The door sealed on tick 5,772 with the same final state hash prefix, `909f8ffed9c54522`.

The screenshots under **Why the wallet can look low** in `Paths.html` link to the same ticks on the map. The visible counters match the amounts picked up.

| Moment | Tick | Kills | Wallet | On floor | Piles | Earned |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Half charge at B | 2,855 | 28 | 14 | 71 | 23 | 85 |
| Half charge at C | 4,343 | 65 | 40 | 165 | 46 | 205 |
| Inside the arena | 5,772 | 86 | 52 | 185 | 58 | 237 |

For the raw comparisons see `through-keeper.gd`, `routeControls1` and `walkPlayer1/01` in the private QA folder. The on-screen FPS includes screen captures, other test processes and the fixed-step driver. The [paired measurements](PERFORMANCE.md) use a separate load.

## Integer boundaries

A wallet of 2,147,483,649 survives Continue. Adding ten at exit leaves 1,073,741,830 behind and keeps 1,073,741,829. Individual stack amounts use signed 32-bit storage. A separate extreme-value probe exposed a negative wrap at a single site. The merge path now keeps excess in another stack at that site.
