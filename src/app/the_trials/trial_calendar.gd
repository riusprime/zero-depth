extends RefCounted
## Pure schedule for a run. Every three-phase block from phase four contains
## one event, one ordinary (possibly cursed) phase and one marked fight.
## Rolling ahead keeps a player's kills and reward choices out of the draw.

const EVENTS := [&"hunt", &"blackout", &"double_trouble", &"flood", &"divide"]
const CURSES := [&"echoing_steps", &"crowns_gaze", &"tithe"]
const CLEAR_PHASES := 10

var _event_rng: RngStream
var _curse_rng: RngStream
var _event_bag := []
var _curse_bag := []
var _last_event := &""
var _last_curse := &""
var _through := 3
var _previous := 0
var _next_curse := 0
var _schedule := {}


func _init(seed_value: int) -> void:
	_event_rng = RngStream.derive(seed_value, "trial_events")
	_curse_rng = RngStream.derive(seed_value, "trial_curses")
	_next_curse = _curse_phase(5, true)


## Called in ascending order. Jumping straight to a late phase in the lab
## walks the same bags as a real run without retaining a history forever.
func kind_at(phase: int) -> StringName:
	while _next_curse <= phase:
		_last_curse = _draw(_curse_rng, _curse_bag, CURSES, _last_curse)
		_schedule[_next_curse] = _last_curse
		_next_curse = _curse_phase(_next_curse + CLEAR_PHASES + 1, false)
	for old in range(_previous, phase):
		_schedule.erase(old)
	_previous = phase
	return _schedule.get(phase, &"")


func _curse_phase(first: int, opening: bool) -> int:
	# Two ordinary slots are always available within the next six phases.
	var last := 10 if opening else first + 5
	while _through < last:
		_last_event = _draw(_event_rng, _event_bag, EVENTS, _last_event)
		_schedule[_through + _event_rng.range_int(1, 2)] = _last_event
		_through += 3
	var candidates := PackedInt32Array()
	for n in range(first, last + 1):
		if n % 3 != 0 and not _schedule.has(n):
			candidates.append(n)
			if not opening and candidates.size() == 2:
				break
	return candidates[_curse_rng.range_int(0, candidates.size() - 1)]


static func _draw(rng: RngStream, bag: Array, choices: Array, previous: StringName) -> StringName:
	if bag.is_empty():
		bag.append_array(choices)
	var pick := rng.range_int(0, bag.size() - 1)
	if bag[pick] == previous:
		pick = (pick + 1) % bag.size()
	return bag.pop_at(pick)
