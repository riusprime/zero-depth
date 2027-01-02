class_name RunRecap
extends RefCounted
## Assemble the finished build and all reached floors while their session data still exists.
## The pause menu can request the same summary without rebuilding the illustrated pages.


static func of(run: RunState, driver: SimDriver, biomes: Array[StringName] = []) -> Dictionary:
	if run == null or driver == null:
		return {}
	var w := driver.world
	var names: Array[String] = []
	for idx in driver.reader.items_owned():
		names.append(String(driver.reader.item_name_key(idx)))
	var out := {
		"floor": run.floor_index,
		"floors": run.table.floors,
		"seconds": float(run.total_ticks(w)) / SimTick.TICKS_PER_SECOND,
		"kills": run.total_kills(w),
		"damage_dealt": w.damage_dealt,
		"damage_taken": w.damage_taken,
		"partial_tally": w.partial_tally,
		"items": names,
		"routes": run.routes.duplicate(),
		"loop": run.loop,
		"loops_cleared": run.loops_cleared(w),
		"true_ending": run.final_fight and driver.reader.final_won(),
		"final_reached": run.final_fight,
		"fragments": RuneFragments.total(run, w),
		"rules": rule_keys(run),
		"threat": driver.reader.threat(),
		"threat_peak": driver.reader.threat_peak(),
	}
	if driver.reader.has_soul():
		out["soul"] = driver.reader.bound_soul()
	if &"shards" in w:
		out["shards"] = int(w.get(&"shards"))
	if not biomes.is_empty():
		out["journey"] = journey(run, biomes, w)
		out["build"] = build(driver.reader)
	return out


## The history is already ordered by absolute floor. Never count the final arena twice.
static func journey(run: RunState, biomes: Array[StringName], w: World) -> Array[Dictionary]:
	var floors: Array[Dictionary] = []
	for f in range(1, run.run_floor() + 1):
		var biome := &""
		if run.is_void(f):
			biome = &"void"
		elif f <= run.biome_order.size() and run.biome_order[f - 1] >= 0:
			var idx := run.biome_order[f - 1]
			if idx < biomes.size():
				biome = biomes[idx]
		var route := &"ROUTE_NORMAL"
		if run.is_deep(f):
			route = &"ROUTE_VOID" if run.is_void(f) else &"ROUTE_DEEP"
		var cleared := f < run.run_floor() or run.final_fight
		if not cleared and w != null and w.boss_flow != null:
			cleared = w.boss_flow.opened_tick >= 0
		floors.append({"biome": biome, "route": route, "cleared": cleared})
	return floors


## Cards from the wand take precedence over their backing inventory ids. Consumed
## partners remain in the simulation for element synergy but have no second slot.
static func build(reader: WorldReader) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	var used := {}
	for card: Dictionary in reader.wand()["cards"]:
		var fusion: Dictionary = card.get("fusion", {})
		var row := _entry(card.id, card.name_key, &"UI_RECAP_WAND", card.level)
		if not fusion.is_empty():
			row["fusion"] = fusion.duplicate()
			used[fusion.primary] = true
			used[fusion.secondary] = true
		used[card.id] = true
		cards.append(row)
	for a in reader.abilities():
		if not used.has(a.id):
			cards.append(_entry(a.id, a.name_key, &"UI_RECAP_WAND", a.level))
			used[a.id] = true
	for spell: Dictionary in reader.spells()["slots"]:
		cards.append(_entry(spell.id, spell.name_key, &"UI_RECAP_SPELLS", spell.level))
	for idx in reader.items_owned():
		var id := reader.item_id(idx)
		if not used.has(id):
			cards.append(_entry(id, reader.item_name_key(idx), &"UI_RECAP_PASSIVES", 1))
			used[id] = true
	var powers := reader.power_cards_taken()
	for id: StringName in powers:
		var copies := int(powers[id])
		var key := "POWER_" + String(id).to_upper()
		var row := _entry(id, key, &"UI_RECAP_PASSIVES", copies, true)
		row["gain"] = WorldReader.power_gain(id, copies)
		cards.append(row)
	for stat in reader.stat_cards_taken():
		var row := _entry(stat.id, stat.name_key, &"UI_RECAP_PASSIVES", stat.count, true)
		row["stat"] = stat
		cards.append(row)
	for stat in reader.gamble_stat_count():
		var wins := reader.gamble_stacks(stat)
		if wins <= 0:
			continue
		var terms := reader.gamble_terms(stat)
		var row := _entry(terms.id, &"UI_RECAP_FORTUNE", &"UI_RECAP_FORTUNE", wins, true)
		row["fortune"] = terms
		cards.append(row)
	for bound: Dictionary in reader.starbound()["cards"]:
		if bound.picks > 0:
			var key := String(bound.id).to_upper()
			var row := _entry(bound.id, key, &"UI_RECAP_ASTRAL", bound.picks, true)
			row["stacks"] = bound.stacks
			cards.append(row)
	for c in reader.constellations():
		var id := WorldReader.constellation_card_id(c)
		cards.append(_entry(id, WorldReader.constellation_name_key(c), &"UI_RECAP_ASTRAL", 1))
	for c in reader.curses_owned():
		cards.append(_entry(reader.curse_id(c), reader.curse_name_key(c), &"UI_RECAP_ASTRAL", 1))
	for k in reader.relic_count():
		if reader.relic_held(k):
			var id := reader.relic_id(k)
			cards.append(_entry(id, "RELIC_" + String(id).to_upper(), &"UI_RECAP_ASTRAL", 1))
	for c in reader.combos_owned():
		var row := _entry(reader.combo_id(c), reader.combo_name_key(c), &"UI_RECAP_PAIRS", 1)
		row["parts"] = reader.combo_item_ids(c)
		cards.append(row)
	for k in reader.pair_count():
		if reader.pair_mask() & (1 << k):
			var row := _entry(
				StringName("pair_" + String(reader.pair_id(k))),
				reader.pair_name_key(k),
				&"UI_RECAP_PAIRS",
				reader.pair_level(k)
			)
			row["parts"] = reader.pair_card_ids(k)
			cards.append(row)
	return cards


static func _entry(
	id: StringName, key: StringName, group: StringName, level: int, copies := false
) -> Dictionary:
	return {
		"id": id,
		"name_key": key,
		"group": group,
		"level": maxi(1, level),
		"copies": copies,
	}


static func rule_keys(run: RunState) -> PackedStringArray:
	var out := PackedStringArray()
	for id in run.loop_rules:
		out.append(LoopRules.name_key(id))
	return out
