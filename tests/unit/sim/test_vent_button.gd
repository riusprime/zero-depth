extends GutTest
## The Vent button (v0.3.5 K, owner F1) with the shipped heat data: dash and blink no longer vent, a press during
## hit-stop waits for it, and overheated the button only clicks. (Venting while Hot and its blast: test_heat.gd.)

const P := InputFrame.PRIMARY
const S := InputFrame.SHOOT
const U := InputFrame.UTILITY
const D := InputFrame.DASH
const V := InputFrame.VENT
const M := HeatTable.MILLI
const K := ActorStore.Kind

var _repo: ContentRepository
var _items: Array[ItemTable] = []
var _heat: HeatTable


func before_all() -> void:
	_repo = ContentRepository.load_all()
	_items = ContentCompiler.compile_items(_repo)
	_heat = ContentCompiler.compile_heat(_repo.get_def(&"heat", &"overclock"))


func _index(id: StringName) -> int:
	for i in _items.size():
		if _items[i].id == id:
			return i
	return -1


## The runner (four-slash combo) with heat, the item tables, the given items owned, still dummies at `enemies`.
func _world(
	items: Array = [], enemies: Array = [Vector2(1.2, 0)], utility: int = PlayerTable.Utility.NONE
) -> World:
	var t := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	t.crit_chance_permille = 0  # exact numbers here; crit has its own tests (v0.4.0 BS)
	t.utility = utility
	var w := World.new(5, t)
	w.dummy_speed = 0.0
	w.set_item_tables(_items)
	Heat.enable(w, _heat)
	for id: StringName in items:
		assert_true(w.add_item(_index(id)), "added %s" % id)
	for at: Vector2 in enemies:
		w.add_dummy(at, 0.35, 5000)
	return w


func _f(held: int = 0, pressed: int = 0, aim: int = 0, move := Vector2i.ZERO) -> InputFrame:
	return InputFrame.make(move, aim, 300, held, pressed)


func _idle(w: World, n: int, held: int = 0) -> void:
	for i in n:
		w.step(_f(held))


## Presses attack and steps until the swing and its hit-stop are over.
func _swing(w: World) -> void:
	w.step(_f(0, P))
	for k in 120:
		if w.swing_t == 0 and w.freeze_ticks == 0 and w.input_buffer[0] == 0:
			break
		w.step(_f())


func _events(w: World, kind: SimEvent.Kind, effect := &"", after: int = 0) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for e in w.events_since(after):
		if e.kind == kind and (effect == &"" or e.effect_id == effect):
			out.append(e)
	return out


func test_dash_and_blink_no_longer_vent() -> void:
	# v0.3.5 K (owner F1): venting moved to its own button.
	var w := _world([], [Vector2(1.5, 0)])
	w.heat.milli = 60 * M
	w.step(_f(0, D, 0, Vector2i(0, 127)))
	assert_true(w.is_dashing(), "the dash went")
	assert_eq(_events(w, SimEvent.Kind.HIT, Heat.EFFECT_VENT).size(), 0, "a Hot dash vents nothing")
	assert_eq(w.heat.vent_tick, -1)
	assert_true(Heat.hot(w), "still Hot")
	var b := _world([], [Vector2(5, 1.0)], PlayerTable.Utility.BLINK)
	b.heat.milli = 60 * M
	b.step(_f(0, U, 0, Vector2i(127, 0)))
	assert_eq(b.blink_tick, 0, "the blink went")
	assert_eq(
		_events(b, SimEvent.Kind.HIT, Heat.EFFECT_VENT).size(), 0, "a Hot blink vents nothing"
	)
	b.step(_f(0, V))
	var blast := _events(b, SimEvent.Kind.HIT, Heat.EFFECT_VENT)
	assert_eq(blast.size(), 1, "blinked 5 m next to the enemy, then the Vent button vented there")
	assert_eq(blast[0].amount, 30)
	assert_eq(b.heat.milli, 0)


