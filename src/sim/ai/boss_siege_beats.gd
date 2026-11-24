class_name BossSiegeBeats
extends RefCounted
## The Siege Engine's big beats on the shared rhythm (BossBeats): the Target Lock (its circle and its shell), the
## Shockwave under the cover rule (its windup and its blast) and the ammo cart (its roll, then its Doom Shell or its
## blast). What each needs and how it begins is here; when each comes is BossBeats's.
## - The order (order_of, compiled into BossBeatTable.orders): a phase plays the beats it has, round and round: the
##   Lock (from lock_phase), the Shockwave (from cover_phase, when the phase has a `slam_ring` attack), the cart (from
##   doom_phase; passed once the phase's carts_in are spent). Before cover_phase the cart opens the order, so even a
##   phase cut short by a fast kill meets its cart.
## - A beat begins once the boss's attack under way, if any, is a light one (LIGHT: the turrets' cross and the rail)
##   and no falling rock of its is still coming down (ready). The Shockwave also needs the boss between attacks and a
##   boulder standing; with none standing it waits up to one Lock's length (lock_ticks) from the tick it was due, then
##   is passed, so it never strikes with no cover to take.
## - The hold: the boss starts only its light attacks from the tick a beat is due through its calm (no mortar or
##   barrage, so no falling rock; no punish and no gap-closer); while the Shockwave is due it starts nothing, so the
##   Shockwave can begin (BossBeatKinds.needs_idle). Under the cover rule the Shockwave starts only as its beat
##   (BossSiege.holds).
## Pure: no stream is drawn.

const M := BossAttackTable.Move
const NONE := BossBeatKinds.NONE
const LOCK := BossBeatKinds.SIEGE_LOCK
const SHOCK := BossBeatKinds.SIEGE_SHOCK
const CART := BossBeatKinds.SIEGE_CART
## The moves the boss may start while a beat runs or is due: the turrets' cross and the rail.
const LIGHT: Array[int] = [M.PATTERN, M.LANES]


## The beats `phase` plays, in order (read live, so a change to the siege table is seen at once).
static func order_of(t: BossTable, st: BossSiegeTable, phase: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var cart := st.carts_in(phase) > 0
	var early := phase < st.cover_phase
	if cart and early:
		out.append(CART)
	if phase >= st.lock_phase:
		out.append(LOCK)
	if not early and shock_of(t, phase) >= 0:
		out.append(SHOCK)
	if cart and not early:
		out.append(CART)
	return out


## The `slam_ring` attack of the table's phase `phase` (its index in the boss's attacks), or -1.
static func shock_of(t: BossTable, phase: int) -> int:
	if phase < 0 or phase >= t.phase_attacks.size():
		return -1
	for k in t.phase_attacks[phase]:
		if t.attacks[k].move == M.SLAM_RING:
			return k
	return -1


## BossBeatKinds.start: beat `kind` of boss i (in `phase`) begins, is passed, or waits.
static func start(w: World, i: int, kind: int, phase: int) -> int:
	var fs := w.boss_fight
	match kind:
		LOCK:
			BossSiege.begin_lock(w, i, BossAi.table_of(w, i).siege)
			return BossBeatKinds.STARTED
		SHOCK:
			if fs.sg_b_x.is_empty():
				var waited := w.tick - fs.beat_at
				var wait := BossAi.table_of(w, i).siege.lock_ticks
				return BossBeatKinds.PASSED if waited >= wait else BossBeatKinds.NOT_YET
			if w.actors.state[i] != EnemyAi.State.MOVE:
				return BossBeatKinds.NOT_YET
			BossAi.start_attack(w, i, shock_of(BossAi.table_of(w, i), phase))
			return BossBeatKinds.STARTED
		CART:
			var st := BossAi.table_of(w, i).siege
			if fs.sg_doom_n >= st.carts_in(phase):
				return BossBeatKinds.PASSED
			return BossBeatKinds.STARTED if BossDoom.send(w, i, st) else BossBeatKinds.RETRY
	return BossBeatKinds.PASSED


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


## True when a beat of boss i may begin as far as the siege goes: the hero lives, the attack under way (if any) is a
## light one and no falling rock of its is still coming down.
static func ready(w: World, i: int) -> bool:
	if w.player_dead():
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
