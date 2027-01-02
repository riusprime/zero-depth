class_name ChallengeRules
extends RefCounted
## Rules shared by the separate, single-descent contracts. New choices use the
## ordinary pick protocol, so saves, controllers and replays agree on the choice.

const IDS: Array[StringName] = [
	&"overdrive",
	&"double_edge",
	&"last_breath",
	&"three_of_a_kind",
	&"kings_guard",
	&"close_quarters",
	&"borrowed_power",
	&"glass_arsenal",
	&"stillwater",
	&"black_ribbon",
	&"inheritance",
	&"reshuffle",
]
const THREE := &"three_of_a_kind"
const LOAN := &"borrowed_power"
const GLASS := &"glass_arsenal"
const RIBBON := &"black_ribbon"
const HEIR := &"inheritance"
const RANDOM := &"reshuffle"
const BORROWED_RANK := 3
const SET_SIZE := 3


static func rank_step(w: World) -> int:
	return 2 if w.challenge_id == GLASS else 1


static func blocked(w: World, code: int) -> bool:
	return w.challenge_id == &"overdrive" and is_form(w, code)


static func form_slot(w: World) -> int:
	# The blade's alternate primary swings are patterns.
	return AttackSlots.FORM if AttackSlots.gun(w) else AttackSlots.PATTERN


static func is_form(w: World, code: int) -> bool:
	return AttackSlots.category(w, code) == form_slot(w)


static func powers(w: World) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in RunPowers.IDS.size():
		if RunPowers.copies(w, k) > 0:
			out.append(k)
	return out


static func power_swap(w: World, code: int) -> bool:
	return (
		w.challenge_id == THREE
		and code >= 0
		and Offers.type_of(code) == Offers.POWER
		and RunPowers.copies(w, Offers.power_of(code)) == 0
		and powers(w).size() >= SET_SIZE
	)


static func replace_power(w: World, code: int, slot: int) -> bool:
	var owned := powers(w)
	var incoming := Offers.power_of(code)
	if slot < 0 or slot >= owned.size() or not RunPowers.can_take(w, incoming):
		return false
	var k := owned[slot]
	w.power_counts[k] = 0
	ChallengeLoadout.clear_stock(w, k)
	return RunPowers.take(w, incoming)


## All content, including the character-specific cards and curse tables, is
## available here. Never open a second draft in the final arena or on Continue.
static func enter(w: World, final_arena: bool) -> void:
	if w.challenge_id == &"overdrive":
		ChallengeLoadout.basic_only(w)
		return
	if final_arena:
		return
	var rng := RngStream.derive(w.seed_value, "challenge:" + String(w.challenge_id))
	match w.challenge_id:
		GLASS:
			if w.floor_index > 1:
				ChallengeLoadout.decay(w)
		RANDOM:
			if w.floor_index > 1:
				ChallengeLoadout.reshuffle(w, rng)
		HEIR:
			if w.floor_index == 1:
				for k in _loan_pool(w, rng).slice(0, 2):
					RunPowers.take(w, k)
			else:
				var own := powers(w)
				if own.size() > 1:
					for k in own:
						w.challenge_offer.append(Offers.power_code(k))
		LOAN:
			for k in _loan_pool(w, rng).slice(0, SET_SIZE):
				w.challenge_offer.append(Offers.power_code(k))
		RIBBON:
			_offer_curses(w, rng)


static func _loan_pool(w: World, rng: RngStream) -> PackedInt32Array:
	var fresh := PackedInt32Array()
	var repeat := PackedInt32Array()
	for k in RunPowers.IDS.size():
		if not RunPowers.can_take(w, k) or RunPowers.copies(w, k) > 0:
			continue
		if w.challenge_history.has(k):
			repeat.append(k)
		else:
			fresh.append(k)
	ChallengeLoadout.shuffle(fresh, rng)
	ChallengeLoadout.shuffle(repeat, rng)
	fresh.append_array(repeat)
	return fresh


static func _offer_curses(w: World, rng: RngStream) -> void:
	var fresh := PackedInt32Array()
	var repeat := PackedInt32Array()
	for c in w.ev.curses.size():
		var t := w.ev.curses[c]
		if t.retired or t.weight <= 0 or not t.is_trade_off() or Curses.owned(w, c):
			continue
		# A mandatory floor pick must always leave the player able to dash.
		if t.effect == Curses.Effect.NO_DASH or t.effect_2 == Curses.Effect.NO_DASH:
			continue
		if w.challenge_history.has(c):
			repeat.append(c)
		else:
			fresh.append(c)
	ChallengeLoadout.shuffle(fresh, rng)
	ChallengeLoadout.shuffle(repeat, rng)
	fresh.append_array(repeat)
	for c in fresh.slice(0, 2):
		w.challenge_offer.append(Offers.curse_code(c))


static func choose(w: World, frame: InputFrame) -> void:
	var index := frame.pick - 1
	if index < 0 or index >= w.challenge_offer.size():
		return
	var code := w.challenge_offer[index]
	match w.challenge_id:
		LOAN:
			var k := Offers.power_of(code)
			w.challenge_history.clear()
			for candidate in w.challenge_offer:
				w.challenge_history.append(Offers.power_of(candidate))
			for n in BORROWED_RANK:
				RunPowers.take(w, k)
			w.challenge_choice = k
		RIBBON:
			var c := Offers.curse_of(code)
			if not Curses.add(w, c):
				return
			w.challenge_choice = c
		HEIR:
			ChallengeLoadout.apply_powers(w, ChallengeLoadout.draft(w, Offers.power_of(code)))
		_:
			return
	w.challenge_offer.clear()
	w.input_buffer.fill(0)


## Save the outcome of an actual departure only. The Crown is part of floor
## five. Its loan lasts through the fight, and the fifth boss pays its boon.
static func depart(w: World, carry: Dictionary, final_arena: bool) -> void:
	var k := w.challenge_choice
	if k < 0:
		return
	if w.challenge_id == RIBBON:
		var curses: PackedInt32Array = carry[&"curses_owned"]
		var at := curses.find(k)
		if at >= 0:
			curses.remove_at(at)
			carry[&"curses_owned"] = curses
			var boons := w.challenge_history.duplicate()
			boons.append(k)
			carry[&"challenge_history"] = boons
	elif w.challenge_id == LOAN and not final_arena:
		var counts: PackedInt32Array = carry[&"power_counts"]
		counts[k] = maxi(0, counts[k] - BORROWED_RANK)
		carry[&"power_counts"] = counts
		carry[&"challenge_history"] = w.challenge_history.duplicate()
		if counts[k] == 0 and carry.has(&"power_bank"):
			var stock: PackedInt32Array = carry[&"power_bank"]
			ChallengeLoadout.clear_bank(stock, k)
			carry[&"power_bank"] = stock


static func hash_into(w: World, h: StateHasher) -> void:
	if (
		w.challenge_choice < 0
		and w.challenge_offer.is_empty()
		and w.challenge_history.is_empty()
		and w.challenge_combat.is_empty()
	):
		return
	h.add_int(w.challenge_choice)
	for values: PackedInt32Array in [w.challenge_offer, w.challenge_history, w.challenge_combat]:
		h.add_int(values.size())
		h.add_ints(values)
