class_name BossDodge
extends RefCounted
## The dodge-first parts of the boss framework
## (BossAi calls them). Markers that follow the player's exact position, lock and strike (`marks`, `row_lanes`: one
## shape function each, mark_of and row_lanes_of, drawn and hit alike, EI-07); the `pattern` move's waves
## (BulletPatterns) and a burst's landing; the shield of a signature pattern (shielded(), read by Damage and the
## views); and what the views and avatars read (marks_telegraph, pattern_telegraph, pattern_state).
## Pure: no stream is drawn here.


## One fan from the attack lock, also used during a guardian's combined final phase.
## Only the main attack consumes the hit flag.
static func fire_fan(w: World, i: int, atk: BossAttackTable, aim := -1) -> void:
	var a := w.actors
	var lock := a.lock_a[i] if aim < 0 else aim
	for k in atk.count:
		var ang := BossAi.lane_angle(atk, lock, k)
		var dir := Kin.dir(ang)
		var muzzle := Vector2(a.lock_x[i], a.lock_y[i]) + dir * (a.radius[i] + atk.radius_m + 0.05)
		w.queue_projectile(
			a.ids[i],
			ActorStore.TEAM_ENEMY,
			muzzle,
			dir * atk.speed,
			BossAi.powered(w, i, atk.damage),
			atk.radius_m,
			atk.bolt_life_ticks,
			SimEvent.TAG_PROJECTILE
		)


## A move that lays tracked markers one after another (marks, row_lanes).
static func is_marker_move(move: int) -> bool:
	return move == BossAttackTable.Move.MARKS or move == BossAttackTable.Move.ROW_LANES


## `t` ticks into a marker attack: marker k starts at k × mark_gap_ticks, follows the player's exact
## position until its windup's last lock_ticks, then holds until it strikes (at k × mark_gap_ticks + windup_ticks).
static func track_marks(w: World, b: int, atk: BossAttackTable, t: int) -> void:
	if w.player_dead():
		return
	for k in atk.count:
		if t < k * atk.mark_gap_ticks + atk.windup_ticks - atk.lock_ticks:
			w.bosses.set_pt(b, k, w.player_pos())
			if atk.second_ticks > 0:  # Its second cross sits beside it, locking with it
				w.bosses.set_pt(b, atk.count + k, BossHard.second_point(w, b, atk, w.player_pos()))


## Marker k's state `t` ticks into its attack: -1 not started, 0 tracking, 1 locked, 2 striking (this
## tick), 3 done.
static func mark_state(atk: BossAttackTable, k: int, t: int) -> int:
	if k >= atk.count:  # A second cross
		return BossHard.second_state(atk, k, t)
	var t0 := k * atk.mark_gap_ticks
	if t < t0:
		return -1
	if t < t0 + atk.windup_ticks - atk.lock_ticks:
		return 0
	if t < t0 + atk.windup_ticks:
		return 1
	return 2 if t == t0 + atk.windup_ticks else 3


## Ticks into boss i's attack (its windup, then its active time).
static func attack_ticks(w: World, i: int, atk: BossAttackTable) -> int:
	var st := w.actors.state_t[i]
	return st if w.actors.state[i] == EnemyAi.State.WINDUP else atk.windup_ticks + st


## A shielded attack (the signature pattern) is winding up or running: hits spark off (Damage). It opens
## between patterns. a shielded Cross opens only for its window (its active time after the spin).
static func shielded(w: World, i: int) -> bool:
	if not BossAi.is_boss_kind(w.actors.kinds[i]):
		return false
	var s := w.actors.state[i]
	if s != EnemyAi.State.WINDUP and s != EnemyAi.State.ACTIVE:
		return false
	var atk := BossAi.attack_of(w, i)
	if atk != null and atk.move == BossAttackTable.Move.CROSS and BossPrism.in_window(w, i):
		return false  # The Cross's window, between two spins
	if (
		atk != null
		and atk.shield_active_ticks >= 0
		and s == EnemyAi.State.ACTIVE
		and w.actors.state_t[i] >= atk.shield_active_ticks
	):
		return false  # The shield holds only the first part of the pattern
	return atk != null and atk.shielded


