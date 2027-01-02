class_name RegionalBoss
extends RefCounted
## Bridge to zd_regional_boss.cpp. The native brain chooses and steers, places the
## paired targets and judges the player's counter. BossAi keeps the combat clocks,
## phase gates, attack geometry and damage path shared by every floor boss.

enum Counter {
	AX,
	AY,
	BX,
	BY,
	ACTIVE,
	SOLVED,
	WINDOW,
	WINDOW_TICKS,
	RADIUS,
	WIND_X,
	WIND_Y,
	PULSE_TICK,
	TRIGGER_TICK,
	NEXT_BEAT,
	VOLLEY,
	SIZE
}
const K := ActorStore.Kind
const S := EnemyAi.State
const SPECIAL := [&"seed_snare", &"resonance", &"mooring"]
const SEQUENCES := [&"root_bloom", &"silk_chord"]
const PLUCK_TICKS := 8
const STUN_MULT := 1650
const STATES := [&"spawn", &"move", &"windup", &"active", &"recover", &"stunned", &"gate"]
const C := Counter


static func owns(kind: int) -> bool:
	return kind >= K.GRAFTHEART and kind <= K.SILK_LEVIATHAN


static func _arena(w: World, i: int) -> Rect2:
	if w.bosses.arena.has_area():
		return w.bosses.arena
	# Combat labs have no room bounds.
	return Rect2(w.actors.pos(i) - Vector2(11, 11), Vector2(22, 22))


static func choose(w: World, b: int, t: BossTable, distance: float) -> int:
	var bs := w.bosses
	var sweep := t.attack_index(&"bell_sweep")
	var reach := t.attacks[sweep].max_range_m if sweep >= 0 else 0.0
	var native: Object = w.native
	var pick: int = native.regional_choice(
		t.phase_attacks[bs.phase[b]], bs.entry[b], bs.last_attack[b], sweep, reach, distance
	)
	bs.entry[b] = -1
	return pick


static func move(w: World, i: int, b: int, t: BossTable, speed: float) -> void:
	if w.player_dead() or speed <= 0.0:
		return
	var at := w.actors.pos(i)
	var native: Object = w.native
	var step: Vector2 = native.regional_step(
		t.kind - K.GRAFTHEART,
		w.bosses.fight_t[b],
		at,
		w.player_pos(),
		_arena(w, i),
		t.keep_distance_m,
		speed
	)
	w.actors.set_pos(i, at + step)


static func start(w: World, i: int, b: int, atk: BossAttackTable) -> void:
	w.boss_fight.regional = PackedFloat32Array()
	if atk.id in SPECIAL:
		counter(w, i, b, atk)
	elif atk.id == &"silk_chord":
		# Use the native mooring placement, radius and saved row. Neither the
		# hanging puzzle's current nor its volleys accompany this shorter cast.
		var native: Object = w.native
		var args := PackedInt32Array(
			[
				K.SILK_LEVIATHAN - K.GRAFTHEART,
				0,
				0,
				atk.windup_ticks,
				atk.lock_ticks,
				w.actors.lock_a[i],
				w.tick
			]
		)
		var row: PackedFloat32Array = native.regional_counter(
			args, w.actors.pos(i), w.player_pos(), _arena(w, i), atk.length_m, PackedFloat32Array()
		)
		row[C.WIND_X] = 0
		row[C.WIND_Y] = 0
		w.boss_fight.regional = row


static func _cut(w: World, atk: BossAttackTable, k: int) -> bool:
	return atk.id == &"silk_chord" and k == atk.count / 2 and w.boss_fight.regional[C.SOLVED] != 0


static func _lane(w: World, i: int, atk: BossAttackTable, k: int) -> Obb:
	if atk.id == &"root_bloom":
		return BossAi.flood_lane_of(w, i, k)
	return BossAi.lane_of(w, i, k)


## One line at a time. Leave the normal hit latch set throughout the cast.
static func strike(w: World, i: int, atk: BossAttackTable) -> void:
	var age := w.actors.state_t[i]
	var gap := atk.active_ticks / atk.count
	var k := age / gap
	if k >= atk.count or age % gap >= PLUCK_TICKS or _cut(w, atk, k):
		return
	var lane := _lane(w, i, atk, k)
	if Collide.circle_vs_obb(w.player_pos(), w.player.radius_m, lane) != Vector2.ZERO:
		BossAi.hit_player(w, i, atk, SimEvent.TAG_AREA, w.actors.pos(i))


## The view gets the exact saved boxes and clock used for damage.
static func sequence(w: World, i: int, atk: BossAttackTable) -> Array[Dictionary]:
	var age := w.actors.state_t[i]
	if w.actors.state[i] == S.WINDUP:
		age -= atk.windup_ticks
	var result: Array[Dictionary] = []
	for k in atk.count:
		var left := k * (atk.active_ticks / atk.count) - age
		if left <= -PLUCK_TICKS or _cut(w, atk, k):
			continue
		result.append({"lane": _lane(w, i, atk, k), "left": left, "index": k})
	return result


