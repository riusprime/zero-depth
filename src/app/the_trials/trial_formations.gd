extends RefCounted
## A phase's entire roster is drafted up front, independently of combat RNG.
## Each file has an approach and a footprint. The director decides when there
## is room to signal and admit each individual member.

const K := ActorStore.Kind
const SECOND := SimTick.TICKS_PER_SECOND
const CROSSINGS_FROM := 19
const FILES := &"charger_files"
const FAN := &"shooter_fan"
const WEDGE := &"golem_wedge"
const CRESCENT := &"crescent"
const WAVE := &"swarm"
const SHAPES := [FILES, FAN, WEDGE, CRESCENT, WAVE]
# One row per phase: seconds, planned arrivals including the mark, simultaneous bodies.
const PRESSURE := [
	[30, 14, 5],
	[32, 16, 5],
	[34, 18, 5],
	[34, 19, 6],
	[36, 21, 7],
	[38, 24, 8],
	[38, 25, 8],
	[39, 26, 9],
	[40, 27, 9],
	[41, 28, 10],
	[42, 30, 10],
	[44, 32, 11],
	[44, 33, 12],
	[45, 34, 12],
	[46, 36, 13],
	[47, 38, 13],
	[48, 40, 14],
	[50, 40, 14],
	[50, 41, 14],
	[51, 42, 15],
	[52, 43, 15],
	[53, 44, 15],
	[54, 45, 16],
	[54, 46, 16],
	[54, 46, 16],
	[55, 46, 16],
	[56, 47, 17],
	[57, 48, 17],
	[58, 49, 18],
	[60, 50, 18],
]

var duration := 0
var budget := 0
var limit := 0
var lead := &""
var groups: Array[Group] = []
var _rng: RngStream
var _phase := 0


class Group:
	var shape: StringName
	var kinds: PackedInt32Array
	var at := 0
	var stride := 0
	var turn := 0
	var sign_side := 1
	var origin := Vector2.ZERO
	var heading := 0

	func position(n: int) -> Vector2:
		var forward := Kin.dir(heading)
		var side := Vector2(-forward.y, forward.x) * sign_side
		var rank := (n + 1) / 2
		var wing := -1 if n % 2 == 0 else 1
		match shape:
			FILES:
				return origin + forward * (7.2 + (n / 2) * 1.15) + side * (wing * 1.55)
			FAN:
				var spread := (n * 2 - kinds.size() + 1) * 117
				return origin + Kin.dir(heading + spread * sign_side) * 9.0
			WEDGE:
				return origin + forward * (6.8 + rank * 1.8) + side * (wing * rank * 1.8)
			CRESCENT:
				return origin + Kin.dir(heading + rank * wing * 320 * sign_side) * 7.6
			_:
				return origin + forward * (7.5 + n / 3) + side * (n % 3 - 1) * 1.25


func plan(
	seed_value: int, phase: int, previous: StringName, event: StringName, marked: bool
) -> void:
	_rng = RngStream.derive(seed_value, "trial_formation_%d" % phase)
	_phase = phase
	var row: Array = PRESSURE[mini(phase, PRESSURE.size()) - 1]
	duration = row[0] * SECOND
	budget = row[1]
	limit = row[2]
	var room := budget - int(marked)
	if phase == 1:
		# A lone, distant charger leaves the opening mutation easy to see.
		_add(FILES, PackedInt32Array([K.CHARGER]))
		room -= 1
	elif event == &"double_trouble":
		var shape := CRESCENT if previous == WEDGE else WEDGE
		_add(shape, PackedInt32Array([K.WARDEN, K.RUBBLE_WARDEN]))
		room -= 2
	elif event == &"hunt":
		var shape := CRESCENT if previous == FILES else FILES
		_add(shape, _file(FILES, mini(6, phase)))
		room -= groups[0].kinds.size()
	elif event == &"flood" and phase == 17 and previous != FILES:
		_flood_crossing()
		return
	var bag := []
	var last: StringName = previous if groups.is_empty() else groups.back().shape
	while room > 0:
		if bag.is_empty():
			bag = SHAPES.duplicate()
		var index := _rng.range_int(0, bag.size() - 1)
		if bag.size() > 1 and bag[index] == last:
			index = (index + 1) % bag.size()
		var shape: StringName = bag.pop_at(index)
		var count := mini(room, _size(shape))
		var group := _file(shape, count)
		if phase >= CROSSINGS_FROM and event == &"":
			# The second marksman fires from the far wing after the first
			# lane is already visible. Keep the same headcount and cadence.
			if shape == FAN and count >= 5:
				group[4] = K.SNIPER
			elif shape == FILES and count >= 6:
				group[0] = K.EMBER_CHARGER
				group[5] = K.FROST_CHARGER
			elif marked and shape == CRESCENT and count >= 6:
				# A marksman closes the far end of a full escort.
				group[5] = K.SNIPER
		# A shooting gallery needs a pursuer. Give a leading swarm its front line.
		if groups.is_empty() and shape in [FAN, WAVE]:
			group.insert(0, _charger())
			if group.size() > room:
				group.resize(room)
		_add(shape, group)
		room -= group.size()
		last = shape
	lead = groups[0].shape
	_schedule(marked)


