# Return to the Rune Ring

Each of the sixteen sockets in `data/hub/rune_ring.tres` corresponds to one Rune Archive discovery. The first is south of the machine. The next ones light clockwise. The Runic Stone's lore, trial unlocks and Rune Fragment balance are separate systems.

## Discovery order

A successful run pickup adds its actual collectible ID to the profile's ordered `hall_runes.slots` and `hall_runes.pending` arrays. Both are saved in the pickup transaction. The Keystone and the hall's own pedestal discovery light immediately and occupy sockets without entering the pending list. Duplicate finds cannot queue a replay or pay another fragment.

Older profiles retain the lit prefix they already had. When the next collectible is recorded, the game seeds the prefix from valid known entries in Archive order. Explicit arrays preserve discovery order through sorted JSON writes. Unknown IDs, duplicate entries and missing data cannot light an unrelated stone.

## A real visit

Preparing the title's parked hall consumes nothing. On an actual visit, the hall reads valid pending IDs in socket order. With none, input is live immediately. Otherwise the camera opens on the ring under the loading cover. The hall holds the hero and the regular station controls while the sequence runs.

Each new socket has its find's name, tint and a pitched crystal note. A sweep crosses the carved groove and a single shared 3D particle batch supplies short-lived, faceted fragments. Known stones stay subdued. The earliest beat follows the cover by 0.23 seconds. The space between notes shrinks for larger batches, so even all sixteen settle and restore the camera in less than 4.6 seconds at normal frame rates. Reduced motion removes the moving glint, orbiting fragments and camera glide.

The current interact binding, accept, pause or a primary click skips the sequence. Completion and skip restore the full ring, camera, prompt and input together. One profile write removes only the IDs in the displayed batch. A closed session or failed write keeps its discoveries pending so they can be seen on the next visit.

## Checks

- `tests/unit/app/test_hall_runes.gd` covers legacy saves, duplicate and invalid IDs, the parked hall, interruption, disk reload, a failed write, skip, reduced motion and a full ring.
- `tests/e2e/test_e2e_collectibles.gd` follows a real Blood Coin pickup through the pause menu, reveal, skip and Archive.
- `scripts/shots/hall_return_review.gd` captures the authored room at fixed beats. Use `-- out=<folder>` and optionally `only=es`, `only=one` or `only=still`.
