class_name CardForecast
extends RefCounted
## What taking card `code`
## changes, as one before → after pair, worked out by the same sim steps the take runs (EI-07: a forecast calls the
## outcome's own function), so the card's numbers are the numbers you get:
## - a stat card: the stat's shown value now and after one card (Stats.card_amount, Stats.stepped within the cap;
##   Stats.max_hp_at for HP, effective crit chance and multiplier, per mille otherwise). v0.8.0 SG (owner O91,
##   "Show actual marginal gains on cards"): damage shows the additive bucket (Stats.bucket_at: the damage stat and
##   Hoarder's bonus now, Onrush's movement left out), attack speed the weapon attack's rate after the curve with its
##   wand bonus and Heavy Hands counted (AttackRate.weapon_rate_at); the step within the loop's cap
##   (Stats.cap_of), and an attack-speed card past the curve's top (loop 2 on) also gives the damage bucket now and
##   after ("dmg_old", "dmg_new": Stats.bucket_at with the stat's overflow);
## - Starbound cards use effective stacks, including Supernova. Timed bonuses show the new cap and amount per event.
## - an ability card: its level now (0: new) and after (Abilities.level_after);
## - a wand card: its level now (0: not held) and after (CardLevels.level_after; the boss's altar's
##   level-5 rule is gone, so every source takes it one level up); and its overlevel multiplier now and
##   after ("over_old", "over_new", per mille: CardLevels.overlevel_permille, the compile's own; 1000 below its max);
## - any other card (a passive mod, a trigger, a curse): no number (KIND_NONE).
## gain(): a stat card's shown amount, the forecast's new − old for attack speed (what the card really adds after
## the curve), else the card's amount (Offers.info's "amount", the card's sentence).
## Pure: it reads the world and writes nothing.

const KIND_NONE := 0
const KIND_LEVEL := 1
const KIND_PERMILLE := 2
const KIND_HP := 3


