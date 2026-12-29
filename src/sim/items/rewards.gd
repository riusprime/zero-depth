class_name Rewards
extends RefCounted
## The economy and rewards (v0.3.0 PLAN, E; owner lines L6, L7, L9).
## - Shards: every enemy kill pays its kind's shards × (1 + bonus × danger tier), rounded half up; a kind marked
##   shards_by_floor (a boss) pays shards × the floor number instead. every kill's shards are
##   then × shard_permille (−30 % in the data), rounded half up.
## - Altars (free) and chests (cost shards) stand on the layout's item spots, one per room while rooms last, never
##   in the start hall. Their counts and order come from the loot stream. the first spot filled is
##   in a room next to the start hall (start_first) and always holds an altar. at most
##   altars_cap altars; the altars rolled past it become chests (the same draws, the same spots).
##   the spots in the floor's sealed arenas (FloorLayout.arena_rooms) are filled first, the arena nearest the start
##   hall first (so the first altar sits in the nearest arena), then the rest as before; a reward in an arena that
##   isn't cleared is locked (Arenas.locked: nearest never offers it).
## - The interact button within reach opens the nearest one. A chest you can't afford stays shut (the world
##   records the refusal for the view). Opening rolls the offer once: up to offer_size different items from the
##   pool (loot stream; chests weight rare items higher). The world then waits for the pick (World.choosing):
##   every gameplay phase is frozen while the tick count runs on. A pick takes that card (a chest's price is paid
##   then), consumes the reward and returns the other cards to the pool; a cancel keeps the reward and its
##   rolled offer for later, so reopening shows the same cards.
## - v0.8.0 N7 (owner O61, "chest will give you a random object, and you can only chose in altars"; D48): a chest
##   rolls one card (Offers.CHEST_CARDS) by the chest's odds and deals it on the open (deal: the reward is DEALT)
##   while the world waits for the panel, which shows it with its numbers before and after; the next pick input of
##   any value (the panel's confirm, a click, a cancel) takes it, paid then, and closes the chest. No choice. Taken
##   on that answer, not on the open, so the card's forecast reads the state before the take (EI-07). A cursed chest
##   (Curses) still asks: its curse card or its one card, as before (D49: T rises only by the player's choice). A
##   card that needs the swap (every wand slot full) opens the swap on the answer; a skip shows the card again and a
##   cancel then leaves the chest shut, unpaid, its card kept. An older save's chest rolled with three cards deals
##   its first card.


## Shards a kill of `kind` pays now (0 for kinds without a table or without shards).
static func shards_for_kill(w: World, kind: int) -> int:
	if BossAi.is_boss_kind(kind):
		return _scaled(w, w.reward_table.boss_shards * maxi(1, w.floor_index))
	var t := w.enemy_table(kind)
	if t == null or t.shards <= 0:
		return 0
	if t.shards_by_floor:
		return _scaled(w, t.shards * maxi(1, w.floor_index))
	# The floor's plain 30 s tier, not the curve's. capped at
	# the tier of the floor's peak phase start, so staying longer stops paying more.
	var tier := 0
	if w.spawner != null:
		tier = w.spawner.tier_at(w.run_ticks)
		var c := w.spawner.curve
		if w.reward_table.shard_tier_caps_at_peak and c != null:
			tier = mini(
				tier,
				w.spawner.tier_at(
					maxi(c.starts[c.phase_count() - 1], w.reward_table.shard_cap_min_ticks)
				)
			)
	return _scaled(
		w, (t.shards * (1000 + w.reward_table.shard_tier_bonus_permille * tier) + 500) / 1000
	)


## A kill's shards × the table's shard_permille, rounded half up.
static func _scaled(w: World, amount: int) -> int:
	var m := w.reward_table.shard_permille
	return amount if m == 1000 else (amount * m + 500) / 1000


## A kill of `kind` lays its shards on the floor (ShardDrops) rather than paying at once: a normal
## enemy, not a boss nor a shards_by_floor kind.
static func lies_on_floor(w: World, kind: int) -> bool:
	if BossAi.is_boss_kind(kind) or not EnemyAi.is_enemy_kind(kind):
		return false
	var t := w.enemy_table(kind)
	return t == null or not t.shards_by_floor