## A pattern attack's active tick st: a burst's shell lands (a disc that hurts, where the windup locked),
## and each wave tick fires its wave from the body (or the landing point) toward the locked aim.
static func resolve_pattern(w: World, i: int, b: int, atk: BossAttackTable, st: int) -> void:
	if atk.move == BossAttackTable.Move.GREAT_JAVELIN:  # Its own flight, not a bullet pattern
		BossGreatJavelin.throw(w, i, b, atk, st)
		return
	var pat := atk.pattern
	if pat == null:
		return
	var burst := pat.kind == BulletPatternTable.Kind.BURST
	if burst and st == pat.lob_ticks:
		var c := w.bosses.pt(b, 0)
		if AttackShapes.disc_touches(c, pat.land_radius_m, w.player_pos(), w.player.radius_m):
			BossAi.hit_player(w, i, atk, SimEvent.TAG_AREA, c)
	var k := BulletPatterns.wave_at(pat, st)
	var part := 0 if pat.cross_delay_ticks > 0 else -1  # The crossing wall leaves later
	var kc := BulletPatterns.cross_wave_at(pat, st)
	if k < 0 and kc < 0:
		return
	if k >= 0:
		BossHard.aim_fan(w, i, atk, k)  # The first fan leads you, the next aims where you are
	var origin := w.bosses.pt(b, 0) if burst else w.actors.pos(i)
	var r := 0.0 if burst else w.actors.radius[i] + pat.radius_m + BulletPatterns.MUZZLE_M
	var dmg := BossAi.orb_damage(w, i, atk)
	var n := 0
	if kc >= 0:
		n += BulletPatterns.fire(
			w, i, pat, kc, origin, w.actors.lock_a[i], r, dmg, -2, Vector2i.ZERO, 1
		)
	if k >= 0:
		n += BulletPatterns.fire(
			w, i, pat, k, origin, w.actors.lock_a[i], r, dmg, -2, Vector2i.ZERO, part
		)
	BossRicochet.arm_pattern(w, atk, n)  # The Turret Cross's embers bounce once


## Where marker k of a `marks` attack stands (it follows the player until it locks).
static func mark_of(w: World, i: int, k: int) -> Vector2:
	return w.bosses.pt(BossAi.entry_of(w, i), k)


## Marker k of a `row_lanes` attack: a lane from the boss's edge through its point and, with a spread, one more each
## side of it, each reaching length_m unless a wall cuts it short. The lane through the point comes first. `from_atk`
## is the attack when the boss may have left it this tick (a stun).
static func row_lanes_of(w: World, i: int, k: int, from_atk: BossAttackTable = null) -> Array[Obb]:
	var atk := from_atk if from_atk != null else BossAi.attack_of(w, i)
	var from := w.actors.pos(i)
	var aim := Kin.angle_of(mark_of(w, i, k) - from)
	var turns: Array[int] = [0]
	if atk.spread > 0:
		turns.append(atk.spread)
		turns.append(-atk.spread)
	var out: Array[Obb] = []
	for turn in turns:
		var ang := (aim + turn) & 4095
		var start := from + Kin.dir(ang) * w.actors.radius[i]
		var run := EnemyAi.clear_run(w, start, ang, atk.length_m, atk.half_width_m)
		out.append(AttackShapes.lane(start, ang, maxf(run, 0.01), atk.half_width_m))
	return out


## The part of a lane a `row_lanes` strike has risen through `local` ticks after it began: from the slice it rose
## on the tick before to the one it rises on now (the last slice reaches the lane's end). Null is returned
## before the strike and after the lane ran out.
static func lane_slice(o: Obb, atk: BossAttackTable, local: int) -> Obb:
	var waves := atk.lane_wave_ticks()
	var span := o.half.x * 2.0
	var d0 := 0.0 if waves <= 1 else atk.speed * local
	var d1 := span if local >= waves - 1 else minf(span, atk.speed * (local + 1))
	if local < 0 or local >= waves or d1 <= d0:
		return null
	var start := o.center - o.axis_u * o.half.x
	return Obb.make(
		start + o.axis_u * ((d0 + d1) * 0.5), Vector2((d1 - d0) * 0.5, o.half.y), o.angle
	)


