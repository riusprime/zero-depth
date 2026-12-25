extends GutTest

const Crests := preload("res://src/presentation/world_view/attack_forms/spell_crests.gd")
const Fragments := preload("res://src/presentation/world_view/attack_forms/astral_fragments.gd")


func test_cover_and_live_spells_share_only_the_shape() -> void:
	var samples: Array[MultiMesh] = []
	Crests.prepare_samples(samples)
	assert_eq(samples.size(), Crests.BATCH_NAMES.size())
	var live := Crests.new()
	add_child_autofree(live)
	live._capacity = 4
	for form: Crests.Facets.Form in Crests.Facets.Form.values():
		var sample := samples[form]
		live._add(form, Transform3D.IDENTITY, Color.WHITE)
		var cast: MultiMesh = live._batches[form]
		assert_eq(sample.mesh, cast.mesh)
		assert_ne(sample, cast)
		assert_true(sample.use_custom_data and cast.use_custom_data)
		assert_eq(sample.instance_count, 1)
		assert_eq(cast.instance_count, 4)
		assert_eq(live.count(form), 1)


func test_fragment_draws_use_private_uniforms_and_batches() -> void:
	var samples: Array = []
	Fragments.prepare_samples(samples)
	var live := Fragments.new()
	add_child_autofree(live)
	assert_eq(samples.size(), live._meshes.size())
	for i in samples.size():
		var sample: MultiMesh = samples[i][0]
		var material: ShaderMaterial = samples[i][1]
		var cast: MultiMesh = live._meshes[i]
		assert_ne(sample, cast)
		assert_eq(sample.mesh, cast.mesh)
		assert_true(sample.use_custom_data and sample.use_colors)
		assert_eq(cast.visible_instance_count, 0)
		assert_ne(material, live._materials[i])
		assert_eq(material.shader, live._materials[i].shader)
		assert_eq(material.get_shader_parameter(&"form"), i)
		assert_eq(material.render_priority, live._materials[i].render_priority)


func test_a_frozen_dash_pose_survives_the_next_cloth_update() -> void:
	var cloth := ClothMesh.new()
	assert_eq(cloth.snapshot().get_surface_count(), 0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	cloth.redraw(arrays)
	var frozen := cloth.snapshot()
	assert_ne(frozen, cloth)
	assert_eq(frozen.get_surface_count(), 1)
	assert_eq(frozen.get_aabb(), cloth.get_aabb())
	cloth.redraw([])
	assert_eq(cloth.get_surface_count(), 0)
	assert_eq(frozen.get_surface_count(), 1)
	assert_eq(cloth.snapshot().get_surface_count(), 0)
