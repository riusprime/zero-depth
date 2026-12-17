class_name BossBeats
extends RefCounted
## Every boss's fight rhythm, one scheduler for all (BossTable.beats, a BossBeatTable; BossFightStore.beat_*): one big
## mechanic at a time, with calm between, so that a player who reads each one can dodge everything. What each kind of
## beat does is BossBeatKinds's; when each comes is this.
## - The order: a phase plays its beats (BossBeatTable.orders) round and round.
## - The spacing: the phase's first beat first_of(phase) after the boss first stands in it; each next one calm_ticks
##   and then the phase's gap after the last one ended (no gap in the phase's first round when first_round_calm, so
##   a phase cut short by a fast kill still shows its whole order). Never two at once.
## - A beat begins once it is due, the boss is not kneeling, the calm is over and the kind's own needs are met
##   (BossBeatKinds.ready, start); a phase's first beat also waits for the kneel's adds to rise. A beat the boss starts
##   itself (an attack of the order picked as its entry or its punish, the Tidecaller's Pull) is taken as the beat
##   running; the order's attacks are never picked by weight (may_pick).
## - A kneel ends the beat running (BossBeatKinds.stop), as the hero's death does: the new phase's order starts after
##   it.
## - The hold: from the tick a beat is due, through the beat, to hold_ticks after it ends, the boss starts only the
##   phase's light attacks (holds: its pick, its punish and its gap-closer); while a beat that needs the boss between
##   attacks is due, it starts nothing (BossBeatKinds.needs_idle).
## - One boss runs the rhythm at a time: the first live one with beats, once it has risen. Its own mechanic ticks it
##   (BossSiege, BossDance: BossBeatTable.driven), else tick() does (tick phase 6).
## Pure: no stream is drawn.

const NONE := BossBeatKinds.NONE


## Tick phase 6 (BossSignatures.advance): the rhythm of a boss whose own mechanic does not tick it.
static func tick(w: World) -> void:
	var i := boss_of(w)
	if i < 0 or table_of(w, i) == null or table_of(w, i).driven:
		return
	if BossSlow.fight_over(w):
		cancel(w)
		return
	advance(w, i, w.bosses.phase[BossAi.entry_of(w, i)])


## The boss that runs the rhythm (its actor index), or -1. The first live one with beats takes it once it has risen.
static func boss_of(w: World) -> int:
	var bs := w.bosses
	var fs := w.boss_fight
	var a := w.actors
	if fs.beat_boss >= 0:
		var i := a.index_of(fs.beat_boss)
		return i if i >= 0 and a.dead[i] == 0 else -1
	for b in bs.size():
		var t: BossTable = w.boss_tables[bs.table[b]]
		var i := a.index_of(bs.ids[b])
		if t.beats == null or i < 0 or a.dead[i] == 1 or a.state[i] == EnemyAi.State.SPAWN:
			continue
		if BossTwin.is_twin(w, i):
			continue  # A pair's rhythm is its boss's (the amber Warden's)
		fs.clear_beats()
		fs.beat_boss = bs.ids[b]
		return i
	return -1


static func table_of(w: World, i: int) -> BossBeatTable:
	return BossAi.table_of(w, i).beats


## Boss i's table (BossBeatKinds reads the rhythm's numbers from its beats' source).
static func _t(w: World, i: int) -> BossTable:
	return BossAi.table_of(w, i)


## One tick of boss i's rhythm (in `phase`): a beat over ends; one it started itself is taken as the beat running; the
## first tick the boss stands in a new phase starts that phase's order; the next beat begins when it may.
static func advance(w: World, i: int, phase: int) -> void:
	var fs := w.boss_fight
	var t := _t(w, i)
	if fs.beat_boss != w.actors.ids[i]:
		fs.clear_beats()
		fs.beat_boss = w.actors.ids[i]
	if fs.beat_run != NONE and w.actors.state[i] == BossAi.GATE:
		BossBeatKinds.stop(w, i, fs.beat_run)
		end(w, i, phase)
	if fs.beat_run == NONE:
		var own := BossBeatKinds.adopted(w, i, BossBeatKinds.order_of(t, phase))
		if own != NONE:
			begin(w, i, phase, own)
	elif not BossBeatKinds.running(w, i, fs.beat_run):
		end(w, i, phase)
	if w.actors.state[i] != BossAi.GATE and phase != fs.beat_phase:
		fs.beat_phase = phase
		fs.beat_k = 0
		if fs.beat_run == NONE:
			fs.beat_at = w.tick + BossBeatKinds.first_of(t, phase)
	var next := next_of(w, i, phase)
	if next == NONE or not may_begin(w, i, phase, next):
		return
	match BossBeatKinds.start(w, i, next, phase):
		BossBeatKinds.STARTED:
			begin(w, i, phase, next)
		BossBeatKinds.PASSED:
			skip(w, i, phase, next)
		BossBeatKinds.RETRY:
			fs.beat_at = w.tick + BossBeatKinds.RETRY_TICKS


