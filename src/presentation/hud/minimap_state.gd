class_name MinimapState
extends RefCounted
## What the minimap knows (PLAN v0.3.0 MM, owner L30): which rooms of this floor you have entered, the room you are
## in, and a revision that grows whenever something the map draws changes (a room found, a reward taken, the
## portal opening, the boss door sealing). Presentation-side: it reads WorldReader each tick and never writes the
## sim. The start hall is known from the floor's first tick; a new floor (another layout) starts it over.

## Rooms entered, one byte per room (index = room).
var discovered := PackedByteArray()
## The room the player stands in, or the last one they stood in while crossing a doorway (-1 before any).
var current := -1
## Grows on every change the map has to redraw for.
var revision := 0
## Rooms already entered on a resumed floor (one byte per room), taken when the floor is first read.
var preset := PackedByteArray()
## The rooms the map doesn't show at all yet (WorldReader.hidden_rooms; every
## secret room still unseen): no fill, no doorway, no stub into them, and the full map is fitted without them.
var hidden := PackedInt32Array()
## Door centres only. Never change discovery, hidden rooms or door visibility.
var soul_pins := PackedVector2Array()

var _floor_key := ""
var _rewards_key := PackedInt64Array()
var _portal_open := false
var _loop_open := false
var _door_sealed := false
var _lit := 0


## Reads the world. True when the map's picture changed (beyond the player's own position and facing).
func update(reader: WorldReader) -> bool:
	if not reader.has_floor():
		if _floor_key != "":
			_reset(0)
			_floor_key = ""
			return _bump()
		return false
	var key := "%d:%d:%d" % [reader.seed_value(), reader.floor_index(), reader.floor_room_count()]
	var changed := false
	if key != _floor_key:
		_floor_key = key
		_reset(reader.floor_room_count())
		if preset.size() == discovered.size():
			discovered = preset
		preset = PackedByteArray()
		var start := reader.floor_start_room()
		if start >= 0:
			discovered[start] = 1
			current = start
		changed = true
	var room := reader.floor_room_of(reader.player_pos())
	if room >= 0 and room != current:
		current = room
		changed = true
	if room >= 0 and discovered[room] == 0:
		discovered[room] = 1
		changed = true
	if reader.pillars_lit() != _lit:
		_lit = reader.pillars_lit()
		changed = true
	var hidden_now := reader.hidden_rooms()
	if hidden_now != hidden:
		hidden = hidden_now
		changed = true
	var rewards := _rewards_signature(reader)
	if rewards != _rewards_key:
		_rewards_key = rewards
		changed = true
	if reader.loop_device_active() != _loop_open:
		_loop_open = reader.loop_device_active()
		changed = true
	if reader.portal_active() != _portal_open or reader.boss_door_sealed() != _door_sealed:
		_portal_open = reader.portal_active()
		_door_sealed = reader.boss_door_sealed()
		changed = true
	return _bump() if changed else false


func is_discovered(room: int) -> bool:
	return room >= 0 and room < discovered.size() and discovered[room] == 1


func discovered_count() -> int:
	return discovered.count(1)


## Door i leads from a room you know into one you don't: the map draws it as an open stub (unexplored space).
func door_to_unknown(reader: WorldReader, i: int) -> bool:
	var d := reader.floor_door_rooms(i)
	return is_discovered(d.x) != is_discovered(d.y) and not door_hidden(reader, i)


## Door i is drawn at all: at least one of its rooms is known.
func door_known(reader: WorldReader, i: int) -> bool:
	var d := reader.floor_door_rooms(i)
	return (is_discovered(d.x) or is_discovered(d.y)) and not door_hidden(reader, i)


## Door i leads into the hidden room (drawn as plain wall until it opens).
func door_hidden(reader: WorldReader, i: int) -> bool:
	var d := reader.floor_door_rooms(i)
	return hidden.has(d.x) or hidden.has(d.y)


## Indices of doorways that lead into rooms you haven't entered yet.
func unknown_doors(reader: WorldReader) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in reader.floor_door_count():
		if door_to_unknown(reader, i):
			out.append(i)
	return out


## The rewards the map shows: those standing in rooms you know, as reward indices.
func visible_rewards(reader: WorldReader) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in reader.reward_count():
		if is_discovered(reader.floor_room_of(reader.reward_pos(i))):
			out.append(i)
	return out


func _reset(rooms: int) -> void:
	discovered = PackedByteArray()
	discovered.resize(rooms)
	current = -1
	_rewards_key.clear()
	_portal_open = false
	_loop_open = false
	_door_sealed = false


func _bump() -> bool:
	revision += 1
	return true


## Ids and affordability of every reward still standing (a taken one leaves the store; a chest turns affordable).
func _rewards_signature(reader: WorldReader) -> PackedInt64Array:
	var parts := reader.minimap_flags()
	var count := reader.reward_count()
	parts.append(count)
	for i in count:
		var state := int(reader.reward_affordable(i)) + 2 * int(reader.reward_locked(i))
		parts.append((reader.reward_id(i) << 2) | state)
	var events := reader.event_count()
	parts.append(events)
	for e in events:
		parts.append(reader.event_state(e))
	soul_pins.clear()
	var guide := reader.cartographer()
	if guide or reader.affinity_maps_secrets():
		var flags := 1 if guide else 0
		for spot: Dictionary in reader.secret_spots():
			flags = flags * 2 + int(spot.found)
			if guide and not spot.found:
				soul_pins.append(spot.pos)
		parts.append(flags)
	return parts