## Tick phase 9: actor i died. Pays its shards and emits SHARDS (amount = shards, at the body); a normal
## enemy's shards lie at the body instead (ShardDrops), paid and announced when the hero takes them.
static func on_kill(w: World, i: int) -> void:
	var amount := Gamble.shard_gain(w, shards_for_kill(w, w.actors.kinds[i]))  # the shrine's shard gain
	amount = Stats.shards(w, amount)  # The shard gain stat
	Overrun.on_kill(w, i, amount)  # An Overrun kill counts toward the clear
	HealOrbs.on_kill(w, i)  # Maybe a heal orb
	amount = Affinities.shards(w, amount)  # A5 Guardian picks up fewer
	if amount <= 0:
		return
	if lies_on_floor(w, w.actors.kinds[i]):  # A normal kill's shards lie at the body
		ShardDrops.drop(w, w.actors.pos(i), amount)
		return
	w.shards += amount
	var me := w.actors.ids[0]
	var e := w.emit_event(SimEvent.Kind.SHARDS, w.actors.ids[i], me, me, w.actors.pos(i))
	e.amount = amount


## Places the floor's altars and chests on the layout's item spots (setup). Counts and the altar/chest order are
## drawn from the loot stream; chest prices follow chest order and World.floor_index. v0.9.0 FV (owner Q24, "Scale
## with floor size"): the ranges are the floor's room band's (RewardTable.counts_for; the boss room not counted).
static func place(w: World, layout: FloorLayout) -> void:
	var t := w.reward_table
	var order := arena_first(layout, spot_order(layout))
	var kinds := PackedInt32Array()
	var counts := t.counts_for(layout.room_count() - (1 if layout.boss_room >= 0 else 0))
	for k in w.rng_loot.range_int(counts[0], counts[1]):
		kinds.append(RewardStore.Kind.ALTAR)
	for k in w.rng_loot.range_int(counts[2], counts[3]):
		kinds.append(RewardStore.Kind.CHEST)
	if t.altars_cap > 0:  # The altars past the cap become chests
		for k in range(t.altars_cap, kinds.size()):
			kinds[k] = RewardStore.Kind.CHEST
	for k in range(kinds.size() - 1, 0, -1):
		var j := w.rng_loot.range_int(0, k)
		var swap := kinds[k]
		kinds[k] = kinds[j]
		kinds[j] = swap
	var altar := kinds.find(RewardStore.Kind.ALTAR)  # The first spot takes an altar
	if altar > 0:
		kinds[altar] = kinds[0]
		kinds[0] = RewardStore.Kind.ALTAR
	var chests := 0
	for k in mini(kinds.size(), order.size()):
		var price := 0
		if kinds[k] == RewardStore.Kind.CHEST:
			price = t.chest_price(chests, w.floor_index)
			chests += 1
		var spot := w.solids.clear_of_doors(layout, layout.item_spots[order[k]])  # Off the doorways
		w.add_reward(kinds[k], spot, price)
	_place_extras(w, layout, order, kinds, chests)


## After the floor's usual placement, about
## extra_chest_permille / extra_altar_permille per mille more chests and altars: n x permille / 1000 whole extras, plus
## one more with the remainder's chance (one loot-stream draw per kind, only when there is a remainder). An extra takes
## the next unused item spot (none left: none placed) and an extra altar is not held by altars_cap. Drawn last, so
## the counts, order and prices above are unchanged.
static func _place_extras(
	w: World, layout: FloorLayout, order: PackedInt32Array, kinds: PackedInt32Array, chests: int
) -> void:
	var t := w.reward_table
	var used := mini(kinds.size(), order.size())
	var n_altar := 0
	for k in used:
		if kinds[k] == RewardStore.Kind.ALTAR:
			n_altar += 1
	var wants := [
		[RewardStore.Kind.CHEST, (used - n_altar) * t.extra_chest_permille],
		[RewardStore.Kind.ALTAR, n_altar * t.extra_altar_permille],
	]
	for want in wants:
		var milli: int = want[1]
		var extra := milli / 1000
		if milli % 1000 > 0 and w.rng_loot.range_int(0, 999) < milli % 1000:
			extra += 1
		for e in extra:
			if used >= order.size():
				return
			var price := 0
			if want[0] == RewardStore.Kind.CHEST:
				price = t.chest_price(chests, w.floor_index)
				chests += 1
			var spot := w.solids.clear_of_doors(layout, layout.item_spots[order[used]])
			w.add_reward(want[0], spot, price)
			used += 1


