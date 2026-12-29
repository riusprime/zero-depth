extends GutTest

const Clearance := preload("res://src/presentation/world_view/heroes/hood_clearance.gd")
const Impacts := preload("res://src/presentation/world_view/attack_forms/impact_powers.gd")


func test_full_crowd_clears_the_hood_in_the_camera_plane_only() -> void:
	var guard := Clearance.new()
	guard.axes = Basis.from_euler(Vector3(-.72, .75, 0))
	guard.center = Vector3(3.1, 1.1, 4.7)
	var half := Vector2(.31, .31)
	var crossing := guard.center + guard.axes.z * 1.1
	assert_eq(guard.shift(crossing, half), Vector3.ZERO)
	assert_eq(guard.number_opacity(crossing, half), 1.0)
	guard.strength = 1.0
	for d in [Vector2.ZERO, Vector2(.3, -.22), Vector2(-.37, .1), Vector2(.24, .38)]:
		var at: Vector3 = crossing + guard.axes.x * d.x + guard.axes.y * d.y
		var change := guard.shift(at, half)
		var destination := at + change
		assert_lt(absf(guard.axes.z.dot(change)), .0001, "same billboard depth")
		assert_gt(destination.distance_to(crossing), .65, "outside the hood")
		assert_lt(guard.shift(destination, half).length(), .0001, "never drifts on repeats")
	var safe := crossing + guard.axes.x * .91
	assert_eq(guard.shift(safe, half), Vector3.ZERO)
	assert_eq(guard.number_opacity(safe, half), 1.0)
	assert_eq(guard.number_opacity(crossing, half), 0.0)
	guard.strength = .33
	assert_almost_eq(guard.number_opacity(crossing, half), .67, .001)


func test_icons_and_counts_move_together_and_reset_to_the_same_anchor_after_a_crowd() -> void:
	var stand: Node3D = add_child_autofree(Node3D.new())
	stand.rotation.y = .79
	var row := StatusBadges.new(stand, 1.3)
	var guard := Clearance.new()
	guard.center = Vector3(0, 1.6, 0)
	guard.strength = 1.0
	row.update({&"burn": 4}, Vector3.RIGHT)
	var entry: Dictionary = row.badges[&"burn"]
	var icon := entry.icon as Sprite3D
	var label := entry.label as Label3D
	var first := icon.global_position
	var gap := label.global_position - first
	row.clear_head(guard)
	var shifted := icon.global_position
	assert_gt(shifted.distance_to(first), .48)
	assert_true((label.global_position - shifted).is_equal_approx(gap))
	for i in 8:
		row.update({&"burn": 4}, Vector3.RIGHT)
		row.clear_head(guard)
	assert_true(shifted.is_equal_approx(icon.global_position))
	assert_eq(row.shown(&"burn"), 4)
	guard.strength = 0.0
	row.clear_head(guard)
	assert_true(icon.global_position.is_equal_approx(first))
	assert_true(label.global_position.is_equal_approx(first + gap))
	row.update({&"burn": 7}, Vector3.RIGHT, true)
	var compact := icon.global_position
	guard.strength = 1.0
	row.clear_head(guard)
	assert_gt(compact.distance_to(icon.global_position), .48)
	assert_false(label.visible)
	guard.center += Vector3.RIGHT * 2.0
	row.clear_head(guard)
	assert_true(icon.global_position.is_equal_approx(compact))
	assert_eq(row.shown(&"burn"), 7)


class Canvas:
	extends AttackFormCanvas
	var impacts := Impacts.new()
	var stamps: Array[Dictionary] = []

	func _draw_build_attacks(_now: float) -> void:
		impacts.draw(self, stamps, 72)

	func mount_at(index: int) -> Vector3:
		return (get_node("Impact_stamp") as AttackFormPool).instance_transform(index).origin


func test_matching_enemy_seals_shift_locally_without_touching_the_hit_or_link_geometry() -> void:
	var host: Canvas = add_child_autofree(Canvas.new())
	for pos in [Vector2(.6, 0), Vector2(-3, 0)]:
		host.stamps.append(
			{
				"id": &"passing_sentence",
				"phase": &"seal",
				"age": 17,
				"duration": 120,
				"pos": pos,
				"index": host.stamps.size(),
				"radius": .33,
				"uid": 12
			}
		)
	host.stamps.append(
		{
			"id": &"passing_sentence",
			"phase": &"share",
			"age": 5,
			"duration": 16,
			"pos": Vector2.ZERO,
			"start": Vector2(.6, 0),
			"end": Vector2(-3, 0),
			"radius": .33,
			"index": 0,
			"uid": 14
		}
	)
	var stamps := host.stamps.duplicate(true)
	host.draw_at(5)
	var near := host.mount_at(0)
	var other := host.mount_at(1)
	var link := host.get_node("Impact_bond") as AttackFormPool
	var before := link.instance_transform(0)
	var guard := Clearance.new()
	host.impacts.labels = guard
	guard.center = near
	guard.strength = 1.0
	host.draw_at(5)
	assert_gt(host.mount_at(0).distance_to(near), .5)
	assert_eq(host.mount_at(1), other)
	assert_eq(link.instance_transform(0), before)
	assert_eq(host.stamps, stamps)
	guard.strength = 0.0
	host.draw_at(5)
	assert_eq(host.mount_at(0), near)
