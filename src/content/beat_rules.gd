class_name BeatRules
extends RefCounted
## The content rules of a boss's fight rhythm (BossDefinition.beats; BossBeats plays it): one big beat at a time.
## Per phase (one entry for each of the boss's phases, in order) the beats it plays round and round ("orders": a named
## set piece of the boss's, or the id of one of the phase's own attacks started as a beat), the gap after each beat's
## calm ("gap_seconds"), and the attacks it may still start while a beat is due, runs or its hold lasts ("light": ids
## of its attacks). A named set piece needs the mechanic it belongs to.

## key: [default, min, max]. Starting values (the boss rhythm audit: the first beat 3 s after the kneel, a 3 s calm
## after each, the phase's first round with the calm only).
const SPEC := {
	"first_seconds": [3.0, 0.5, 60.0],
	"calm_seconds": [3.0, 0.5, 30.0],
	"hold_seconds": [3.0, 0.0, 30.0],
	"wait_seconds": [0.0, 0.0, 30.0],
	"first_round_calm": [1, 0, 1],
	"quake_pulses": [2, 1, 6],
	"swarm_cap": [0, 0, 20],
	"pattern_waits_eggs": [0, 0, 1],
	"hazards_last": [0, 0, 1],
}
## The per-phase lists.
const ORDERS := "orders"
const LIGHT := "light"
const GAPS := "gap_seconds"
const MAX_GAP_SECONDS := 60.0
## The named set pieces, and the mechanic each needs (a BossDefinition field that must not be empty).
const NAMED := {
	"quake": "quake",
	"great_javelin": "",
	"banner": "warlord",
	"duel": "warlord",
	"lattice": "lattice",
	"bell": "time",
	"ward": "wardens",
	"ward_charge": "wardens",
	"plate": "forge",
	"overpressure": "forge",
}


## The beats dictionary's value for `key` (its default when the dictionary leaves it out).
static func value(d: Dictionary, key: String) -> float:
	return float(d.get(key, (SPEC[key] as Array)[0]))


## The per-phase list `key` of phase k (an empty list past its end).
static func phase_list(d: Dictionary, key: String, k: int) -> Array:
	var all: Array = d.get(key, [])
	return all[k] if k < all.size() and all[k] is Array else []


## BossDefinition.validate.
static func validate(def: BossDefinition, issues: Array[ValidationIssue]) -> void:
	var d := def.beats
	var p := def.resource_path
	if d.is_empty():
		return
	for k: Variant in d:
		if k == ORDERS or k == LIGHT or k == GAPS:
			continue
		if not SPEC.has(k):
			issues.append(ValidationIssue.new(&"unknown_field", p, "beats: unknown key %s" % k))
			continue
		var spec: Array = SPEC[k]
		var v := float(d[k])
		if v < float(spec[1]) or v > float(spec[2]):
			issues.append(
				ValidationIssue.new(&"range", p, "beats.%s: %s..%s" % [k, spec[1], spec[2]])
			)
	var n := def.phases.size()
	for key: String in [ORDERS, LIGHT, GAPS]:
		if d.has(key) and (not d[key] is Array or (d[key] as Array).size() != n):
			issues.append(ValidationIssue.new(&"beats", p, "beats.%s: one entry per phase" % key))
	if not d.has(ORDERS):
		issues.append(ValidationIssue.new(&"missing", p, "beats.orders is required"))
	for k in n:
		_check_phase(def, d, k, issues)


static func _check_phase(
	def: BossDefinition, d: Dictionary, k: int, issues: Array[ValidationIssue]
) -> void:
	var p := def.resource_path
	var ph := def.phases[k]
	for v: Variant in phase_list(d, ORDERS, k):
		var name := str(v)
		if NAMED.has(name):
			var need: String = NAMED[name]
			if need != "" and (def.get(need) as Dictionary).is_empty():
				issues.append(
					ValidationIssue.new(&"beats", p, "beats: %s needs the boss's %s" % [name, need])
				)
			if name == "great_javelin" and not _has_move(def, ph, &"great_javelin"):
				issues.append(ValidationIssue.new(&"beats", p, "beats: no great javelin in phase"))
			if name == "lattice" and k < int(LatticeRules.value(def.lattice, "lattice_phase")):
				issues.append(
					ValidationIssue.new(&"beats", p, "beats: no lattice before its phase")
				)
		elif ph == null or not ph.attack_ids.has(name):
			issues.append(
				ValidationIssue.new(&"attacks", p, "beats.orders: %s is not a phase attack" % name)
			)
	for v: Variant in phase_list(d, LIGHT, k):
		if def.attack(StringName(str(v))) == null:
			issues.append(ValidationIssue.new(&"attacks", p, "beats.light: no attack %s" % v))
	var gaps: Array = d.get(GAPS, [])
	if k < gaps.size():
		var g := float(gaps[k])
		if g < 0.0 or g > MAX_GAP_SECONDS:
			issues.append(ValidationIssue.new(&"range", p, "beats.gap_seconds: 0..60"))


static func _has_move(def: BossDefinition, ph: BossPhaseDefinition, move: StringName) -> bool:
	if ph == null:
		return false
	for aid in ph.attack_ids:
		var a := def.attack(StringName(aid))
		if a != null and a.move == move:
			return true
	return false
