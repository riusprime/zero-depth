extends GutTest

const Detail := preload("res://src/presentation/world_view/region_details.gd")
const Scenery := preload("res://src/presentation/world_view/region_scenery.gd")


func test_all_story_meshes_fit_the_rear_ledge() -> void:
	for key in [
		&"ruins",
		&"night_rocks",
		&"belfry",
		&"hanging_market",
		&"red_canyon",
		&"starfall",
		&"wispwood",
		&"frozen_shore",
		&"outpost"
	]:
		for variant in 2:
			var mesh := Detail.new(variant).make(key, variant)
			assert_eq(mesh.get_surface_count(), 1)
			var box := mesh.get_aabb()
			assert_true(box.is_finite(), String(key))
			assert_lt(box.end.z, 1.5, String(key))
			assert_gt(box.position.z, -1.34, String(key))
			assert_lt(box.size.x, 4.65, String(key))
			assert_gt(box.size.y, 2., String(key))


func test_landmarks_require_a_clear_wall() -> void:
	var decor := Scenery.new()
	autofree(decor)
	decor._biome = &"ruins"
	var room := Rect2(0, 0, 10, 10)
	decor._rooms = [room]
	decor._support.append(Rect2(0, 10, 10, 1))
	decor._reserved.append(Rect2(0, 9, 10, 3))
	decor._story(0, room)
	assert_eq(decor._stories, 0)
	decor._reserved.clear()
	decor._story(0, room)
	assert_eq(decor._stories, 0, "No gate, no sentinel")
	decor._doors = [Rect2(0, 10, 2, 1)]
	decor._story(0, room)
	assert_eq(decor._stories, 1)
	var ledge := decor.find_child("Ruins", true, false) as MeshInstance3D
	assert_gt(ledge.position.y, ProceduralWall.MAX_H)
	assert_true(ledge.has_node("OathSentinel"))


func test_ledge_uses_wall_texture_channels() -> void:
	var mesh := ProceduralWall.ledge(Vector2(4., 4.5), 1.44)
	assert_eq(mesh.get_surface_count(), 1)
	var arrays := mesh.surface_get_arrays(0)
	var top := 0
	var sides := 0
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var n: Vector3 = arrays[Mesh.ARRAY_NORMAL][i]
		var col: Color = arrays[Mesh.ARRAY_COLOR][i]
		if n.y > .6:
			top += 1
			assert_eq(col.a, 1.)
		elif col.a == 0.:
			sides += 1
	assert_gt(top, 0)
	assert_eq(sides + top, arrays[Mesh.ARRAY_VERTEX].size())


func test_trader_keeps_existing_stall_and_wall_binding() -> void:
	var pieces := [{"piece": &"spice_stall", "wall": 9, "xform": Transform3D.IDENTITY}]
	var displayed := Scenery.market_variant(pieces)
	assert_eq(displayed[0]["piece"], &"silk_trader")
	assert_eq(displayed[0]["wall"], 9)
	assert_eq(displayed[0]["xform"], Transform3D.IDENTITY)
	assert_eq(pieces[0]["piece"], &"spice_stall")
	assert_true(Scenery.market_variant([]).is_empty())


func test_tripo_landmarks_fit_their_plinth() -> void:
	for id in [&"oath_sentinel", &"silk_trader", &"sun_bell"]:
		var art := KitModels.get_piece(id)
		assert_false(art.is_empty(), String(id))
		if art.is_empty():
			continue
		var size: Vector3 = art["size"]
		assert_lt(size.x, 4.08)
		assert_lt(size.z, 2.18)
		assert_gt(size.y, 2.5)
		assert_not_null(art["material"])


func test_merged_critical_survives_and_respects_low_density() -> void:
	var fx := ImpactFx.new()
	var layer := VfxLayer.new()
	add_child_autofree(layer)
	for crit in [false, true]:
		fx.add(
			Vector3.ZERO,
			Vector3.RIGHT,
			Vector3.RIGHT,
			Color.WHITE,
			0,
			1.,
			ImpactFx.OTHER,
			&"",
			crit
		)
	assert_eq(fx.live(), 1)
	layer.begin(3.)
	fx.draw(layer)
	assert_eq(layer.used(&"prism"), 1)
	layer.density = .25
	layer.begin(5.)
	fx.draw(layer)
	assert_eq(layer.used(&"prism"), 0)
	layer.begin(15.)
	fx.draw(layer)
	assert_eq(fx.live(), 0)