## {kind, old, new, stat (the Stats.Stat, or -1)} for card `code` taken from reward index `_reward` (-1: not from
## a reward, e.g. the shop; no source changes the forecast any more, the argument stays for the callers).
static func of(w: World, code: int, _reward: int = -1) -> Dictionary:
	var out := {"kind": KIND_NONE, "old": 0, "new": 0, "stat": -1}
	match Offers.type_of(code):
		Offers.STAT:
			var s := Offers.stat_of(code)
			var t := Stats.table(w, s)
			if t == null:
				return out
			var v := Stats.value(w, s)
			var amount := Stats.card_amount(w, s, Offers.rarity_of(code))
			var after := Stats.stepped(t, s, v, amount, Stats.cap_of(w, s, t))  # The loop's cap
			out["stat"] = s
			if s == Stats.Stat.MAX_HP:
				out["kind"] = KIND_HP
				out["old"] = Stats.max_hp(w)
				var rarity := Offers.rarity_of(code)
				after = Stats.hp_step(w, v, amount, rarity)
				out["new"] = Stats.max_hp_at(w, after, rarity)
				out["heal"] = maxi(0, int(out["new"]) - int(out["old"]))
				out["hp_old"] = w.actors.hp[0]
				out["hp_new"] = w.actors.hp[0] + int(out["heal"])
			elif s == Stats.Stat.CRIT_CHANCE or s == Stats.Stat.CRIT_DAMAGE:
				var chance := s == Stats.Stat.CRIT_CHANCE
				out["kind"] = KIND_PERMILLE
				out["old"] = Stats.crit_chance(w) if chance else Stats.crit_mult(w)
				out["new"] = (
					Stats.crit_chance_at(w, after) if chance else Stats.crit_mult_at(w, after)
				)
				out["crit"] = critical(
					w,
					int(out["new"]) if chance else Stats.crit_chance(w),
					Stats.crit_mult(w) if chance else int(out["new"])
				)
			elif s == Stats.Stat.DAMAGE and w.challenge_id == &"overdrive":
				var extra := AttackRate.converted(w, after) - AttackRate.converted(w, v)
				var speed := Stats.value(w, Stats.Stat.ATTACK_SPEED)
				out["stat"] = Stats.Stat.ATTACK_SPEED
				out["kind"] = KIND_PERMILLE
				out["old"] = AttackRate.weapon_rate_at(w, speed)
				out["new"] = AttackRate.weapon_rate_at(w, speed + extra)
			elif s == Stats.Stat.DAMAGE:  # The bucket (without Onrush's movement)
				out["kind"] = KIND_PERMILLE
				out["old"] = Stats.bucket_at(w, v, false)
				out["new"] = Stats.bucket_at(w, after, false)
			elif s == Stats.Stat.ATTACK_SPEED:  # The weapon attack's rate after the curve
				out["kind"] = KIND_PERMILLE
				out["old"] = AttackRate.weapon_rate_at(w, v)
				out["new"] = AttackRate.weapon_rate_at(w, after)
				if AttackRate.overflow_at(w, after) > 0:  # Past the curve's top, the damage bucket
					var d := Stats.value(w, Stats.Stat.DAMAGE)
					out["dmg_old"] = Stats.bucket_at(w, d, false, v)
					out["dmg_new"] = Stats.bucket_at(w, d, false, after)
			else:
				out["kind"] = KIND_PERMILLE
				out["old"] = Stats.total_at(w, s, v)
				out["new"] = Stats.total_at(w, s, after)
		Offers.ABILITY:
			var idx := Offers.ability_of(code)
			out["kind"] = KIND_LEVEL
			out["old"] = Abilities.level_of(w, idx)
			out["new"] = Abilities.level_after(w, idx)
			if idx < 0 or idx >= w.ability_tables.size():
				return out
			var t := w.ability_tables[idx]
			var level := int(out["new"])
			match t.kind:
				AbilityTable.Kind.AEGIS:
					out["detail"] = &"UI_PICK_AEGIS"
					out["args"] = [t.extra(level)]
					out["cooldown"] = Stats.cooldown(w, t.cooldown_at(level))
				AbilityTable.Kind.BLINK:
					out["detail"] = &"UI_PICK_BLINK"
					out["args"] = [t.extra(level)]
					out["cooldown"] = Stats.cooldown(w, t.cooldown_at(level))
				AbilityTable.Kind.COMBO_SWORD:
					out["detail"] = &"UI_PICK_SWORD"
					out["args"] = [t.damage_permille(level) / 10, t.radius_permille(level) / 10]
		Offers.STARBOUND:
			var k := Offers.starbound_of(code)
			var card := Starbound.table(w, k)
			if card == null:
				return out
			var held := Starbound.stacks(w, k)
			var after := held + Starbound.copy_size(w)
			out["starbound"] = k
			out["kind"] = KIND_PERMILLE
			out["old"] = card.amount * held
			out["new"] = card.amount * after
			match k:
				Starbound.RISING_EDGE, Starbound.FERVOUR:
					# Each event affects every effective stack. Copies never extend the timer.
					out["per_event"] = card.amount * after
					out["old"] = card.cap * held
					out["new"] = card.cap * after
				Starbound.ECHO_CAST:
					out["old"] = mini(card.cap * 1000, card.amount * held)
					out["new"] = mini(card.cap * 1000, card.amount * after)
				Starbound.ARC_JUMP:
					out["kind"] = KIND_LEVEL
		Offers.POWER:
			return RunPowers.forecast(w, Offers.power_of(code))
		Offers.SPELL:  # A spell's level now (0: new) and after (Spells.level_after, the take's own)
			var k := Offers.spell_of(code)
			out["kind"] = KIND_LEVEL
			out["old"] = Spells.level(w, k)
			out["new"] = Spells.level_after(w, k)
			var t := Spells.table(w, k)
			if t != null and int(out["old"]) > 0 and not t.damage.is_empty():
				out["base_before"] = SpellTable.at_i(t.damage, int(out["old"]))
				out["base_after"] = SpellTable.at_i(t.damage, int(out["new"]))
		Offers.MOD:
			var fusion := Fusions.primary_at(w, code)
			if fusion >= 0:
				out["kind"] = KIND_LEVEL
				out["old"] = Fusions.level(w, fusion)
				out["new"] = CardLevels.level_after(w, code)
				out["fusion"] = Fusions.read(w, fusion)
				return out
			if CardLevels.ranks(w, code):
				var held := CardLevels.level(w, code) if w.items_owned.has(code) else 0
				out["kind"] = KIND_LEVEL
				out["old"] = held
				out["new"] = CardLevels.level_after(w, code)
				# Past its max a level is an overlevel: its main number now and after, per mille (the
				# compile's own CardLevels.overlevel_permille)
				var base := CardLevels.max_level(w, code)
				out["over_old"] = CardLevels.overlevel_permille(w, code, maxi(0, held - base))
				out["over_new"] = CardLevels.overlevel_permille(
					w, code, maxi(0, int(out["new"]) - base)
				)
				_wand_detail(w, code, out, base)
	return out