## `order` with the spots in arena rooms first (start_first among them), then the others (start_first
## among them); without arenas, start_first(order) as before.
static func arena_first(layout: FloorLayout, order: PackedInt32Array) -> PackedInt32Array:
	if layout.arena_rooms.is_empty():
		return start_first(layout, order)
	var inside := PackedInt32Array()
	var rest := PackedInt32Array()
	for k in order:
		if layout.arena_rooms.has(layout.item_rooms[k]):
			inside.append(k)
		else:
			rest.append(k)
	if inside.is_empty():
		return start_first(layout, order)
	var out := start_first(layout, inside)
	out.append_array(start_first(layout, rest))
	return out


## `order` with the first spot of the room nearest the start hall (fewest hops; the first
## such in `order`) moved to the front, so the floor's first reward, an altar, is next to the start.
static func start_first(layout: FloorLayout, order: PackedInt32Array) -> PackedInt32Array:
	var best := -1
	for k in order.size():
		var hops := layout.hops[layout.item_rooms[order[k]]]
		if best < 0 or hops < layout.hops[layout.item_rooms[order[best]]]:
			best = k
	return Routes.to_front(order, best)


## Item spot indices in fill order: each room's first spot (in room order), then the second spots.
static func spot_order(layout: FloorLayout) -> PackedInt32Array:
	var first := PackedInt32Array()
	var second := PackedInt32Array()
	for i in layout.item_spots.size():
		if i > 0 and layout.item_rooms[i - 1] == layout.item_rooms[i]:
			second.append(i)
		else:
			first.append(i)
	first.append_array(second)
	return first


## The reward within interact reach nearest the player (lowest index on a tie), or -1.
static func nearest(w: World) -> int:
	var best := -1
	var best_d := Stats.reach(w, w.reward_table.interact_radius_m)  # Pickup range
	var p := w.player_pos()
	for i in w.rewards.size():
		if Arenas.locked(w, i):  # Locked until its arena clears
			continue
		# Measured to the footprint's surface, not its centre (the hero cannot stand on it)
		var d := (
			Kin.length(w.rewards.pos(i) - p)
			- Solids.reach_bonus(w, Solids.Kind.REWARD, w.rewards.ids[i])
		)
		if d <= best_d and (best < 0 or d < best_d):
			best = i
			best_d = d
	return best


static func can_afford(w: World, i: int) -> bool:
	return w.shards >= price_of(w, i)


## Reward i's price now: its placed price under the prices curse.
static func price_of(w: World, i: int) -> int:
	return w.rewards.price[i]


## Tick phase 2b: a buffered interact press next to a reward opens it. True if the world is now choosing.
static func interact(w: World) -> bool:
	if w.player_dead() or w.buffered(InputFrame.INTERACT) == 0:
		return false
	var i := nearest(w)
	if i < 0:
		return false
	w.consume_buffered(InputFrame.INTERACT)
	if not can_afford(w, i):
		_deny(w, i)
		return false
	if w.rewards.rolled[i] == 0:
		w.rewards.set_offer(i, Offers.roll(w, i))  # Abilities, stat cards and mods
		Curses.on_offer_rolled(w, i)  # A chest may turn cursed
	else:
		_refresh(w, i)
	if w.rewards.offer_of(i).is_empty():
		w.rewards.rolled[i] = 0  # an empty roll isn't kept: a later press rolls again (audit G-1)
		_deny(w, i)
		return false
	w.choosing = w.rewards.ids[i]
	if deals(w, i):
		deal(w, i)  # v0.8.0 N7
	return true


## Old packed rewards can outlive their tables. Never ask Offers.info or a grant
## helper to index a retired row, missing card or invalid stat rarity.
static func _known(w: World, code: int) -> bool:
	var available := false
	match Offers.type_of(code):
		Offers.MOD:
			available = (
				code >= 0 and code < w.item_tables.size() and not w.item_tables[code].retired
			)
		Offers.ABILITY:
			var idx := Offers.ability_of(code)
			available = idx < w.ability_tables.size() and not w.ability_tables[idx].retired
		Offers.STAT:
			var table := Stats.table(w, Offers.stat_of(code))
			available = table != null and Offers.rarity_of(code) < table.amounts.size()
		Offers.CURSE:
			var c := Offers.curse_of(code)
			available = c < w.ev.curses.size() and not w.ev.curses[c].retired
		Offers.STARBOUND:
			available = Starbound.table(w, Offers.starbound_of(code)) != null
		Offers.SPELL:
			available = Spells.table(w, Offers.spell_of(code)) != null
		Offers.POWER:
			available = Offers.power_of(code) < RunPowers.IDS.size()
	return available