## The beats boss i's `phase` plays, in order.
static func order(w: World, i: int, phase: int) -> PackedInt32Array:
	var t := _t(w, i)
	return BossBeatKinds.order_of(t, phase) if t.beats != null else PackedInt32Array()


## The next beat of `phase` (NONE when it plays none).
static func next_of(w: World, i: int, phase: int) -> int:
	var o := order(w, i, phase)
	return NONE if o.is_empty() else o[w.boss_fight.beat_k % o.size()]


## True when boss i may begin beat `kind` now: it is the next of this phase's order, its time has come, none runs,
## the calm since the last is over, the boss is not kneeling and the kind's own needs are met.
static func may_begin(w: World, i: int, phase: int, kind: int) -> bool:
	var fs := w.boss_fight
	if fs.beat_boss != w.actors.ids[i] or fs.beat_run != NONE:
		return false
	if fs.beat_phase != phase or fs.beat_at < 0 or w.tick < fs.beat_at:
		return false
	if fs.beat_end >= 0 and w.tick < fs.beat_end + BossBeatKinds.calm_of(_t(w, i)):
		return false
	if w.actors.state[i] == BossAi.GATE or next_of(w, i, phase) != kind:
		return false
	if fs.beat_k == 0 and adds_rising(w):
		return false
	return BossBeatKinds.ready(w, i, kind)


## True while an enemy that is not a boss still rises (the kneel's adds come in with the normal spawn-in).
static func adds_rising(w: World) -> bool:
	var a := w.actors
	for j in range(1, a.size()):
		if a.dead[j] == 0 and a.state[j] == EnemyAi.State.SPAWN and BossAi.entry_of(w, j) < 0:
			return true
	return false


## Beat `kind` begins now (the next beat of the order when it is that one).
static func begin(w: World, i: int, phase: int, kind: int) -> void:
	var fs := w.boss_fight
	if fs.beat_phase == phase and next_of(w, i, phase) == kind:
		fs.beat_k += 1
	fs.beat_run = kind
	fs.beat_at = -1
	fs.beat_from = w.tick


## The beat running ends now: the next one after the calm and the phase's gap.
static func end(w: World, i: int, phase: int) -> void:
	var fs := w.boss_fight
	var t := _t(w, i)
	fs.beat_run = NONE
	fs.beat_end = w.tick
	var gap := BossBeatKinds.gap_of(t, phase)
	if t.beats.first_round_calm and fs.beat_k < order(w, i, phase).size():
		gap = 0  # The phase's first round: the calm only
	fs.beat_at = w.tick + BossBeatKinds.calm_of(t) + gap


## A beat that cannot begin (a Shockwave with no boulder standing, a cart with none left this phase, a High Tide with
## no dry floor) is passed: the next one after the calm.
static func skip(w: World, i: int, phase: int, kind: int) -> void:
	begin(w, i, phase, kind)
	end(w, i, phase)


## True while a beat is due for the boss running the rhythm (it may wait for an attack under way, or its own needs).
static func due(w: World) -> bool:
	var fs := w.boss_fight
	return fs.beat_run == NONE and fs.beat_at >= 0 and w.tick >= fs.beat_at


## The actor index of the boss that runs the rhythm when it is `body` or, for a twin pair, its other body; else -1.
## The rhythm holds both bodies of a pair.
static func owner_of(w: World, body: int) -> int:
	var fs := w.boss_fight
	if body < 0 or fs.beat_boss < 0:
		return -1
	if fs.beat_boss == w.actors.ids[body]:
		return body
	var j := BossTwin.partner_of(w, body)
	return j if j >= 0 and fs.beat_boss == w.actors.ids[j] else -1