## The markers of a marks / row_lanes attack showing now (started, not yet struck).
static func marks_telegraph(w: World, i: int, atk: BossAttackTable) -> Dictionary:
	var t := attack_ticks(w, i, atk)
	var items: Array[Dictionary] = []
	var first := -1
	for k in BossHard.marker_count(atk):
		var st := mark_state(atk, k, t)
		if st < 0 or st > 2:
			continue
		var pr := clampi((t - k * atk.mark_gap_ticks) * 1000 / maxi(1, atk.windup_ticks), 0, 1000)
		if k >= atk.count:  # A second cross fills from the lock to its strike
			var shown := (k - atk.count) * atk.mark_gap_ticks + atk.windup_ticks - atk.lock_ticks
			var span := BossHard.strike_at(atk, k) + atk.windup_ticks - shown
			pr = clampi((t - shown) * 1000 / maxi(1, span), 0, 1000)
		if first < 0:
			first = pr
		var item := {"locked": st >= 1, "progress": pr}
		if atk.move == BossAttackTable.Move.MARKS:
			item["shape"] = &"disc"
			item["center"] = mark_of(w, i, k)
			item["radius"] = atk.radius_m
			if atk.pattern != null and st == 1:  # The egg flies onto its locked circle
				var t_lock := k * atk.mark_gap_ticks + atk.windup_ticks - atk.lock_ticks
				item["lob"] = {
					"from": w.actors.pos(i),
					"to": item["center"],
					"progress": clampi((t - t_lock) * 1000 / maxi(1, atk.lock_ticks), 0, 1000)
				}
		else:
			item["shape"] = &"lanes"
			item["obbs"] = row_lanes_of(w, i, k)
			item["wave"] = atk.speed  # Metres a tick the strike runs out along the lanes
		items.append(item)
	if items.is_empty():
		return {}
	return {
		"shape": &"marks",
		"items": items,
		"progress": first,
		"move": atk.move,
		"tracked": true,
		"locked": items[0]["locked"]
	}


## A pattern's cast, for its windup and its whole firing: {"shape": &"cast", "ground": false, "progress",
## "move", "look"}. Nothing on the ground (owner N15/N16: no line for shots; TelegraphViews skips it); the boss's body
## winds up and holds its cast pose from it (the avatar reads the progress), so every wave's shots come from a cast
## the player saw for at least the windup (the readable-cause rule; windups are >= MIN_TELEGRAPH_TICKS).
static func cast_telegraph(atk: BossAttackTable, windup: bool, progress: int) -> Dictionary:
	return {
		"shape": &"cast",
		"ground": false,
		"progress": progress if windup else 1000,
		"move": atk.move,
		"look": atk.pattern.look
	}


## A pattern draws nothing on the ground but a burst's landing marker (and its flying shell);
## the rest of a pattern's time is its cast (cast_telegraph).
static func pattern_telegraph(
	w: World, i: int, b: int, atk: BossAttackTable, windup: bool, progress: int
) -> Dictionary:
	if atk.move == BossAttackTable.Move.GREAT_JAVELIN:  # Its line and its landing mark
		return BossGreatJavelin.telegraph(w, i, atk, windup, progress)
	var pat := atk.pattern
	if pat == null:
		return {}
	var st := w.actors.state_t[i]
	if pat.kind != BulletPatternTable.Kind.BURST or (not windup and st > pat.lob_ticks):
		return cast_telegraph(atk, windup, progress)
	var commit := atk.lock_ticks if atk.lock_ticks > 0 else BossAi.table_of(w, i).commit_ticks
	var out := {
		"shape": &"disc",
		"center": w.bosses.pt(b, 0),
		"radius": pat.land_radius_m,
		"progress": progress if windup else 1000,
		"move": atk.move,
		"tracked": true,
		"locked": not windup or st >= atk.windup_ticks - commit
	}
	if not windup:
		out["lob"] = {
			"from": w.actors.pos(i),
			"to": w.bosses.pt(b, 0),
			"progress": clampi(st * 1000 / maxi(1, pat.lob_ticks), 0, 1000)
		}
	return out