## Time the volleys to the first tide, then split the return into flanking
## pairs. On later visits to The Flood the standard shuffle takes over.
func _flood_crossing() -> void:
	lead = FILES
	for spec in [
		[0, FILES, 10],
		[8, FAN, 5],
		[16, WAVE, 12],
		[25, WEDGE, 3],
		[30, CRESCENT, 4],
		[36, CRESCENT, 2],
		[40, CRESCENT, 2],
		[45, CRESCENT, 2],
	]:
		_add(spec[1], _file(spec[1], spec[2]))
		groups[-1].at = spec[0] * SECOND


func _size(shape: StringName) -> int:
	match shape:
		FILES:
			return clampi(2 + _phase / 2, 2, 10)
		FAN:
			return clampi(1 + _phase / 4, 1, 5)
		WEDGE:
			return clampi(1 + _phase / 6, 1, 4)
		CRESCENT:
			return clampi(2 + _phase / 3, 2, 6)
		_:
			return clampi(2 + _phase / 2, 3, 12)


func _charger() -> int:
	var veteran := mini(580, (_phase - 5) * 22)
	if _phase < 6 or not _rng.chance_permille(veteran):
		return K.CHARGER
	return K.FROST_CHARGER if _phase >= 9 and _rng.range_int(0, 1) == 1 else K.EMBER_CHARGER


func _file(shape: StringName, count: int) -> PackedInt32Array:
	var kinds := PackedInt32Array()
	for i in count:
		match shape:
			FILES:
				kinds.append(_charger())
			FAN:
				var shooter := K.NEEDLE
				if i == 1 and _phase >= 5:
					shooter = K.SNIPER
					if _phase >= 15 and _rng.chance_permille(500):
						shooter = K.SPLIT_SNIPER
				elif i == 2 and _phase >= 8:
					shooter = K.ARC_CASTER
				kinds.append(shooter)
			WEDGE:
				var rubble := _phase >= 7 and i % 2 == 1
				kinds.append(K.RUBBLE_WARDEN if rubble else K.WARDEN)
			CRESCENT:
				if i == 1 and _phase >= 12:
					kinds.append(K.STAR_WARPER)
				elif i == 3 and _phase >= 16 and _rng.chance_permille(450):
					kinds.append(K.GRAVITY_NODE)
				else:
					kinds.append(_charger() if i % 3 != 2 else K.SWARMER)
			WAVE:
				kinds.append(K.SWARMER)
	return kinds


func _add(shape: StringName, kinds: PackedInt32Array) -> void:
	var file := Group.new()
	file.shape = shape
	file.kinds = kinds
	file.stride = _rng.range_int(18, 23) if shape == WAVE else _rng.range_int(22, 30)
	file.turn = _rng.range_int(1190, 2770)
	file.sign_side = -1 if _rng.range_int(0, 1) == 0 else 1
	groups.append(file)


## Distribute the breathing room between files and keep two seconds clear
## before the bell. The director reserves the entrance for a marked target.
func _schedule(marked: bool) -> void:
	var travel := 0
	for file in groups:
		travel += (file.kinds.size() - 1) * file.stride
	var rest := duration - 2 * SECOND - travel - int(marked) * 3 * SECOND
	var offset := 0
	for i in groups.size():
		var file := groups[i]
		file.at = offset + rest * i / maxi(1, groups.size() - 1)
		offset += (file.kinds.size() - 1) * file.stride
