class_name ChallengeLoadout
extends RefCounted
## Changes at a real floor boundary. The original seed and the chosen keeper
## produce the same preview and result without consuming combat or loot RNG.


static func shuffle(values: PackedInt32Array, rng: RngStream) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.range_int(0, i)
		var tmp := values[i]
		values[i] = values[j]
		values[j] = tmp


static func basic_only(w: World) -> void:
	# Continue can carry a pre-restriction form, its folded partner or a
	# pending swap. Remove just the form and let its other ingredient return.
	for code in w.items_owned.duplicate():
		if not ChallengeRules.blocked(w, code):
			continue
		Fusions.unfold(w, code)
		Shop.remove_item(w, code)
		CardLevels.reset(w, code)
		BuildSlots.sync(w)
	if ChallengeRules.blocked(w, w.swap_code):
		BuildSlots.close_swap(w)


static func decay(w: World) -> void:
	for levels: PackedInt32Array in [w.ability_levels, w.spell_levels, w.power_counts]:
		for i in levels.size():
			if levels[i] > 1:
				levels[i] -= 1
	for code in w.items_owned:
		if CardLevels.level(w, code) > 1:
			CardLevels.set_level(w, code, CardLevels.level(w, code) - 1)
	for at in range(0, w.fusions.size(), Fusions.STRIDE):
		var n := at + Fusions.UPGRADES
		w.fusions[n] = maxi(0, w.fusions[n] - 1)
	Modifiers.invalidate(w)


static func clear_bank(bank: PackedInt32Array, k: int) -> void:
	if k == RunPowers.Kind.FLEET and bank.size() > RunPowers.ROCKET_BANK:
		bank[RunPowers.ROCKET_BANK] = 0
	if k == RunPowers.Kind.CHARM and bank.size() > RunPowers.DIE_BANK:
		bank[RunPowers.DIE_BANK] = 0


static func clear_stock(w: World, k: int) -> void:
	clear_bank(w.power_bank, k)
	var s := w.powers
	if s == null:
		return
	match k:
		RunPowers.Kind.FLEET:
			s.rockets = 0
		RunPowers.Kind.CHARM:
			s.die_left = 0
		RunPowers.Kind.VALVE:
			s.valve = 0
		RunPowers.Kind.CROSS:
			s.sequence = 0
			s.barrels_until = 0
		RunPowers.Kind.BELL:
			s.bell_ready = false
		RunPowers.Kind.SENTENCE:
			s.links.clear()


## A deterministic matching, rather than a greedy draw. An early low-level
## slot can yield a large-cap card when a later high-level slot needs it.
## Each row ends with its current identity as a legal fallback.
static func _assign(
	row: int, choices: Array[PackedInt32Array], used: Dictionary, seen: Dictionary
) -> bool:
	for k in choices[row]:
		if seen.has(k):
			continue
		seen[k] = true
		if not used.has(k) or _assign(used[k], choices, used, seen):
			used[k] = row
			return true
	return false


static func _matching(choices: Array[PackedInt32Array]) -> PackedInt32Array:
	var used := {}
	var out := PackedInt32Array()
	out.resize(choices.size())
	for i in choices.size():
		if not _assign(i, choices, used, {}):
			return PackedInt32Array()
	for k: int in used:
		out[used[k]] = k
	return out


static func draft(w: World, keep := -1) -> PackedInt32Array:
	var rng := RngStream.derive(w.seed_value, "challenge:passives:%d" % keep)
	var owned := ChallengeRules.powers(w)
	var choices: Array[PackedInt32Array] = []
	for k in owned:
		var fresh := PackedInt32Array()
		var familiar := PackedInt32Array()
		if k != keep:
			for j in RunPowers.IDS.size():
				if j == k or j == keep or RunPowers.CAP[j] < RunPowers.copies(w, k):
					continue
				if not RunPowers.can_take(w, j, true):
					continue
				if owned.has(j):
					familiar.append(j)
				else:
					fresh.append(j)
		shuffle(fresh, rng)
		shuffle(familiar, rng)
		fresh.append_array(familiar)
		fresh.append(k)
		choices.append(fresh)
	var result := _matching(choices)
	var out := w.power_counts.duplicate()
	if result.size() != owned.size():
		return out
	out.fill(0)
	for i in result.size():
		var j := result[i]
		if j >= out.size():
			out.resize(RunPowers.CAP.size())
		out[j] = RunPowers.copies(w, owned[i])
	return out


static func apply_powers(w: World, counts: PackedInt32Array) -> void:
	for k in ChallengeRules.powers(w):
		if k >= counts.size() or counts[k] == 0:
			clear_stock(w, k)
	w.power_counts = counts
	if not counts.is_empty():
		PowerState.ensure(w)


static func reshuffle(w: World, rng: RngStream) -> void:
	_switch_utility(w)
	_exchange_fusions(w, rng)
	# Pick the form first so the compatibility table describes the new weapon.
	_cards(w, rng, true)
	_cards(w, rng, false)
	w.combos_owned = Engines.combos_for(w.combo_tables, w.items_owned)
	w.set_items_owned(w.items_owned)
	_spells(w, rng)
	apply_powers(w, draft(w))