## A cancelled offer keeps its exact roll. An intervening reward, weapon swap or old
## save can make one card impossible. Only that slot changes, before it is shown.
static func _useful(w: World, i: int, code: int) -> bool:
	if not _known(w, code):
		return false
	match Offers.type_of(code):
		Offers.MOD:
			var ceiling := -1
			var element := -1
			if LootPacing.is_jackpot(w, w.rewards.ids[i], code):
				ceiling = LootPacing.ceiling(w) + 1
				element = LootPacing.element_ceiling(w) + 1
			elif BossReward.is_legendary(w, i):
				ceiling = LootPacing.next_ceiling(w)
				element = LootPacing.element_ceiling(w, 1)
			return CardLevels.can_take(w, code, ceiling, element) and ItemPool.usable(w, code)
		Offers.STARBOUND:
			return Starbound.can_take(w, Offers.starbound_of(code))
		Offers.SPELL:
			return Spells.can_offer(w, Offers.spell_of(code))
		Offers.CURSE:
			return not Curses.owned(w, Offers.curse_of(code))
	return Shop.can_apply(w, code)


static func _refresh(w: World, i: int) -> bool:
	var original := w.rewards.offer_of(i)
	var row := original.duplicate()
	var id := w.rewards.ids[i]
	for k in range(row.size() - 1, -1, -1):
		var code := row[k]
		if _useful(w, i, code):
			continue
		var next := _replacement(w, i, row, k)
		# Jackpot history can contain the same code from another room.
		for j in range(w.loot_jackpots.size() - 1, 0, -2):
			if w.loot_jackpots[j - 1] == id and w.loot_jackpots[j] == code:
				if next < 0:
					w.loot_jackpots.remove_at(j)
					w.loot_jackpots.remove_at(j - 1)
				else:
					w.loot_jackpots[j] = next
		var curse := w.ev.cursed_ids.find(id)
		if next >= 0:
			row[k] = next
			if curse >= 0 and w.ev.cursed_slot[curse] == k and Offers.type_of(next) == Offers.CURSE:
				w.ev.cursed_curse[curse] = Offers.curse_of(next)
		else:
			# A depleted table can leave a short offer. Never charge for an empty one.
			row.remove_at(k)
			if curse >= 0 and w.ev.cursed_slot[curse] == k:
				Curses.on_pick(w, id, -1)  # Remove the exhausted mark without granting it.
			elif curse >= 0 and w.ev.cursed_slot[curse] > k:
				w.ev.cursed_slot[curse] -= 1
	if row == original:
		return false
	var state := w.rewards.rolled[i]
	w.rewards.set_offer(i, row)
	w.rewards.rolled[i] = 0 if row.is_empty() else state
	return true


## Keep family and rarity where possible. Each replacement has a private deterministic
## draw, never advancing the floor's loot, event or shop sequences.
static func _replacement(w: World, i: int, row: PackedInt32Array, k: int) -> int:
	var id := w.rewards.ids[i] if i >= 0 else w.shop.id
	var code := row[k]
	var rng := RngStream.derive(w.seed_value, "reserve:%d:%d:%d" % [id, k, code])
	var jackpot := i >= 0 and LootPacing.is_jackpot(w, id, code)
	var boss := i >= 0 and BossReward.is_legendary(w, i)
	var tier := int(Offers.info(w, code).rarity) if _known(w, code) else Stats.Rarity.COMMON
	if (
		i < 0
		and Offers.type_of(code) not in [Offers.MOD, Offers.ABILITY, Offers.POWER, Offers.STAT]
	):
		return _stat_instead(w, row, tier, rng)
	var pool := PackedInt32Array()
	if jackpot:
		pool = LootPacing.jackpot_pool(w, row)
		tier = maxi(tier, Offers.EPIC)
	elif boss:
		if Offers.type_of(code) == Offers.MOD:
			pool = Offers.boss_upgrades(w, row)
		tier = Offers.LEGENDARY
	else:
		pool = _alternates(w, row, code, tier)
		if i >= 0 and (Routes.is_epic_altar(w, i) or TimedDoor.is_epic(w, i)):
			tier = Offers.EPIC
	if not pool.is_empty():
		return pool[rng.range_int(0, pool.size() - 1)]
	if Offers.type_of(code) == Offers.CURSE:
		return -1  # A trade-off can be replaced only by another trade-off.
	return _stat_instead(w, row, tier, rng)


