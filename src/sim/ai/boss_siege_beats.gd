class_name BossSiegeBeats
extends RefCounted
## The Siege Engine's fight rhythm (BossSiegeTable.beat_*; BossFightStore.sg_beat_*): one big mechanic at a time, so
## that a player who reads each one can dodge everything. The big beats are the Target Lock (its circle and its
## shell), the Shockwave under the cover rule (its windup and its blast) and the ammo cart (its roll, then its Doom
## Shell or its blast).
## - The order: a phase plays the beats it has, round and round: the Lock (from lock_phase), the Shockwave (from
##   cover_phase, when the phase has a `slam_ring` attack), the cart (from doom_phase; passed once the phase's
##   carts_in are spent). Before cover_phase the cart opens the order, so even a phase cut short by a fast kill meets
##   its cart.
## - The spacing: the phase's first beat beat_first_ticks after it begins (the first tick the boss stands in it); each
##   next one beat_calm_ticks and then the phase's gap_ticks after the last one ended. Never two at once.
## - A beat begins once it is due, the boss is not kneeling, none of its attacks but a light one (LIGHT: the turrets'
##   cross and the rail) is under way, and no falling rock of its is still coming down. The Shockwave also needs the
##   boss between attacks and a boulder standing; with none standing when it is due it is passed, so it never strikes
##   with no cover to take.
## - The hold: from the tick a beat is due, through the beat and the calm after it, the boss starts only its light
##   attacks (no mortar or barrage, so no falling rock; no punish and no gap-closer); while the Shockwave is due it
##   starts nothing, so the Shockwave can begin. Under the cover rule the Shockwave starts only as its beat
##   (BossSiege.holds).
## Pure: no stream is drawn.

const M := BossAttackTable.Move
const NONE := 0
const LOCK := 1
const SHOCK := 2
const CART := 3
## The moves the boss may start while a beat runs or is due: the turrets' cross and the rail.
const LIGHT: Array[int] = [M.PATTERN, M.LANES]
## A cart with no open way: the next try this many ticks later.
const RETRY_TICKS := 60


## BossSiege.advance, after the lock and the cart ran this tick (boss i in `phase`): a beat over ends; the first tick
## the boss stands in a new phase starts that phase's order; the next beat begins when it may.
static func advance(w: World, i: int, st: BossSiegeTable, phase: int) -> void:
	var fs := w.boss_fight
	if fs.sg_beat_run != NONE and not running(w, i, fs.sg_beat_run):
		end(w, st, phase)
	if w.actors.state[i] != BossAi.GATE and phase != fs.sg_beat_phase:
		fs.sg_beat_phase = phase
		fs.sg_beat_k = 0
		if fs.sg_beat_run == NONE:
			fs.sg_beat_at = w.tick + st.beat_first_ticks
	if not _may_begin(w, i, phase):
		return
	match next_of(w, i, st, phase):
		LOCK:
			BossSiege.begin_lock(w, i, st)
			_begin(w, i, st, phase, LOCK)
		SHOCK:
			if w.boss_fight.sg_b_x.is_empty():
				skip(w, i, st, phase, SHOCK)
			elif w.actors.state[i] == EnemyAi.State.MOVE:
				BossAi.start_attack(w, i, shock_of(w, i, phase))
				_begin(w, i, st, phase, SHOCK)
		CART:
			if fs.sg_doom_n >= st.carts_in(phase):
				skip(w, i, st, phase, CART)
			elif BossDoom.send(w, i, st):
				_begin(w, i, st, phase, CART)
			else:
				fs.sg_beat_at = w.tick + RETRY_TICKS


