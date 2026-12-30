extends SceneTree
## Sample the same rigs as the first floor and check every value after compression.
## The Windows exporter only includes these tables on a freshly prepared build.

const PropRig := preload("res://src/presentation/world_view/prop_vat.gd")
const Forge := preload("res://src/presentation/world_view/forge_relief.gd")
const Masonry := preload("res://src/presentation/world_view/crack_relief.gd")
const Gate := preload("res://src/presentation/world_view/fold_gate.gd")
const Figures := preload("res://src/presentation/world_view/attack_forms/power_figures.gd")
const Relic := preload("res://src/presentation/world_view/abyss/relic.gd")
const Rim := preload("res://src/presentation/world_view/abyss/rim.gd")
const Vault := preload("res://src/presentation/world_view/abyss/vault.gd")
const Paver := preload("res://src/presentation/world_view/abyss/paver.gd")
const Causeway := preload("res://src/presentation/world_view/abyss/causeway.gd")
const Obelisk := preload("res://src/presentation/world_view/abyss/obelisk.gd")
const DEVICE_RIGS := (
	[Forge, Masonry, Gate, Vault, Obelisk, Rim, Relic, Paver, Causeway] + Figures.RIGS
)
const DEST := "res://build/pose-tables"


func _initialize() -> void:
	var result := _write_tables()
	PropRig.clear_cache()
	VatBake.clear_cache()
	quit(result)


func _write_tables() -> int:
	if DirAccess.make_dir_recursive_absolute(DEST) != OK:
		push_error("Cannot prepare the pose directory")
		return 1
	var other := [WorldReader.KIND_CHARGER, WorldReader.KIND_HATCHLING]
	var keys := PackedStringArray()
	var size := 0
	var tables: Array[Dictionary] = []
	for kind: int in ShaderWarmup.HORDE_KINDS + other + SoloVat.KINDS:
		if not VatCrowd.supports(kind):
			continue
		tables.append(VatBake.pose_for(kind))
	for rig in DEVICE_RIGS:
		var model := PropRig.make_reference(rig.KEY, rig.build)
		tables.append(VatBake.bake(model))
		model.free()
	for pose in tables:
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
			push_error("Mismatched animation rows for " + key)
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
	print("Verified %d animation rigs, %d bytes before compression" % [keys.size(), size])
	return 0
