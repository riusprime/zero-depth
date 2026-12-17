extends GutTest
## The Bell's throw is fair: its landing is fixed as the wait for the toll begins and shown for the whole wait, the
## hero lands exactly there, and no hostile shot alive at the toll passes within the hero's radius of it in the
## 0.5 s after (a spot a shot will cross is passed over when the landing is fixed, and the shots fired during the
## wait that would cross it go at the toll). The wait itself is still 2 s.

const CLEAR := BossRewind.LAND_CLEAR_TICKS


func _i(w: World, aid: int) -> int:
	return w.actors.index_of(aid)


## A hushed, still Judge in phase 2 with the hero 400 ticks along a line and the Bell's cast due on the next tick.
## Returns [world, the Judge's id].
func _cast() -> Array:
	var s := JudgeLab.fight(Vector2(-10, -8), Vector2(6, 6))
	var w: World = s[0]
	JudgeLab.hush(w, s[1])
	BossAi.table_of(w, _i(w, s[1])).speed = 0.0
	JudgeLab.set_phase(w, s[1], 1)
	w.boss_fight.time_field_due = 1 << 29
	w.boss_fight.time_back = 1
	_walk(w, 400)
	w.boss_fight.time_bell_due = w.tick
	return s


func _walk(w: World, n: int) -> void:
	for k in n:
		w.actors.set_pos(0, Vector2(-10.0 + 0.01 * w.tick, -8.0))
		w.step(InputFrame.new())


func _land(w: World) -> Vector2:
	return WorldReader.new(w).boss_time()["land"]


## A hostile shot that reaches `spot` `ticks` from now, flying from `dir` at 0.05 m a tick (3 m/s).
func _shot_at(w: World, spot: Vector2, ticks: int, dir := Vector2(1, 0)) -> int:
	var v := dir.normalized() * 0.05
	var id := w.take_id()
	w.projectiles.add(id, -1, ActorStore.TEAM_ENEMY, spot - v * ticks, v, 0.2, 600, 10)
	return id


func test_the_landing_is_fixed_as_the_cast_begins_and_the_hero_lands_on_it() -> void:
	var s := _cast()
	var w: World = s[0]
	var tt := BossAi.table_of(w, _i(w, s[1])).time
	var cast := w.tick
	var expect := BossRewind.copy_at(w, tt, 1, tt.bell_cast_ticks)
	_walk(w, 1)
	assert_eq(int(WorldReader.new(w).boss_time()["bell_left"]), 119, "the wait is still 2 s")
	var land := _land(w)
	assert_almost_eq(land, expect, Vector2(0.001, 0.001), "where the copy will stand at the toll")
	for k in 119:
		_walk(w, 1)
		assert_eq(_land(w), land, "the same spot for the whole wait")
	var copy: Vector2 = WorldReader.new(w).boss_time()["copy"]
	_walk(w, 1)
	var snaps := JudgeLab.effects(w, BossRewind.SNAP)
	assert_eq(snaps.map(func(e: SimEvent) -> int: return e.tick), [cast + 120], "the toll")
	assert_eq(snaps[0].pos, land, "the hero lands on the shown spot")
	assert_almost_eq(w.player_pos(), land, Vector2(0.001, 0.001))
	assert_almost_eq(
		land, copy, Vector2(0.151, 0.001), "where the copy stood at the toll, as before"
	)
	assert_false(WorldReader.new(w).boss_time().has("land"), "no landing with no toll awaited")


func test_a_spot_a_live_shot_will_cross_after_the_toll_is_passed_over() -> void:
	var s := _cast()
	var w: World = s[0]
	var tt := BossAi.table_of(w, _i(w, s[1])).time
	var plain := BossRewind.copy_at(w, tt, 1, tt.bell_cast_ticks)
	_shot_at(w, plain, tt.bell_cast_ticks + 10)  # It crosses the plain spot 10 ticks after the toll
	_walk(w, 1)
	var land := _land(w)
	assert_gt(land.distance_to(plain), 0.4, "another spot")
	assert_lt(land.distance_to(plain), BossRewind.RING_M * 3.0 + 0.01, "close by")
	var reach := w.player.radius_m + BossRewind.LAND_MARGIN_M
	var p := w.projectiles
	assert_false(
		BossRewind.crosses(
			Vector2(p.pos_x[0], p.pos_y[0]),
			Vector2(p.vel_x[0], p.vel_y[0]),
			p.radius[0],
			p.life[0],
			land,
			reach,
			tt.bell_cast_ticks - 1,
			tt.bell_cast_ticks - 1 + CLEAR
		),
		"the shot misses the spot chosen"
	)