## The pattern boss i is firing now, for its avatar and the views: {} or {"id" (the pattern's), "kind"
## (BulletPatternTable.Kind), "look", "shielded", "winding" (true in the windup), "progress" (0..1000 of the windup,
## then of the active time)}.
static func pattern_state(w: World, i: int) -> Dictionary:
	var atk := BossAi.attack_of(w, i)
	var s := w.actors.state[i]
	if (
		atk == null
		or atk.pattern == null
		or (s != EnemyAi.State.WINDUP and s != EnemyAi.State.ACTIVE)
	):
		return {}
	var winding := s == EnemyAi.State.WINDUP
	var total := atk.windup_ticks if winding else atk.active_ticks
	return {
		"id": atk.pattern.id,
		"kind": atk.pattern.kind,
		"look": atk.pattern.look,
		"shielded": atk.shielded,
		"winding": winding,
		"progress": clampi(w.actors.state_t[i] * 1000 / maxi(1, total), 0, 1000)
	}


## Tick phase 6: marker k strikes on active tick k × mark_gap_ticks, once, where it locked (each marker may hit;
## the player's hurt iframes still apply).
static func resolve_marks(w: World, i: int, b: int, atk: BossAttackTable, st: int) -> void:
	var p := w.player_pos()
	var pr := w.player.radius_m
	for k in BossHard.marker_count(atk):
		var at := BossHard.strike_at(atk, k)
		if k < atk.count and atk.pattern != null and atk.egg_ticks <= 0:
			burst_mark(w, i, atk, k, st - k * atk.mark_gap_ticks)  # An egg bursts on its own clock
		var waves := atk.lane_wave_ticks() if atk.move == BossAttackTable.Move.ROW_LANES else 1
		if atk.pillar_ticks > 0 and st == at + waves and (atk.second_ticks <= 0 or k >= atk.count):
			# The spikes stay as pillars, the tick after the lanes ran out (the strike's own lanes,
			# drawn and hit while they rise, are never cut short by its pillars). with second volleys,
			# only the second ones leave pillars (the first ones' would cut the second ones' lanes short).
			BossSignatures.raise_pillars(w, i, atk, k)
		if atk.move == BossAttackTable.Move.ROW_LANES:
			if st >= at and st < at + waves:
				_strike_lanes(w, i, b, atk, k, st - at)
			continue
		if st != at:
			continue
		w.bosses.hit[b] = 0
		if atk.move == BossAttackTable.Move.MARKS:
			var c := mark_of(w, i, k)
			if AttackShapes.disc_touches(c, atk.radius_m, p, pr):
				BossAi.hit_player(w, i, atk, SimEvent.TAG_AREA, c)
			BossSignatures.lay_egg(w, b, atk, c, k)  # The egg stays, to pop or to hatch
			if k == BossHard.marker_count(atk) - 1:
				BossHazard.rock_stage(w, i, b)  # The Barrage's last shell brings a rock down
			BossTide.undertow(w, atk, c)  # The Undertow drags the player toward it
			BossShade.snuff(w, atk, c)  # The Snuff puts out the lantern nearest it


## Marker k of a `row_lanes` attack, `local` ticks into its strike: the slice of every lane that rises now hurts a
## player standing in it (the hurt iframes keep a lingering player from being hit by two slices), and on the last
## tick a lane through a quake pillar shatters it.
static func _strike_lanes(
	w: World, i: int, b: int, atk: BossAttackTable, k: int, local: int
) -> void:
	if local == 0:
		w.bosses.hit[b] = 0
	var lanes := row_lanes_of(w, i, k, atk)
	var p := w.player_pos()
	var pr := w.player.radius_m
	for o in lanes:
		var s := lane_slice(o, atk, local)
		if s != null and Collide.circle_vs_obb(p, pr, s) != Vector2.ZERO:
			BossAi.hit_player(w, i, atk, SimEvent.TAG_AREA, s.center)
			break
	if local == atk.lane_wave_ticks() - 1:
		BossQuake.lanes_strike(w, i, k, atk)  # A lane through a quake pillar shatters it


