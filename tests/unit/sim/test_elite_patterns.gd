extends GutTest

const K := ActorStore.Kind
const S := EnemyAi.State
const A := EliteAi.Attack
const NEW := [K.IRON_DUELIST, K.RAMPART, K.STANDARD_BEARER, K.HARPOONER]


func _fight(kind: int, distance: float = 5.0, ally := false) -> World:
	var w := CombatLab.world()
	w.actors.hp[0] = 10000
	w.actors.max_hp[0] = 10000
	w.actors.set_pos(0, Vector2(distance, 0))
	Elites.spawn(w, kind, Vector2.ZERO, Elites.Source.DEV)
	w.actors.cd[1] = 0
	if ally:
		w.add_enemy(K.CHARGER, Vector2(0, 3))
		w.actors.cd[2] = 9999
	return w


func _wait(w: World, state: int, attack := -1, ticks := 500) -> void:
	for t in ticks:
		if w.actors.state[1] == state and (attack < 0 or w.actors.pick[1] == attack):
			return
		w.step(InputFrame.new())
	fail_test("Kind %d did not enter %d (%d)" % [w.actors.kinds[1], state, attack])


func _hit(w: World, amount: int, target := 1) -> int:
	var id := w.actors.ids[0]
	return Damage.hit(
		w, target, amount, id, id, w.take_root(), 0, w.player_pos(), w.actors.pos(target)
	)


func test_guard_then_lunge_and_sweep_only_to_shield_side() -> void:
	for side in [-1, 1]:
		var w := _fight(K.IRON_DUELIST)
		var a := w.actors
		_wait(w, S.WINDUP)
		assert_false(EliteAi.telegraph(w, 1).locked)
		CombatLab.idle(w, 31)
		assert_true(EliteAi.telegraph(w, 1).locked)
		assert_between(a.pos_x[1], 1.0, 1.3, "two measured steps")
		assert_eq(Damage.target_mult(w, 1, w.player_pos())[0], 350)
		assert_eq(Damage.target_mult(w, 1, Vector2.ZERO)[0], 1450)
		_wait(w, S.WINDUP, A.BASIC)
		assert_lt(a.hp[0], 10000)
		var after := a.hp[0]
		var tg := EliteAi.telegraph(w, 1)
		assert_eq(tg.shape, &"arc")
		a.set_pos(0, tg.center + Vector2(0, side * 1.7))
		_wait(w, S.RECOVER)
		assert_eq(a.hp[0] < after, side == 1)
		assert_eq(Damage.target_mult(w, 1, a.pos(1) + Vector2.LEFT)[0], 1450)


func test_duelist_alternates_real_sweeps_and_preserves_the_next_side_on_continue() -> void:
	var w := _fight(K.IRON_DUELIST)
	for side: int in [1, -1, 1]:
		var a := w.actors
		a.set_pos(0, a.pos(1) + Vector2(4.5, 0))
		a.cd[1] = 0
		_wait(w, S.WINDUP, A.ABILITY)
		_wait(w, S.WINDUP, A.BASIC)
		var telegraph := EliteAi.telegraph(w, 1)
		var expected := (a.lock_a[1] + side * ElitePatterns.SWEEP_TURN) & 4095
		assert_eq(telegraph.angle, expected, "mirror the actual arc on the next pair")
		var saved := World.from_snapshot(
			bytes_to_var(var_to_bytes(w.to_snapshot())), _fight(K.IRON_DUELIST)
		)
		assert_not_null(saved)
		if saved == null:
			return
		assert_eq(saved.state_hash(), w.state_hash())
		assert_eq(EliteAi.telegraph(saved, 1), telegraph)
		var origin := a.pos(1)
		var before := a.hp[0]
		a.set_pos(0, origin + Vector2(0, side * 1.65))
		saved.actors.set_pos(0, origin - Vector2(0, side * 1.65))
		_wait(w, S.RECOVER)
		_wait(saved, S.RECOVER)
		assert_lt(a.hp[0], before, "the warned side is dangerous")
		assert_eq(saved.actors.hp[0], before, "the other flank is safe")
		_wait(w, S.MOVE)


