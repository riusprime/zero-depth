extends SceneTree
## Convert the verified output of prepare_fold.py into compact CPU geometry.
## godot --headless -s scripts/assets/import_fold.gd -- PATH_TO_CUTS
## Run once per source revision. Record the four printed hashes in the model ledger.
## No GPU meshes, raw Tripo files or image maps are required during game loading.

const DEST := {
	"fusion_altar": "devices",
	"void_stalker": "enemies",
	"void_knight": "enemies",
	"void_sentry": "enemies",
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Supply the local cuts directory")
		quit(1)
		return
	for key: String in DEST:
		if not _process_model(args[0].path_join(key), key):
			push_error("Rejected cuts for " + key)
			quit(1)
			return
	quit(0)


func _process_model(stem: String, key: String) -> bool:
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(stem + ".meta.json"))
	if not meta is Dictionary or meta.get("parts", []).is_empty():
		return false
	var path := stem + ".rig"
	if FileAccess.get_sha256(path) != meta.sha256:
		return false
	var blob := FileAccess.open(path, FileAccess.READ)
	if not blob or blob.get_length() != int(meta.size):
		return false
	var plates := _read_parts(blob, meta.parts)
	if plates.is_empty() or blob.get_position() != blob.get_length():
		return false
	return _save_resource(key, meta, plates)


func _read_parts(blob: FileAccess, rows: Array) -> Dictionary:
	var parts := {}
	var triangles := 0
	var vertices := 0
	for part: Dictionary in rows:
		var id := StringName(part.name)
		if id == &"" or parts.has(id) or part.layers.size() != 2 or part.pivot.size() != 3:
			return {}
		var point := Vector3(part.pivot[0], part.pivot[1], part.pivot[2])
		if not point.is_finite() or point.length() > 3.0:
			return {}
		var layers := [point]
		for layer: Variant in part.layers:
			if layer == null:
				layers.append(null)
				continue
			var arrays := _layer(blob, int(layer.vertices), int(layer.faces))
			if arrays.is_empty():
				return {}
			vertices += int(layer.vertices)
			triangles += int(layer.faces)
			layers.append(arrays)
		if layers[1] == null and layers[2] == null:
			return {}
		parts[id] = layers
	return {"parts": parts, "vertices": vertices, "triangles": triangles}


func _save_resource(key: String, meta: Dictionary, plates: Dictionary) -> bool:
	var parts: Dictionary = plates.parts
	var vertices: int = plates.vertices
	var triangles: int = plates.triangles
	var data := Resource.new()
	data.resource_name = key
	data.set_meta(&"source_sha256", String(meta.source))
	data.set_meta(&"cuts_sha256", String(meta.sha256))
	data.set_meta(&"plates", parts)
	var dest := "res://assets/models/%s/%s.res" % [DEST[key], key]
	if ResourceSaver.save(data, dest, ResourceSaver.FLAG_COMPRESS) != OK:
		return false
	var reread := ResourceLoader.load(dest, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not reread or var_to_bytes(reread.get_meta(&"plates")) != var_to_bytes(parts):
		return false
	print("FOLD MODEL ", key, " ", vertices, " ", triangles, " ", FileAccess.get_sha256(dest))
	return true


func _layer(blob: FileAccess, vertices: int, faces: int) -> Array:
	if vertices < 3 or faces < 1 or vertices > 24000 or faces > 12000:
		return []
	if blob.get_position() + vertices * 36 + faces * 12 > blob.get_length():
		return []
	var positions := blob.get_buffer(vertices * 12).to_float32_array()
	var normals := blob.get_buffer(vertices * 12).to_float32_array()
	var dyes := blob.get_buffer(vertices * 12).to_float32_array()
	var indices := blob.get_buffer(faces * 12).to_int32_array()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var color := PackedColorArray()
	v.resize(vertices)
	n.resize(vertices)
	color.resize(vertices)
	for i in vertices:
		var k := 3 * i
		v[i] = Vector3(positions[k], positions[k + 1], positions[k + 2])
		n[i] = Vector3(normals[k], normals[k + 1], normals[k + 2])
		color[i] = Color(dyes[k], dyes[k + 1], dyes[k + 2]).srgb_to_linear()
		if not v[i].is_finite() or not n[i].is_normalized() or v[i].length() > 3.0:
			return []
	for id in indices:
		if id < 0 or id >= vertices:
			return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = color
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