func test_a_vent_press_during_hit_stop_waits_for_it() -> void:
	var w := _world([], [Vector2(1.5, 0)])
	w.heat.milli = 60 * M
	w.add_freeze(3)
	w.step(_f(0, V))
	assert_eq(w.heat.vent_tick, -1, "frozen: buffered")
	_idle(w, 3)
	assert_gt(w.heat.vent_tick, -1, "vented once the hit-stop ended")
	assert_eq(_events(w, SimEvent.Kind.VENT).size(), 1, "once")


func test_overheated_the_vent_button_does_nothing() -> void:
	var w := _world()
	Heat.add(w, 100 * M)
	assert_true(Heat.stalled(w))
	var seq := w.last_event_seq()
	w.step(_f(0, V))
	assert_eq(_events(w, SimEvent.Kind.HIT, Heat.EFFECT_VENT, seq).size(), 0)
	assert_eq(_events(w, SimEvent.Kind.VENT_COLD, &"", seq).size(), 1, "a (silent) cold event")
	assert_true(Heat.stalled(w), "the stall runs on")


func _arena() -> World:
	var w := _world([], [])
	w.set_enemy_tables(CombatLab.tables())
	return w


## Keep the foe in a windup throughout the slide so its own walking
## cannot affect distance measurements.
func _foe(w: World, kind: int, pos: Vector2) -> int:
	var a := w.actors
	var i := a.index_of(w.add_enemy(kind, pos))
	a.hp[i] = 900
	a.max_hp[i] = 900
	a.invuln[i] = 0
	a.state[i] = EnemyAi.State.WINDUP
	a.windup[i] = 180
	return i


func test_vent_only_slides_surviving_regular_foes_inside_the_pressure_front() -> void:
	var w := _arena()
	var a := w.actors
	var near := _foe(w, K.CHARGER, Vector2(1.2, 0))
	var outer := _foe(w, K.DUST_MITE, Vector2(0, -2.25))
	var edge := _foe(w, K.CHARGER, Vector2(-2.6, 0))
	var far := _foe(w, K.CHARGER, Vector2(4, 0))
	w.set_boss_tables(BossLab.tables())
	var boss := BossLab.ready_boss(w, &"gatekeeper", Vector2(0, 1.8))
	for kind in [K.BREAKER, K.RIFT_HUNTER, K.CONDUIT, K.WIRE_POST, K.GRAVITY_NODE]:
		_foe(w, kind, Vector2(1, 0.6))
	var passive := _foe(w, K.ROCK_LURKER, Vector2(0.7, 0.8))
	w.ruins_rocks.add_hide(a.ids[passive], a.pos(passive), 0.25)
	var egg := _foe(w, K.HATCHLING, Vector2(0.5, 1))
	a.state[egg] = BossSignatures.EGG
	var protected := _foe(w, K.CHARGER, Vector2(0.9, 0.7))
	a.invuln[protected] = 9
	var friendly := _foe(w, K.CHARGER, Vector2(1, 1))
	a.teams[friendly] = ActorStore.TEAM_PLAYER
	var killed := _foe(w, K.CHARGER, Vector2(1, -1))
	a.hp[killed] = 1
	w.add_dummy(Vector2(1.1, 0), 0.35, 500)
	w.shard_drops.add(Vector2(0.7, -1), 7)
	var shard := w.shard_drops.pos(0)
	var old_boss_hp := a.hp[boss]
	Heat.add(w, 60 * M)
	assert_true(Heat.vent(w))
	assert_eq(w.blade.k_ids, PackedInt32Array([a.ids[near], a.ids[outer]]))
	assert_eq(a.hp[near], 870, "normal damage still lands once")
	assert_eq(a.hp[edge], 870, "grazing the rim still deals the original damage")
	assert_eq(a.hp[far], 900)
	assert_lt(a.hp[boss], old_boss_hp, "a boss still takes the blast")
	assert_eq(a.dead[killed], 1)
	assert_eq(a.hp[friendly], 900)
	for step in BladeForms.table(w).knock_ticks:
		BladeForms.advance(w)
	assert_almost_eq(a.pos(near).x, 1.2 + Heat.VENT_PUSH_M, 0.001)
	assert_almost_eq(a.pos(outer).y, -2.25 - 0.30 * Heat.VENT_PUSH_M, 0.001)
	assert_eq(a.state[near], EnemyAi.State.WINDUP, "no interrupt")
	assert_eq(w.shard_drops.pos(0), shard)
	assert_eq(w.shard_drops.total(), 7)
	assert_eq(w.blade.k_ids.size(), 0)