## Remember the last muzzle direction while the separate ground lane can
## still track. Leave a successful counter live during the stagger.
static func windup(w: World, i: int, b: int, atk: BossAttackTable, head: int) -> bool:
	if atk.id == &"petal_fan":
		GraftheartEscorts.fan(w, i, b, _arena(w, i))
		return false
	if atk.id == &"seed_snare":
		GraftheartEscorts.yield_lane(w, atk.windup_ticks - w.actors.state_t[i], _arena(w, i))
	if atk.id == &"silk_chord":
		var row := w.boss_fight.regional
		if row[C.SOLVED] == 0:
			for k in 2:
				var pos := Vector2(row[2 * k], row[2 * k + 1])
				if Kin.length(w.player_pos() - pos) <= row[C.RADIUS]:
					row[C.SOLVED] = 1 << k
					row[C.PULSE_TICK] = w.tick
					row[C.WINDOW] = 0
					break
		return false
	if atk.id not in SPECIAL:
		return false
	var a := w.actors
	if w.bosses.phase[b] == 2 and braced(a.kinds[i], a.state_t[i], atk.windup_ticks):
		a.facing[i] = head
	if counter(w, i, b, atk):
		return true
	if a.state_t[i] >= atk.windup_ticks:
		w.boss_fight.regional = PackedFloat32Array()
	return false


## Called after tracking so the seed check uses precisely the lane shown on this tick.
## Return true when the native counter supersedes the attack's usual transition.
static func counter(w: World, i: int, b: int, atk: BossAttackTable) -> bool:
	if w.player_dead():
		return false
	var a := w.actors
	var bs := w.bosses
	var args := PackedInt32Array(
		[
			a.kinds[i] - K.GRAFTHEART,
			bs.phase[b],
			a.state_t[i],
			atk.windup_ticks,
			atk.lock_ticks,
			a.lock_a[i],
			w.tick
		]
	)
	var reach := bs.pts_x[b * BossStore.MAX_PTS] + a.radius[i]
	var native: Object = w.native
	var row: PackedFloat32Array = native.regional_counter(
		args,
		Vector2(a.lock_x[i], a.lock_y[i]),
		w.player_pos(),
		_arena(w, i),
		reach,
		w.boss_fight.regional
	)
	if row.size() != C.SIZE:
		push_error("RegionalBoss received an invalid native counter row")
		return false
	w.boss_fight.regional = row
	if row[C.TRIGGER_TICK] >= 0:
		var t: BossTable = w.boss_tables[bs.table[b]]
		bs.attack[b] = -1
		bs.stagger_t[b] = t.stagger_ticks
		bs.exposed_t[b] = t.weak_ticks
		EnemyAi.enter_state(a, i, BossAi.STAGGERED)
		var event := w.emit_event(
			SimEvent.Kind.STATUS_APPLY, a.ids[i], a.ids[i], a.ids[i], a.pos(i)
		)
		event.effect_id = &"regional_stun"
		event.amount = t.stagger_ticks
		return true
	if row[C.NEXT_BEAT] != 0:
		a.state_t[i] = 0
		return true
	if row[C.VOLLEY] != 0:
		var t: BossTable = w.boss_tables[bs.table[b]]
		var fan := t.attack_index(&"petal_fan" if t.kind == K.GRAFTHEART else &"broadside")
		BossDodge.fire_fan(w, i, t.attacks[fan], a.facing[i])
	return false


## The last mooring hauls the stunned hull into sword range. The rope aims
## at the fixed anchor and never follows a retreating player. Use state ticks
## and the saved target so recovering the fight replays the same movement.
static func reel(w: World, i: int) -> void:
	var a := w.actors
	if a.state_t[i] >= 42 or not stunned(w, i):
		return
	var row := w.boss_fight.regional
	if int(row[C.SOLVED]) != 3:
		return
	var at := a.pos(i)
	var delta := Vector2(row[C.BX], row[C.BY]) - at
	var gap := Kin.length(delta)
	var hold := a.radius[i] + w.player.radius_m + 0.79
	if gap <= hold:
		return
	var speed := minf(0.28, 0.05 + (gap - hold) * 0.13)
	var step := delta * (minf(gap - hold, speed) / gap)
	var space := a.radius[i] + w.player.radius_m + 0.14
	if Kin.length(at + step - w.player_pos()) < space:
		return
	a.set_pos(i, at + step)


static func wind(w: World) -> Vector2:
	var row := w.boss_fight.regional
	if row.is_empty():
		return Vector2.ZERO
	return Vector2(row[C.WIND_X], row[C.WIND_Y])