## True while the rhythm of boss `body` (either body of a pair) holds its attacks: a beat runs, or the next is due, or
## the last ended less than hold_ticks ago.
static func holding(w: World, body: int) -> bool:
	var fs := w.boss_fight
	var i := owner_of(w, body)
	if i < 0:
		return false
	var t := _t(w, i)
	if t.beats == null:
		return false
	if fs.beat_run != NONE or BossBeatKinds.adopted(w, i, order(w, i, fs.beat_phase)) != NONE:
		return true
	var next := next_of(w, i, fs.beat_phase)
	if due(w) and next != NONE and BossBeatKinds.holds_while_due(w, i, next):  # No beat: no hold
		return true
	return fs.beat_end >= 0 and w.tick < fs.beat_end + BossBeatKinds.hold_of(t)


## True while boss i may not start attack atk on its own (its pick, its punish, its gap-closer): the rhythm holds it
## (only the phase's light attacks start), or the beat due needs the boss between attacks.
static func holds(w: World, body: int, atk: BossAttackTable) -> bool:
	var fs := w.boss_fight
	var i := owner_of(w, body)
	if atk == null or i < 0:
		return false
	var t := BossAi.table_of(w, i)
	if t.beats == null:
		return false
	var next := next_of(w, i, fs.beat_phase) if due(w) else NONE
	if next != NONE and BossBeatKinds.needs_idle(w, next):
		return true  # Nothing starts, so the beat can
	var phase := w.bosses.phase[BossAi.entry_of(w, i)]
	return holding(w, i) and not BossBeatKinds.is_light(t, phase, atk)


## BossAi._choose (through BossSiege.may_use): false for an attack the rhythm starts as a beat of this phase (never
## picked by weight), for a bullet pattern while an egg of the boss's lies when its rhythm says so, and for a Bomb
## Launch while the Foundry's plate drone lives.
static func may_pick(w: World, i: int, atk: BossAttackTable) -> bool:
	var t := _t(w, i)
	if t.beats == null or t.beats.source != BossBeatTable.DATA:
		return true
	var phase := w.bosses.phase[BossAi.entry_of(w, i)]
	var k := t.attacks.find(atk)
	for kind in t.beats.order_of(phase):
		if BossBeatKinds.attack_in(t, phase, kind) == k:
			return false
		if kind == BossBeatKinds.WARLORD_JAVELIN and atk.move == BossAttackTable.Move.GREAT_JAVELIN:
			return false
	if t.beats.pattern_waits_eggs and atk.move == BossAttackTable.Move.PATTERN:
		return not _egg_lies(w)
	if atk.move == BossAttackTable.Move.BROOD and BossForge.plate_drone_lives(w, i):
		return false  # The plate's drone is the only bomb on the floor while it is worn
	return true


static func _egg_lies(w: World) -> bool:
	for j in range(1, w.actors.size()):
		if w.actors.dead[j] == 0 and BossSignatures.is_egg(w, j):
			return true
	return false


## The hero is dead or out of the room: the beat running ends now (the rhythm goes on).
static func cancel(w: World) -> void:
	var fs := w.boss_fight
	if fs.beat_run == NONE:
		return
	var i := w.actors.index_of(fs.beat_boss) if fs.beat_boss >= 0 else -1
	if i < 0 or table_of(w, i) == null:
		fs.beat_run = NONE
		return
	end(w, i, w.bosses.phase[BossAi.entry_of(w, i)])


## BossSignatures.on_boss_gone: the boss that ran the rhythm takes it with it.
static func on_boss_gone(w: World, boss_id: int) -> void:
	if w.boss_fight.beat_boss == boss_id:
		w.boss_fight.clear_beats()


## The reader's "beats": "running" (the kind running, NONE), "next" (the next beat's kind, NONE when the phase plays
## none), "in" (ticks until it is due, 0 when due, -1 while one runs or before the phase's order starts), "held" (the
## boss starts only its light attacks now) and "order" (the phase's beats).
static func state(w: World, i: int, phase: int) -> Dictionary:
	var fs := w.boss_fight
	var running := fs.beat_run
	if running == NONE:
		running = BossBeatKinds.adopted(w, i, order(w, i, phase))
	return {
		"running": running,
		"next": next_of(w, i, phase),
		"in": maxi(0, fs.beat_at - w.tick) if fs.beat_at >= 0 else -1,
		"held": holding(w, i),
		"order": order(w, i, phase),
	}
