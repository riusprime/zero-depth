extends GutTest
## Resolve the same blast in both actor orders. Guard lasts through that
## impact, including the point it shatters, and never shields the next shot.

const K := ActorStore.Kind
const W := preload("res://tests/support/mx4_world.gd")


func _target_pair(first: bool) -> World:
	var w := W.world(&"gun", [&"gun_void"])
	w.set_enemy_tables(CombatLab.tables())
	var at := Vector2(4, .57)
	if first:
		Elites.spawn(w, K.STANDARD_BEARER, at, Elites.Source.DEV)
	w.add_dummy(Vector2(4, -.57), .35, 1000)
	if not first:
		Elites.spawn(w, K.STANDARD_BEARER, at, Elites.Source.DEV)
	var i := 1 if first else 2
	var a := w.actors
	a.state[i] = EnemyAi.State.ACTIVE
	a.state_t[i] = 0
	a.windup[i] = 0
	a.pick[i] = EliteAi.Attack.ABILITY
	a.facing[i] = 2048
	a.lock_x[i] = at.x
	a.lock_y[i] = at.y
	a.lock_len[i] = 4
	a.invuln[i] = 0
	CombatLab.idle(w, 1)  # Build the same body grid an active blast reads.
	assert_true(ElitePatterns.planted(a, i))
	assert_true(ElitePatterns.guarded(w, 3 - i))
	return w


func test_a_bomb_that_shatters_the_standard_hits_both_orders_the_same() -> void:
	for first in [true, false]:
		var w := _target_pair(first)
		var a := w.actors
		var i := 1 if first else 2
		var root := w.take_root()
		var at := Vector2(4, 0)
		var spec := AttackSpec.new()
		spec.form = AttackSpec.Form.LOB
		Attacks.land_lob(w, spec, at, 1.8, 20, root, 0, 100, &"")
		assert_false(ElitePatterns.planted(a, i))
		assert_eq(a.hp[i], a.max_hp[i] - 16, "4 guard, 16 through")
		assert_eq(a.hp[3 - i], 988, "the same blast still meets guard")
		Attacks.land_lob(w, spec, at, 1.8, 20, w.take_root(), 0, 100, &"")
		assert_eq(a.hp[3 - i], 968, "next root already has full damage")


func test_a_real_void_pulse_preserves_guard_for_that_pulse_in_either_order() -> void:
	for first in [true, false]:
		var w := _target_pair(first)
		var a := w.actors
		var i := 1 if first else 2
		W.run(w, 1, 0, W.S)
		assert_eq(w.projectiles.size(), 1)
		w.projectiles.pos_x[0] = 4
		w.projectiles.pos_y[0] = 0
		VoidShots._aura(w, 0, VoidShots.hit_index(w.mx))
		assert_false(ElitePatterns.planted(a, i))
		assert_eq(a.hp[3 - i], 988)
		var next := w.take_root()
		var id := a.ids[0]
		assert_eq(
			Damage.hit(w, 3 - i, 20, id, id, next, SimEvent.TAG_AREA, Vector2(4, 0), a.pos(3 - i)),
			20
		)


func test_guard_does_not_transfer_to_another_impact_or_a_later_tick() -> void:
	var w := _target_pair(true)
	var a := w.actors
	var root := w.take_root()
	var id := a.ids[0]
	var hit := Vector2(4, 0)
	var other := Vector2(4, .2)
	assert_eq(Damage.hit(w, 1, 4, id, id, root, SimEvent.TAG_AREA, hit, a.pos(1)), 0)
	assert_eq(Damage.hit(w, 2, 20, id, id, root, SimEvent.TAG_AREA, other, a.pos(2)), 20)
	assert_eq(Damage.hit(w, 2, 20, id, id, root, SimEvent.TAG_AREA, hit, a.pos(2), &"splash"), 20)
	assert_eq(Damage.hit(w, 2, 20, id, id, root, 0, hit, a.pos(2)), 20)
	assert_eq(Damage.hit(w, 2, 20, id, id, root, SimEvent.TAG_AREA, hit, a.pos(2)), 12)
	CombatLab.idle(w, 1)
	assert_eq(Damage.hit(w, 2, 20, id, id, root, SimEvent.TAG_AREA, hit, a.pos(2)), 20)
