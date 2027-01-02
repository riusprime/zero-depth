class_name AbyssHunters
extends RefCounted
## Eight waves during a 45-second defense. Each arrives in two groups from
## different rifts. One place stays free for the independent crystal attacker.
## The Heart, player and allies never count against the twelve opponents.

const K := ActorStore.Kind
const LIMIT := 12
const FIRST := 4
const SLOTS := FIRST + LIMIT - 1
# Gaps in seconds: 5, 5.5, 6, 5, 7, 5.5, 6, 5. The final value is the end.
const START := [0, 300, 630, 990, 1290, 1710, 2040, 2400, 2700]
const TEAMS := [
	[[K.VOID_MOTE, K.VOID_MOTE, K.VOID_WEAVER], [K.VOID_MOTE, K.VOID_MOTE]],
	[[K.VOID_MOTE, K.VOID_MOTE, K.VOID_SENTRY], [K.VOID_MOTE, K.VOID_SENTRY]],
	[[K.VOID_MOTE, K.VOID_MOTE, K.VOID_KNIGHT], [K.VOID_MOTE, K.VOID_MOTE]],
	[[K.VOID_MOTE, K.VOID_MOTE, K.VOID_RAY], [K.VOID_MOTE, K.VOID_MOTE]],
]
const CROSSING := [K.VOID_MOTE, K.VOID_MOTE]
const FLANK := [534, -804, 786, -496, 655, -945, 478, -672]


static func wave(ticks: int) -> int:
	for i in range(1, START.size()):
		if ticks < START[i]:
			return i - 1
	return START.size() - 2


static func _second(n: int) -> int:
	return (START[n] + START[n + 1]) / 2


static func age(z: AbyssState) -> int:
	if z.traversing():
		return (z.defense_ticks - AbyssWaves.DURATION) % AbyssWaves.DASH_WAVE
	var n := wave(z.defense_ticks)
	var split := _second(n)
	return z.defense_ticks - (split if z.defense_ticks >= split else int(START[n]))


static func _team(z: AbyssState) -> Array:
	if z.traversing():
		return CROSSING
	var n := wave(z.defense_ticks)
	return TEAMS[(n + z.phase) % TEAMS.size()][int(z.defense_ticks >= _second(n))]


## A slot is promised for the full tell. Reserve once and never top up a
## warning if the player frees more space while the tear is already visible.
static func count(z: AbyssState) -> int:
	var bits := z.hunter_mask
	var total := 0
	while bits > 0:
		bits &= bits - 1
		total += 1
	return total


static func mouth(z: AbyssState) -> Vector2:
	return z.center + Kin.dir(z.hunter_bearing & 4095) * (z.arena_radius * 0.76)


## Pick the flank once, relative to the hero at the start of the tell.
## Moving can evade the arrival. Never slide a portal along behind the player.
static func _bearing(w: World, z: AbyssState) -> int:
	var n := wave(z.defense_ticks)
	var turn := n * 2 + int(z.defense_ticks >= _second(n))
	if z.traversing():
		turn = (z.defense_ticks - AbyssWaves.DURATION) / AbyssWaves.DASH_WAVE
	var offset := int(FLANK[(turn + z.phase * 3) % FLANK.size()])
	var here := Kin.angle_of(z.walker(w) - z.center)
	var angle := (here + offset) & 4095
	if z.hunter_bearing >= 0 and absi(((angle - z.hunter_bearing + 2048) & 4095) - 2048) < 704:
		# A fixed angle on the opposite flank separates the two candidates
		# by at least 1,460 units. One is always clear of the last opening.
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
	var left := mini(space(w, z), _team(z).size())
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


static func advance(w: World, z: AbyssState) -> void:
	var elapsed := age(z)
	if elapsed == 0:
		warn(w, z)
	elif elapsed == AbyssWaves.TELL and z.hunter_mask:
		if z.hunter_bearing >= 0:
			_release(w, z)
		z.hunter_mask = 0


static func _release(w: World, z: AbyssState) -> void:
	var team := _team(z)
	var size := mini(count(z), mini(space(w, z), team.size()))
	var tangent := Kin.dir((z.hunter_bearing + 1024) & 4095)
	var at := mouth(z)
	var spawned := 0
	for slot in range(FIRST, SLOTS):
		if spawned >= size:
			break
		if not (z.hunter_mask & (1 << (slot - FIRST))):
			continue
		var kind: int = team[spawned]
		if w.enemy_table(kind) == null or w.actors.index_of(z.invaders[slot]) >= 0:
			continue
		var offset := (spawned - (size - 1) * 0.5) * 1.05
		var id := w.add_enemy(kind, at + tangent * offset)
		z.invaders[slot] = id
		SpawnDirector.scale_arrival(w, w.actors.index_of(id), w.run_ticks)
		spawned += 1
	if spawned > 0:
		z.checkpoint_tick = w.tick