func test_rampart_commits_once_then_banks_once() -> void:
	var w := _fight(K.RAMPART)
	var a := w.actors
	_wait(w, S.WINDUP)
	var first: Obb = EliteAi.telegraph(w, 1).obb
	a.set_pos(0, Vector2(9, 3))
	CombatLab.idle(w, 15)
	assert_eq(a.facing[1], first.angle)
	_wait(w, S.WINDUP, A.BASIC)
	assert_eq(a.hp[0], 10000)
	var second: Obb = EliteAi.telegraph(w, 1).obb
	assert_ne(first.angle, second.angle)
	assert_gte(a.windup[1], 48)
	_wait(w, S.RECOVER)
	assert_eq(CombatLab.player_damage(w).size(), 1)
	assert_false(EliteAi.vulnerable(w, 1))


func test_wall_crash_prevents_bank_and_exposes_only_flank_and_rear() -> void:
	var w := _fight(K.RAMPART)
	_wait(w, S.WINDUP)
	w.add_barrier(Obb.make(Vector2(3, 0), Vector2(.2, 5), 0))
	_wait(w, S.RECOVER)
	assert_eq(w.actors.pick[1], A.ABILITY)
	assert_lt(w.actors.pos_x[1], 2.0)
	assert_eq(w.actors.hp[0], 10000)
	assert_true(EliteAi.vulnerable(w, 1))
	assert_eq(Damage.target_mult(w, 1, w.actors.pos(1) + Vector2.UP)[0], 1650)
	assert_eq(Damage.target_mult(w, 1, w.player_pos())[0], 1000)


func test_banner_guards_allies_inside_only_and_shatters_on_hit() -> void:
	var w := _fight(K.STANDARD_BEARER, 3, true)
	var a := w.actors
	_wait(w, S.ACTIVE, A.ABILITY)
	assert_true(ElitePatterns.planted(a, 1))
	assert_eq(_hit(w, 10, 2), 6)
	var near := a.pos(2)
	a.set_pos(2, Vector2(0, 7))
	assert_eq(_hit(w, 10, 2), 10)
	a.set_pos(2, near)
	assert_eq(_hit(w, ElitePatterns.banner_hp(a, 1) + 5), 5)
	assert_true(EliteAi.vulnerable(w, 1))
	assert_eq(_hit(w, 10, 2), 10)
	assert_eq(_hit(w, 10), 15)


func test_staff_sweeps_alone_or_after_allies_leave() -> void:
	for ally in [false, true]:
		var w := _fight(K.STANDARD_BEARER, 2.5, ally)
		if ally:
			_wait(w, S.ACTIVE, A.ABILITY)
			w.actors.set_pos(2, Vector2(0, 9))
		_wait(w, S.WINDUP, A.BASIC)
		assert_eq(EliteAi.telegraph(w, 1).shape, &"disc")
		assert_gte(w.actors.windup[1], 48)
		_wait(w, S.RECOVER)
		assert_lt(w.actors.hp[0], 10000)


func test_hook_miss_cover_and_lateral_dash_cancel_before_pull() -> void:
	for counter in ["none", "miss", "cover", "dash"]:
		var w := _fight(K.HARPOONER, 8)
		_wait(w, S.WINDUP)
		assert_eq(EliteAi.telegraph(w, 1).shape, &"lane")
		if counter == "miss":
			w.actors.set_pos(0, Vector2(8, 3))
		_wait(w, S.ACTIVE)
		assert_eq(w.actors.hp[0], 10000)
		if counter == "cover":
			w.add_barrier(Obb.make(Vector2(4, 0), Vector2(.2, 2), 0))
		elif counter == "dash":
			w.step(Mx4World.frame(InputFrame.DASH, 0, 1024, Vector2i(0, 127)))
		elif counter == "none":
			CombatLab.idle(w, ElitePatterns.SLACK - 1)
			assert_eq(w.actors.hp[0], 10000)
			assert_eq(w.player_pos(), Vector2(8, 0))
		_wait(w, S.RECOVER)
		assert_eq(EliteAi.vulnerable(w, 1), counter != "none", counter)
		assert_eq(w.player_pos().x < 7, counter == "none", counter)
		assert_eq(w.actors.hp[0] < 10000, counter == "none", counter)