func test_pressure_excludes_scripts_but_reaches_regular_wardens_and_hatched_foes() -> void:
	var w := _arena()
	w.set_boss_tables(BossLab.tables())
	BossLab.ready_boss(w, &"gatekeeper", Vector2(8, 0))
	var a := w.actors
	var cart := _foe(w, K.WARDEN, Vector2(1.3, 0))
	var orbit := _foe(w, K.LENS_DRONE, Vector2(0, 1.3))
	EnemyAi.enter_state(a, cart, BossDoom.CART)
	EnemyAi.enter_state(a, orbit, BossLattice.ORBIT)
	for state in [BossSignatures.EGG, BossSignatures.EGG_BURST, BossSignatures.EGG_GONE]:
		EnemyAi.enter_state(a, _foe(w, K.HATCHLING, Vector2(0, -1.2)), state)
	var normal := _foe(w, K.WARDEN, Vector2(-1.3, 0))
	var hatch := _foe(w, K.HATCHLING, Vector2(1, 0.9))
	BossSignatures.make_egg(w, hatch, [0, 10, -1])
	BossSignatures.egg_think(w, hatch)
	assert_eq(a.state[hatch], EnemyAi.State.SPAWN)
	a.invuln[hatch] = 0
	EnemyAi.enter_state(a, hatch, EnemyAi.State.MOVE)
	Heat.add(w, 60 * M)
	assert_true(Heat.vent(w))
	assert_eq(w.blade.k_ids, PackedInt32Array([a.ids[normal], a.ids[hatch]]))
	assert_lt(a.hp[cart], 900, "the cart still takes its normal damage")
	assert_lt(a.hp[orbit], 900)
	BladeForms.advance(w)
	assert_eq(a.pos(cart), Vector2(1.3, 0))
	assert_eq(a.pos(orbit), Vector2(0, 1.3))


func test_script_control_drops_only_the_live_vent_slide_and_release_does_not_resume_it() -> void:
	var w := _arena()
	var a := w.actors
	var drone := _foe(w, K.LENS_DRONE, Vector2(1.25, 0))
	var cart := _foe(w, K.WARDEN, Vector2(-1.25, 0))
	var plain := _foe(w, K.LENS_DRONE, Vector2(0, 1.25))
	BladeForms.hit_push(w, plain, Vector2.ZERO, 0.2)
	Heat.add(w, 60 * M)
	assert_true(Heat.vent(w))
	assert_eq(w.blade.k_ids.size(), 3)
	BladeForms.advance(w)
	var drone_at := a.pos(drone)
	var cart_at := a.pos(cart)
	var plain_at := a.pos(plain)
	EnemyAi.enter_state(a, drone, BossLattice.ORBIT)
	EnemyAi.enter_state(a, cart, BossDoom.CART)
	EnemyAi.enter_state(a, plain, BossLattice.ORBIT)
	BladeForms.advance(w)
	assert_eq(a.pos(drone), drone_at)
	assert_eq(a.pos(cart), cart_at)
	assert_gt(a.pos(plain).y, plain_at.y, "ordinary hit push is unchanged")
	assert_eq(w.blade.k_ids, PackedInt32Array([a.ids[plain]]))
	w.boss_fight.hl_d_id.append(a.ids[drone])
	BossLattice.free_drones(w)
	assert_eq(a.state[drone], EnemyAi.State.MOVE)
	BladeForms.advance(w)
	assert_eq(a.pos(drone), drone_at)
	w.kit.vent_cd = 0
	Heat.add(w, 60 * M)
	assert_true(Heat.vent(w))
	assert_true(w.blade.k_ids.has(a.ids[drone]), "a fresh vent reaches the released drone")


