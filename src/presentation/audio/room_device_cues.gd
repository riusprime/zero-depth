extends RefCounted
## The actual release, not the press. Prime from a save without repeating a past cue.
var _devices: Array[Dictionary] = []


func prime(reader: WorldReader) -> void:
	_devices.clear()
	for k in reader.room_device_count():
		var d := reader.room_device(k)
		if d.style == &"DEVICE_ROOTS":
			d.frame = 2 + d.root_delay
			d.sound = [&"rune_erupt", reader.interactable_pos(d.slot), 0.86]
		elif d.style == &"DEVICE_BELL":
			d.frame = 2 + d.bell_delay
			d.sound = [&"boss_judge_echo", reader.interactable_pos(d.slot), 1.24, -4.0]
		else:
			d.frame = 2
			d.sound = [&"pillar_turn", reader.interactable_pos(d.slot), 0.81]
		var state := reader.interactable_state(d.slot)
		if state >= 0 and state < d.frame:
			_devices.append(d)


func collect(reader: WorldReader, out: Array) -> void:
	for i in range(_devices.size() - 1, -1, -1):
		var d := _devices[i]
		var state := reader.interactable_state(d.slot)
		if state < 0 or state >= d.frame:
			out.append(d.sound)
			_devices.remove_at(i)