func test_hook_tracks_the_slack_line_only_after_contact() -> void:
	var w := _fight(K.HARPOONER, 5)
	_wait(w, S.WINDUP)
	var a := w.actors
	var angle := a.lock_a[1]
	_wait(w, S.ACTIVE)
	a.set_pos(0, Vector2(3, 4))
	w.step(InputFrame.new())
	assert_eq(a.facing[1], Kin.angle_of(w.player_pos() - a.pos(1)))
	assert_ne(a.facing[1], angle)
	assert_eq(a.lock_a[1], angle)
	assert_eq(WorldReader.new(w).harpoon_tip(1), w.player_pos())


func test_late_dash_reels_the_hook_without_snapping_back_out() -> void:
	var w := _fight(K.HARPOONER, 8)
	var reader := WorldReader.new(w)
	_wait(w, S.ACTIVE)
	CombatLab.idle(w, ElitePatterns.SLACK - 2)
	w.step(Mx4World.frame(InputFrame.DASH, 0, 1024, Vector2i(0, 127)))
	assert_eq(w.actors.state[1], S.ACTIVE)
	var tip := ElitePatterns.origin(w.actors, 1)
	assert_eq(reader.harpoon_tip(1), tip)
	w.step(InputFrame.new())
	assert_eq(w.actors.state[1], S.RECOVER)
	assert_eq(reader.harpoon_tip(1), tip)
	w.step(InputFrame.new())
	var at := w.actors.pos(1)
	assert_lt(reader.harpoon_tip(1).distance_to(at), tip.distance_to(at))


func test_room_fit_requires_escape_and_clear_run() -> void:
	var f := FloorLayout.new()
	f.rooms = [Rect2(-8, -8, 16, 16), Rect2(24, 0, 12, 3)]
	for kind: int in NEW:
		assert_true(Elites.fits(f, 0, kind))
		assert_false(Elites.fits(f, 1, kind))
	f.walls.append(Obb.make(Vector2.ZERO, Vector2.ONE, 0))
	assert_false(Elites.fits(f, 0, K.RAMPART))


func test_brace_keeps_the_warning_under_frost_and_body_pressure() -> void:
	for kind: int in NEW:
		var w := _fight(kind, 4.5, kind == K.STANDARD_BEARER)
		_wait(w, S.WINDUP)
		if kind == K.IRON_DUELIST:
			CombatLab.idle(w, 31)
		var a := w.actors
		var at := a.pos(1)
		var axis := Kin.dir(a.lock_a[1])
		var hp := a.hp[1]
		var nova := SpellTable.new()
		nova.id = &"spell_frost_nova"
		nova.spell = Spells.FROST_NOVA
		nova.push_m = 1.0
		nova.damage = PackedInt32Array([20])
		Spells.nova_ring(w, nova, 1, at + Vector2.UP, PackedInt32Array([1]), w.take_root())
		assert_lt(a.hp[1], hp)
		w.add_enemy(K.CHARGER, at + Vector2(0, -.3))
		var other := a.size() - 1
		CombatLab.idle(w, 10)
		assert_eq(a.pos(1), at, "braced during cast %d" % kind)
		assert_eq(ElitePatterns.origin(a, 1), at)
		assert_gt(a.pos(other).distance_to(at), .7)
		_wait(w, S.ACTIVE)
		Spells._push(w, 1, a.pos(1) + Vector2.UP, 1.0)
		CombatLab.idle(w, 2)
		assert_almost_eq((a.pos(1) - at).cross(axis), 0.0, .001)
		if kind in [K.IRON_DUELIST, K.RAMPART]:
			assert_gt((a.pos(1) - at).dot(axis), .5, "keeps its own attack movement")
		else:
			assert_eq(a.pos(1), at)


func test_recovery_and_ordinary_windups_still_take_knockback() -> void:
	var w := _fight(K.HARPOONER)
	_wait(w, S.WINDUP)
	w.actors.set_pos(0, Vector2(5, 3))
	_wait(w, S.RECOVER)
	w.add_enemy(K.CHARGER, Vector2(0, 3))
	EnemyAi.enter_state(w.actors, 2, S.WINDUP)
	for i in [1, 2]:
		Spells._push(w, i, w.actors.pos(i) + Vector2.LEFT, 1.0)
	for tick in Spells.PUSH_TICKS:
		Spells._advance_pushes(w)
	assert_almost_eq(w.actors.pos_x[1], .5, .001)
	assert_almost_eq(w.actors.pos_x[2], 1.0, .001)