## The Brood Mother's Egg Storm: marker k of a `marks` attack with a pattern is an egg's landing; `local`
## ticks after it struck (0 = the strike) the pattern's waves burst from it (its lob was the marker's lock), aimed
## at where the player stands then (the pattern's aim offset puts the player in a gap), from egg_r out of its
## centre. BulletPatterns.fire leaves out the shots that would spawn on the player.
static func burst_mark(w: World, i: int, atk: BossAttackTable, k: int, local: int) -> void:
	var pat := atk.pattern
	if local < 0:
		return
	var kw := BulletPatterns.wave_at(pat, local + pat.lob_ticks)
	if kw < 0:
		return
	var c := mark_of(w, i, k)
	BulletPatterns.fire(
		w, i, pat, kw, c, Kin.angle_of(w.player_pos() - c), egg_r(atk), BossAi.orb_damage(w, i, atk)
	)


## How far from a landing's (or an eruption's) centre its burst's shots appear: half its circle.
static func egg_r(atk: BossAttackTable) -> float:
	return atk.radius_m * 0.5


## A burrow with a lock (the Brood Mother's): its eruption circle follows the player's exact position
## while the ripple tracks (BossStore point 0); it locks there for the lock.
static func tracked_burrow(atk: BossAttackTable) -> bool:
	return atk.move == BossAttackTable.Move.BURROW and atk.lock_ticks > 0


## A burrow's eruption burst (its pattern, a ring), `st` ticks after it erupted at `c`, aimed at the
## player (a ring's gap is centred on its aim).
static func burst_eruption(w: World, i: int, atk: BossAttackTable, c: Vector2, st: int) -> void:
	var pat := atk.pattern
	if pat == null:
		return
	var kw := BulletPatterns.wave_at(pat, st + pat.lob_ticks)
	if kw < 0:
		return
	BulletPatterns.fire(
		w, i, pat, kw, c, Kin.angle_of(w.player_pos() - c), egg_r(atk), BossAi.orb_damage(w, i, atk)
	)


## Ticks a burrow's eruption lasts (its burst's waves; 1 without a pattern).
static func eruption_ticks(atk: BossAttackTable) -> int:
	if atk.pattern == null:
		return 1
	return atk.pattern.duration_ticks() - atk.pattern.lob_ticks


## The circles of volley k of a `grid` attack: the cells of the count × count board (cell_m apart,
## centred where the windup locked, on the player) whose colour is k's (even volleys hold the centre cell, the
## player's), leaving out a cell whose centre is in a wall. Drawn and struck alike (EI-07).
static func grid_discs(w: World, i: int, k: int) -> PackedVector2Array:
	var atk := BossAi.attack_of(w, i)
	var c := mark_of(w, i, 0)
	var h := atk.count / 2
	var out := PackedVector2Array()
	var safe: Array = (
		BossHard.safe_cells_of(w, BossAi.entry_of(w, i), atk, c, k) if atk.safe_cells > 0 else []
	)
	for y in range(-h, h + 1):
		for x in range(-h, h + 1):
			if atk.safe_cells > 0:  # Every cell but the safe ones
				if safe.has(Vector2i(x, y)):
					continue
			elif absi(x + y) % 2 != k % 2:
				continue
			var at := c + Vector2(x, y) * atk.cell_m
			if EnemyAi.clear_of_walls(w, at, 0.05):
				out.append(at)
	return out


## Volley k's state `t` ticks into a grid attack (mark_state's codes): the first volley's board tracks the
## player until the lock; each later volley (the board stays where it locked) stays hidden until the volley before it
## lands, then shows (locked) for one mark_gap_ticks before it strikes: one colour at a time.
static func grid_state(atk: BossAttackTable, k: int, t: int) -> int:
	var strike := k * atk.mark_gap_ticks + atk.windup_ticks
	if k > 0 and t < strike - atk.mark_gap_ticks:
		return -1
	if t < atk.windup_ticks - atk.lock_ticks:
		return 0
	if t < strike:
		return 1
	return 2 if t == strike else 3