## Describe the actual held modifier, without forecasting another purchase.
## An upgrade preview shows old → new. A loss only shows the held value.
static func held_detail(w: World, idx: int) -> Dictionary:
	var rank := CardLevels.level(w, idx)
	var base := CardLevels.max_level(w, idx)
	var over := CardLevels.overlevel_now(w, idx)
	var out := {"old": rank - 1, "new": rank, "over_old": 1000, "over_new": over}
	_wand_detail(w, idx, out, base)
	if out.has("factors"):
		out["factors"] = [out["factors"].back()]
		out["detail"] = StringName(String(out["detail"]).replace("UI_NEXT_", "DEVOUR_HELD_"))
	return out


## Base card values before form and lane limits. Percents are in basis points.
static func _keeper_detail(id: StringName, rank: int, over: int, out: Dictionary) -> void:
	var bonus := KeeperWandCards.bonus_bp(id, rank, over)
	match id:
		&"gun_accelerator", &"gun_expansion":
			if over > 1000:
				out["detail"] = &"UI_WAND_PEAK"
				out["percent_bp"] = [roundi(10000000.0 / mini(2000, over))]
			elif id == &"gun_accelerator":
				out["detail"] = &"UI_WAND_SPEED"
				out["percent_bp"] = [7500, [17500, 22500, 30000][rank - 1]]
			else:
				out["detail"] = &"UI_WAND_SIZE"
				out["percent_bp"] = [6500 - 500 * rank, 10000 + 5000 * rank]
		&"gun_shotgun":
			out["detail"] = &"UI_WAND_FAN"
			out["count"] = 1 + 2 * rank
			out["percent_bp"] = [10000 + bonus, [7000, 6000, 5500][rank - 1]]
		&"gun_burst":
			out["detail"] = &"UI_WAND_BEATS"
			out["count"] = rank + 2
			out["percent_bp"] = [10000 + bonus]
		&"gun_rewind":
			out["detail"] = &"UI_WAND_RETURN"
			out["percent_bp"] = [bonus, 10000 + 2500 * rank]


