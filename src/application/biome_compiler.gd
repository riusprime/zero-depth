class_name BiomeCompiler
extends RefCounted
## Compile gameplay data from the floor's actual biome. Visual settings stay in presentation.


## Used for new floors, Continue and live tuning. The current biome can be supplied directly
## by the floor builder. Live tuning resolves it from the same run order.
static func floor_spawning(
	repo: ContentRepository, run: RunState, biome: BiomeDefinition = null
) -> SpawnTable:
	var t := ContentCompiler.compile_floor_spawning(repo, run.floor_index)
	if biome == null and run.table != null and not run.biome_order.is_empty():
		var def: RunDefinition = repo.get_def(&"run", run.table.id)
		var region := run.biome_of()
		if def != null and region >= 0 and region < def.biomes.size():
			biome = repo.get_def(&"biomes", run.biome_id(def.biomes))
	if biome != null:
		t.pressure_weights = biome.pressure_weights.duplicate()
	return t


## The biome's ice, ready for IcePatches.place; null when the biome has no surface.
static func compile_ice(def: BiomeDefinition) -> IceField:
	if def == null or def.surface == null or def.surface.kind != &"ice":
		return null
	return compile_surface(def)


## The biome's surface of any kind (ice or starglow), ready for IcePatches.place; null when it has none.
static func compile_surface(def: BiomeDefinition) -> IceField:
	if def == null or def.surface == null:
		return null
	var s := def.surface
	var f := IceField.new()
	f.kind = s.kind
	f.speed_permille = int(round(s.speed_scale * 1000.0))
	f.room_share_permille = s.room_share_permille
	f.patches_min = s.patches_min
	f.patches_max = s.patches_max
	f.size_min_dm = int(round(s.size_min_m * 10.0))
	f.size_max_dm = int(round(s.size_max_m * 10.0))
	f.clearance_m = s.clearance_m
	f.accel_permille = ContentCompiler.ease_permille(s.accel_seconds)
	f.decel_permille = ContentCompiler.ease_permille(s.stop_seconds)
	return f
