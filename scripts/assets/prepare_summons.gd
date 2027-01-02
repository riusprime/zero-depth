extends SceneTree
## Offline conversion of the two supplied GLBs. Pass their folder after --.
const OUTPUT := "res://assets/models/summons/"
const SWIVEL := 0.235
const EYE := 0.77


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	for file: String in ["ram creature 3d model.glb", "sentry.glb"]:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(args[0].path_join(file), state) != OK:
			quit(1)
			return
		var root_node := doc.generate_scene(state)
		var instance := (
			root_node.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		)
		var arrays := instance.mesh.surface_get_arrays(0)
		root_node.free()
		var ram := file.begins_with("ram")
		var json := state.get_json()
		var image: Dictionary = json.bufferViews[json.images[0].bufferView]
		var start := int(image.get("byteOffset", 0))
		var jpg := FileAccess.open(OUTPUT + ("ram.jpg" if ram else "sentry.jpg"), FileAccess.WRITE)
		jpg.store_buffer(state.get_buffers()[0].slice(start, start + int(image.byteLength)))
		jpg.close()
		arrays[Mesh.ARRAY_TANGENT] = null
		if ram:
			_save(_skin(arrays), "ram")
		else:
			_save(_cut(arrays, false), "sentry_base")
			_save(_cut(arrays, true), "sentry_aim")
	quit()


func _save(mesh: ArrayMesh, label: String) -> void:
	var err := ResourceSaver.save(mesh, OUTPUT + label + ".res", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error(error_string(err))
	print(label, " ", mesh.get_aabb())


func _forward(p: Vector3) -> Vector3:
	return Vector3(p.z, p.y, -p.x)


func _skin(arrays: Array) -> ArrayMesh:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in vertices.size():
		var p := vertices[i]
		var foot := (0 if p.z > 0 else 2) + (0 if p.x < 0 else 1)
		# Feather the four short legs into the fleece, excluding the belly.
		var leg := (
			(1.0 - smoothstep(0.07, 0.225, p.y))
			* smoothstep(0.055, 0.135, absf(p.x))
			* smoothstep(0.04, 0.152, absf(p.z))
		)
		var head := (1.0 - leg) * smoothstep(0.04, 0.26, p.z) * smoothstep(0.175, 0.36, p.y)
		bones.append_array(PackedInt32Array([0, 1, 2 + foot, 0]))
		weights.append_array(PackedFloat32Array([1.0 - leg - head, head, leg, 0]))
		vertices[i] = _forward(p) * 1.24
		normals[i] = _forward(normals[i])
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Split intersecting faces exactly at the turntable. UVs follow the cut.
func _cut(arrays: Array, upper: bool) -> ArrayMesh:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indices.size(), 3):
		var poly := []
		for edge in 3:
			var a := indices[i + edge]
			var b := indices[i + (edge + 1) % 3]
			var inside := vertices[a].y >= SWIVEL
			if inside == upper:
				poly.append([vertices[a], normals[a], uv[a]])
			if inside != (vertices[b].y >= SWIVEL):
				var t := inverse_lerp(vertices[a].y, vertices[b].y, SWIVEL)
				poly.append(
					[
						vertices[a].lerp(vertices[b], t),
						normals[a].lerp(normals[b], t).normalized(),
						uv[a].lerp(uv[b], t)
					]
				)
		for j in range(2, poly.size()):
			for v: Array in [poly[0], poly[j - 1], poly[j]]:
				tool.set_normal(_forward(v[1]))
				tool.set_uv(v[2])
				var p := (_forward(v[0]) + Vector3.RIGHT * 0.012) * 1.29
				tool.add_vertex(p - Vector3.UP * EYE if upper else p)
	tool.index()
	return tool.commit()
