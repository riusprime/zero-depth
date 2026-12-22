extends GutTest
## Check the same positions and warnings read by the arena effects. The test
## worlds use ordinary Keeper tables and the native projectile collision sweep.

const Trials := preload("res://src/app/the_trials/trial_world.gd")
const Arena := preload("res://src/app/the_trials/trial_arena.gd")
const K := ActorStore.Kind
const SECOND := SimTick.TICKS_PER_SECOND
var _repo: ContentRepository
var _w: Trials


func _arena(kind: StringName) -> Arena:
	if _repo == null:
		_repo = ContentRepository.load_all()
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"starfall")
	_w = PlaygroundScenario.build(_repo, &"gun", biome, Vector2i(3, 3), false, Trials, 114)
	_w.prepare(_repo)
	var arena := Arena.new()
	arena.begin(_w, kind, _w.RADIUS, 17, 100)
	return arena


func _enemy(kind: int, p: Vector2) -> int:
	var id := _w.add_enemy(kind, p)
	var a := _w.actors
	var i := a.index_of(id)
	a.max_hp[i] = 1000
	a.hp[i] = a.max_hp[i]
	a.invuln[i] = 0
	a.state[i] = EnemyAi.State.MOVE
	return i


func test_hunters_intercept_the_keeper_then_scatter_when_the_leader_falls() -> void:
	var arena := _arena(&"hunt")
	var leader := _enemy(K.CHARGER, _w.centre + Vector2(6, 0))
	var hunter := _enemy(K.CHARGER, _w.centre + Vector2(7, 0))
	var a := _w.actors
	arena.landed(_w, leader, 0)
	arena.landed(_w, hunter, 1)
	assert_eq(a.max_hp[leader], 2000)
	_w.vel = Vector2(0, 0.1)
	arena.advance(_w, 1)
	assert_lt(a.plan_x[hunter], 0.0)
	assert_gt(a.plan_y[hunter], 0.0)
	a.remove_sorted(PackedInt32Array([leader]))
	arena.advance(_w, 2)
	assert_eq(arena.leader_id, -1)
	assert_gt(a.plan_x[1], 0.0)
	assert_gt(a.cd[1], 0)
	arena.advance(_w, 2 + SECOND)
	assert_true(arena.pack_ids.is_empty())


func test_blackout_lanterns_extend_a_shooters_warning_on_the_safe_route() -> void:
	var arena := _arena(&"blackout")
	var i := _enemy(K.NEEDLE, _w.centre + Vector2(5, 0))
	var a := _w.actors
	a.state[i] = EnemyAi.State.WINDUP
	a.windup[i] = 32
	arena.advance(_w, 1)
	assert_eq(a.windup[i], 32)
	a.set_pos(0, arena.lanterns[0])
	arena.advance(_w, 2)
	assert_eq(a.windup[i], 56)
	a.state_t[i] += 1
	arena.advance(_w, 3)
	assert_eq(a.windup[i], 56)


func test_linked_wardens_alternate_protection_and_both_stagger_on_separation() -> void:
	var arena := _arena(&"double_trouble")
	var first := _enemy(K.WARDEN, _w.centre + Vector2(3, -1))
	var second := _enemy(K.RUBBLE_WARDEN, _w.centre + Vector2(3, 1))
	var a := _w.actors
	arena.landed(_w, first, 0)
	arena.landed(_w, second, 1)
	arena.advance(_w, 1)
	assert_eq(arena.guard_id, a.ids[first])
	assert_gt(a.invuln[first], 0)
	arena.advance(_w, SECOND * 2)
	assert_eq(arena.guard_id, a.ids[second])
	assert_gt(a.invuln[second], 0)
	a.set_pos(second, _w.centre + Vector2(-5, 0))
	arena.advance(_w, SECOND * 2 + 1)
	assert_eq(arena.guard_id, -1)
	assert_gt(a.frozen_t[first], 0)
	assert_gt(a.frozen_t[second], 0)
	arena.advance(_w, SECOND * 9)
	assert_eq(arena.guard_id, -1, "staying apart never rearms the guard")


func test_the_tide_carries_a_pursuer_but_leaves_the_opening_clear() -> void:
	var arena := _arena(&"flood")
	arena.advance(_w, 6 * SECOND)
	assert_true(arena.casting)
	assert_false(arena.striking())
	var gap := _w.centre + arena.across * arena.gap
	_w.actors.set_pos(0, gap)
	var p := gap + arena.across * 3.2
	var i := _enemy(K.CHARGER, p)
	arena.advance(_w, 10 * SECOND)
	assert_true(arena.striking())
	assert_eq(arena.warning_fraction(), 1.0)
	assert_eq(_w.player_pos(), gap)
	assert_gt((_w.actors.pos(i) - p).dot(arena.axis), 0.1)
	var first := arena.axis
	arena.advance(_w, 20 * SECOND)
	assert_eq(first, -arena.axis)
	assert_false(arena.striking())