func test_shots_fired_during_the_wait_give_way_at_the_toll() -> void:
	var s := _cast()
	var w: World = s[0]
	_walk(w, 60)
	var land := _land(w)
	var hit := _shot_at(w, land, 60 + 12, Vector2(0, 1))  # Fired mid-wait, it would cross 12 ticks after the toll
	var miss := _shot_at(w, land + Vector2(3.0, 0), 60 + 12, Vector2(0, 1))
	_walk(w, 61)
	assert_eq(JudgeLab.effects(w, BossRewind.SNAP).size(), 1, "the toll")
	var ids := Array(w.projectiles.ids)
	assert_false(ids.has(hit), "the shot that would cross the landing is gone")
	assert_true(ids.has(miss), "one that passes elsewhere stays")
	var seq := w.last_event_seq()
	CombatLab.idle(w, CLEAR)
	var hits := w.events_since(seq).filter(
		func(e: SimEvent) -> bool:
			return e.kind == SimEvent.Kind.HIT and e.tags & SimEvent.TAG_PROJECTILE != 0
	)
	assert_eq(hits.size(), 0, "no shot hits the hero standing where it landed")


func test_with_no_free_spot_the_hero_stays_and_nothing_is_marked_elsewhere() -> void:
	var s := _cast()
	var w: World = s[0]
	var i := _i(w, s[1])
	_walk(w, 1)
	assert_eq(w.boss_fight.time_land, 1, "a landing fixed")
	w.bosses.arena = Rect2(Vector2(40, 40), Vector2(1, 1))  # No spot is inside it
	BossRewind.fix_landing(w, i, 119)
	assert_eq(w.boss_fight.time_land, 0, "no landing fixed")
	assert_eq(BossRewind.landing_shown(w), w.player_pos(), "the mark is the hero itself")
	var from := w.player_pos()
	w.boss_fight.time_bell_at = w.tick
	BossRewind.advance(w, i, BossAi.table_of(w, i))
	var snaps := JudgeLab.effects(w, BossRewind.SNAP)
	assert_eq(snaps.size(), 1, "it tolls")
	assert_eq([snaps[0].amount, w.player_pos()], [0, from], "the hero stays")


