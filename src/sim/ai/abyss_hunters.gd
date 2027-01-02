class_name AbyssHunters
extends RefCounted
## The eight main waves have their own clock. Each can send one more
## squad when the fight thins out. The pillar Stalker has the last place.
## The Heart, player and allies never count against the twelve opponents.

const K := ActorStore.Kind
const LIMIT := 12
const FIRST := 4
const SLOTS := FIRST + LIMIT - 1
# Gaps in seconds: 5, 5.5, 6, 5, 7, 5.5, 6, 5. The final value is the end.
const START := [0, 300, 630, 990, 1290, 1710, 2040, 2400, 2700]
const SURGES := [1, 4, 6]
# Front line, flanking pair on a surge, reinforcements after losses.
const TEAMS := [
	[
		[K.VOID_KNIGHT, K.VOID_STALKER, K.VOID_MOTE],
		[K.VOID_RAY, K.VOID_SENTRY],
		[K.VOID_BLOOM, K.VOID_STALKER]
	],
	[
		[K.VOID_BLOOM, K.VOID_STALKER, K.VOID_SENTRY],
		[K.VOID_KNIGHT, K.VOID_MOTE],
		[K.VOID_RAY, K.VOID_WEAVER]
	],
	[
		[K.VOID_RAY, K.VOID_WEAVER, K.VOID_STALKER],
		[K.VOID_BLOOM, K.VOID_MOTE],
		[K.VOID_KNIGHT, K.VOID_MOTE]
	],
	[
		[K.VOID_KNIGHT, K.VOID_WEAVER, K.VOID_STALKER],
		[K.VOID_STALKER, K.VOID_SENTRY],
		[K.VOID_RAY, K.VOID_SENTRY]
	],
]
const CROSSING := [K.VOID_STALKER, K.VOID_MOTE]
const FLANK := [534, -804, 786, -496, 655, -945, 478, -672]


static func wave(ticks: int) -> int:
	for i in range(1, START.size()):
		if ticks < START[i]:
			return i - 1
	return START.size() - 2


static func age(z: AbyssState) -> int:
	return z.defense_ticks - z.hunter_since if z.hunter_since >= 0 else AbyssWaves.TELL


static func _surge(z: AbyssState) -> bool:
	if not z.defending():
		return false
	var n := wave(z.defense_ticks)
	return n in SURGES and z.hunter_since == START[n]


static func _team(z: AbyssState, flank: int) -> Array:
	if z.traversing():
		return CROSSING
	var n := wave(z.defense_ticks)
	var squad := 2 if z.hunter_since > START[n] else flank
	return TEAMS[(n + z.phase) % TEAMS.size()][squad]


## Reserve once. A kill during the warning cannot increase its payload.
static func count(z: AbyssState) -> int:
	var bits := z.hunter_mask
	var total := 0
	while bits > 0:
		bits &= bits - 1
		total += 1
	return total


static func first_group(z: AbyssState, total: int) -> int:
	return (total + 1) / 2 if _surge(z) else total


static func _offset(z: AbyssState) -> int:
	var n := wave(z.defense_ticks)
	var turn := n * 2 + int(z.hunter_since > START[n])
	if z.traversing():
		turn = (z.defense_ticks - AbyssWaves.DURATION) / AbyssWaves.DASH_WAVE
	return FLANK[(turn + z.phase * 3) % FLANK.size()]


static func _angle(z: AbyssState, flank: int) -> int:
	return (z.hunter_bearing - flank * signi(_offset(z)) * 1550) & 4095


static func mouth(z: AbyssState, flank := 0) -> Vector2:
	return z.center + Kin.dir(_angle(z, flank)) * (z.arena_radius * 0.76)