## A card's next material change, for the short second line. Use the actual
## compiled operation, including the form's alternate reading and Twin Star.
static func _wand_detail(w: World, idx: int, out: Dictionary, base: int) -> void:
	var item := w.item_tables[idx]
	var rank := int(out["new"])
	var over := int(out["over_new"])
	if rank <= int(out["old"]) or item.modifiers.is_empty():
		return
	if KeeperWandCards.IDS.has(item.id):
		_keeper_detail(item.id, mini(rank, base), over, out)
		return
	var m := item.modifiers[0].at(mini(rank, base)).overlevelled(over, maxi(0, rank - base))
	if item.id == &"gun_twin":
		var spec := Modifiers.bolt(w)
		var count := m.twin_lanes()
		out["detail"] = &"UI_TWIN_LANES"
		out["count"] = count
		if Laser.held(spec):
			out["detail"] = &"UI_TWIN_BEAMS"
		elif RuneExplosion.is_rune(spec):
			out["detail"] = &"UI_TWIN_RUNES"
			return
		elif Wisps.is_wisps(spec):
			var n := WispMods.count(w, spec)
			if WispMods.mask(spec) & WispMods.TWIN:
				n -= WispMods.param(w, "twin_wisps") + spec.pattern_extras
			out["count"] = n + WispMods.param(w, "twin_wisps") + count - 2
			out["detail"] = &"UI_TWIN_WISPS"
			return
		elif spec != null and spec.seekers > 0:
			var n := SeekerMods.count(w, spec, SeekerMods.mask(spec) & ~SeekerMods.TWIN)
			out["count"] = n * SeekerMods.param(w, "twin_mult") + count - 2
			out["detail"] = &"UI_TWIN_SEEKERS"
			var limit := ShotCap.per_attack(w)
			if limit > 0 and int(out["count"]) > limit:
				out["detail"] = &"UI_TWIN_SEEKERS_MERGED"
				out["shot_limit"] = limit
			return
		for op in m.ops:
			if op.field == &"share_permille":
				out["share"] = roundi(op.value)
		return
	if rank <= base:
		if int(out["old"]) > 0:
			_base_detail(w, item, m, out, rank)
		return
	var share := item.id == &"frost_core" or not item.el_level_permille.is_empty()
	for mod in item.modifiers:
		share = share or mod.has_share()
	out["detail"] = &"UI_NEXT_SHARE" if share else &"UI_NEXT_MULT"
	out["factors"] = [int(out["over_old"]), over]
	if item.id == &"shared_stress_mark":
		out["extra"] = &"UI_NEXT_MARK"
		out["recovery"] = StressMarks.recovery(w, idx, rank)
	if item.id == &"gun_mine":
		match AttackSlots.form_id(w):
			&"void":
				out["detail"] = &"UI_NEXT_RADIUS"
			&"wave":
				out["detail"] = &"UI_NEXT_DURATION"
	var field: StringName = ModifierTable.EXTRA_FIELDS.get(item.id, &"")
	var gain := ModifierTable.extra_gain(over)
	match field:
		&"pierce", &"bounces":
			out["bonus"] = rank - base
			out["extra"] = &"UI_NEXT_PIERCE" if field == &"pierce" else &"UI_NEXT_BOUNCE"
		&"radius_m", &"void_mm", &"rune_mm", &"wave_mm":
			out["extra"] = &"UI_NEXT_AREA"
			out["bonus_pct"] = gain
		&"reach_bonus_permille":
			out["extra"] = &"UI_NEXT_REACH"
			out["bonus_pct"] = gain
		&"counter_ticks", &"imprint_ticks", &"orbit_ticks":
			out["extra"] = &"UI_NEXT_TIME"
			out["bonus_pct"] = gain
		&"wisp_permille", &"repeat_damage_permille":
			out["extra"] = &"UI_NEXT_SECONDARY"
			out["bonus_pct"] = gain