static func _alternates(w: World, row: PackedInt32Array, code: int, tier: int) -> PackedInt32Array:
	var pool := PackedInt32Array()
	match Offers.type_of(code):
		Offers.MOD:
			for idx in ItemPool.available(w, tier == Offers.LEGENDARY):
				var t := w.item_tables[idx]
				if not row.has(idx) and t.tier() == tier and t.offer_weight_permille > 0:
					pool.append(idx)
		Offers.ABILITY:
			for idx in w.ability_tables.size():
				# An epic altar's upgrade must remain an upgrade.
				if not Abilities.owned(w, idx) and Abilities.owned(w, Offers.ability_of(code)):
					continue
				if Abilities.can_take(w, idx) and int(w.ability_tables[idx].rare) == tier:
					pool.append(Offers.ability_code(idx))
		Offers.CURSE:
			for c in w.ev.curses.size():
				var t := w.ev.curses[c]
				if t.weight > 0 and t.is_trade_off() and not Curses.owned(w, c):
					pool.append(Offers.curse_code(c))
		Offers.STARBOUND:
			for n in w.starbound_tables.size():
				if Starbound.can_take(w, n) and w.starbound_tables[n].weight > 0:
					pool.append(Offers.starbound_code(n))
		Offers.SPELL:
			for n in Spells.pool(w):
				pool.append(Offers.spell_code(n))
		Offers.POWER:
			for n in RunPowers.IDS.size():
				var alt := Offers.power_code(n)
				if (
					RunPowers.can_take(w, n)
					and not w.rewards.offer.has(alt)
					and not w.shop.offer.has(alt)
				):
					pool.append(alt)
	for c in row:
		var at := pool.find(c)
		if at >= 0:
			pool.remove_at(at)
	return pool


static func _stat_instead(w: World, row: PackedInt32Array, tier: int, rng: RngStream) -> int:
	var stats := PackedInt32Array()
	var weights := PackedInt32Array()
	for s in w.stat_tables.size():
		var t := w.stat_tables[s]
		if t == null or tier >= t.amounts.size() or t.weight <= 0 or Stats.at_cap(w, s):
			continue
		if (
			tier == Offers.LEGENDARY
			and (w.legendary_table == null or not w.legendary_table.stats.has(s))
		):
			continue
		var duplicate := false
		for c in row:
			duplicate = duplicate or (Offers.type_of(c) == Offers.STAT and Offers.stat_of(c) == s)
		if not duplicate:
			stats.append(Offers.stat_code(s, tier))
			weights.append(t.weight)
	var at := Offers.pick(rng, weights)
	return stats[at] if at >= 0 else -1


## An old held Homing or Swirl retains its invested levels. Its now-useless stocked
## duplicate cannot be bought or appear as another upgrade. Leave sold slots alone.
static func refresh_legacy_stock(w: World) -> bool:
	var changed := false
	for k in w.shop.offer.size():
		var code := w.shop.offer[k]
		if code < 0:
			continue
		var known := _known(w, code)
		if known and Offers.type_of(code) in [Offers.STAT, Offers.POWER, Offers.ABILITY]:
			continue
		if known and Offers.type_of(code) == Offers.MOD:
			if not w.items_owned.has(code) or not CardLevels.ONE_SHOT.has(w.item_tables[code].id):
				continue
		var next := _replacement(w, -1, w.shop.offer, k)
		w.shop.offer[k] = next if next >= 0 else ShopState.SOLD
		changed = true
	return changed


## Already open at Continue: validate before the first visible frame. A replacement
## always needs fresh consent, including when a legacy swap dialog was on top.
static func after_restore(w: World) -> void:
	var i := w.rewards.index_of(w.choosing) if w.choosing >= 0 else -1
	if i >= 0 and _refresh(w, i):
		if BuildSlots.swapping(w) or w.rewards.offer_of(i).is_empty():
			# A DEALT chest would otherwise interpret an old swap answer as acceptance.
			BuildSlots.close_swap(w)
			_resume(w)
	if w.shop.open and refresh_legacy_stock(w):
		BuildSlots.close_swap(w)


