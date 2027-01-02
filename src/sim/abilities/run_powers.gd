class_name RunPowers
extends RefCounted

## Independent reward family. Codes and ownership are separate from item
## tables, so old saves keep both historical and character-specific indices.
enum Kind {
	BELL, CROSS, NEEDLES, SENTENCE, VALVE, HOSPITAL, CUT, FLEET, CHARM, FLYWHEEL, MIRROR, LIGHT
}
const IDS: Array[StringName] = [
	&"bellringer",
	&"crossfire",
	&"wall_of_needles",
	&"passing_sentence",
	&"pressure_valve",
	&"field_hospital",
	&"draw_cut",
	&"treasure_fleet",
	&"bad_luck_charm",
	&"flywheel",
	&"blood_mirror",
	&"last_light"
]
const CAP := [8, 6, 8, 6, 8, 6, 6, 20, 12, 4, 4, 3]
const WEIGHT := [9, 8, 7, 9, 8, 7, 8, 7, 6, 7, 7, 6]
const ALTAR_ODDS := 270
const SHOP_ODDS := 220
const BELL_WAIT := 90
const CROSS_GAP := 60
const CROSS_NEED := 8
const CROSS_TIME := 120
const LINK_TIME := 120
const CUT_TIME := 60
const BLOCK_TIME := 60
const ROCKET_BANK := 0
const DIE_BANK := 1
const ROLL_SERIAL := 2
const UNIT := [1, 1, 4, 1, 1, 1, 1, 3, 1, 12, 2, 1]


static func copies(w: World, k: int) -> int:
	if k < 0 or k >= w.power_counts.size() or k >= CAP.size():
		return 0
	return clampi(w.power_counts[k], 0, CAP[k])


static func bank(w: World, k: int) -> int:
	return w.power_bank[k] if k >= 0 and k < w.power_bank.size() else 0


static func deposit(w: World, k: int, n: int) -> void:
	if n <= 0:
		return
	if w.power_bank.size() < 3:
		w.power_bank.resize(3)
	w.power_bank[k] = mini(1 << 28, w.power_bank[k] + n)


## While the beacon is charging, a shop or altar cannot consume its last
## available rank. Lower ranks remain available as long as another still fits.
static func _reserved(w: World, k: int) -> bool:
	var at := w.ev.defend * Events.MAX_CHOICES
	return (
		at >= 0
		and at < w.ev.roll_card.size()
		and w.ev.roll_card[at] == Offers.power_code(k)
		and next_rank(w, k) >= CAP[k]
	)


static func take(w: World, k: int) -> bool:
	if k < 0 or k >= CAP.size() or copies(w, k) >= CAP[k] or _reserved(w, k):
		return false
	if w.challenge_id == &"three_of_a_kind" and ChallengeRules.power_swap(w, Offers.power_code(k)):
		return false
	var width := CAP.size() if k >= Kind.FLYWHEEL else int(Kind.FLYWHEEL)
	if w.power_counts.size() < width:
		w.power_counts.resize(width)
	w.power_counts[k] = next_rank(w, k)
	PowerState.ensure(w)
	return true


static func familiar(w: World) -> bool:
	return "campaign" in w and w.get("campaign") == true


static func weapon(w: World) -> bool:
	return PlayerBuild.has_gun(w) or PlayerBuild.has_blade(w) or familiar(w)


static func next_rank(w: World, k: int) -> int:
	var held := copies(w, k)
	return mini(held + ChallengeRules.rank_step(w), CAP[k]) if held > 0 else 1