func test_vent_clips_again_after_other_motion_or_a_new_wall_and_plain_slides_do_not() -> void:
	for new_wall in [false, true]:
		var w := _arena()
		var a := w.actors
		var vent := _foe(w, K.CHARGER, Vector2(1.2, 0))
		var plain := _foe(w, K.CHARGER, Vector2(1.2, 1))
		BladeForms.hit_push(w, plain, Vector2(0, 1), Heat.VENT_PUSH_M)
		var wall := 2.0 + a.radius[vent]
		var thin := Obb.make(Vector2(wall + 0.005, 0), Vector2(0.005, 3.0), 0)
		if not new_wall:
			w.set_walls([thin])
		Heat.add(w, 60 * M)
		assert_true(Heat.vent(w))
		if new_wall:
			w.set_walls([thin])
		a.set_pos(vent, Vector2(1.98, 0))
		a.set_pos(plain, Vector2(1.98, 1))
		BladeForms.advance(w)
		assert_almost_eq(a.pos(vent).x, 2.0, 0.00001)
		assert_gt(a.pos(plain).x, 2.0)
		assert_eq(w.blade.k_ids, PackedInt32Array([a.ids[plain]]))


func test_compiled_gun_vent_uses_heat_sink_range_and_a_stable_overlap_direction() -> void:
	var w := Mx4World.world(&"gun", [&"heat_sink"], [], [], true)
	w.set_enemy_tables(CombatLab.tables())
	var overlap := _foe(w, K.CHARGER, Vector2.ZERO)
	var outer := _foe(w, K.EMBER_CHARGER, Vector2(0, 2.8))
	var edge := _foe(w, K.CHARGER, Vector2(3.25, 0))
	var dir := Kin.dir(w.swing_angle)
	Heat.add(w, 50 * M)
	assert_not_null(Modifiers.vent(w))
	assert_true(Heat.vent(w))
	assert_almost_eq(w.heat.vent_radius, 3.25, 1e-5)
	assert_eq(w.actors.hp[outer], 863, "the spec deals its original 37 damage")
	assert_eq(w.blade.k_ids.size(), 2)
	for step in BladeForms.table(w).knock_ticks:
		BladeForms.advance(w)
	assert_lt(w.actors.pos(overlap).distance_to(dir * Heat.VENT_PUSH_M), 0.001)
	assert_almost_eq(w.actors.pos(outer).y, 2.8 + Heat.VENT_PUSH_M * 1.35 / 3.25, 0.001)
	assert_eq(w.actors.pos(edge), Vector2(3.25, 0))


func test_vent_stops_at_walls_and_pressure_cannot_cross_one() -> void:
	var w := _arena()
	var i := _foe(w, K.CHARGER, Vector2(1.2, 0))
	var j := _foe(w, K.CHARGER, Vector2(-1.7, 0))
	var wall := 1.2 + w.actors.radius[i] + 0.04
	(
		w
		. set_walls(
			[
				Obb.make(Vector2(wall + 0.015, 0), Vector2(0.015, 3.0), 0),
				Obb.make(Vector2(-0.9, 0), Vector2(0.05, 3.0), 0),
			]
		)
	)
	Heat.add(w, 72 * M)
	w.step(_f(0, V))
	assert_eq(w.blade.k_ids, PackedInt32Array([w.actors.ids[i]]))
	for step in BladeForms.table(w).knock_ticks + 2:
		assert_lte(w.actors.pos(i).x + w.actors.radius[i], wall + 0.0001)
		w.step(_f())
	assert_almost_eq(w.actors.pos(i).x, 1.24, 0.001)
	assert_almost_eq(w.actors.pos(j).x, -1.7, 0.001)


