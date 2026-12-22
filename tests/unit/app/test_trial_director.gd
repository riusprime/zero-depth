extends GutTest
## Check the schedule apart from the player's choices, then check admission,
## attack commitment and the two win conditions with real Keeper worlds.

const Trials := preload("res://src/app/the_trials/trial_world.gd")
const Calendar := preload("res://src/app/the_trials/trial_calendar.gd")
const Director := preload("res://src/app/the_trials/phase_director.gd")
const Formations := preload("res://src/app/the_trials/trial_formations.gd")
const K := ActorStore.Kind
var _repo: ContentRepository


func _world(phase: int, seed_number := 113) -> Trials:
	if _repo == null:
		_repo = ContentRepository.load_all()
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"starfall")
	var w: Trials = PlaygroundScenario.build(
		_repo, &"gun", biome, Vector2i(3, 3), false, Trials, seed_number
	)
	w.prepare(_repo)
	w.ledger.wave = phase - 1
	w.actors.set_pos(0, w.altars[1])
	w.step(InputFrame.new())
	w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
	return w


func test_event_bags_and_curse_spacing_hold_past_phase_thirty() -> void:
	var starts := {}
	for seed_number in range(110, 142):
		var calendar := Calendar.new(seed_number)
		var events := []
		var curses := []
		var last_curse := -1
		var previous := &""
		var count := 0
		var direct := Calendar.new(seed_number)
		for phase in range(1, 154):
			var kind := calendar.kind_at(phase)
			if phase >= 142:
				assert_eq(direct.kind_at(phase), kind)
			if kind in Calendar.EVENTS:
				count += 1
				assert_ne(kind, previous)
				assert_false(events.has(kind))
				previous = kind
				events.append(kind)
			elif kind in Calendar.CURSES:
				if last_curse < 0:
					starts[phase] = true
					assert_between(phase, 5, 10)
				else:
					assert_between(phase - last_curse, 11, 16)
				last_curse = phase
				assert_false(curses.has(kind))
				curses.append(kind)
				if curses.size() == Calendar.CURSES.size():
					curses.clear()
			if phase % 3 == 0:
				assert_eq(kind, &"", "no stack with a marked opponent")
				assert_eq(count, int(phase > 3))
				count = 0
			if phase >= 17 and (phase - 17) % 15 == 0:
				assert_eq(events.size(), 5)
				events.clear()
		assert_gte(last_curse, 137)
	assert_gt(starts.size(), 1)


func test_roster_variety_and_budget_are_independent_of_kills() -> void:
	var previous := &""
	var shapes := {}
	var fast_chase := false
	var shooters := false
	var swarm := false
	var calendar := Calendar.new(170)
	for phase in range(1, 101):
		var roster := Formations.new()
		var marked := phase % 3 == 0
		roster.plan(170, phase, previous, calendar.kind_at(phase), marked)
		assert_ne(roster.lead, previous)
		previous = roster.lead
		shapes[previous] = true
		var count := int(marked)
		for file in roster.groups:
			assert_between(file.stride, 18, 30)
			count += file.kinds.size()
			if file.shape == Formations.FILES and file.kinds.size() == 10:
				fast_chase = true
			if file.shape == Formations.FAN and file.kinds.size() == 5:
				shooters = true
			if file.shape == Formations.WAVE and file.kinds.size() == 12:
				swarm = true
		assert_eq(count, roster.budget)
		assert_between(roster.limit, 5, 18)
		assert_between(roster.duration, 30 * Trials.SECOND, 60 * Trials.SECOND)
		if phase >= 25:
			assert_between(count, 45, 50)
	assert_eq(shapes.size(), 5)
	assert_true(fast_chase and shooters and swarm)


func test_a_flood_crossing_can_stage_the_full_forty_enemy_sequence() -> void:
	var roster := Formations.new()
	roster.plan(147, 17, Formations.FAN, &"flood", false)
	var counts := []
	var entries := []
	for file in roster.groups:
		counts.append(file.kinds.size())
		entries.append(file.at / Trials.SECOND)
	assert_eq(roster.budget, 40)
	assert_eq(roster.duration, 48 * Trials.SECOND)
	assert_eq(counts, [10, 5, 12, 3, 4, 2, 2, 2])
	assert_eq(entries, [0, 8, 16, 25, 30, 36, 40, 45])