func test_lane_commitment_checks_the_heroes_actual_exit() -> void:
	for kind in [K.RAMPART, K.HARPOONER, K.IRON_DUELIST]:
		for blocked in [false, true]:
			var w := _fight(kind, 4)
			var a := w.actors
			EnemyAi.enter_state(a, 1, S.MOVE)
			w.add_barrier(Obb.make(Vector2(4, .9), Vector2(.5, .1), 0))
			if blocked:
				w.add_barrier(Obb.make(Vector2(4, -.9), Vector2(.5, .1), 0))
			EliteAi.think(w, 1)
			assert_eq(a.state[1], S.MOVE if blocked else S.WINDUP)


func test_solid_wall_displacing_the_caster_cancels_without_teleporting() -> void:
	var w := _fight(K.HARPOONER, 5)
	_wait(w, S.WINDUP)
	var at := w.actors.pos(1)
	w.add_barrier(Obb.make(at + Vector2(0, .4), Vector2(1, .2), 0))
	w.step(InputFrame.new())
	assert_eq(w.actors.state[1], S.MOVE)
	assert_lt(w.actors.pos_y[1], at.y - .2)
	assert_true(EliteAi.telegraph(w, 1).is_empty())
	assert_eq(w.actors.hp[0], 10000)


func test_bank_skips_a_newly_blocked_second_lane() -> void:
	var w := _fight(K.RAMPART, 9.0)
	_wait(w, S.ACTIVE)
	var a := w.actors
	var first_end := ElitePatterns.origin(a, 1) + Kin.dir(a.lock_a[1]) * 6.0
	var second := first_end + Vector2(3, 3)
	a.set_pos(0, second)
	for side in [-1, 1]:
		var across: Vector2 = Kin.dir(1536) * (1.1 * side)
		w.add_barrier(Obb.make(second + across, Vector2(.7, .1), 512))
	_wait(w, S.RECOVER)
	assert_eq(a.pick[1], A.ABILITY, "no second charge")
	assert_almost_eq(a.pos(1), first_end, Vector2.ONE * .001, "first lane completed")
	assert_false(EliteAi.vulnerable(w, 1), "no false wall crash")


func test_arrival_skips_the_farthest_pocket_without_an_extra_draw() -> void:
	var w := CombatLab.world()
	var f := FloorLayout.new()
	f.rooms = [Rect2(-10, -10, 20, 20)]
	var pocket := Vector2(8, 8)
	var clear := Vector2(3, 0)
	f.spawn_points = [PackedVector2Array([pocket, clear])]
	f.walls.append(Obb.make(Vector2(6, 8), Vector2(.2, 2), 0))
	w.floor_layout = f
	w.set_walls(f.walls.duplicate())
	w.add_barrier(Obb.make(Vector2(8, 6), Vector2(2, .2), 0))
	w.actors.set_pos(0, Vector2(-5, 0))
	var before := w.state_hash()
	for kind: int in NEW:
		assert_true(Elites.fits(f, 0, kind))
		assert_eq(Elites.arrival_spot(w, 0, kind), clear)
	assert_eq(Elites.arrival_spot(w, 0, K.BREAKER), pocket)
	assert_eq(before, w.state_hash())
	Elites.spawn(w, K.RAMPART, pocket, Elites.Source.LOCKDOWN)
	assert_eq(w.actors.kinds[1], K.RIFT_HUNTER)


func test_new_fights_in_open_and_confined_spaces_restore_mid_attack() -> void:
	for kind: int in NEW:
		for confined in [false, true]:
			for ally in [false, true]:
				var w := _fight(kind, 2.8, ally)
				if confined:
					for side in [-1, 1]:
						w.add_barrier(Obb.make(Vector2(0, side * 3.9), Vector2(6, .2), 0))
					w.add_barrier(Obb.make(Vector2(5, 0), Vector2(.2, 4), 0))
				_wait(w, S.ACTIVE)
				var snap := bytes_to_var(var_to_bytes(WorldSnapshot.take(w))) as Dictionary
				var base := CombatLab.world()
				for wall in w.walls:
					base.add_barrier(wall)
				var restored := World.from_snapshot(snap, base)
				assert_not_null(restored)
				if restored == null:
					continue
				CombatLab.idle(w, 130)
				CombatLab.idle(restored, 130)
				assert_eq(w.state_hash(), restored.state_hash(), "kind %d" % kind)
