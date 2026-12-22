extends GutTest
## Regressions covered here also have live camera captures in the Art Direction Hall.

const Shore := preload("res://src/presentation/world_view/shore_banks.gd")
const Regional := preload("res://src/presentation/world_view/regional_stage.gd")
const Portrait := preload("res://src/presentation/world_view/heroes/portrait.gd")
const Title := preload("res://src/presentation/menus/title_art.gd")


func test_the_title_responds_to_focus_and_freezes_at_rest_without_hiding_the_art() -> void:
	var logo: TextureRect = add_child_autofree(TextureRect.new())
	logo.size = Vector2(220, 100)
	logo.position = Vector2(64, 130)
	var art: Title = add_child_autofree(Title.new(load("res://assets/ui/menu/backdrop.png"), logo))
	art.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var mat := art.material as ShaderMaterial
	var prev := ViewPrefs.reduced_motion
	ViewPrefs.reduced_motion = false
	art.size = Vector2(1280, 720)
	art.light_focus()
	art.advance(0.1)
	assert_gt(float(mat.get_shader_parameter("phase")), 0.0)
	assert_gt(float(mat.get_shader_parameter("blade_focus")), 0.0)
	assert_eq(art.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_true(art.get_node("Sparks").visible)
	ViewPrefs.reduced_motion = true
	art.advance(2.0)
	art.light_focus()
	art.advance(2.0)
	assert_eq(float(mat.get_shader_parameter("phase")), 0.0)
	assert_eq(float(mat.get_shader_parameter("blade_focus")), 0.0)
	assert_false(art.get_node("Sparks").visible)
	assert_true(art.visible)
	for shape: Vector2 in [Vector2(960, 540), Vector2(1800, 756), Vector2(1024, 768)]:
		art.size = shape
		art.advance(0.5)
		assert_eq(mat.get_shader_parameter("canvas_size"), shape)
		assert_eq(
			mat.get_shader_parameter("crest"),
			logo.get_global_rect().get_center() - art.global_position
		)
	ViewPrefs.reduced_motion = prev


func test_only_the_shore_uses_ice_and_keeps_the_snow_texture() -> void:
	var path := String(Regional.GROUND_TEXTURES[&"frozen_shore"])
	var ice := Regional.paving(&"frozen_shore", path, Color.WHITE, 8.0)
	assert_eq(ice.get_shader_parameter("region"), -1)
	assert_eq(ice.get_shader_parameter("ground_texture"), load(path))
	var common := Regional.paving(&"ruins", Regional.GROUND_TEXTURES[&""], Color.WHITE, 8.0)
	assert_ne(common.get_shader_parameter("region"), -1)


func test_banks_are_deterministic_low_and_keep_secret_rooms_separate() -> void:
	var walls := [
		[Vector2(2, 3), Vector2(4, 0.7), 0.0, 0],
		[Vector2(11, 3), Vector2(0.87, 2), 0.56, 1],
	]
	var hidden := {1: 7}
	var groups := Shore.new().bake(walls, [], hidden)
	var repeat := Shore.new().bake(walls, [], hidden)
	assert_eq(groups.size(), 2)
	var rooms := []
	var highest := 0.0
	for key: Vector3i in groups:
		rooms.append(key.y)
		var points: PackedVector3Array = groups[key][0]
		assert_eq(points, repeat[key][0])
		assert_gt(points.size(), 24)
		assert_eq(points.size() % 3, 0)
		assert_eq(points.size(), groups[key][1].size())
		assert_eq(points.size(), groups[key][2].size())
		for v in points:
			highest = maxf(highest, v.y)
	assert_has(rooms, -1)
	assert_has(rooms, 7)
	assert_gt(highest, 0.13)
	assert_lt(highest, StageDresser.DECOR_MAX_HEIGHT)


func test_crushed_car_preserves_the_original_aspect_and_paint_on_the_real_material() -> void:
	var car := KitModels.get_piece(&"car_wreck")
	var dimensions: Vector3 = car["size"]
	assert_almost_eq(dimensions, Vector3(4.586, 1.4, 1.956), Vector3.ONE * 0.003)
	var mesh: ArrayMesh = car.mesh
	assert_eq(mesh.get_surface_count(), 1)
	assert_not_null(car.material.albedo_texture)
	assert_lt(
		mesh.surface_get_array_index_len(0), 12050 * 3, "fewer indices than the original saloon"
	)


func test_orb_glow_enters_the_stage_with_the_final_radial_material() -> void:
	var portrait: Portrait = add_child_autofree(Portrait.new())
	var surfaces: Array[Material] = []
	portrait.child_entered_tree.connect(
		func(part: Node) -> void:
			if part is MeshInstance3D:
				surfaces.append(part.material_override)
	)
	portrait._glow(Vector3.ZERO, 0.301, 0.94)
	assert_eq(surfaces.size(), 1)
	var surface := surfaces.front() as StandardMaterial3D
	assert_same(surface, portrait.get_child(0).material_override)
	assert_true(surface.albedo_texture is GradientTexture2D)
	assert_eq(surface.blend_mode, BaseMaterial3D.BLEND_MODE_ADD)
