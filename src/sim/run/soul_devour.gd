class_name SoulDevour
extends RefCounted
## A paused Build preview is a quote only. The first unpaused input must still
## point to the same owned, unfused, optional card at the same rank and slot.
## As with swaps and wand moves, the command fits the latch's signed int32.

const PICK := 1 << 30
const SLOT_BITS := 4
const LEVEL_SHIFT := SLOT_BITS + 10  # Offers.MOD is in 0..999
const FLOOR_SHIFT := LEVEL_SHIFT + 8
const SAFE_RADIUS := 8.0


static func reason(w: World, code: int) -> StringName:  # gdlint: ignore=max-returns
	var s := w.soul
	if s == null or s.id != BoundSoul.DEVOURER or w.player_dead():
		return &"DEVOUR_INACTIVE"
	if s.last_devour == w.run_floor_index():
		return &"DEVOUR_SPENT"
	if (
		w.swap_code >= 0
		or w.choosing >= 0
		or w.shop.open
		or w.ev.open >= 0
		or w.forge.open
		or not w.constellation_offer.is_empty()
		or not w.challenge_offer.is_empty()
	):
		return &"DEVOUR_CHOICE"
	var flow := w.boss_flow
	if (
		w.arenas.sealed()
		or Lockdowns.holds_spawns(w)
		or w.ev.defend >= 0
		or (w.forgotten != null and w.forgotten.sealed())
		or (
			flow != null
			and (
				flow.holds_world() or flow.door_sealed() or flow.pillar_pan or flow.reveal_tick >= 0
			)
		)
	):
		return &"DEVOUR_SEALED"
	if not _safe(w):
		return &"DEVOUR_COMBAT"
	if code < 0:
		return &"DEVOUR_EMPTY"
	if Offers.type_of(code) != Offers.MOD or code >= w.item_tables.size():
		return &"DEVOUR_PROTECTED"
	if Fusions.primary_at(w, code) >= 0 or Fusions.embedded(w, code):
		return &"DEVOUR_FUSED"
	if not w.items_owned.has(code) or not w.mod_slots.has(code):
		return &"DEVOUR_STALE"
	var t := w.item_tables[code]
	if (
		not BuildSlots.is_modifier(w, code)
		or not CardLevels.is_card(w, code)
		or t.retired
		or t.slot_category == AttackSlots.FORM
		or WandLock.off(w, code)
		or w.shop_table == null
		or w.shop_table.rarity_prices.is_empty()
	):
		return &"DEVOUR_PROTECTED"
	return &""


static func _safe(w: World) -> bool:
	var recent := w.build_state.combat_tick
	# Finishing the double is a safe break, without changing health regen timing.
	if recent >= 0 and recent >= w.soul.bound_tick and not PlayerRegen.out_of_combat(w):
		return false
	if w.freeze_ticks > 0 or w.dash_ticks_left > 0 or w.swing_t > 0 or PlayerSkill.busy(w):
		return false
	var a := w.actors
	for i in range(1, a.size()):
		if a.dead[i] or a.teams[i] != ActorStore.TEAM_ENEMY:
			continue
		if Kin.length(a.pos(i) - w.player_pos()) < SAFE_RADIUS and w.sees(w.player_pos(), a.pos(i)):
			return false
	return true


static func quote(w: World, code: int, slot: int) -> Dictionary:
	var denial := reason(w, code)
	if denial != &"":
		return {"reason": denial}
	var level := CardLevels.level(w, code)
	if slot < 0 or slot >= w.mod_slots.size() or slot >= 16 or level > 255:
		return {"reason": &"DEVOUR_STALE"}
	var lost: Array[StringName] = []
	for c in w.combos_owned:
		var combo := w.combo_tables[c]
		if combo.item_a == code or combo.item_b == code:
			lost.append(combo.name_key)
	var mask := ElementPairs.mask(w)
	for x in ElementPairs.COUNT:
		if (mask & (1 << x)) != 0 and w.item_tables[code].id in ElementPairs.card_ids(x):
			lost.append(ElementPairs.name_key(x))
	var info := Offers.info(w, code)
	var credit := w.shop_table.card_price(int(info.rarity), w.floor_index) / 2
	var pick := PICK | ((w.run_floor_index() & 255) << FLOOR_SHIFT)
	pick |= (level << LEVEL_SHIFT) | (code << SLOT_BITS) | slot
	return {
		"reason": &"",
		"pick": pick,
		"code": code,
		"level": level,
		"credit": credit,
		"name": info.name_key,
		"effect": info.desc_key,
		"combos": lost,
		"detail": CardForecast.held_detail(w, code),
	}


static func consume(w: World, pick: int) -> bool:
	var slot := pick & 15
	if slot >= w.mod_slots.size():
		return false
	var offer := quote(w, w.mod_slots[slot], slot)
	if offer.get("pick", -1) != pick or offer.reason != &"":
		return false
	BuildSlots.drop(w, slot)
	ElementPairs.refresh(w)
	w.soul.last_devour = w.run_floor_index()
	w.soul.devour_tick = w.tick
	w.soul.credit = offer.credit
	w.shards += w.soul.credit
	var pid := w.actors.ids[0]
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, pid, pid, pid, w.player_pos())
	e.effect_id = &"soul_devour"
	e.amount = w.soul.credit
	return true