static func can_take(w: World, k: int, exchanging := false) -> bool:
	if k < 0 or k >= CAP.size() or w.trial_spells != null:
		return false
	if not exchanging and (copies(w, k) >= CAP[k] or _reserved(w, k)):
		return false
	if k >= Kind.FLYWHEEL and (w.reward_powers & (1 << k)) == 0:
		return false
	if k == Kind.HOSPITAL:
		return w.reward_table != null and (w.reward_table.heal_orb_meter > 0 or w.orbs.size() > 0)
	if not weapon(w):
		return false
	match k:
		Kind.NEEDLES:
			if not PlayerBuild.has_gun(w) or familiar(w):
				return false
			# Wisp projectiles and detonations have no direct shot into a solid.
			var form := AttackSlots.form_id(w)
			return form in [&"", &"orbs", &"laser", &"seekers", &"glaive"]
		Kind.CROSS:
			if PlayerBuild.has_blade(w) or familiar(w):
				return true
			var spec := Modifiers.bolt(w)
			if spec == null:
				return false
			var gap := ItemEffects.shot_period_milli_of(w, spec, 0)
			if gap < CROSS_GAP * 1000:
				return true
			if spec.ramp_permille <= 0 or gap > spec.ramp_reset_ticks * 1000:
				return false
			return (
				ItemEffects.shot_period_milli_of(w, spec, spec.ramp_cap_permille) < CROSS_GAP * 1000
			)
		Kind.CUT:
			return PlayerBuild.has_blade(w) and not familiar(w)
		Kind.VALVE:
			return w.heat != null and w.heat.table.perfect_vent_milli < w.heat.table.max_milli()
		Kind.FLEET:
			return (
				w.reward_table != null
				and (w.reward_table.chests_max > 0 or w.reward_table.extra_chest_permille > 0)
			)
		Kind.CHARM:
			return (
				w.gamble_table != null
				and Gamble.fail_permille(w) > 0
				and (
					(Gamble.present(w) and not Gamble.spent(w))
					or w.gamble_table.floor_chance_permille > 0
				)
			)
	return true


static func info(w: World, k: int) -> Dictionary:
	var id := IDS[k]
	var key := "POWER_" + String(id).to_upper()
	var held := copies(w, k)
	return {
		"type": Offers.POWER,
		"id": id,
		"kind": k,
		"name_key": StringName(key),
		"desc_key": StringName(key + "_DESC"),
		"gain_key": StringName(key + "_GAIN"),
		"rarity": 1,
		"level": next_rank(w, k),
		"held_level": held,
		"max_level": CAP[k],
		"amount": UNIT[k] * next_rank(w, k)
	}


static func forecast(w: World, k: int) -> Dictionary:
	var held := copies(w, k)
	var level := next_rank(w, k)
	return {
		"kind": CardForecast.KIND_LEVEL,
		"old": held,
		"new": level,
		"stat": -1,
		"before_count": held * UNIT[k],
		"after_count": level * UNIT[k]
	}


## Offer at most one passive. Respect the only compatible wand pick, the
## first fresh ability, jackpots, spells, Starbound cards and pending stock.
static func into_offer(w: World, i: int, out: PackedInt32Array, shop := false) -> PackedInt32Array:
	if out.is_empty() or w.trial_spells != null or not Offers.enabled(w):
		return out
	var serial := w.shop.rerolls if shop else w.rewards.ids[i]
	var key := "loot:power:%d:%d:%d:%d" % [w.loop, w.floor_index, int(shop), serial]
	var rng := RngStream.derive(w.seed_value, key)
	var chance := SHOP_ODDS if shop else ALTAR_ODDS
	if w.challenge_id == &"borrowed_power":
		chance /= 2
	if not rng.chance_permille(chance):
		return out
	var fits := 0
	for c in out:
		if LootPacing.compatible(w, c):
			fits += 1
	var index := -1
	for j in range(out.size() - 1, -1, -1):
		var code := out[j]
		if Offers.type_of(code) not in [Offers.MOD, Offers.STAT]:
			continue
		if (
			not shop
			and (
				LootPacing.is_jackpot(w, serial, code)
				or (fits == 1 and LootPacing.compatible(w, code))
			)
		):
			continue
		if int(Offers.info(w, code).get("rarity", 0)) >= Offers.EPIC:
			continue
		index = j
		break
	if index < 0:
		return out
	var weights := PackedInt32Array()
	for k in IDS.size():
		var code := Offers.power_code(k)
		var usable := (
			can_take(w, k) and not w.rewards.offer.has(code) and not w.shop.offer.has(code)
		)
		weights.append(WEIGHT[k] if usable else 0)
	var k := Offers.pick(rng, weights)
	if k >= 0:
		out[index] = Offers.power_code(k)
	return out