static func stunned(w: World, i: int) -> bool:
	return (
		owns(w.actors.kinds[i])
		and w.actors.state[i] == BossAi.STAGGERED
		and not w.boss_fight.regional.is_empty()
		and w.boss_fight.regional[C.TRIGGER_TICK] >= 0
	)


## A short cue before the extra shots on the final counter. These are the
## native counter's beat times (tested against the live release). Use the same
## lock angle, muzzle and attack table as BossDodge.fire_fan.
static func _until_shots(kind: int, age: int, duration: int) -> int:
	if kind == K.GRAFTHEART:
		return duration / 3 - age
	if kind == K.SILK_LEVIATHAN:
		for beat in [60, 155, 250]:
			if age <= beat:
				return beat - age
	return -1


## Brace the muzzle for the last 18 ticks, independently of baiting the root
## strike or steering the flood lanes. Facing is part of every saved actor.
static func braced(kind: int, age: int, duration: int) -> bool:
	var left := _until_shots(kind, age, duration)
	return left >= 0 and left < 18


static func _warning(w: World, i: int, t: BossTable, duration: int) -> Dictionary:
	var a := w.actors
	var left := _until_shots(t.kind, a.state_t[i], duration)
	if left < 0 or left > 30:
		return {}
	var fan := t.attack_index(&"petal_fan" if t.kind == K.GRAFTHEART else &"broadside")
	var atk := t.attacks[fan]
	var dirs := PackedVector2Array()
	for k in atk.count:
		dirs.append(Kin.dir(BossAi.lane_angle(atk, a.facing[i], k)))
	return {"dirs": dirs, "muzzle": a.radius[i] + atk.radius_m + 0.05, "ticks": left}


static func read(w: World, i: int) -> Dictionary:
	var a := w.actors
	if i < 1 or not owns(a.kinds[i]) or a.dead[i]:
		return {}
	var b := BossAi.entry_of(w, i)
	var t := BossAi.table_of(w, i)
	var state := a.state[i]
	var arena := _arena(w, i)
	var atk := BossAi.attack_of(w, i)
	var duration := 0
	var at := a.pos(i)
	var target := at
	var attack := &""
	if atk != null or state == BossAi.STAGGERED:
		if atk == null:
			atk = t.attacks[w.bosses.last_attack[b]]
		attack = atk.id
		at = Vector2(a.lock_x[i], a.lock_y[i])
		target = at + Kin.dir(a.lock_a[i]) * atk.length_m
		match state:
			S.WINDUP:
				duration = atk.windup_ticks
			S.ACTIVE:
				duration = atk.active_ticks
			S.RECOVER:
				duration = atk.recover_ticks
			BossAi.STAGGERED:
				duration = t.stagger_ticks
	elif state == BossAi.GATE:
		duration = w.tuning.gate_ticks
	elif state == S.SPAWN:
		duration = w.tuning.boss_intro_ticks
	var row := w.boss_fight.regional
	var live := (
		row.size() == C.SIZE
		and (attack in SPECIAL or (attack == &"silk_chord" and state == S.WINDUP))
	)
	var spots := PackedVector2Array()
	if live:
		spots.append(Vector2(row[C.AX], row[C.AY]))
		spots.append(Vector2(row[C.BX], row[C.BY]))
		if attack == &"seed_snare":
			var reach := w.bosses.pts_x[b * BossStore.MAX_PTS] + a.radius[i]
			target = at + Kin.dir(a.lock_a[i]) * reach
	return {
		"id": t.id,
		"phase": w.bosses.phase[b],
		"pos": a.pos(i),
		"arena": arena,
		"center": arena.get_center(),
		"origin": at,
		"target": target,
		"volley":
		(
			_warning(w, i, t, duration)
			if live and attack in SPECIAL and state == S.WINDUP and w.bosses.phase[b] == 2
			else {}
		),
		"state": STATES[state],
		"attack": attack,
		"sequence":
		sequence(w, i, atk) if attack in SEQUENCES and state in [S.WINDUP, S.ACTIVE] else [],
		"age": a.state_t[i],
		"duration": duration,
		"spots": spots,
		"active": int(row[C.ACTIVE]) if live else -1,
		"solved": int(row[C.SOLVED]) if live else 0,
		"stun": w.bosses.stagger_t[b],
		"pulse_tick": int(row[C.PULSE_TICK]) if live else -1,
		"trigger_tick": int(row[C.TRIGGER_TICK]) if live else -1,
		"window": live and state == S.WINDUP and row[C.WINDOW] != 0,
		"window_ticks": int(row[C.WINDOW_TICKS]) if live else 0,
		"radius": row[C.RADIUS] if live else 0.0,
		"wind": wind(w),
	}