func test_the_divide_blocks_only_the_three_walls_then_shifts_both_gates() -> void:
	var arena := _arena(&"divide")
	var blockers := _w.walls.size()
	var gate := _w.centre + arena.across * arena.gates.x
	var blocked := _w.centre + arena.across * arena.next_gates.x
	var cut := arena.axis * 2.0
	assert_eq(blockers, 67)
	assert_true(_w.sees(gate - cut, gate + cut))
	assert_false(_w.sees(blocked - cut, blocked + cut))
	var pid := _w.actors.ids[0]
	for at in [gate, blocked]:
		_w.queue_projectile(pid, ActorStore.TEAM_PLAYER, at - cut, 2 * cut, 1, 0.05, 15, 0)
	_w._apply_spawns()
	_w._projectile_hits()
	assert_eq(_w.projectiles.size(), 1)
	_w.actors.set_pos(0, gate)
	arena.advance(_w, arena.GATE_PERIOD - 60)
	assert_true(arena.casting)
	assert_almost_eq(arena.warning_fraction(), 0.5, 0.001)
	arena.advance(_w, arena.GATE_PERIOD)
	assert_false(arena.casting)
	assert_false(_w.sees(gate - cut, gate + cut))
	assert_true(_w.sees(blocked - cut, blocked + cut))
	assert_true(EnemyAi.clear_of_walls(_w, _w.player_pos(), _w.actors.radius[0]))
	arena.finish(_w)
	assert_eq(_w.walls.size(), 64)
	assert_true(_w.sees(gate - cut, gate + cut))
	assert_false(arena.active)


func test_echoing_steps_records_distinct_footprints_and_hits_at_the_signalled_ticks() -> void:
	var arena := _arena(&"echoing_steps")
	var start := 3 * SECOND
	var i := _enemy(K.CHARGER, _w.centre)
	var hp := _w.actors.hp[0]
	for n in 3:
		_w.actors.set_pos(0, _w.centre + Vector2(3.0 * n, 0))
		arena.advance(_w, start + n * arena.PRINT_STEP)
		assert_eq(arena.prints[n], _w.player_pos())
		assert_eq(arena.print_fraction(n), 0.0)
	assert_eq(arena.prints.size(), 3)
	arena.advance(_w, start + arena.PRINT_DELAY)
	assert_true(arena.print_striking(0))
	assert_false(arena.print_striking(1))
	assert_eq(_w.actors.hp[i], 800)
	arena.advance(_w, start + arena.PRINT_DELAY + 1)
	assert_eq(_w.actors.hp[i], 800)
	assert_eq(_w.actors.hp[0], hp)
	arena.advance(_w, start + arena.PRINT_DELAY + 2 * arena.PRINT_STEP)
	assert_true(arena.print_striking(2))
	assert_lt(_w.actors.hp[0], hp)


func test_crowns_gaze_locks_then_can_be_baited_through_a_charger() -> void:
	var arena := _arena(&"crowns_gaze")
	var p := _w.centre
	var i := _enemy(K.CHARGER, p)
	var hp := _w.actors.hp[0]
	var start := 3 * SECOND
	arena.advance(_w, start)
	var end := arena.beam_end
	assert_true(arena.casting)
	assert_false(arena.striking())
	_w.actors.set_pos(0, p + arena.across * 3.0)
	arena.advance(_w, start + 60)
	assert_true(arena.threatening(p))
	assert_false(arena.threatening(_w.player_pos()))
	arena.advance(_w, start + 90)
	assert_eq(arena.beam_end, end)
	assert_true(arena.striking())
	assert_eq(_w.actors.hp[i], 700)
	assert_eq(_w.actors.hp[0], hp)


func test_intercepting_a_tithe_hurts_pursuers_and_missing_one_grants_a_shield() -> void:
	var arena := _arena(&"tithe")
	arena.advance(_w, 3 * SECOND)
	assert_eq(arena.spirits.size(), 1)
	var p := arena.spirits[0]
	_w.actors.set_pos(0, p)
	var i := _enemy(K.CHARGER, p + Arena.UP)
	arena.advance(_w, 3 * SECOND + 1)
	assert_eq(arena.blast_tick, _w.tick)
	assert_eq(_w.actors.hp[i], 700)
	assert_true(arena.spirits.is_empty())
	_w.actors.set_pos(0, _w.centre)
	arena.advance(_w, 6 * SECOND)
	assert_eq(arena.spirits.size(), 1)
	arena.spirits[0] = arena.throne
	arena.advance(_w, 6 * SECOND + 1)
	assert_eq(arena.guard_id, _w.actors.ids[i])
	assert_gt(_w.actors.invuln[i], 0)
	arena.advance(_w, 8 * SECOND + 1)
	assert_eq(arena.guard_id, -1)