## The Judge's whole kit in phase 2 or 3 (its own picks, its spirals firing), the Bell on its own clock, the hero
## wandering; at every toll: the hero lands on the spot shown through the wait, and no hostile shot alive then passes
## within its radius of that spot in the next 30 ticks while it stands there.
func test_over_the_seeds_no_toll_lands_the_hero_in_a_shots_path() -> void:
	var seeds := Seeds.count(1000)
	var tolls := 0
	var moved := 0
	var crossed := 0
	var shifted := 0
	var cleared := 0
	for sv in seeds:
		var rng := RngStream.derive(sv, "judge_bell_landing_test")
		var s := JudgeLab.fight(Vector2(-6, -6), Vector2(3, 3), sv + 1)
		var w: World = s[0]
		var aid: int = s[1]
		var t := BossAi.table_of(w, _i(w, aid))
		t.beats = null  # The Bell on its own clock, beside the Judge's own picks
		var phase := 1 + sv % 2
		JudgeLab.set_phase(w, aid, phase)
		w.boss_fight.time_back = 1
		w.step(InputFrame.new())
		w.boss_fight.time_bell_due = w.tick + 90 + rng.range_int(0, 120)
		var heading := rng.range_int(0, 4095)
		var shown := Vector2.INF
		var want := 1 if phase == 1 else t.time.late_tolls
		var seen := 0
		for k in 1400:
			if seen >= want or _i(w, aid) < 0:
				break
			var fs := w.boss_fight
			if fs.time_bell_at >= 0 and w.tick < fs.time_bell_at:
				var land := _land(w)
				if shown != Vector2.INF and land != shown and w.tick != fs.time_bell_from:
					assert_true(false, "seed %d: the landing moved during the wait" % sv)
				if shown == Vector2.INF:  # The wait's first tick: did a shot move the landing off the copy's spot?
					var plain := BossRewind.copy_at(w, t.time, phase, fs.time_bell_at - w.tick)
					shifted += 1 if land.distance_to(plain) > 0.01 else 0
				shown = land
				if k % 20 == 0:
					heading = (heading + rng.range_int(-900, 900)) & 4095
				var to := w.player_pos() + Kin.dir(heading) * 0.06
				if not w.bosses.arena.grow(-1.0).has_point(to):
					heading = (heading + 2048) & 4095
				else:
					w.actors.set_pos(0, to)
			if w.boss_fight.time_bell_at >= 0 and w.tick >= w.boss_fight.time_bell_at:
				cleared += _would_cross(w, shown)
			var seq := w.last_event_seq()
			w.step(InputFrame.new())  # The toll comes on the first tick at or past its own that is not a hit's freeze
			var snaps := JudgeLab.effects(w, BossRewind.SNAP, seq)
			if snaps.is_empty():
				continue
			seen += 1
			tolls += 1
			var at: Vector2 = snaps[0].pos
			moved += 1 if snaps[0].amount > 0 else 0
			if at != shown:
				assert_true(false, "seed %d: landed at %s, shown at %s" % [sv, at, shown])
			var hit := _crossings(w, at, seq)
			crossed += hit
			if hit > 0:
				assert_true(false, "seed %d: %d live shots crossed the landing %s" % [sv, hit, at])
			shown = Vector2.INF
	var line := "bell landings: %d seeds, %d tolls, %d moved the hero, " % [seeds, tolls, moved]
	line += (
		"%d off the copy's spot for a shot, %d shots cleared, %d crossed"
		% [shifted, cleared, crossed]
	)
	gut.p(line)
	assert_gt(tolls, seeds, "the seeds reach their tolls")
	assert_eq(crossed, 0)


## How many hostile shots alive at a toll pass within the hero's radius of `at` (where it landed) in the next CLEAR
## ticks, the hero held there: each tick, the segment every shot alive right after the toll sweeps next; and the
## shots' hits on the hero from the toll's own tick (after event `seq`) on, by those shots.
func _crossings(w: World, at: Vector2, seq: int) -> int:
	var watch := {}
	var p := w.projectiles
	for k in p.size():
		if p.team[k] != ActorStore.TEAM_PLAYER:
			watch[p.ids[k]] = true
	var bad := {}
	var hero := w.actors.ids[0]
	for e in w.events_since(seq):
		if (
			e.kind == SimEvent.Kind.HIT
			and e.target_id == hero
			and e.tags & SimEvent.TAG_PROJECTILE != 0
		):
			bad[e.source_id] = true  # Hit on the toll's own tick: alive at the toll
	for k in CLEAR:
		for j in p.size():
			if watch.has(p.ids[j]):
				var a := Vector2(p.pos_x[j], p.pos_y[j])
				var b := a + Vector2(p.vel_x[j], p.vel_y[j])
				if _seg_dist(at, a, b) <= w.player.radius_m + p.radius[j]:
					bad[p.ids[j]] = true
		w.actors.set_pos(0, at)
		var before := w.last_event_seq()
		w.step(InputFrame.new())
		for e in w.events_since(before):
			if e.kind == SimEvent.Kind.HIT and e.target_id == hero and watch.has(e.source_id):
				bad[e.source_id] = true
	return bad.size()


static func _seg_dist(c: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var u := (
		0.0
		if ab.length_squared() == 0.0
		else clampf((c - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	)
	return c.distance_to(a + ab * u)


## The hostile shots alive now that would pass within the hero's reach of `at` in the next CLEAR moves (the toll's
## clearing takes them).
func _would_cross(w: World, at: Vector2) -> int:
	var p := w.projectiles
	var reach := w.player.radius_m + BossRewind.LAND_MARGIN_M
	var n := 0
	for k in p.size():
		var from := Vector2(p.pos_x[k], p.pos_y[k])
		var v := Vector2(p.vel_x[k], p.vel_y[k])
		if (
			p.team[k] != ActorStore.TEAM_PLAYER
			and BossRewind.crosses(from, v, p.radius[k], p.life[k], at, reach, 0, CLEAR)
		):
			n += 1
	return n