func test_a_vent_slide_is_once_only_and_resumes_identically_after_save() -> void:
	var w := _arena()
	var i := _foe(w, K.CHARGER, Vector2(1.4, 0))
	Heat.add(w, 39 * M)
	w.step(_f(0, V))
	assert_true(w.blade.k_ids.is_empty(), "too cold")
	Heat.add(w, 55 * M)
	w.step(_f(0, V))
	assert_eq(w.blade.knock_ticks_left(0), BladeForms.table(w).knock_ticks - 1)
	assert_eq(w.heat.milli, 0)
	assert_eq(w.kit.vent_cd, w.heat.table.vent_cooldown_ticks)
	var restored := _arena()
	assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
	assert_eq(restored.state_hash(), w.state_hash())
	for world in [w, restored]:
		Heat.add(world, 65 * M)
	for step in BladeForms.table(w).knock_ticks + 3:
		w.step(_f(0, V))
		restored.step(_f(0, V))
		assert_eq(restored.state_hash(), w.state_hash())
	assert_almost_eq(w.actors.pos(i).x, 1.4 + Heat.VENT_PUSH_M, 0.001)
	assert_true(w.blade.k_ids.is_empty())
	assert_eq(_events(w, SimEvent.Kind.VENT).size(), 1)
	assert_eq(_events(w, SimEvent.Kind.DAMAGE, Heat.EFFECT_VENT).size(), 1)


func test_meltdown_stalls_and_existing_hit_slides_do_not_add_vent_pushes() -> void:
	var w := _arena()
	var i := _foe(w, K.CHARGER, Vector2(1, 0))
	Heat.add(w, 100 * M)
	assert_false(Heat.vent(w))
	assert_true(w.blade.k_ids.is_empty())
	w.heat.stall = 0
	w.item_mods.meltdown_damage_permille = 1000
	Heat.add(w, 100 * M)
	assert_true(w.heat.meltdown)
	assert_eq(w.actors.hp[i], 850)
	assert_true(w.blade.k_ids.is_empty(), "automatic Meltdown keeps its own rules")
	BladeForms.hit_push(w, i, Vector2.ZERO, 0.15)
	Heat.add(w, 60 * M)
	assert_true(Heat.vent(w))
	assert_eq(w.blade.k_ids.size(), 1)
	assert_almost_eq(w.blade.k_step[0] * BladeForms.table(w).knock_ticks, 0.15, 0.001)


## A live player shot approaching the first body's near side. Return its
## original far-side exit, independent of any upcoming pressure step.
func _piercing_shot(w: World, i: int, hot: bool, graze := false, inward := false) -> Vector2:
	var here := w.actors.pos(i)
	var radius := w.actors.radius[i] + 0.1
	var offset := 0.999 * radius if graze else 0.0
	var axis := Vector2.LEFT if inward else Vector2.RIGHT
	var line := here + Vector2(0, offset)
	var start := line - axis * (sqrt(radius * radius - offset * offset) + 0.02)
	var tags := SimEvent.TAG_PROJECTILE | (SimEvent.TAG_PIERCE if hot else 0)
	var p := w.projectiles
	p.add(
		w.take_id(), w.actors.ids[0], ActorStore.TEAM_PLAYER, start, axis * 0.27, 0.1, 50, 5, tags
	)
	if not hot:
		p.moves = true
		p.pierce_left[0] = 1
	var reach := radius + 0.02
	return line + axis * sqrt(reach * reach - offset * offset)


func _check_exit(w: World, expected: Vector2) -> void:
	var p := w.projectiles
	assert_eq(p.size(), 1)
	if p.size() == 1:
		assert_lt(Vector2(p.pos_x[0], p.pos_y[0]).distance_to(expected), 0.00001)
		assert_eq(p.life[0], 50)
		assert_eq(p.tags[0] & SimEvent.TAG_PIERCE, 0)
		assert_eq(p.pierce_left[0], 0)


