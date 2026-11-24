class_name BeatCompiler
extends RefCounted
## Compiles a boss's fight rhythm (BossDefinition.beats, BeatRules) into its table's BossBeatTable, in sim units (its
## own file: ContentCompiler is at its line limit).

## The named set pieces (BeatRules.NAMED) as beat kinds.
const KINDS := {
	"quake": BossBeatKinds.QUAKE,
	"great_javelin": BossBeatKinds.WARLORD_JAVELIN,
	"banner": BossBeatKinds.WARLORD_BANNER,
	"duel": BossBeatKinds.WARLORD_DUEL,
	"lattice": BossBeatKinds.LENS_LATTICE,
	"bell": BossBeatKinds.JUDGE_BELL,
	"ward": BossBeatKinds.TWIN_WARD,
	"ward_charge": BossBeatKinds.TWIN_CHARGE,
	"plate": BossBeatKinds.FOUNDRY_PLATE,
	"overpressure": BossBeatKinds.FOUNDRY_OVER,
}


## PatternCompiler.compile_cadence: the rhythm, or none (t.beats stays as the siege or the dance left it). The boss's
## attacks and phases are compiled already.
static func compile_boss(def: BossDefinition, t: BossTable) -> void:
	var d := def.beats
	if d.is_empty():
		return
	var bt := BossBeatTable.new()
	bt.first_ticks = PackedInt32Array([_ticks(d, "first_seconds")])
	bt.calm_ticks = _ticks(d, "calm_seconds")
	bt.hold_ticks = _span(d, "hold_seconds") if d.has("hold_seconds") else bt.calm_ticks
	bt.wait_ticks = _span(d, "wait_seconds")
	bt.first_round_calm = int(BeatRules.value(d, "first_round_calm")) == 1
	bt.quake_pulses = int(BeatRules.value(d, "quake_pulses"))
	bt.swarm_cap = int(BeatRules.value(d, "swarm_cap"))
	bt.pattern_waits_eggs = int(BeatRules.value(d, "pattern_waits_eggs")) == 1
	bt.hazards_last = int(BeatRules.value(d, "hazards_last")) == 1
	bt.gap_ticks = PackedInt32Array()
	var gaps: Array = d.get(BeatRules.GAPS, [])
	for k in def.phases.size():
		var order := PackedInt32Array()
		for v: Variant in BeatRules.phase_list(d, BeatRules.ORDERS, k):
			var name := str(v)
			order.append(
				(
					KINDS[name]
					if KINDS.has(name)
					else BossBeatKinds.ATTACK + t.attack_index(StringName(name))
				)
			)
		bt.orders.append(order)
		var light := PackedInt32Array()
		for v: Variant in BeatRules.phase_list(d, BeatRules.LIGHT, k):
			light.append(t.attack_index(StringName(str(v))))
		bt.light.append(light)
		var g := float(gaps[k]) if k < gaps.size() else 0.0
		bt.gap_ticks.append(maxi(0, SimTick.seconds_to_ticks(g)))
	t.beats = bt


static func _ticks(d: Dictionary, key: String) -> int:
	return maxi(1, _span(d, key))


## Ticks that may be none (0 s).
static func _span(d: Dictionary, key: String) -> int:
	return maxi(0, SimTick.seconds_to_ticks(BeatRules.value(d, key)))
