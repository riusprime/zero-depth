extends RefCounted
## Bright, positional notes cue the next destination. The heavy attack release
## is separate, and never plays when the player successfully counters it.
const IDS := [
	WorldReader.KIND_GRAFTHEART, WorldReader.KIND_TOLLMASTER, WorldReader.KIND_SILK_LEVIATHAN
]
const WINDUP := {
	&"graftheart": &"boss_telegraph_graftheart",
	&"tollmaster": &"boss_telegraph_tollmaster",
	&"silk_leviathan": &"boss_telegraph_silk_leviathan",
}
const RELEASE := {
	&"thorn_lance": [&"rune_erupt", 0.89],
	&"petal_fan": [&"thorns", 0.87],
	&"seed_snare": [&"rune_erupt", 0.71],
	&"root_fork": [&"rune_erupt", 1.12],
	&"mallet_drop": [&"gate_slam", 1.13],
	&"bell_sweep": [&"boss_twin_chain", 0.92],
	&"bell_peal": [&"boss_judge_echo", 1.23],
	&"resonance": [&"judge_gavel", 0.71],
	&"mallet_cascade": [&"gate_slam", 1.26],
	# Finish the first sweep before the third fan even at the lowest jitter.
	&"broadside": [&"silk_sweep", 0.93],
	&"cargo_rain": [&"container_break", 0.73],
	&"mooring": [&"boss_twin_chain", 0.71],
	&"crosswind": [&"silk_sweep", 1.11],
}
const SUCCESS := {
	&"graftheart": [&"container_break", 0.78],
	&"tollmaster": [&"boss_judge_echo", 1.41],
	&"silk_leviathan": [&"boss_twin_chain", 1.24],
}
var _last := {}


func prime(reader: WorldReader) -> void:
	_last = reader.regional_boss()


func scan(reader: WorldReader, i: int, id: int, voiced: Dictionary, out: Array) -> void:
	var d := reader.regional_boss()
	if d.is_empty():
		_last.clear()
		return
	var before := _last
	_last = d
	var changed: bool = d.state != before.get("state") or d.attack != before.get("attack")
	var at: Vector2 = d.pos
	if d.active >= 0 and d.active < d.spots.size():
		at = d.spots[d.active]
	if d.trigger_tick >= 0 and d.trigger_tick != before.get("trigger_tick", -1):
		var cue: Array = SUCCESS[d.id]
		out.append([cue[0], d.pos, cue[1]])
		out.append([&"boss_stagger", d.pos, 0.87, -3.0])
		return
	if d.state == &"windup":
		if not d.volley.is_empty() and before.get("volley", {}).is_empty():
			var alert := &"growth_windup" if d.id == &"graftheart" else &"wire_windup"
			out.append([alert, d.pos, 1.31, -4.0])
		if d.volley.get("ticks", -1) == 0 and before.get("volley", {}).get("ticks", -1) != 0:
			var shot := &"thorns" if d.id == &"graftheart" else &"silk_sweep"
			out.append([shot, d.pos, 1.16, -2.0])
		if changed:
			out.append([WINDUP[d.id], d.pos, 1.0])
		if d.pulse_tick >= 0 and d.pulse_tick != before.get("pulse_tick", -1):
			var cue: Array = SUCCESS[d.id]
			out.append([cue[0], at, 0.87])
		if d.attack == &"resonance" and d.window and not before.get("window", false):
			out.append([&"boss_judge_echo", at, 1.14])
		if d.attack == &"seed_snare" and not d.window and before.get("window", false):
			out.append([&"pylon_lock", at, 0.81])
		return
	if d.state == &"active" and not d.sequence.is_empty():
		var first: Dictionary = d.sequence[0]
		if first.left <= 0 and (changed or before.get("age", -1) < d.age + first.left):
			var sound := &"rune_erupt" if d.attack == &"root_bloom" else &"silk_sweep"
			out.append([sound, d.pos, .89 + first.index * .08, -4.0])
		return
	_release(reader, i, id, voiced, out, d, before, changed)


func _release(
	reader: WorldReader,
	i: int,
	id: int,
	voiced: Dictionary,
	out: Array,
	d: Dictionary,
	before: Dictionary,
	changed: bool
) -> void:
	var at: Vector2 = d.pos
	if d.state != &"active" or not RELEASE.has(d.attack):
		return
	if d.attack in [&"mallet_drop", &"mallet_cascade"]:
		if reader.boss_strike_index(i) < 0 or not changed and d.age == before.get("age", -1):
			return
		at = _marker(reader.telegraph(i), d.pos)
	elif not changed:
		return
	else:
		at = d.pos
	var sound: Array = RELEASE[d.attack]
	out.append([sound[0], at, sound[1]])
	match d.attack:
		&"mallet_drop", &"mallet_cascade":
			out.append([&"boss_judge_echo", at, 0.76, -4.0])
		&"cargo_rain":
			out.append([&"rock_land", at, 0.91, -3.0])
		&"broadside", &"petal_fan", &"bell_peal":
			voiced[id] = true


static func _marker(tg: Dictionary, fallback: Vector2) -> Vector2:
	for m: Dictionary in tg.get("items", []):
		if m.get("progress", 0) >= 1000:
			return m.get("center", fallback)
	return fallback