func test_crossing_escorts_leave_formation_timings_and_early_rosters_intact() -> void:
	# Blackout uses the same roster draw, with its own rules for shooters.
	for phase in [3, 10, 12, 17, 18, 19, 24, 30]:
		var standard := Formations.new()
		var blackout := Formations.new()
		standard.plan(113, phase, &"", &"", phase % 3 == 0)
		blackout.plan(113, phase, &"", &"blackout", phase % 3 == 0)
		assert_eq(standard.groups.size(), blackout.groups.size())
		for i in standard.groups.size():
			var file := standard.groups[i]
			var previous := blackout.groups[i]
			assert_eq(file.at, previous.at)
			assert_eq(file.stride, previous.stride)
			assert_eq(file.shape, previous.shape)
			assert_eq(file.kinds.size(), previous.kinds.size())
			if phase < 19:
				assert_eq(file.kinds, previous.kinds)
			elif file.shape == Formations.FAN and file.kinds.size() >= 5:
				var snipers := file.kinds.count(K.SNIPER) + file.kinds.count(K.SPLIT_SNIPER)
				assert_eq(snipers, 2)


func test_mandatory_major_event_replaces_the_seal_and_curses_upgrade_the_free_hand() -> void:
	var calendar := Calendar.new(114)
	var seen := []
	for n in range(1, 60):
		var kind := calendar.kind_at(n)
		if kind == &"" or kind in seen:
			continue
		seen.append(kind)
		var w := _world(n, 114)
		var arena := w.director.arena
		assert_eq(arena.kind, kind)
		w.next_seal = 0
		w.step(InputFrame.new())
		assert_true(arena.active)
		assert_false(w.seal.active)
		w.combat_ticks = w.director.duration - 1
		w.step(InputFrame.new())
		assert_false(arena.active)
		assert_eq(w.walls.size(), 64)
		assert_eq(w.ledger.phase, &"draft")
		assert_eq(w.ledger.crowns, 3)
		if kind in Calendar.CURSES:
			assert_gte(w.ledger.offers[1].tier, 2)
	assert_eq(seen.size(), 8)


func test_mobs_stay_fragile_while_pursuers_and_wardens_grow() -> void:
	for phase in [3, 13, 17, 24, 30]:
		var dps := Director.benchmark(phase)
		var heavy := Director.health(phase, K.RUBBLE_WARDEN)
		var charger := Director.health(phase, K.CHARGER)
		var shooter := Director.health(phase, K.NEEDLE)
		assert_lt(Director.health(phase, K.SWARMER), shooter)
		assert_lt(shooter, charger)
		assert_lt(charger, heavy)
		if phase == 30:
			assert_between(charger, dps * 6, dps * 8)
			assert_between(heavy, dps * 10, dps * 16)
			assert_between(shooter, dps * 3, dps * 4)


func test_late_fight_admits_its_whole_budget_with_staggered_warnings() -> void:
	var w := _world(29)
	var d := w.director
	var last := 0
	var count := d.arrivals
	var shortest := d.duration
	var saw_tell := false
	var warned := 0
	for tick in range(1, d.duration):
		if w.actors.size() > 1:
			w.actors.remove_sorted(PackedInt32Array([1]))
		d.advance(w, tick)
		if not d.marks.is_empty():
			saw_tell = true
			warned += 1
		if d.arrivals > count:
			shortest = mini(shortest, tick - last)
			last = tick
			count = d.arrivals
	assert_true(saw_tell)
	assert_gte(warned, d.TELL)
	assert_gte(shortest, d.MIN_SPACING)
	assert_between(count, 45, 50)
	assert_eq(count, d.planned_arrivals)
	assert_eq(d.trimmed, 0)
	assert_true(d.complete(w, d.duration))


func test_capped_phase_keeps_the_crowd_and_reserves_the_champion() -> void:
	var w := _world(30)
	var d := w.director
	var initial := w.actors.ids[1]
	var peak := 0
	for tick in range(1, d.duration + 1):
		d.advance(w, tick)
		peak = maxi(peak, w.actors.size() - 1)
		if tick == d.STAR_AT:
			assert_true(w.boss_alive())
			assert_gt(w.actors.index_of(initial), 0)
	assert_eq(peak, 18)
	assert_eq(d.arrivals, peak)
	assert_true(d.overtime)
	assert_eq(w.actors.size(), 2)
	assert_false(d.complete(w, d.duration))
	assert_eq(d.marks.size(), 0)
	for tick in range(d.duration + 1, d.duration + 200):
		d.advance(w, tick)
	assert_eq(d.arrivals, peak)
	var index := w.actors.index_of(d.star_id)
	w.actors.dead[index] = 1
	w._remove_dead()
	assert_true(d.complete(w, d.duration + 201))
	assert_eq(w.actors.size(), 1)


