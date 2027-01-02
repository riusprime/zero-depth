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

## Integer boundaries

A wallet of 2,147,483,649 survives Continue. Adding ten at exit leaves 1,073,741,830 behind and keeps 1,073,741,829. Individual stack amounts use signed 32-bit storage. A separate extreme-value probe exposed a negative wrap at a single site. The merge path now keeps excess in another stack at that site.
