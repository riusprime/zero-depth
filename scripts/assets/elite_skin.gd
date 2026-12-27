extends SceneTree
## Run headless with -- extract, run elite_skin.py (NumPy), then -- pack.
## Read the exact vertex order used by RigMerge. Flat-shaded seams have
## multiple copies. The offline solver assigns each copy identical weights.
const DIR := "res://build/elite-skin/"


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var pack := OS.get_cmdline_user_args().has("pack")
	for kind: int in EliteAvatar.HEIGHTS:
		var avatar := EliteAvatar.new()
		avatar.setup(kind)
		if RigMerge.merge(avatar, kind).get("surfaces", 0) != 1:
			push_error("Expected one elite mesh")
			quit(1)
			return
		var rig := avatar.merged_rig
		var mesh: Mesh = rig.get_child(0).mesh
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var joints := {}
		for key: String in avatar.parts:
			joints[key] = rig.nodes.find(avatar.parts[key])
		var id: String = EliteAvatar.MODEL_IDS[kind]
		if not pack:
			var f := FileAccess.open(DIR + id + ".bin", FileAccess.WRITE)
			f.store_32(points.size())
			f.store_buffer(points.to_byte_array())
			f.store_buffer(arrays[Mesh.ARRAY_INDEX].to_byte_array())
			f.close()
			var desc := FileAccess.open(DIR + id + ".json", FileAccess.WRITE)
			desc.store_string(JSON.stringify(joints))
			desc.close()
			print(id, " ", points.size(), " ", joints)
		else:
			var f := FileAccess.open(DIR + id + ".weights", FileAccess.READ)
			if f == null or f.get_length() != points.size() * 32:
				push_error("Re-solve skin for " + id)
				quit(1)
				return
			var data := Resource.new()
			var sample := PackedVector3Array()
			for i in range(0, points.size(), 113):
				sample.append(points[i])
			data.set_meta(&"count", points.size())
			data.set_meta(&"sample", sample)
			data.set_meta(&"joints", joints)
			data.set_meta(&"indices", f.get_buffer(points.size() * 16).to_int32_array())
			data.set_meta(&"weights", f.get_buffer(points.size() * 16).to_float32_array())
			f.close()
			var path := "res://assets/models/enemies/" + id + "_weights.res"
			if ResourceSaver.save(data, path, ResourceSaver.FLAG_COMPRESS) != OK:
				push_error("Could not save " + path)
				quit(1)
				return
			print("Baked ", path)
		avatar.free()
	quit()