## Pick both flanks once relative to the hero at the start of the tell.
## Moving can evade the arrival. Never slide a portal behind the player.
static func _bearing(w: World, z: AbyssState) -> int:
	var offset := _offset(z)
	var here := Kin.angle_of(z.walker(w) - z.center)
	var angle := (here + offset) & 4095
	if z.hunter_bearing >= 0 and absi(((angle - z.hunter_bearing + 2048) & 4095) - 2048) < 704:
		angle = (here - signi(offset) * 982) & 4095
	return angle


## Count independent enemies in a mixed training room too. Allow exactly one
## lead Stalker in addition to the hunters even if it is killed mid-wave.
static func space(w: World, z: AbyssState) -> int:
	var a := w.actors
	var left := 2 if z.traversing() else LIMIT - 1
	var lead := z.invaders[z.lane] if z.defending() else -1
	for i in range(1, a.size()):
		if a.dead[i] or a.teams[i] != ActorStore.TEAM_ENEMY:
			continue
		if a.ids[i] != z.actor_id and a.ids[i] != lead:
			left -= 1
	return maxi(0, left)


static func warn(w: World, z: AbyssState) -> void:
	if z.invaders.size() < SLOTS:
		z.invaders.resize(SLOTS)
	z.hunter_mask = 0
	z.hunter_since = z.defense_ticks
	var size := _team(z, 0).size()
	if _surge(z):
		size += _team(z, 1).size()
	var left := mini(space(w, z), size)
	if left == 0:
		return
	for slot in range(FIRST, SLOTS):
		var i := w.actors.index_of(z.invaders[slot])
		if i >= 0 and not w.actors.dead[i]:
			continue
		z.hunter_mask |= 1 << (slot - FIRST)
		left -= 1
		if left == 0:
			break
	z.hunter_bearing = _bearing(w, z)


## After a quick clear a new rift opens 2.5 seconds into the wave.
## In a crowd, wait for a few kills. Leave the next wave a full 90-tick tell.
static func _reinforce(w: World, z: AbyssState, n: int, elapsed: int) -> bool:
	if z.hunter_since > START[n] or elapsed < 150:
		return false
	if z.defense_ticks + AbyssWaves.TELL >= START[n + 1]:
		return false
	var hunters := LIMIT - 1 - space(w, z)
	return hunters <= (4 if elapsed < 180 else 7)


static func advance(w: World, z: AbyssState) -> void:
	var n := wave(z.defense_ticks)
	var elapsed := z.defense_ticks - int(START[n])
	if z.traversing():
		if (z.defense_ticks - AbyssWaves.DURATION) % AbyssWaves.DASH_WAVE == 0:
			warn(w, z)
	elif elapsed == 0 or _reinforce(w, z, n, elapsed):
		warn(w, z)
	if age(z) == AbyssWaves.TELL and z.hunter_mask:
		if z.hunter_bearing >= 0 and z.hunter_since >= 0:
			_release(w, z)
		z.hunter_mask = 0


static func _release(w: World, z: AbyssState) -> void:
	var size := mini(count(z), space(w, z))
	var split := first_group(z, size)
	var spawned := 0
	for slot in range(FIRST, SLOTS):
		if spawned >= size:
			break
		if not (z.hunter_mask & (1 << (slot - FIRST))):
			continue
		var flank := int(spawned >= split)
		var index := spawned - split * flank
		var team := _team(z, flank)
		if index >= team.size() or w.actors.index_of(z.invaders[slot]) >= 0:
			continue
		var kind: int = team[index]
		if w.enemy_table(kind) == null:
			continue
		var width := split if flank == 0 else size - split
		var offset := (index - (width - 1) * 0.5) * 1.10
		var tangent := Kin.dir((_angle(z, flank) + 1024) & 4095)
		var id := w.add_enemy(kind, mouth(z, flank) + tangent * offset)
		z.invaders[slot] = id
		SpawnDirector.scale_arrival(w, w.actors.index_of(id), w.run_ticks)
		spawned += 1
	if spawned > 0:
		z.checkpoint_tick = w.tick