static func _switch_utility(w: World) -> void:
	for code in w.items_owned:
		var it := w.item_tables[code]
		if it.requires_utility >= 0 or it.requires_ability >= 0:
			return
	for s in w.ability_owned.size():
		var held := w.ability_owned[s]
		if not w.ability_tables[held].is_utility():
			continue
		for k in w.ability_tables.size():
			var alt := w.ability_tables[k]
			if k != held and alt.is_utility() and alt.offered and not alt.retired:
				w.ability_owned[s] = k
				return


static func _cards(w: World, rng: RngStream, form: bool) -> void:
	var owned := w.items_owned.duplicate()
	var levels := w.card_levels.duplicate()
	var slots := w.mod_slots.duplicate()
	var codes := PackedInt32Array()
	var choices: Array[PackedInt32Array] = []
	for code in slots:
		if not CardLevels.is_card(w, code) or Fusions.primary_at(w, code) >= 0:
			continue
		if (AttackSlots.category(w, code) == AttackSlots.FORM) == form:
			codes.append(code)
	for code in codes:
		var fresh := PackedInt32Array()
		var familiar := PackedInt32Array()
		var level := CardLevels.level(w, code)
		for j in w.item_tables.size():
			if j == code or not CardLevels.is_card(w, j) or not BuildSlots.is_modifier(w, j):
				continue
			if owned.has(j) and not codes.has(j):
				continue
			if AttackSlots.category(w, code) != AttackSlots.category(w, j):
				continue
			if CardLevels.cap(w, j) < level or not ItemPool.usable(w, j):
				continue
			if codes.has(j):
				familiar.append(j)
			else:
				fresh.append(j)
		shuffle(fresh, rng)
		shuffle(familiar, rng)
		fresh.append_array(familiar)
		fresh.append(code)
		choices.append(fresh)
	var result := _matching(choices)
	if result.size() != codes.size():
		return
	for code in codes:
		CardLevels.reset(w, code)
	for i in codes.size():
		var prev := codes[i]
		var code := result[i]
		w.items_owned[owned.find(prev)] = code
		w.mod_slots[slots.find(prev)] = code
		if prev < levels.size() and levels[prev] > 1:
			CardLevels.set_level(w, code, levels[prev])
	Modifiers.invalidate(w)


## Reroll a fusion as a unit. Retain both ingredient levels and its distinct
## upgrade ledger, and leave the old recipe when no compatible pair exists.
static func _exchange_fusions(w: World, rng: RngStream) -> void:
	for at in range(0, w.fusions.size(), Fusions.STRIDE):
		var a := w.fusions[at + Fusions.PRIMARY]
		var b := w.fusions[at + Fusions.SECONDARY]
		var lv_a := w.fusions[at + Fusions.PRIMARY_LEVEL]
		var lv_b := w.fusions[at + Fusions.SECONDARY_LEVEL]
		var recipes := PackedInt32Array()
		for r in FusionRecipes.ROWS.size():
			if r != w.fusions[at] and FusionRecipes.gun(r) == AttackSlots.gun(w):
				recipes.append(r)
		shuffle(recipes, rng)
		for r in recipes:
			var first := FusionRecipes.code(w, FusionRecipes.primary(r))
			var second := FusionRecipes.code(w, FusionRecipes.secondary(r))
			if first < 0 or second < 0 or w.items_owned.has(first) or w.items_owned.has(second):
				continue
			if AttackSlots.category(w, first) != AttackSlots.category(w, a):
				continue
			if CardLevels.cap(w, first) < lv_a or CardLevels.cap(w, second) < lv_b:
				continue
			if not ItemPool.usable(w, first) or w.locked_items.has(second):
				continue
			var owned := w.items_owned.find(a)
			var slot := w.mod_slots.find(a)
			var partner := w.items_owned.find(b)
			if mini(mini(owned, slot), partner) < 0:
				break
			w.items_owned[owned] = first
			w.mod_slots[slot] = first
			if not ItemPool.usable(w, second):
				w.items_owned[owned] = a
				w.mod_slots[slot] = a
				continue
			w.items_owned[partner] = second
			CardLevels.reset(w, a)
			CardLevels.reset(w, b)
			CardLevels.set_level(w, first, lv_a)
			CardLevels.set_level(w, second, lv_b)
			w.fusions[at] = r
			w.fusions[at + Fusions.PRIMARY] = first
			w.fusions[at + Fusions.SECONDARY] = second
			break


static func _spells(w: World, rng: RngStream) -> void:
	var choices: Array[PackedInt32Array] = []
	for held in w.spell_slots:
		var row := PackedInt32Array()
		for t in w.spell_tables:
			if t.spell != held and Spells.unlocked(w, t):
				row.append(t.spell)
		shuffle(row, rng)
		row.append(held)
		choices.append(row)
	var result := _matching(choices)
	if result.size() == w.spell_slots.size():
		w.spell_slots = result
		if not result.has(Spells.RUNE_BEETLE) and w.powers != null:
			w.powers.coatings.clear()
		for k in result:
			if Spells.neutral(k):
				PowerState.ensure(w)
