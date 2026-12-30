extends RefCounted

## Each entry is [recording, minimum onset separation in ticks, use the far end].
## The bank also limits simultaneous power voices as one family, under warnings.
const ACCENTS := {
	&"bellringer": {&"wave": [&"bell_wave", 6, true]},
	&"crossfire": {&"shot": [&"crossfire_recoil", 7, false]},
	&"wall_of_needles": {&"recall": [&"needle_return", 9, false]},
	&"passing_sentence": {&"share": [&"verdict_link", 13, true]},
	&"pressure_valve": {&"steam": [&"pressure_jet", 9, false]},
	&"spell_rune_beetle":
	{
		&"ram": [&"scarab_roll", 18, false],
		&"impact": [&"scarab_crash", 6, true],
	},
	&"spell_fault_line": {&"eruption": [&"fault_break", 13, true]},
	&"spell_second_hand":
	{
		&"mark": [&"time_mark", 12, false],
		&"strike": [&"time_strike", 6, true],
	},
	&"field_hospital": {&"block": [&"hospital_block", 8, true]},
	&"draw_cut": {&"slash": [&"draw_cut", 9, true]},
	&"treasure_fleet":
	{
		&"rocket": [&"fleet_launch", 7, false],
		&"impact": [&"fleet_impact", 7, true],
	},
	&"bad_luck_charm":
	{
		&"die": [&"charm_tumble", 7, true],
		&"strike": [&"charm_strike", 5, true],
	},
}

## Alternate tunings for prize attacks share the same onset budget and voice
## group as the original instrument, including on simultaneous proc chains.
const PRIZES := {
	&"flywheel": {&"wheel": [&"needle_return", 12, true, 0.73]},
	&"blood_mirror": {&"mirror": [&"time_strike", 12, true, 1.24]},
	&"last_light":
	{&"lit": [&"time_mark", 22, false, 1.4], &"return": [&"hospital_block", 12, false, 1.26]}
}

var _cursor := 0
var _heard := {}


func prime(reader: WorldReader) -> void:
	_cursor = reader.power_serial()
	_heard.clear()


func collect(reader: WorldReader, out: Array) -> void:
	var latest := reader.power_serial()
	if latest == _cursor:
		return
	var after := _cursor
	_cursor = latest
	var tick := reader.tick()
	var left := 2
	for m in reader.power_onsets(after):
		var bank := PRIZES if PRIZES.has(m.id) else ACCENTS
		if not bank.has(m.id):
			continue
		var phases: Dictionary = bank[m.id]
		if not phases.has(m.phase):
			continue
		var sound: Array = phases[m.phase]
		var key: StringName = sound[0]
		if tick - int(_heard.get(key, -100)) < int(sound[1]):
			continue
		var pitch := float(sound[3]) if sound.size() > 3 else 1.0
		if key == &"charm_strike":
			pitch = 0.83 + 0.055 * int(m.value)
		elif key == &"bell_wave":
			pitch = 1.0 - 0.025 * mini(6, int(m.index))
		out.append([key, m.end if sound[2] else m.start, pitch])
		_heard[key] = tick
		left -= 1
		if left == 0:
			break


func loss(reader: WorldReader, event: SimEvent, out: Array) -> void:
	out.append([&"gamble_fail", event.pos, 1.0])
	if reader.charm_copies() > 0 and reader.banked_dice() > 0:
		out.append([&"charm_bank", event.pos, 1.0])


func portal(reader: WorldReader, event: SimEvent, out: Array) -> void:
	match event.effect_id:
		&"ascension":
			out.append([&"ascension_open", null, 1.0])
		&"loop_device":
			out.append([&"loop_device_open", null, 1.0])
		_:
			out.append([&"portal_open", null, 1.0])
			if event.amount == 1:
				out.append([&"deep_portal_open", reader.deep_portal_pos(), 1.0])
