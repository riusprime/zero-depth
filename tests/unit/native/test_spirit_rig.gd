extends GutTest
## Rebuild each species beside the original hierarchy. Check every attachment
## on every sample, including moving feet, visual hit recoil, and a teleport.
const Spirit := preload("res://src/app/character_trial/menagerie.gd")


func _bone(matrix: PackedVector4Array, i: int) -> Transform3D:
	var x := matrix[3 * i]
	var y := matrix[3 * i + 1]
	var z := matrix[3 * i + 2]
	return Transform3D(
		Basis(Vector3(x.x, y.x, z.x), Vector3(x.y, y.y, z.y), Vector3(x.z, y.z, z.z)),
		Vector3(x.w, y.w, z.w)
	)


func test_all_forms_keep_the_authored_transforms_and_triangle_counts() -> void:
	var writer := ClassDB.instantiate(&"ZdEffects") as Object
	for kind in Spirit.Models.FUR.size():
		var prototype := Spirit.new()
		var reference := Spirit.new()
		var pet := Spirit.new()
		var other := Spirit.new()
		var data := Spirit.Rig.bake(prototype, kind)
		prototype.free()
		assert_false(data.is_empty())
		add_child_autofree(reference)
		add_child_autofree(pet)
		add_child_autofree(other)
		reference.build(kind, 3)
		var forms := {kind: data}
		pet.build(kind, 3, forms, writer)
		other.build(kind, 4, forms, writer)
		var parts := reference.find_children("*", "MeshInstance3D", true, false)
		assert_eq(pet.find_children("*", "MeshInstance3D", true, false).size(), 1)
		assert_eq(parts.size(), pet._rig.joints.size())
		assert_same(other.get_node("Facets").mesh, pet.get_node("Facets").mesh)
		assert_ne(other._rig.material, pet._rig.material)
		var original := 0
		for part: MeshInstance3D in parts:
			original += part.mesh.surface_get_array_index_len(0)
		var mesh: ArrayMesh = data.mesh
		assert_eq(mesh.get_surface_count(), 1)
		assert_gt(original, 0)
		assert_eq(mesh.surface_get_array_index_len(0), original)
		for tick: int in [0, 1, 2, 4, 5, 6, 8, 24, 25, 27]:
			var p := Vector2(0.08 * tick, sin(0.11 * tick))
			if tick > 24:
				p += Vector2(-4, 3)
			reference.pose(p, tick * 20, tick, 3, 0.79, 0.42)
			pet.pose(p, tick * 20, tick, 3, 0.79, 0.42)
			assert_true(pet.transform.is_equal_approx(reference.transform))
			var rows: PackedVector4Array = pet._rig.material.get_shader_parameter(&"joints")
			assert_eq(rows.size(), 3 * Spirit.Rig.CAPACITY)
			for i in parts.size():
				var joint := parts[i] as Node3D
				var actual := pet.global_transform * _bone(rows, i)
				var expected := joint.global_transform
				assert_lt(actual.origin.distance_to(expected.origin), 0.00001)
				for k in 3:
					assert_lt(actual.basis[k].distance_to(expected.basis[k]), 0.00001)


func test_joint_source_refuses_out_of_order_parents() -> void:
	var writer := ClassDB.instantiate(&"ZdEffects") as Object
	var node := Node3D.new()
	add_child_autofree(node)
	assert_true(writer.joint_rows([node], PackedInt32Array([0])).is_empty())
	assert_true(writer.joint_rows([node], PackedInt32Array([-2])).is_empty())
	assert_true(writer.joint_rows([], PackedInt32Array([-1])).is_empty())
