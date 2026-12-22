extends SceneTree
## Sample the same rigs as the first floor and check every value after compression.
## The Windows exporter only includes these tables on a freshly prepared build.

const DEST := "res://build/pose-tables"


func _initialize() -> void:
	var result := _write_tables()
	VatBake.clear_cache()
	quit(result)


func _write_tables() -> int:
	if DirAccess.make_dir_recursive_absolute(DEST) != OK:
		push_error("Cannot prepare the enemy pose directory")
		return 1
	var other := [WorldReader.KIND_CHARGER, WorldReader.KIND_HATCHLING]
	var keys := PackedStringArray()
	var size := 0
	for kind: int in ShaderWarmup.HORDE_KINDS + other + SoloVat.KINDS:
		if not VatCrowd.supports(kind):
			continue
		var pose := VatBake.pose_for(kind)
		var key: String = pose.key
		if not key.is_valid_identifier():
			push_error("Invalid rig key " + key)
			return 2
		if key in keys:
			continue
		var path := DEST.path_join(key + ".rows")
		var rows: PackedFloat32Array = pose.data
		var file := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		if file == null:
			push_error("Cannot write " + path)
			return 3
		file.store_buffer(rows.to_byte_array())
		file.close()
		var restored := VatBake.read_rows(DEST, key, rows.size())
		if restored.to_byte_array() != rows.to_byte_array():
			push_error("Mismatched enemy animation rows for " + key)
			return 4
		keys.append(key)
		size += rows.size() * 4
	if keys.is_empty():
		push_error("No poses were captured")
		return 5
	return _write_index(keys, size)


func _write_index(keys: PackedStringArray, size: int) -> int:
	var index := FileAccess.open(DEST.path_join("index.txt"), FileAccess.WRITE)
	if index == null:
		return 6
	index.store_string("\n".join(keys))
	index.close()
	print("Verified %d enemy rigs, %d bytes before compression" % [keys.size(), size])
	return 0
