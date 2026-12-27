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


func test_close_numbers_leave_space_for_the_hero_in_each_camera_direction() -> void:
	var head := Vector3(3.0, 1.35, -1.7)
	for yaw in [0.0, PI * 0.25, PI, -PI * 0.5]:
		var axes := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.67)
		var origin := head - axes.z * 1.8
		var shifted := DamageNumbers.clear_head(origin, head, axes, 69, 2, true)
		assert_gt(axes.y.dot(shifted - head), 0.60, "space for the pop")
		assert_almost_eq(axes.x.dot(shifted - head), 0.0, 0.0001)
		assert_almost_eq(axes.z.dot(shifted - head), -1.8, 0.0001)
		for offset in [axes.x * 2.0, axes.y, -axes.y]:
			var distant: Vector3 = origin + offset
			assert_eq(DamageNumbers.clear_head(distant, head, axes, 86, 4, true), distant)
		var near := origin + axes.x * 0.7
		assert_eq(DamageNumbers.clear_head(near, head, axes, 37, 1, false), near)
		var big := DamageNumbers.clear_head(near, head, axes, 86, 4, true)
		assert_gt(axes.y.dot(big - head), 0.65, "a wide crit still overlaps")


func test_a_walking_hero_can_pass_under_a_thrown_crit_without_dragging_it() -> void:
	var axes := Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.RIGHT, -0.65)
	var d := axes.x * 0.118 - axes.y * 0.22
	assert_lt(DamageNumbers.face_visibility(d, axes, 0.345, 2), 0.15)
	assert_eq(DamageNumbers.face_visibility(d + axes.x, axes, 0.345, 2), 1.0)
	assert_eq(DamageNumbers.face_visibility(d - axes.y, axes, 0.345, 2), 1.0)
	var edge := DamageNumbers.face_visibility(axes.x * 0.56, axes, 0.345, 2)
	assert_gt(edge, 0.10)
	assert_lt(edge, 1.0)
	for px in [37, 69, 86]:
		var crit: bool = px > 37
		var start := DamageNumbers.clear_head(Vector3.ZERO, Vector3.ZERO, axes, px, 2, crit)
		var h: float = px * 0.005 * (1.6 if crit else 1.0)
		assert_eq(DamageNumbers.face_visibility(start, axes, h, 2), 1.0, "starts at full opacity")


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