func test_overtime_preserves_the_mark_and_retires_only_support_shots_without_kills() -> void:
	for phase in [3, 6, 12, 18, 24]:
		var w := _world(phase)
		var d := w.director
		d.advance(w, d.STAR_AT - d.TELL)
		d.advance(w, d.STAR_AT)
		var a := w.actors
		var star := a.index_of(d.star_id)
		var hp := a.max_hp[star] - 33
		a.hp[star] = hp
		a.state[star] = EnemyAi.State.WINDUP
		a.state_t[star] = 9
		for owner in [a.ids[0], a.ids[1], d.star_id]:
			var team := ActorStore.TEAM_PLAYER if owner == a.ids[0] else ActorStore.TEAM_ENEMY
			w.queue_projectile(owner, team, w.centre, Vector2.RIGHT, 1, 0.1, 30, 0)
		w._apply_spawns()
		var cursor := w.last_event_seq()
		d.advance(w, d.duration)
		assert_eq(a.size(), 2)
		assert_eq(a.ids[1], d.star_id)
		assert_eq(a.hp[1], hp)
		assert_eq(a.state[1], EnemyAi.State.WINDUP)
		assert_eq(a.state_t[1], 9)
		assert_eq(w.projectiles.owner, PackedInt32Array([a.ids[0], d.star_id]))
		assert_eq(w.kills, 0)
		assert_eq(w.ledger.crowns, 0)
		assert_eq(w.boss_alive(), phase % 6 == 0)
		for event in w.events_since(cursor):
			assert_eq(event.kind, SimEvent.Kind.ENEMY_DISSOLVED)
		assert_false(d.complete(w, d.duration))


func test_early_kill_buys_space_and_still_requires_the_bell() -> void:
	for phase in [3, 6, 12, 21, 30]:
		var w := _world(phase)
		var d := w.director
		d.advance(w, d.STAR_AT - d.TELL)
		assert_eq(d.marks.size(), 1)
		assert_eq(d.mark_kind(0), d.star_kind)
		assert_eq(d.mark_fraction(0, d.STAR_AT - d.TELL), 0.0)
		d.advance(w, d.STAR_AT)
		var index := w.actors.index_of(d.star_id)
		w.actors.dead[index] = 1
		w._remove_dead()
		d.advance(w, d.STAR_AT + 1)
		assert_false(d.complete(w, d.STAR_AT + 1))
		assert_true(d.complete(w, d.duration))
		assert_gt(d.trimmed, 0)
		assert_true(d.marks.is_empty())


func test_early_elite_clear_advances_a_warned_arrival_without_spending_an_extra_file() -> void:
	var w := _world(21, 114)
	var d := w.director
	var cleared_at := 17 * d.SECOND
	var before := 0
	var longest := 0
	var arrived := 0
	var previous := 0
	var due := 0
	for tick in range(1, d.duration):
		var a := w.actors
		var gone := PackedInt32Array()
		for i in range(1, a.size()):
			if a.ids[i] != d.star_id or tick >= cleared_at:
				gone.append(i)
		a.remove_sorted(gone)
		before = d.arrivals
		d.advance(w, tick)
		if tick < cleared_at:
			continue
		if tick == cleared_at:
			assert_gt(d.trimmed, 0)
			previous = tick
		if due == 0 and not d.marks.is_empty():
			due = d.due
		if d.arrivals > before:
			if arrived == 0:
				assert_eq(tick, due, "the scout waits until the warning finishes")
				assert_gte(tick - cleared_at, d.SECOND + d.TELL)
			longest = maxi(longest, tick - previous)
			previous = tick
			arrived += 1
		assert_false(d.complete(w, tick))
	assert_gt(arrived, 0)
	assert_lte(longest, d.EMPTY_BREAK + 1)
	assert_eq(d.arrivals + d.trimmed, d.planned_arrivals)
	assert_true(d.complete(w, d.duration))


func test_ten_chargers_can_pursue_but_only_two_begin_an_attack() -> void:
	var w := _world(28)
	var a := w.actors
	a.remove_sorted(PackedInt32Array([1]))
	for n in 10:
		var id := w.add_enemy(K.CHARGER, w.player_pos() + Kin.dir(n * 4096 / 10) * 4.5)
		var i := a.index_of(id)
		a.state[i] = EnemyAi.State.MOVE
		a.cd[i] = 0
	w._space_attacks()
	var ready := 0
	for i in range(1, a.size()):
		ready += int(a.cd[i] == 0)
	assert_eq(ready, 2)
	for i in range(1, a.size()):
		if a.cd[i] == 0:
			a.state[i] = EnemyAi.State.WINDUP
		a.cd[i] = 0
	w._space_attacks()
	var delayed := 0
	for i in range(1, a.size()):
		delayed += int(a.cd[i] > 0)
	assert_eq(delayed, 8)