func test_either_pierce_waits_one_step_then_finishes_the_full_vent_slide_after_resume() -> void:
	for hot in [true, false]:
		var w := _arena()
		var start := Vector2(1.4, 0)
		var i := _foe(w, K.WARDEN, start)
		var exit_pos := _piercing_shot(w, i, hot)
		var ticks := BladeForms.table(w).knock_ticks
		Heat.add(w, 60 * M)
		w.step(_f(0, V))
		_check_exit(w, exit_pos)
		assert_eq(w.actors.pos(i), start)
		assert_eq(w.blade.knock_ticks_left(0), ticks)
		assert_ne(w.blade.k_left[0] & BladeState.WATCH_EXIT, 0)
		var hp := w.actors.hp[i]
		assert_eq(_events(w, SimEvent.Kind.DAMAGE).size(), 2)
		assert_eq(hp, 872, "the Warden's armour applies to both the blast and the shot")
		var restored := _arena()
		assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
		assert_eq(restored.state_hash(), w.state_hash())
		for step in ticks:
			w.step(_f())
			restored.step(_f())
			assert_eq(restored.state_hash(), w.state_hash())
			assert_eq(w.actors.hp[i], hp, "the same outgoing shot cannot damage this body again")
			var x := start.x + (step + 1) * Heat.VENT_PUSH_M / ticks
			assert_almost_eq(w.actors.pos(i).x, x, 0.00001)
		assert_true(w.blade.k_ids.is_empty())


func _judge_arena() -> World:
	var w := _arena()
	w.set_boss_tables(BossLab.tables())
	var judge := BossLab.ready_boss(w, &"clockwork_judge", Vector2(-10, -10))
	w.actors.state[judge] = BossAi.STAGGERED
	w.bosses.stagger_t[BossAi.entry_of(w, judge)] = 1000
	var field := BossAi.table_of(w, judge).time.field
	BossShotFields.place(w, w.actors.ids[judge], field, Vector2(1.7, 0))
	return w


func test_a_judge_field_cannot_push_a_foe_back_onto_either_pierce_even_after_a_clear_step() -> void:
	for hot in [true, false]:
		var w := _judge_arena()
		var start := Vector2(1.4, 0)
		var i := _foe(w, K.WARDEN, start)
		var exit_pos := _piercing_shot(w, i, hot)
		Heat.add(w, 60 * M)
		w.step(_f(0, V))
		var hp := w.actors.hp[i]
		assert_eq(w.actors.pos(i), start)
		w.step(_f())
		assert_almost_eq(w.projectiles.pos_x[0], exit_pos.x + 0.054, 0.00001)
		assert_eq(w.actors.pos(i), start, "0.074 m clearance still cannot fit a 0.075 m step")
		var restored := _judge_arena()
		assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
		for t in range(2, 15):
			w.step(_f())
			restored.step(_f())
			assert_eq(restored.state_hash(), w.state_hash())
			assert_eq(w.actors.hp[i], hp)
			assert_eq(w.projectiles.size(), 1)
			if w.projectiles.size() > 0:
				assert_almost_eq(w.projectiles.pos_x[0], exit_pos.x + t * 0.054, 0.00001)
				var gap := w.projectiles.pos_x[0] - w.actors.pos(i).x
				assert_gt(gap, w.actors.radius[i] + w.projectiles.radius[0])
			if t == 2:
				assert_almost_eq(w.actors.pos(i).x, 1.475, 0.00001)
		assert_true(w.blade.k_ids.is_empty())
		assert_almost_eq(w.actors.pos(i).x, start.x + Heat.VENT_PUSH_M, 0.00001)


func test_removed_shots_free_the_slide_immediately_and_persistent_obstruction_expires() -> void:
	for hot in [true, false]:
		for remove in [true, false]:
			var w := _judge_arena()
			var start := Vector2(1.4, 0)
			var i := _foe(w, K.WARDEN, start)
			_piercing_shot(w, i, hot)
			Heat.add(w, 60 * M)
			w.step(_f(0, V))
			var hp := w.actors.hp[i]
			if remove:
				w.projectiles.remove_sorted(PackedInt32Array([0]))
			else:
				w.projectiles.vel_x[0] = 0.001  # Slower than the shipping field.
			w.step(_f())
			assert_almost_eq(w.actors.pos(i).x, 1.475 if remove else 1.4, 0.00001)
			_idle(w, BladeState.MAX_WAITS)
			assert_true(w.blade.k_ids.is_empty())
			assert_eq(w.actors.hp[i], hp)
			assert_almost_eq(w.actors.pos(i).x, 2.0 if remove else 1.4, 0.00001)


