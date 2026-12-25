extends GutTest
## Cooldowns change independently. Keep the plate, text, binding and countdown in the same slot.

var draws := [0, 0, 0, 0]


func _hit(i: int) -> void:
	draws[i] += 1


func test_a_countdown_only_repaints_its_own_foreground() -> void:
	InputDefaults.apply()
	var w := World.new(3, PlayerTable.starting_values())
	var reader := WorldReader.new(w)
	var row := AbilitySquares.new()
	add_child_autofree(row)
	row.set_anchors_preset(Control.PRESET_TOP_LEFT)
	row.size = Vector2(1920, 1080)
	w.dash_cooldown_left = 26
	row.sync(reader)
	await wait_process_frames(3)
	draws.fill(0)
	var dash := row.shown().find(&"dash")
	assert_gt(dash, 0)
	row._plates[0].draw.connect(_hit.bind(0))
	row._faces[0].draw.connect(_hit.bind(1))
	row._plates[dash].draw.connect(_hit.bind(2))
	row._faces[dash].draw.connect(_hit.bind(3))
	var arcs := [0]
	row._sweeps[dash].draw.connect(func() -> void: arcs[0] += 1)
	w.dash_cooldown_left -= 1
	row.sync(reader)
	await wait_process_frames(2)
	assert_eq(arcs[0], 1, "the ring moved while both readouts were 0.4")
	assert_eq(draws, [0, 0, 0, 0])
	w.dash_cooldown_left = 18
	row.sync(reader)
	await wait_process_frames(2)
	assert_eq(arcs[0], 2)
	assert_eq(draws, [0, 0, 0, 1], "the text now reads 0.3")
	w.dash_cooldown_left = 0
	row.sync(reader)
	await wait_process_frames(2)
	assert_eq(draws[2], 1)
	assert_eq(arcs[0], 3, "the sweep is cleared on becoming ready")
	assert_eq(draws[0], 0)
	row.set_bottom_lift(99.0)
	await wait_process_frames(2)
	assert_eq(draws[0], 1)
	assert_eq(draws[1], 1)
	row.size = Vector2(1280, 720)
	await wait_process_frames(2)
	assert_eq(draws[0], 2)
	assert_almost_eq(row.rect_of(&"dash").end.y, 621.0, 0.01)


func test_health_warning_only_tints_the_metal_and_invalidates_the_cached_image() -> void:
	var medal := AstralHudParts.HpMedal.new()
	var still := HudStill.new()
	var parent := Control.new()
	add_child_autofree(parent)
	parent.add_child(medal)
	parent.add_child(still)
	still.add_part(medal)
	await wait_process_frames(4)
	for k in 4:
		still.step()
	assert_true(still.frozen(medal))
	var previous := medal._rings.self_modulate
	medal._rings.draw.connect(_hit.bind(0))
	medal._face.draw.connect(_hit.bind(1))
	medal._outlines.draw.connect(_hit.bind(2))
	draws.fill(0)
	medal.warn = 0.65
	still.step()
	assert_false(still.frozen(medal))
	assert_ne(medal._rings.self_modulate, previous)
	assert_eq(medal._rings.self_modulate, medal._outlines.self_modulate)
	assert_eq(medal._face.self_modulate, Color.WHITE)
	await wait_process_frames(2)
	assert_eq(draws, [0, 0, 0, 0])
	medal.warn = 0.0
	assert_eq(medal._rings.self_modulate, previous)


func test_spell_art_reuses_the_style_without_sharing_between_different_states() -> void:
	var row := SpellSquares.new()
	add_child_autofree(row)
	row.set_anchors_preset(Control.PRESET_TOP_LEFT)
	row.size = Vector2(1920, 1080)
	row.position = Vector2(14, 11)
	row.set_bottom_lift(200)
	assert_eq(row._plate(Color.CYAN), row._plate(Color.CYAN))
	assert_ne(row._plate(Color.CYAN), row._plate(Color(Color.CYAN, 0.45)))
	assert_eq(row._plate(SpellSquares.EMPTY, true).get_border_width(SIDE_LEFT), 1)
	var span := row.drawn_rect()
	assert_eq(span.position, row.rect_of(0).position + row.global_position)
	assert_eq(span.end, row.rect_of(3).end + row.global_position)
	assert_lt(span.get_area(), 8000.0)


func test_spell_masks_cover_the_cooling_angle_and_stay_inside_the_square() -> void:
	var rect := Rect2(1614, 856, 36, 36)
	assert_true(SpellSquares.wedge(rect, 0.0).is_empty())
	var failures := 0
	for k in range(1, 257):
		var share := k / 256.0
		var mask := SpellSquares.wedge(rect, share)
		if mask.size() != 1 or Geometry2D.triangulate_polygon(mask[0]).is_empty():
			failures += 1
			continue
		for point in mask[0]:
			if not rect.grow(0.001).has_point(point):
				failures += 1
		for i in 64:
			var turned := (i + 0.376) / 64.0
			var direction := Vector2.from_angle(turned * TAU - PI / 2.0)
			var radius := 17.7 / maxf(absf(direction.x), absf(direction.y))
			var inside := Geometry2D.is_point_in_polygon(
				rect.get_center() + radius * direction, mask[0]
			)
			if inside != (turned > 1.0 - share):
				failures += 1
	assert_eq(failures, 0)