static func _status(n: int, current: int, limit: int, ticks: int, ready: bool) -> Dictionary:
	return {"copies": n, "current": current, "max": limit, "ticks": maxi(0, ticks), "ready": ready}


static func status(w: World) -> Dictionary:
	var out := {}
	var s := w.powers
	if s != null:
		for k in IDS.size():
			var n := copies(w, k)
			if n <= 0:
				continue
			match k:
				Kind.BELL:
					var age := s.clock - s.last_attack
					out[IDS[k]] = _status(
						n,
						mini(age, BELL_WAIT),
						BELL_WAIT,
						BELL_WAIT - age,
						s.bell_ready or age >= BELL_WAIT
					)
				Kind.CROSS:
					out[IDS[k]] = _status(
						n,
						s.sequence,
						CROSS_NEED,
						s.barrels_until - s.clock,
						s.clock < s.barrels_until
					)
				Kind.NEEDLES:
					out[IDS[k]] = _status(n, s.needles.size(), n * 4, 0, not s.needles.is_empty())
				Kind.SENTENCE:
					out[IDS[k]] = _status(
						n, s.links.size(), n + 1, s.link_until - s.clock, s.links.size() > 1
					)
				Kind.VALVE:
					out[IDS[k]] = _status(n, s.valve, n, 0, PowerCombat.can_vent(w))
				Kind.HOSPITAL:
					var active := PowerGuard.orb(w) >= 0
					var ticks := (
						0 if s.blocked_at.is_empty() else BLOCK_TIME + s.blocked_at[0] - s.clock
					)
					out[IDS[k]] = _status(
						n,
						maxi(0, n - s.blocked_at.size()),
						n,
						ticks,
						active and s.blocked_at.size() < n
					)
				Kind.CUT:
					out[IDS[k]] = _status(
						n, int(s.draw_id >= 0), 1, s.draw_until - s.clock, s.draw_id >= 0
					)
				Kind.FLYWHEEL:
					out[IDS[k]] = _status(n, s.spokes, 5, 0, s.spokes == 4)
				Kind.MIRROR:
					out[IDS[k]] = _status(n, s.mirror, 0, 0, s.mirror > 0)
				Kind.LIGHT:
					var wait := PrizeCombat.recharge(n)
					out[IDS[k]] = _status(
						n, mini(wait, s.light_ticks), wait, wait - s.light_ticks, s.light_ready
					)
				Kind.FLEET, Kind.CHARM:
					var amount := bank(w, ROCKET_BANK if k == Kind.FLEET else DIE_BANK)
					out[IDS[k]] = _status(n, amount, 0, 0, amount > 0)
	for i in w.spell_slots.size():
		var k := w.spell_slots[i]
		if not Spells.neutral(k):
			continue
		var t := Spells.table(w, k)
		if t == null:
			continue
		var ticks := w.spell_cd[i] if i < w.spell_cd.size() else 0
		var level := Spells.level(w, k)
		var limit := SpellTable.at_i(t.count, level)
		var current := 0
		if s != null:
			if k == Spells.SECOND_HAND:
				current = s.hands.size()
				if s.record_until > s.clock:
					ticks = s.record_until - s.clock
			elif k == Spells.RUNE_BEETLE:
				current = s.coatings.size()
				limit = 2 if level >= 4 else 1
		out[t.id] = _status(level, current, limit, ticks, ticks == 0)
	return out


static func hash_into(w: World, h: StateHasher) -> void:
	h.add_ints(w.power_counts)
	h.add_ints(w.power_bank)
	if w.powers != null:
		w.powers.hash_into(h)