func test_a_grazing_pierce_can_still_reach_the_next_target_during_the_vent_slide() -> void:
	for hot in [true, false]:
		var w := _arena()
		var i := _foe(w, K.WARDEN, Vector2(1.05, 0.88))
		Heat.add(w, 60 * M)
		w.step(_f(0, V))
		var start := w.actors.pos(i)
		var exit_pos := _piercing_shot(w, i, hot, true)
		var second := w.actors.index_of(w.add_dummy(exit_pos + Vector2(0.21, 0), 0.08, 500))
		w.step(_f())
		_check_exit(w, exit_pos)
		assert_eq(w.actors.pos(i), start, "a later step waits if its projection overlaps")
		var hp := w.actors.hp[i]
		assert_eq(w.actors.hp[second], 500)
		w.step(_f())
		assert_eq(w.actors.hp[i], hp)
		assert_eq(w.actors.hp[second], 495)
		assert_eq(w.projectiles.size(), 0)


func test_the_next_sweep_still_checks_a_thin_wall_just_beyond_the_exit() -> void:
	for hot in [true, false]:
		var w := _arena()
		var start := Vector2(1.4, 0)
		var i := _foe(w, K.WARDEN, start)
		var exit_pos := _piercing_shot(w, i, hot)
		var wall := exit_pos + Vector2(0.125, 0)
		w.set_walls([Obb.make(wall, Vector2(0.005, 2), 0)])
		var second := w.actors.index_of(w.add_dummy(wall + Vector2(0.2, 0), 0.08, 500))
		Heat.add(w, 60 * M)
		w.step(_f(0, V))
		_check_exit(w, exit_pos)
		assert_eq(w.actors.pos(i), start)
		var hp := w.actors.hp[i]
		var behind := w.actors.hp[second]
		w.step(_f())
		assert_eq(w.actors.hp[i], hp)
		assert_eq(w.actors.hp[second], behind)
		assert_eq(w.projectiles.size(), 0, "wall stopped the outgoing shot")


func test_a_vent_whose_step_clears_the_exit_keeps_moving_normally() -> void:
	for hot in [true, false]:
		var w := _arena()
		var i := _foe(w, K.WARDEN, Vector2(1.4, 0))
		var exit_pos := _piercing_shot(w, i, hot, false, true)
		Heat.add(w, 60 * M)
		w.step(_f(0, V))
		_check_exit(w, exit_pos)
		var ticks := BladeForms.table(w).knock_ticks
		assert_eq(w.blade.knock_ticks_left(0), ticks - 1)
		assert_almost_eq(w.actors.pos(i).x, 1.4 + Heat.VENT_PUSH_M / ticks, 0.00001)


func test_plain_hit_slides_keep_the_original_tick_count_and_do_not_wait_for_pierces() -> void:
	for hot in [true, false]:
		for vent in [true, false]:
			var w := _arena()
			var i := _foe(w, K.WARDEN, Vector2(1.4, 0))
			var ticks := BladeForms.table(w).knock_ticks
			BladeForms.hit_push(w, i, Vector2.ZERO, Heat.VENT_PUSH_M)
			w.step(_f())
			assert_eq(w.blade.k_left[0], ticks - 1, "ordinary mid-slide save uses plain ticks")
			var restored := _arena()
			assert_eq(WorldSnapshot.apply(restored, WorldSnapshot.take(w)), "")
			assert_eq(restored.state_hash(), w.state_hash())
			var exit_pos := _piercing_shot(restored, i, hot)
			if vent:
				Heat.add(restored, 60 * M)
			restored.step(_f(0, V if vent else 0))
			_check_exit(restored, exit_pos)
			assert_eq(restored.blade.k_left[0], ticks - 2)
			assert_almost_eq(restored.actors.pos(i).x, 1.4 + 2 * Heat.VENT_PUSH_M / ticks, 0.00001)