func test_a_veteran_can_intercept_a_circle_but_never_aims_again_after_the_warning() -> void:
	var w := _world(28)
	var a := w.actors
	var p := w.centre + Vector2(8, 0)
	w.vel = Vector2(0, 0.08)
	a.set_pos(0, p)
	var id := w.add_enemy(K.EMBER_CHARGER, p + Vector2(0, 5))
	var i := a.index_of(id)
	a.state[i] = EnemyAi.State.WINDUP
	a.windup[i] = 30
	a.lock_x[i] = a.pos(i).x
	a.lock_y[i] = a.pos(i).y
	var original := Kin.angle_of(p - a.pos(i))
	a.lock_a[i] = original
	w.director.advance(w, 1)
	var intercept := a.lock_a[i]
	assert_ne(intercept, original)
	assert_gt(a.lock_len[i], 0.0)
	w.vel = -w.vel
	a.state_t[i] += 1
	w.director.advance(w, 2)
	assert_eq(a.lock_a[i], intercept)


func test_dash_onto_a_mark_forces_a_fresh_warning() -> void:
	var w := _world(1)
	var d := w.director
	for tick in range(1, d.duration):
		d.advance(w, tick)
		if not d.marks.is_empty():
			break
	assert_false(d.marks.is_empty())
	var old := d.marks[0]
	w.actors.set_pos(0, old)
	var before := d.arrivals
	var due := d.due
	d.advance(w, due)
	assert_eq(d.arrivals, before)
	assert_gte(d.marks[0].distance_to(old), 2.0)
	assert_eq(d.mark_fraction(0, due), 0.0)


func test_a_late_crossing_shot_commits_before_the_keeper_can_reverse() -> void:
	for reverse in [false, true]:
		var w := _world(30)
		var a := w.actors
		a.remove_sorted(PackedInt32Array([1]))
		w.director._signal_at = w.director.duration
		a.set_pos(0, w.centre + Vector2(8, 0))
		for tick in 45:
			w.step(_orbit(w, false))
		var id := w.add_enemy(K.SNIPER, w.centre)
		var i := a.index_of(id)
		a.max_hp[i] = Director.health(30, K.SNIPER)
		a.hp[i] = a.max_hp[i]
		a.state[i] = EnemyAi.State.MOVE
		a.cd[i] = 0
		var start := a.hp[0]
		var shot := -1
		var warned := 0
		var shifted := false
		for tick in 90:
			w.step(_orbit(w, reverse and warned >= 12))
			if a.state[i] != EnemyAi.State.WINDUP:
				continue
			if shot < 0:
				shot = a.lock_a[i]
			warned += 1
			shifted = shifted or shot != a.lock_a[i]
		assert_gte(warned, w.enemy_table(K.SNIPER).windup_ticks)
		assert_false(shifted)
		assert_eq(a.hp[0] == start, reverse)


func test_veteran_routes_leave_a_charger_chasing_and_frozen_bodies_alone() -> void:
	var w := _world(30)
	var a := w.actors
	a.remove_sorted(PackedInt32Array([1]))
	a.set_pos(0, w.centre + Vector2(8, 0))
	w.vel = Vector2(0, 0.08)
	for n in 4:
		var i := a.index_of(w.add_enemy(K.EMBER_CHARGER, w.centre + Vector2(0, n)))
		a.state[i] = EnemyAi.State.MOVE
		a.frozen_t[i] = 60 if n == 0 else 0
		a.plan_x[i] = 1.0
		a.plan_y[i] = 0.0
	w.director.advance(w, 1)
	assert_eq(a.plan_y[1], 0.0)
	assert_gt(a.plan_y[2], 0.0)
	assert_gt(a.plan_y[3], 0.0)
	assert_eq(a.plan_y[4], 0.0)


func _orbit(w: Trials, reverse: bool) -> InputFrame:
	var d := w.player_pos() - w.centre
	var r := d.normalized()
	var tangent := Vector2(-r.y, r.x) * (-1 if reverse else 1)
	var move := (tangent + r * (8.0 - d.length()) * 0.7).normalized()
	return InputFrame.make(Vector2i(move * 127), 0, 0, 0, 0)


func test_a_normal_bell_accepts_fifteen_survivors_and_pays_once() -> void:
	var w := _world(29)
	var d := w.director
	for tick in range(1, d.duration - 1):
		d.advance(w, tick)
	assert_gte(w.actors.size() - 1, 15)
	w.combat_ticks = d.duration - 1
	w.step(InputFrame.new())
	assert_true(w.choosing_card())
	assert_eq(w.actors.size(), 1)
	assert_eq(w.ledger.wave, 29)
	assert_eq(w.ledger.crowns, 3)
	assert_eq(w.phase_kills, 0)
	assert_eq(d.trimmed + d.arrivals, d.planned_arrivals)
	w.step(InputFrame.new())
	assert_eq(w.ledger.crowns, 3)
