class_name Fusions
extends RefCounted
## A fused wand slot keeps its original primary code. The partner remains owned exactly once
## for element stacks, pairs, spells and carries, but is no longer a slot or an independent offer.
## Packed for RunCarry, snapshots and hashes. The permanent IDs are FusionRecipes.ROWS.

const STRIDE := 6
const PRIMARY := 1
const SECONDARY := 2
const PRIMARY_LEVEL := 3
const SECONDARY_LEVEL := 4
const UPGRADES := 5
const BASE_UPGRADES := 4


static func primary_at(w: World, code: int) -> int:
	for at in range(0, w.fusions.size(), STRIDE):
		if w.fusions[at + PRIMARY] == code:
			return at
	return -1


static func secondary_at(w: World, code: int) -> int:
	for at in range(0, w.fusions.size(), STRIDE):
		if w.fusions[at + SECONDARY] == code:
			return at
	return -1


static func embedded(w: World, code: int) -> bool:
	return not w.fusions.is_empty() and secondary_at(w, code) >= 0


## A stolen fusion disables both halves. A Blade fusion must be on the root swing.
## The Gun compiles its Form first even when physically right of a trigger.
static func active(w: World, recipe: int) -> int:
	for at in range(0, w.fusions.size(), STRIDE):
		if w.fusions[at] != recipe:
			continue
		var code := w.fusions[at + PRIMARY]
		if not w.mod_slots.has(code) or WandLock.off(w, code):
			return -1
		if not FusionRecipes.gun(recipe) and not before_cut(w, code):
			return -1
		return at
	return -1


static func before_cut(w: World, code: int) -> bool:
	for item in w.mod_slots:
		if item == code:
			return true
		if Wand.trigger_of(w, item) >= 0 and not WandLock.off(w, item):
			return false
	return false


static func level(w: World, at: int) -> int:
	return w.fusions[at + PRIMARY_LEVEL] + w.fusions[at + UPGRADES]


## Even a form normally limited to one can be improved after forging it.
static func cap(w: World, at: int) -> int:
	var steps := BASE_UPGRADES + CardLevels.overlevel_room(w)
	# Each Roost step recruits one more feather. There is no 33rd mark in the field.
	if w.fusions[at] == FusionRecipes.Recipe.STORM_ROOST:
		steps = mini(steps, FusionArsenal.FEATHER_LIMIT - FusionArsenal.BASE_FEATHERS)
	return w.fusions[at + PRIMARY_LEVEL] + steps


## A fusion begins its own upgrade track at the stored primary's invested level. A stage
## ceiling of two allows one upgrade even if the primary already reached a higher level.
static func offer_cap(w: World, at: int, ceiling := -1) -> int:
	var pace := ceiling if ceiling > 0 else LootPacing.ceiling(w)
	if pace >= CardLevels.MAX_LEVEL:
		return cap(w, at)
	return w.fusions[at + PRIMARY_LEVEL] + maxi(0, pace - 1)


static func upgrade(w: World, at: int) -> bool:
	if level(w, at) >= cap(w, at) or WandLock.off(w, w.fusions[at + PRIMARY]):
		return false
	w.fusions[at + UPGRADES] += mini(ChallengeRules.rank_step(w), cap(w, at) - level(w, at))
	Modifiers.invalidate(w)
	return true


static func read(w: World, at: int) -> Dictionary:
	var recipe := w.fusions[at]
	return {
		"id": FusionRecipes.id(recipe),
		"primary": FusionRecipes.primary(recipe),
		"secondary": FusionRecipes.secondary(recipe),
		"primary_key": Offers.item_keys(w, w.item_tables[w.fusions[at + PRIMARY]])[0],
		"secondary_key": Offers.item_keys(w, w.item_tables[w.fusions[at + SECONDARY]])[0],
		"primary_level": w.fusions[at + PRIMARY_LEVEL],
		"secondary_level": w.fusions[at + SECONDARY_LEVEL],
		"upgrades": w.fusions[at + UPGRADES],
		"level": level(w, at),
		"max_level": cap(w, at),
		"desc_key": FusionRecipes.key(recipe, "_DESC"),
		"gain_key": FusionRecipes.key(recipe, "_UP"),
	}


