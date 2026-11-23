extends GutTest
## BossHealView: the green ring and lift play once when the boss door seals, and never for a floor loaded sealed.


func _fx() -> PackFx:
	return add_child_autofree(PackFx.new())


func _world() -> World:
	return RunLab.new(SharedContent.repo(), 94, &"blade").floor_world()


func test_the_pack_ids_are_registered() -> void:
	var fx := _fx()
	assert_true(fx.has_id(BossHealView.RING_ID))
	assert_true(fx.has_id(BossHealView.LIFT_ID))


func test_it_plays_once_on_the_seal() -> void:
	var w := _world()
	w.actors.invuln[0] = 1000000
	var reader := WorldReader.new(w)
	var v := BossHealView.new()
	v.pack_fx = _fx()
	add_child_autofree(v)
	v.setup(reader)
	v.sync(reader)
	assert_eq(v.played, 0, "nothing before the seal")
	w.actors.set_pos(0, w.floor_layout.boss_door_inside(BossFlow.ENTRY_DEPTH_M + 1.2))
	w.vel = Vector2.ZERO
	CombatLab.idle(w, 3)
	v.sync(reader)
	assert_eq(v.played, 1, "the seal heal shows")
	assert_eq(v.pack_fx.live_count(&"area") + v.pack_fx.live_count(&"status"), 2, "ring and lift")
	v.sync(reader)
	assert_eq(v.played, 1, "once")


func test_a_floor_loaded_sealed_shows_nothing() -> void:
	var w := _world()
	w.actors.invuln[0] = 1000000
	w.actors.set_pos(0, w.floor_layout.boss_door_inside(BossFlow.ENTRY_DEPTH_M + 1.2))
	CombatLab.idle(w, 3)
	var reader := WorldReader.new(w)
	var v := BossHealView.new()
	add_child_autofree(v)
	v.setup(reader)
	v.sync(reader)
	assert_eq(v.played, 0)