## Reward i is a chest that deals its card (no choice): a chest not cursed (a cursed one still asks).
static func deals(w: World, i: int) -> bool:
	return (
		w.rewards.kind[i] == RewardStore.Kind.CHEST
		and not w.ev.cursed_ids.has(w.rewards.ids[i])
		and not w.rewards.offer_of(i).is_empty()
	)


## Deals chest i's card: its first card (an older save's three-card offer keeps only it); the chest
## is DEALT: the next pick input of any value takes it (Rewards.choose).
static func deal(w: World, i: int) -> void:
	w.rewards.set_offer(i, PackedInt32Array([w.rewards.offer_of(i)[0]]))
	w.rewards.rolled[i] = RewardStore.DEALT


## While choosing: a pick takes that card, a cancel closes the choice; anything else waits.
## picking a new modifier with the six slots full opens the swap (BuildSlots): the next answer names the held
## modifier it replaces (then the card is taken as a pick), or skips back to the cards.
static func choose(w: World, frame: InputFrame) -> void:
	var i := w.rewards.index_of(w.choosing)
	if i < 0:
		BuildSlots.close_swap(w)
		_resume(w)
		return
	var offer := w.rewards.offer_of(i)
	var replace := -1
	var k := frame.pick - 1
	if BuildSlots.swapping(w) and w.swap_source == BuildSlots.Source.REWARD:
		var s := BuildSlots.swap_answer(w, frame)
		if s == -2:
			return
		k = w.swap_ref
		if k < 0 or k >= offer.size() or w.swap_code != offer[k]:
			BuildSlots.close_swap(w)
			_resume(w)
			return
		BuildSlots.close_swap(w)
		if s < 0:
			return  # skipped: back to the cards
		replace = s
	elif w.rewards.rolled[i] == RewardStore.DEALT:  # Any other answer takes the dealt card
		if frame.pick == InputFrame.PICK_NONE:
			return
		if frame.pick == InputFrame.PICK_CANCEL:
			_resume(w)  # The chest stays shut, unpaid, card kept
			return
		k = 0
	elif frame.pick == InputFrame.PICK_CANCEL:
		_resume(w)
		return
	if k < 0 or k >= offer.size() or not can_afford(w, i):
		return
	# Never silently buy a substitute with a click sent for an obsolete card.
	if (
		not _useful(w, i, offer[k])
		or (replace >= 0 and not BuildSlots.can_replace(w, offer[k], replace))
	):
		_resume(w)
		_deny(w, i)
		return
	if replace < 0 and BuildSlots.needs_swap(w, offer[k]):
		BuildSlots.open_swap(w, offer[k], BuildSlots.Source.REWARD, k)
		return
	_take(w, i, k, replace)
	if not BossReward.another_pick(w, i):  # A later loop's boss altar gives more picks
		w.solids.remove(w, Solids.Kind.REWARD, w.rewards.ids[i])  # Its footprint goes with it
		w.rewards.remove_at(i)
	_resume(w)


## Card k of reward i's offer is taken: the price paid, the PICKUP event, the card applied (into wand slot `replace`
## when the swap named one) and the cursed card's curse (no legendary level-5 rule any more).
static func _take(w: World, i: int, k: int, replace: int) -> void:
	w.shards -= price_of(w, i)
	var idx := w.rewards.offer_of(i)[k]
	var at := w.rewards.pos(i)
	var e := w.emit_event(
		SimEvent.Kind.PICKUP, w.rewards.ids[i], w.actors.ids[0], w.actors.ids[0], at
	)
	e.amount = idx
	if w.rewards.kind[i] == RewardStore.Kind.CHEST:
		var n := RunPowers.copies(w, RunPowers.Kind.FLEET)
		RunPowers.deposit(w, RunPowers.ROCKET_BANK, n * 3)
	Offers.apply(w, idx, replace)  # An item (mod), an ability or a stat card
	Curses.on_pick(w, w.rewards.ids[i], k)  # The cursed card brings its curse


## Back to play: no choice open, and nothing pressed during the choice fires afterwards.
static func _resume(w: World) -> void:
	w.choosing = -1
	for s in w.input_buffer.size():
		w.input_buffer[s] = 0


static func _deny(w: World, i: int) -> void:
	w.reward_denied_id = w.rewards.ids[i]
	w.reward_denied_tick = w.tick