static func _base_detail(
	w: World, item: ItemTable, m: ModifierTable, out: Dictionary, rank: int
) -> void:
	if item.id == &"frost_core":
		if rank == 2:
			out["detail"] = &"UI_NEXT_FROST_BITE"
			out["share"] = item.el_frostbite_permille
		else:
			out["detail"] = &"UI_NEXT_SHATTER"
			out["count"] = item.el_shard_count
			out["share"] = item.el_shard_permille
		return
	if not item.el_level_permille.is_empty():
		var row := item.el_level_permille
		out["detail"] = &"UI_NEXT_ELEMENT"
		out["factors"] = [row[mini(rank - 2, row.size() - 1)], row[mini(rank - 1, row.size() - 1)]]
		return
	if item.id == &"split_shot":
		out["detail"] = &"UI_NEXT_SPLIT"
		out["count"] = 1 + rank
		return
	if item.id == &"halo_shot":
		out["detail"] = &"UI_NEXT_HALO"
		var s := Modifiers.bolt(w)
		var n := rank - 1
		if Laser.held(s):
			n += 3
		elif Wisps.is_wisps(s):
			n += WispMods.param(w, "halo_wisps")
		elif s != null and s.lance > 0:
			n += LanceMods.param(w, "halo_count")
		elif s != null and s.glaive > 0:
			n += GlaiveMods.param(w, "halo_count")
		elif s != null and s.seekers > 0:
			n += SeekerMods.count(w, s, SeekerMods.mask(s) & ~SeekerMods.HALO)
		else:
			n = roundi(m.ops[0].value) / 1000
		out["count"] = n
		return
	for op in m.ops:
		if op.op == ModifierOp.Op.HOOK or op.op == ModifierOp.Op.REMNANT:
			for child in op.child_ops:
				if child.field in [&"count", &"chains"] and child.per_level > 0.0:
					out["detail"] = (
						&"UI_NEXT_ARCS" if child.field == &"chains" else &"UI_NEXT_BOLTS"
					)
					out["count"] = roundi(child.value) + (1 if child.op == ModifierOp.Op.ADD else 0)
					return
			if op.per_level > 0.0:
				out["detail"] = &"UI_NEXT_HOOK"
				out["share"] = op.damage_permille
				return
		if op.field == &"repeats":
			out["detail"] = &"UI_NEXT_REPEATS"
			out["count"] = roundi(op.value)
			return
		if op.field in [&"damage", &"imprint_permille", &"counter_permille"] and op.per_level > 0.0:
			out["detail"] = &"UI_NEXT_HIT"
			out["share"] = roundi(op.value)
			return
		if op.field == &"reach_bonus_permille":
			out["detail"] = &"UI_NEXT_REACH"
			out["share"] = roundi(op.value)
			return


## Chance includes the overflow used for doubles. "hits" is the chance of at least one crit.
static func critical(w: World, chance: int, mult: int) -> Dictionary:
	return {
		"chance": chance,
		"hits": mini(1000, chance),
		"mult": mult,
		"double": Stats.double_chance_at(w, chance),
		"double_mult": Stats.doubled(mult),
	}


## What stat card `code` really adds, per mille (the sentence's number: Offers.info "amount"): attack
## speed the rate's rise after the curve, any other stat its amount (Stats.card_amount).
static func gain(w: World, code: int) -> int:
	var s := Offers.stat_of(code)
	if s == Stats.Stat.MAX_HP:
		var legendary := Offers.rarity_of(code) == Stats.Rarity.LEGENDARY
		var other_legacy := w.legacy_hp_ordinary if legendary else w.legacy_hp_rewards
		var mixed := Stats.hp_picks(w.stat_cards, not legendary) > other_legacy
		if mixed or (w.floor_hp_core_cap >= 0 and w.floor_hp_bonus > w.floor_hp_core_cap):
			var hp := of(w, code)
			var current := maxi(1, int(hp["old"]))
			return (int(hp["heal"]) * 1000 + current / 2) / current
	if s not in [Stats.Stat.ATTACK_SPEED, Stats.Stat.CRIT_CHANCE, Stats.Stat.CRIT_DAMAGE]:
		var amount := Stats.card_amount(w, s, Offers.rarity_of(code))
		var t := Stats.table(w, s)
		var cap := Stats.cap_of(w, s, t)
		if cap <= 0 or t == null:
			return amount
		var v := Stats.value(w, s)
		var room := maxi(0, v - cap if Stats.MODE[s] == Stats.CUT else cap - v)
		if Stats.MODE[s] == Stats.ADD or t.additive:
			return mini(amount, room)
		return mini(amount, (room * 1000 + v / 2) / maxi(1, v))
	var f := of(w, code)
	return int(f["new"]) - int(f["old"])