## Give the visible card a single identity for pause, builds, Codex, shop, picks and swaps.
static func face(w: World, code: int, info: Dictionary) -> Dictionary:
	var at := primary_at(w, code)
	if at < 0:
		return info
	var recipe := w.fusions[at]
	info.id = FusionRecipes.id(recipe)
	info.name_key = FusionRecipes.key(recipe)
	info.desc_key = FusionRecipes.key(recipe, "_DESC")
	info.rarity = Offers.LEGENDARY
	info.wand = true
	info.max_level = cap(w, at)
	info.held_level = level(w, at)
	info.level = mini(int(info.held_level) + ChallengeRules.rank_step(w), int(info.max_level))
	info.base_max = w.fusions[at + PRIMARY_LEVEL] + BASE_UPGRADES
	info.fusion = read(w, at)
	return info


## Embedded elements compile next to their host, once. Fused traits are replaced by the
## recipe's attack. Including the old Mine, Split, Echo or Fissure would run both effects.
static func add_element(w: World, code: int, mods: Array[ModifierTable]) -> void:
	var at := primary_at(w, code)
	if at < 0:
		return
	var partner := w.fusions[at + SECONDARY]
	if AttackSlots.category(w, partner) == AttackSlots.ELEMENT:
		for m in w.item_tables[partner].modifiers:
			mods.append(m.at(CardLevels.base_level(w, partner)))


## Only the confirmed shrine transaction calls this, after rechecking the live ingredients.
static func fold(w: World, recipe: int, a: int, b: int) -> void:
	w.fusions.append_array([recipe, a, b, CardLevels.level(w, a), CardLevels.level(w, b), 0])
	# Removing one partner leaves the order of every surviving slot intact.
	w.mod_slots.remove_at(w.mod_slots.find(b))
	_retarget_offers(w, a, b)
	w.refresh_build(false)


## A reserved upgrade can survive leaving a room or closing the shop. Fold it into a fusion
## upgrade too. If the same choice already contains the primary, retain choice diversity.
static func _retarget_offers(w: World, a: int, b: int) -> void:
	# Each row contains card codes only. A floor pickup and a core are independent offers.
	_retarget(w, a, b, w.shop.offer, maxi(1, w.shop.offer.size()))
	_retarget(w, a, b, w.ev.roll_card, Events.MAX_CHOICES)
	_retarget(w, a, b, w.cores.card, 1)
	_retarget(w, a, b, w.pickups.item, 1)
	_retarget(w, a, b, w.rewards.offer, RewardStore.OFFER_SLOTS, true)


static func _retarget(
	w: World, a: int, b: int, codes: PackedInt32Array, width: int, reward := false
) -> void:
	for k in codes.size():
		if codes[k] != b:
			continue
		var row := k / width
		var start := row * width
		var target := a
		if width > 1 and codes.slice(start, start + width).has(a):
			var spare := ItemPool.available(w)
			if not spare.is_empty():
				target = spare[0]  # Legal, unreserved and deterministic. No extra random draw.
		codes[k] = target
		if reward:
			# The jackpot list stores (reward ID, card code) pairs, including previously
			# claimed jackpots. Change only the code tied to this exact offer.
			for j in range(1, w.loot_jackpots.size(), 2):
				if w.loot_jackpots[j - 1] == w.rewards.ids[row] and w.loot_jackpots[j] == b:
					w.loot_jackpots[j] = target


## A swap drops the whole recipe and its live attack, including the hidden half. Return the
## partner for the caller's single ownership and pair rebuild.
static func unfold(w: World, code: int) -> int:
	var at := primary_at(w, code)
	if at < 0:
		return -1
	var b := w.fusions[at + SECONDARY]
	w.forge.clear_recipe(w.fusions[at])
	for k in STRIDE:
		w.fusions.remove_at(at)
	CardLevels.reset(w, b)
	return b
