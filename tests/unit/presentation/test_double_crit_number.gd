extends GutTest
## v0.10.5 W3-P10a (owner W7, G1 A2): a double crit's damage number is the crit number, 25 % bigger, in ice-white
## #CFE4FF with a thin ink #0E131C edge; a plain crit keeps its look. Read from the DAMAGE event's TAG_DOUBLE_CRIT.

const W := preload("res://tests/support/mx4_world.gd")


func _numbers() -> DamageNumbers:
	var n := DamageNumbers.new()
	add_child_autofree(n)
	n.set_process(false)
	return n


func _damage(w: World, target: int, amount: int, tags: int) -> void:
	var e := w.emit_event(
		SimEvent.Kind.DAMAGE, w.actors.ids[0], w.actors.ids[0], target, Vector2(1, 0)
	)
	e.amount = amount
	e.tags = tags


func test_a_double_crit_number_is_bigger_ice_white_with_a_thin_ink_edge() -> void:
	assert_eq(DamageNumbers.DOUBLE_CRIT_SIZE, roundi(DamageNumbers.CRIT_SIZE * 1.25))
	var w := W.world(&"gun", [], [[Vector2(1, 0), 500]])
	var target := w.actors.ids[1]
	_damage(w, target, 40, SimEvent.TAG_CRIT)
	_damage(w, target, 100, SimEvent.TAG_CRIT | SimEvent.TAG_DOUBLE_CRIT)
	var n := _numbers()
	n.sync(WorldReader.new(w))
	var shown := n.shown()
	assert_eq(shown.size(), 2)
	assert_eq(shown[0], ["40", true, DamageNumbers.CRIT_SIZE], "a crit keeps its look")
	assert_eq(shown[1], ["100", true, DamageNumbers.DOUBLE_CRIT_SIZE])
	var crit: Label3D = n.label_at(0)[0]
	var double: Label3D = n.label_at(1)[0]
	assert_eq(crit.modulate, DamageNumbers.CRIT_COLOR)
	assert_eq(crit.outline_size, DamageNumbers.EDGE_SIZE)
	assert_eq(double.modulate, Color("#CFE4FF"))
	assert_eq(double.outline_modulate, Color("#0E131C"))
	assert_lt(double.outline_size, crit.outline_size, "a thin edge")


func test_batched_digits_follow_the_label_pool_through_reuse_and_expiry() -> void:
	var n := _numbers()
	n.prepare()
	assert_not_null(n._batch)
	if n._batch == null:
		return
	var reference := _numbers()
	for i in DamageNumbers.POOL + 3:
		for view in [n, reference]:
			view.show_number(Vector2(i, 0), i + 1, i % 2 == 0)
	for view in [n, reference]:
		view._process(0.1)
	assert_eq(n.shown(), reference.shown())
	assert_eq(n.get_child_count(), 1, "two passes share a single batch")
	assert_eq(n._batch.instances.visible_instance_count, 40, "4 through 43")
	for k in DamageNumbers.POOL:
		assert_eq(n.label_at(k)[0].position, reference.label_at(k)[0].position)
		assert_eq(n.label_at(k)[0].modulate, reference.label_at(k)[0].modulate)
	n._process(1.0)
	assert_eq(n.showing(), 0)
	assert_false(n.is_processing())
	assert_eq(n._batch.instances.visible_instance_count, 0)
	n.show_number(
		Vector2.ZERO,
		105047031,
		true,
		DamageNumbers.DOUBLE_CRIT_COLOR,
		DamageNumbers.DOUBLE_CRIT_SIZE,
		true
	)
	n._process(0.1)
	assert_eq(n._batch.instances.visible_instance_count, 3)
	assert_true(n.is_processing())
	n.show_number(Vector2.ZERO, -3, false, Color.WHITE, 44)
	n._process(0.1)
	assert_eq(n.shown()[1], ["-3", false, 44])
	assert_eq(n._batch.instances.visible_instance_count, 3)