## A grid's telegraph: &"marks" with one disc item per circle of each volley showing now (its progress
## over its own showing time: the whole windup for the first, one mark_gap for the later ones).
static func grid_telegraph(w: World, i: int, atk: BossAttackTable) -> Dictionary:
	var t := attack_ticks(w, i, atk)
	var items: Array[Dictionary] = []
	var first := -1
	var locked := false
	for k in atk.volleys:
		var st := grid_state(atk, k, t)
		if st < 0 or st > 2:
			continue
		var span := atk.windup_ticks if k == 0 else atk.mark_gap_ticks
		var t0 := k * atk.mark_gap_ticks + atk.windup_ticks - span
		var pr := clampi((t - t0) * 1000 / maxi(1, span), 0, 1000)
		if first < 0:
			first = pr
			locked = st >= 1
		for c: Vector2 in grid_discs(w, i, k):
			items.append(
				{
					"shape": &"disc",
					"center": c,
					"radius": atk.radius_m,
					"locked": st >= 1,
					"progress": pr
				}
			)
	if items.is_empty():
		return {}
	return {
		"shape": &"marks",
		"items": items,
		"progress": first,
		"move": atk.move,
		"tracked": true,
		"locked": locked
	}


## Tick phase 6: volley k of a grid strikes on active tick k × mark_gap_ticks, once, on its colour's
## circles (each volley may hit; the hurt iframes still apply).
static func resolve_grid(w: World, i: int, b: int, atk: BossAttackTable, st: int) -> void:
	var gap := maxi(1, atk.mark_gap_ticks)
	if st % gap != 0 or st / gap >= atk.volleys:
		return
	w.bosses.hit[b] = 0
	if st / gap == atk.volleys - 1:
		BossHazard.rock_stage(w, i, b)  # The Mortar's last volley brings a rock down
	var p := w.player_pos()
	for c: Vector2 in grid_discs(w, i, st / gap):
		if AttackShapes.disc_touches(c, atk.radius_m, p, w.player.radius_m):
			BossAi.hit_player(w, i, atk, SimEvent.TAG_AREA, c)
			return


## Molten flood lane k of a `row_flood` attack: along the row (x) through the tracked point, offset
## gap_m × (k - (count - 1) / 2) in y, reaching length_m / 2 each way from the player's x unless a wall cuts it
## short.
static func row_flood_of(w: World, i: int, k: int) -> Obb:
	var atk := BossAi.attack_of(w, i)
	var c := mark_of(w, i, 0) + Vector2(0.0, atk.gap_m * (k - (atk.count - 1) * 0.5))
	var fwd := EnemyAi.clear_run(w, c, 0, atk.length_m * 0.5, atk.half_width_m)
	var back := EnemyAi.clear_run(w, c, 2048, atk.length_m * 0.5, atk.half_width_m)
	return AttackShapes.lane(c - Vector2(back, 0.0), 0, maxf(fwd + back, 0.01), atk.half_width_m)


## A raining pattern's drops in the air now (a FLOWER with rain_ticks: each wave is thrown up from the
## body as the wave starts and lands, as a shot, rain_ticks later): [from, to, progress 0..1, progress a tick] per
## drop, where wave_shots puts it. Pure; for the views only (a drop hurts once it has landed).
static func rain_drops(w: World, i: int) -> Array:
	var out := []
	var atk := BossAi.attack_of(w, i)
	if atk == null or atk.pattern == null or w.actors.state[i] != EnemyAi.State.ACTIVE:
		return out
	var pat := atk.pattern
	if pat.rain_ticks <= 0:
		return out
	var st := w.actors.state_t[i]
	var from := w.actors.pos(i)
	var r := w.actors.radius[i] + pat.radius_m + BulletPatterns.MUZZLE_M
	var step := 1.0 / pat.rain_ticks
	for k in pat.waves:
		var t := st - k * pat.wave_gap_ticks
		if t < 0 or t >= pat.rain_ticks:
			continue
		var shots := BulletPatterns.wave_shots(pat, k, from, w.actors.lock_a[i], r)
		for to: Vector2 in shots[0]:
			out.append([from, to, float(t) / pat.rain_ticks, step])
	return out
