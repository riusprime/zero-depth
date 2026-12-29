extends GutTest
## The Fold stays below solid ground except for cover already in collision.
const Fold := preload("res://src/presentation/world_view/fold_backdrop.gd")
const WALL := [Vector2(7.5, 6), Vector2(1.25, 0.85), PI / 4.0, 1, &"rock_large", -1.0]

var _old_density := ""
var _old_calm := false


func before_each() -> void:
	_old_density = ViewPrefs.effects_density
	_old_calm = ViewPrefs.reduced_motion
	ViewPrefs.effects_density = "high"
	ViewPrefs.reduced_motion = false


func after_each() -> void:
	ViewPrefs.effects_density = _old_density
	ViewPrefs.reduced_motion = _old_calm


func test_cluster_replaces_one_blocker_without_changing_lights_or_gameplay_props() -> void:
	var placements := [
		{"wall": 0, "piece": &"rock_large", "kind": &"cover"},
		{"wall": 0, "piece": &"rock_large", "kind": &"cover"},
		{"wall": 0, "piece": &"fire_barrel", "kind": &"light"},
		{"wall": -1, "piece": &"rock_large", "kind": &"decor"},
	]
	var copy := placements.duplicate(true)
	var surfaces := Fold.cover([WALL], placements, 99)
	assert_eq(placements.size(), 2)
	assert_eq(placements[0].kind, &"light")
	assert_eq(placements[1].kind, &"decor")
	assert_eq(surfaces.size(), 1)
	assert_eq(surfaces[0].size(), 1)
	var v: PackedVector3Array = surfaces[0][0][Mesh.ARRAY_VERTEX]
	var repeat := Fold.cover([WALL], copy, 99)
	assert_eq(v, repeat[0][0][Mesh.ARRAY_VERTEX])
	var mesh := Fold._mesh(surfaces[0][0])
	var high := mesh.get_aabb().end.y
	assert_gt(high, 1.1)
	assert_lte(high, 1.9)
	var center := SimPlane.to_3d(WALL[0])
	var inv := Basis(Vector3.UP, -WALL[2])
	var ext := Vector3.ZERO
	for point in v:
		ext = ext.max((inv * (point - center)).abs())
	assert_lte(ext.x, WALL[1].x + 0.37)
	assert_lte(ext.z, WALL[1].y + 0.37)


