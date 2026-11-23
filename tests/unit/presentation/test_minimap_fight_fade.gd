extends GutTest
## The corner map's fight fade: what counts as a fight (a live enemy in the hero's room, or the hero's room sealed),
## and how the map moves to FIGHT_ALPHA (smoothly, or at once under reduced motion).


func _world(run_seed: int) -> World:
	var w := RunLab.new(SharedContent.repo(), run_seed, &"blade").floor_world()
	w.actors.invuln[0] = 1000000
	return w


## A plain enemy kind the run has.
func _kind(w: World) -> int:
	for kind in 64:
		if w.enemy_table(kind) != null and w.enemy_table(kind).elite == null:
			return kind
	return -1


func _clear_enemies(w: World) -> void:
	for i in range(1, w.actors.size()):
		w.actors.dead[i] = 1


func after_each() -> void:
	ViewPrefs.reduced_motion = false


func test_a_live_enemy_in_the_heros_room_is_a_fight_and_a_dead_or_distant_one_is_not() -> void:
	var w := _world(310)
	var reader := WorldReader.new(w)
	_clear_enemies(w)
	assert_false(Minimap.fight_on(reader), "calm with nobody alive")
	var hero_room := reader.floor_room_of(reader.player_pos())
	var near := reader.player_pos() + Vector2(1.5, 0.0)
	assert_eq(reader.floor_room_of(near), hero_room, "the spot is in the hero's room")
	var id := w.add_enemy(_kind(w), near)
	assert_true(Minimap.fight_on(reader), "a live enemy in the room")
	w.actors.dead[w.actors.index_of(id)] = 1
	assert_false(Minimap.fight_on(reader), "dead")
	var far := Vector2.ZERO
	for r in reader.floor_room_count():
		if r != hero_room:
			far = reader.floor_room(r).get_center()
			break
	w.add_enemy(_kind(w), far)
	assert_false(Minimap.fight_on(reader), "an enemy in another room is not a fight")


func test_the_map_fades_to_the_fight_alpha_over_the_fade_time() -> void:
	var m := Minimap.new()
	add_child_autofree(m)
	m._fight = true
	m._fade(MinimapStyle.FIGHT_FADE_S * 0.5)
	assert_lt(m.corner_alpha(), 1.0, "on its way down")
	assert_gt(m.corner_alpha(), MinimapStyle.FIGHT_ALPHA, "not there yet")
	m._fade(MinimapStyle.FIGHT_FADE_S)
	assert_almost_eq(m.corner_alpha(), MinimapStyle.FIGHT_ALPHA, 0.001, "settled at 40 %")
	m._fight = false
	m._fade(MinimapStyle.FIGHT_FADE_S * 2.0)
	assert_almost_eq(m.corner_alpha(), 1.0, 0.001, "back to full when the fight ends")


func test_reduced_motion_switches_at_once() -> void:
	ViewPrefs.reduced_motion = true
	var m := Minimap.new()
	add_child_autofree(m)
	m._fight = true
	m._fade(0.001)
	assert_almost_eq(m.corner_alpha(), MinimapStyle.FIGHT_ALPHA, 0.0001, "no easing")
	m._fight = false
	m._fade(0.001)
	assert_almost_eq(m.corner_alpha(), 1.0, 0.0001)


func test_the_corner_map_is_380_px_at_4_5_px_per_metre() -> void:
	assert_eq(MinimapStyle.CORNER_SIZE, Vector2(380, 380))
	assert_eq(MinimapStyle.CORNER_PX_PER_M, 4.5)
	assert_almost_eq(MinimapStyle.ROOM_EDGE.a, 0.45, 0.001, "room outlines at about 0.45")
	assert_gt(MinimapStyle.CURRENT_EDGE.a, MinimapStyle.ROOM_EDGE.a, "the current room is brighter")
