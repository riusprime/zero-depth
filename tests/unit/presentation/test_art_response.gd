extends GutTest

const Roof := preload("res://src/presentation/world_view/roof_light.gd")
const Foliage := preload("res://src/presentation/world_view/stage_foliage.gd")
const Trim := preload("res://src/presentation/world_view/region_details.gd")
const Tailor := preload("res://src/presentation/world_view/summoner_avatar.gd")

var _active := 0
var _calm := false
var _density := ""


func before_each() -> void:
	_active = ArtLayers.active
	_calm = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density
	ViewPrefs.effects_density = "high"
	ViewPrefs.reduced_motion = false


func after_each() -> void:
	ArtLayers.active = _active
	ViewPrefs.reduced_motion = _calm
	ViewPrefs.effects_density = _density


func test_roof_openings_are_pinned_to_their_baked_world_locations() -> void:
	for moon: bool in [true, false]:
		var data := Roof.surface(Rect2(-32, -32, 64, 64), moon)
		var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		assert_gt(verts.size(), 0)
		for j in range(0, verts.size(), 6):
			var at := (verts[j] + verts[j + 1]) * 0.5
			var foot := Vector2(at.x - 0.08 * at.z, at.z).posmod(32.0)
			var near := INF
			for r: Vector4 in Roof.MOON if moon else Roof.OPENINGS:
				near = minf(near, foot.distance_to(Vector2(r.x, r.y)))
			assert_lt(near, 0.0001)
		assert_eq(data[Mesh.ARRAY_COLOR].size(), verts.size())
		assert_eq(data[Mesh.ARRAY_TEX_UV].size(), verts.size())
		assert_true(Roof.surface(Rect2(1, 1, 1, 1), moon).is_empty())


func test_one_shaft_mesh_per_room_and_no_hidden_room_or_low_quality_leak() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var rooms := [Rect2(-32, -32, 64, 64), Rect2(64, 64, 64, 64)]
	var roof := Roof.new()
	var q := ViewBuildQueue.new()
	q.add("roof", roof.queue.bind(holder, q, &"ruins", rooms, PackedInt32Array([1])))
	q.run_all()
	assert_eq(holder.get_child_count(), 1)
	var piece := holder.get_child(0) as MeshInstance3D
	var mat := piece.material_override as ShaderMaterial
	assert_eq(piece.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(mat.get_shader_parameter("wind"), 1.0)
	roof.sync(true)
	assert_eq(mat.get_shader_parameter("wind"), 0.0)
	var disabled := Roof.new()
	var low := ViewBuildQueue.new()
	ViewPrefs.effects_density = "low"
	low.add("roof", disabled.queue.bind(holder, low, &"night_rocks", rooms, PackedInt32Array()))
	low.run_all()
	assert_eq(holder.get_child_count(), 1)


func test_foliage_obeys_culling_and_live_motion_prefs_without_editing_originals() -> void:
	var plant := Foliage.new()
	var source: StandardMaterial3D = KitModels.get_piece(&"grass_tuft").material
	var before := source.vertex_color_use_as_albedo
	var moving := plant.finish(&"grass_tuft", source, true) as ShaderMaterial
	assert_not_null(moving)
	if moving == null:
		return
	assert_same(moving.get_shader_parameter("paint"), source.albedo_texture)
	assert_true(moving.shader.code.contains("cull_disabled"))
	assert_eq(moving.get_shader_parameter("wind"), 1.0)
	ViewPrefs.reduced_motion = true
	plant.sync()
	assert_eq(moving.get_shader_parameter("wind"), 0.0)
	ViewPrefs.effects_density = "low"
	assert_true(plant.finish(&"grass_tuft", source, true) is StandardMaterial3D)
	assert_eq(before, source.vertex_color_use_as_albedo)
	ArtLayers.active = 0
	assert_same(plant.finish(&"grass_tuft", source, false), source)


func test_new_trim_uses_one_mesh_with_the_original_wind_channels() -> void:
	for id: StringName in [&"canopy", &"tapestry", &"root", &"bracket", &"bloom", &"ivy"]:
		var trim := Trim.new(2).make(id, 2)
		assert_eq(trim.get_surface_count(), 1, id)
		var arrays := trim.surface_get_arrays(0)
		assert_eq(arrays[Mesh.ARRAY_VERTEX].size(), arrays[Mesh.ARRAY_TEX_UV2].size(), id)
		assert_gt(trim.get_aabb().size.length(), 0.1, id)


func test_priority_edges_keep_the_base_material_and_existing_hit_channel() -> void:
	var tex := ProjectileMeshes.noise()
	var base := EnemyLooks.body(Color.WHITE, tex, Color.BLACK, 0.0)
	var high := EnemyLooks.elite_plate(base)
	assert_not_same(base, high)
	assert_same(high, EnemyLooks.elite_plate(base))
	assert_same(high.get_shader_parameter("texture_albedo"), tex)
	assert_true(EnemyLooks.is_body(high))
	assert_false(base.shader.code.contains("bevel"))
	assert_true(high.shader.code.contains("1.0-zd_hit.a"))
	for enabled: bool in [true, false]:
		ArtLayers.active = ArtLayers.ALL if enabled else 0
		var hero := Tailor.new()
		hero.setup()
		add_child_autofree(hero)
		hero.set_process(false)
		assert_eq(hero._hood_mat.rim_enabled, enabled)
		assert_eq((hero.cloak.material_override as StandardMaterial3D).rim_enabled, enabled)
		assert_eq(hero._hood_mat.emission, Color.BLACK)
		var boss := BossBodyGlow.overlay(Color.BLUE)
		assert_eq(boss.get_shader_parameter("rim"), 0.0)
		assert_eq(boss.get_shader_parameter("fill"), 0.0)
		assert_eq(boss.get_shader_parameter("skylight"), 0.17 if enabled else 0.0)
		var trail := HeroPulseViews.trail_material(Color.PURPLE)
		assert_eq(trail.get_shader_parameter("bright_spine"), enabled)