func test_fractured_rock_fits_thin_or_rotated_cover_and_keeps_a_recessed_core() -> void:
	var split_count := 0
	var largest := Vector2.ZERO
	for half: Vector2 in [
		Vector2(1.25, 0.85), Vector2(0.38, 2.45), Vector2.ONE * 0.52, Vector2(2.4, 1.55)
	]:
		for i in 12:
			var wall := WALL.duplicate()
			wall[1] = half
			wall[2] = PI * i / 6.0
			var props := [{"wall": 0, "piece": &"rock_large", "kind": &"cover"}]
			var data := Fold.cover([wall], props, i * 31 + 1)
			var points: PackedVector3Array = data[0][0][Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = data[0][0][Mesh.ARRAY_TEX_UV]
			var inv := Basis(Vector3.UP, -wall[2])
			var extent := Vector3.ZERO
			var core := 0.0
			var hover := false
			for j in points.size():
				var p := inv * (points[j] - SimPlane.to_3d(wall[0]))
				extent = extent.max(p.abs())
				core = maxf(core, uv[j].x)
				hover = hover or uv[j].y < -0.5
			largest = largest.max(Vector2(extent.x, extent.z) - half)
			assert_lte(extent.y, 1.91)
			if hover:
				split_count += 1
				assert_gt(core, 2.85)
	assert_lte(largest.x, 0.37)
	assert_lte(largest.y, 0.37)
	assert_gt(split_count, 8)
	assert_lt(split_count, 30)


func test_closed_ledge_city_and_debris_stay_below_walkable_area() -> void:
	var r := Rect2(-12, -9, 24, 18)
	var edge := BiomeEdge.new()
	add_child_autofree(edge)
	assert_true(BiomeEdge.has_style(&"fold"))
	var prepared := {}
	BiomeEdge._layout(&"fold", [r], r, 123, prepared)
	edge._attach(&"fold", Color.INDIGO, {}, prepared)
	assert_not_null(edge.fold)
	assert_not_null(edge.underside)
	assert_lt(edge.underside.get_aabb().end.y, 0.0)
	var groups := {
		"BrokenLedges": "cliffs",
		"InvertedTowers": "citadels",
		"Basalt": "isles",
		"Spires": "spires",
		"Rafts": "rafts",
		"Upwellings": "plumes",
		"FloatingColumns": "drift"
	}
	for id: String in groups:
		var group := edge.get_node(id) as MultiMeshInstance3D
		assert_not_null(group)
		assert_gt(group.multimesh.instance_count, 0)
		var upper := -INF
		# The dummy renderer returns identity for every multi-mesh transform.
		# Test actual worker placements against the built surface instead.
		for xf: Transform3D in prepared.fold[groups[id]]:
			upper = maxf(upper, (xf * group.multimesh.mesh.get_aabb()).end.y)
		assert_lt(upper, 0.0, id)
	assert_lt(Fold.DEPTH + 8.0, -2.0)


func test_motion_can_stop_in_place_and_recovers_after_combat() -> void:
	var r := Rect2(-12, -9, 24, 18)
	var edge := BiomeEdge.new()
	add_child_autofree(edge)
	edge.build(&"fold", [r], r, Color.INDIGO, 413)
	var fold := edge.fold
	var solid := Fold.Stone.material(false)
	var faded := Fold.Stone.material(true)
	fold.set_cover([solid, faded])
	assert_true(fold.fragments.visible)
	fold._update(0.25)
	assert_gt(fold.clock, 0.0)
	var last := fold.clock
	fold.fighting = true
	fold._update(1.0)
	assert_lt(fold.clock - last, 0.85)
	for mat: ShaderMaterial in [solid, faded, fold.rise]:
		assert_eq(mat.get_shader_parameter(&"time_s"), fold.clock)
		assert_eq(mat.get_shader_parameter(&"strength"), fold.strength)
	assert_lt(fold.strength, 1.0)
	fold.fighting = false
	fold._update(1.0)
	assert_eq(fold.strength, 1.0)
	last = fold.clock
	ViewPrefs.reduced_motion = true
	fold._update(1.0)
	assert_eq(last, fold.clock)
	assert_eq(faded.get_shader_parameter(&"time_s"), last)
	assert_false(fold.fragments.visible)
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "low"
	fold._update(1.0)
	assert_false(fold.fragments.visible)
	assert_lt(fold.strength, 1.0)


func test_colored_wall_gems_are_seeded_low_and_clear_of_doors_lights_and_keep_points() -> void:
	var walls := [[Vector2.ZERO, Vector2(26.0, 0.5), 0.0, 0, &"", -1.0]]
	var room := Rect2(-26, 0, 52, 7)
	var door := Rect2(-1, 0, 2, 1)
	var keep := Vector2(7.5, 0.6)
	var lamp := Vector2(-7.5, 0.6)
	var lamps := [{"kind": &"light", "xform": Transform3D(Basis.IDENTITY, SimPlane.to_3d(lamp))}]
	var a := Fold.rims(walls, lamps, [room], [door], [keep], 42)
	var b := Fold.rims(walls, lamps, [room], [door], [keep], 42)
	assert_eq(a.size(), 1)
	var points: PackedVector3Array = a[0][0][Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = a[0][0][Mesh.ARRAY_COLOR]
	assert_eq(points, b[0][0][Mesh.ARRAY_VERTEX])
	var rose := 0
	var high := 0.0
	var clear := INF
	var off_edge := false
	var tall_reach := 0.0
	for i in points.size():
		var p := SimPlane.to_sim(points[i])
		clear = minf(clear, minf(p.distance_to(keep), p.distance_to(lamp)))
		off_edge = off_edge or door.grow(1.0).has_point(p) or not room.has_point(p)
		high = maxf(high, points[i].y)
		if points[i].y > StageDresser.DECOR_MAX_HEIGHT:
			tall_reach = maxf(tall_reach, absf(p.y) - 0.5)
		if colors[i].r > 0.6 and colors[i].b > 0.55:
			rose += 1
	assert_false(off_edge)
	assert_gt(rose, 4)
	assert_gt(high, 0.2)
	assert_lte(high, ShardDressing.LOW_HEIGHT)
	assert_lte(tall_reach, ShardDressing.TALL_HUG)
	assert_gt(clear, 1.0)
	assert_true(Fold.rims(walls, lamps, [room], [room], [], 42).is_empty())


func test_hidden_void_tiles_share_the_animated_paving_and_pause_with_cover() -> void:
	var biome := load("res://data/biomes/void.tres") as BiomeDefinition
	var r := Rect2(-12, -9, 24, 18)
	var stage := StageView.new()
	add_child_autofree(stage)
	stage.prop_style = &"void"
	stage.mood = biome.mood
	stage.palette = biome.palette
	stage._ground_rects = [r]
	var hidden: Array[Rect2] = [Rect2(12, -2, 4, 4)]
	stage._hidden_ground[1] = hidden
	stage._build_room_ground()
	var ground := stage.floor_material
	var secret := stage.get_node("HiddenGround1_0") as MultiMeshInstance3D
	assert_false(secret.visible)
	assert_same(secret.material_override, ground)
	assert_same(ground.shader, preload("res://src/presentation/world_view/fold_floor.gdshader"))
	assert_ne(ground.shader, StageView.District.ground_program(&"starfall"))
	assert_eq(ground.get_shader_parameter(&"region"), -6)
	stage.edge = BiomeEdge.new()
	stage.add_child(stage.edge)
	stage.edge.build(&"fold", [r], r, biome.palette["edge"], 42)
	stage._connect_fold()
	var fold := stage.edge.fold
	fold._update(0.53)
	var saved := fold.clock
	assert_gt(saved, 0.0)
	assert_eq(ground.get_shader_parameter(&"time_s"), saved)
	ViewPrefs.reduced_motion = true
	fold._update(0.42)
	assert_eq(ground.get_shader_parameter(&"time_s"), saved)
	stage.reveal_hidden(1)
	assert_true(secret.visible)
	ViewPrefs.effects_density = "low"
	fold.fighting = true
	fold._update(1.0)
	assert_lt(fold.strength, 0.5)
	assert_eq(ground.get_shader_parameter(&"strength"), fold.strength)
	assert_eq(ground.get_shader_parameter(&"time_s"), saved)