## The beats `phase` plays, in order.
static func order(w: World, i: int, st: BossSiegeTable, phase: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var cart := st.carts_in(phase) > 0
	var early := phase < st.cover_phase
	if cart and early:
		out.append(CART)
	if phase >= st.lock_phase:
		out.append(LOCK)
	if not early and shock_of(w, i, phase) >= 0:
		out.append(SHOCK)
	if cart and not early:
		out.append(CART)
	return out


## The next beat of `phase` (NONE when it plays none).
static func next_of(w: World, i: int, st: BossSiegeTable, phase: int) -> int:
	var o := order(w, i, st, phase)
	return NONE if o.is_empty() else o[w.boss_fight.sg_beat_k % o.size()]


## The `slam_ring` attack of boss i's phase `phase` (its index in the boss's attacks), or -1.
static func shock_of(w: World, i: int, phase: int) -> int:
	var t := BossAi.table_of(w, i)
	if phase < 0 or phase >= t.phase_attacks.size():
		return -1
	for k in t.phase_attacks[phase]:
		if t.attacks[k].move == M.SLAM_RING:
			return k
	return -1


## True while beat `kind` of boss i still runs: the lock's circle is out, the Shockwave winds up or strikes, a cart
## rolls or its Doom Shell is due.
static func running(w: World, i: int, kind: int) -> bool:
	match kind:
		LOCK:
			return w.boss_fight.sg_lock_from >= 0
		SHOCK:
			return shocking(w, i)
		CART:
			return BossDoom.busy(w)
	return false


## True while boss i winds up a `slam_ring` attack or strikes with it.
static func shocking(w: World, i: int) -> bool:
	var atk := BossAi.attack_of(w, i)
	if atk == null or atk.move != M.SLAM_RING:
		return false
	var s := w.actors.state[i]
	return s == EnemyAi.State.WINDUP or s == EnemyAi.State.ACTIVE


## True when the next beat of boss i's `phase` may begin now (the class comment's rule; the Shockwave's own needs are
## advance's).
static func _may_begin(w: World, i: int, phase: int) -> bool:
	var fs := w.boss_fight
	if fs.sg_beat_run != NONE or fs.sg_beat_phase != phase or fs.sg_beat_at < 0:
		return false
	if w.tick < fs.sg_beat_at or w.actors.state[i] == BossAi.GATE or w.player_dead():
		return false
	var atk := BossAi.attack_of(w, i)
	if atk != null and not LIGHT.has(atk.move):
		return false
	return not _rock_coming(w, w.actors.ids[i])


## True while a falling rock of boss `id`'s has not landed yet.
static func _rock_coming(w: World, id: int) -> bool:
	var bs := w.bosses
	for k in bs.hz_x.size():
		if bs.hz_boss[k] == id and bs.hz_arm[k] > w.tick:
			return true
	return false


static func _begin(w: World, i: int, st: BossSiegeTable, phase: int, kind: int) -> void:
	var fs := w.boss_fight
	if next_of(w, i, st, phase) == kind:
		fs.sg_beat_k += 1
	fs.sg_beat_run = kind
	fs.sg_beat_at = -1


## The beat running ends now: the next one after the calm and the phase's gap.
static func end(w: World, st: BossSiegeTable, phase: int) -> void:
	var fs := w.boss_fight
	fs.sg_beat_run = NONE
	fs.sg_beat_end = w.tick
	fs.sg_beat_at = w.tick + st.beat_calm_ticks + st.gap_ticks(phase)


## A beat that cannot begin (a Shockwave with no boulder standing, a cart with none left this phase) is passed.
static func skip(w: World, i: int, st: BossSiegeTable, phase: int, kind: int) -> void:
	_begin(w, i, st, phase, kind)
	end(w, st, phase)


## True while a beat is due for boss i (it may wait for an attack under way, or a rock still falling).
static func _due(w: World, i: int) -> bool:
	var fs := w.boss_fight
	if fs.sg_beat_run != NONE or fs.sg_beat_at < 0 or w.tick < fs.sg_beat_at:
		return false
	return fs.sg_beat_phase == w.bosses.phase[BossAi.entry_of(w, i)]


## True while boss i, running the siege, may not start attack atk (the class comment's hold).
static func holds(w: World, i: int, atk: BossAttackTable) -> bool:
	var fs := w.boss_fight
	if atk == null or fs.sg_boss != w.actors.ids[i]:
		return false
	var st := BossAi.table_of(w, i).siege
	var phase := w.bosses.phase[BossAi.entry_of(w, i)]
	var next := next_of(w, i, st, phase) if _due(w, i) else NONE
	if next == SHOCK and not fs.sg_b_x.is_empty():
		return true  # Nothing starts, so the Shockwave can
	return (held(w, st) or next != NONE) and not LIGHT.has(atk.move)


## True while a beat runs or its calm is not over.
static func held(w: World, st: BossSiegeTable) -> bool:
	var fs := w.boss_fight
	if fs.sg_beat_run != NONE:
		return true
	return fs.sg_beat_end >= 0 and w.tick < fs.sg_beat_end + st.beat_calm_ticks


## The hero is dead or out of the room: the beat running ends now.
static func cancel(w: World, st: BossSiegeTable, phase: int) -> void:
	if w.boss_fight.sg_beat_run != NONE:
		end(w, st, phase)


## The reader's "beats": "running" (NONE, LOCK, SHOCK or CART), "next" (the next beat's kind, NONE when the phase
## plays none), "in" (ticks until it is due, 0 when due, -1 while one runs or before the phase's order starts),
## "held" (the boss starts only its light attacks now) and "order" (the phase's beats).
static func state(w: World, i: int, st: BossSiegeTable, phase: int) -> Dictionary:
	var fs := w.boss_fight
	return {
		"running": fs.sg_beat_run,
		"next": next_of(w, i, st, phase),
		"in": maxi(0, fs.sg_beat_at - w.tick) if fs.sg_beat_at >= 0 else -1,
		"held": held(w, st) or _due(w, i),
		"order": order(w, i, st, phase),
	}
