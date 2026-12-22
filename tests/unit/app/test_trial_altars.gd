extends GutTest

const Altars := preload("res://src/app/the_trials/arena/relic_altars.gd")
const HERE := Vector2(26.0, -13.0)
const IDS: Array[StringName] = [&"thorn_guard", &"pilgrims_thread", &"storm_quill"]
var _reduced := false
var _density := ""


func before_each() -> void:
	_reduced = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density


func after_each() -> void:
	ViewPrefs.reduced_motion = _reduced
	ViewPrefs.effects_density = _density


func _setup() -> Altars:
	var scene := Altars.new()
	add_child_autofree(scene)
	scene.setup(HERE)
	return scene


func _points() -> PackedVector2Array:
	var up := Vector2(-1, 1).normalized() * 4.2
	var right := Vector2(1, 1).normalized() * 4.65
	return PackedVector2Array([HERE + up - right, HERE + up, HERE + up + right])


func test_anchors_are_absolute_and_empty_offers_stop_the_display() -> void:
	var scene := _setup()
	assert_false(scene.visible)
	assert_false(scene.is_processing())
	var points := _points()
	scene.sync(points, IDS, 1)
	assert_true(scene.is_processing())
	assert_true(scene.visible)
	for i in IDS.size():
		var a := scene.get_child(i) as Node3D
		assert_true(a.visible)
		assert_true(a.global_position.is_equal_approx(SimPlane.to_3d(points[i])))
		var item := a.get_node("Relic") as MeshInstance3D
		var m := item.material_override as ShaderMaterial
		assert_eq(m.get_shader_parameter("hue"), Altars.tint(IDS[i]))
		assert_eq(m.get_shader_parameter("focus"), 1.0 if i == 1 else 0.0)
	scene.sync(PackedVector2Array([points[1]]), [&"choir_bell"], -1)
	assert_false(scene.get_child(1).visible)
	assert_false(scene.get_child(2).visible)
	scene.sync(PackedVector2Array(), [], -1)
	assert_false(scene.visible)
	assert_false(scene.is_processing())


func test_every_relic_has_a_solid_silhouette_and_repeated_visits_reuse_it() -> void:
	var scene := _setup()
	var points := _points()
	var count := scene.find_children("*", "", true, false).size()
	var mesh_for := {}
	for pass_index in 2:
		for id: StringName in Altars.COLORS:
			scene.sync(points, [id], 0)
			var body := scene.get_node("Altar0/Relic") as MeshInstance3D
			assert_gt(body.mesh.get_aabb().size.z, 0.16, "%s has depth" % id)
			assert_gt(body.mesh.get_aabb().size.y, 1.0, "%s is visible from the camera" % id)
			if pass_index == 0:
				assert_false(mesh_for.values().has(body.mesh))
				mesh_for[id] = body.mesh
			else:
				assert_same(body.mesh, mesh_for[id])
	assert_eq(mesh_for.size(), 12)
	assert_eq(scene.find_children("*", "", true, false).size(), count)


func test_reduced_motion_highlights_the_choice_without_rotating_or_bobbing() -> void:
	ViewPrefs.reduced_motion = true
	ViewPrefs.effects_density = "low"
	var scene := _setup()
	scene.sync(_points(), IDS, -1)
	var body := scene.get_node("Altar0/Relic") as MeshInstance3D
	var pose := body.transform
	var halo := scene.get_node("Altar0/Aura") as MeshInstance3D
	var mat := halo.material_override as ShaderMaterial
	assert_false(mat.get_shader_parameter("motes"))
	scene.sync(_points(), IDS, 0)
	scene._process(0.1)
	assert_eq(mat.get_shader_parameter("focus"), 1.0)
	assert_eq(mat.get_shader_parameter("time"), 0.0)
	assert_eq(body.transform, pose)
