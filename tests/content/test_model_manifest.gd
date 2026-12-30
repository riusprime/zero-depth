extends GutTest
## Owner-supplied models (docs/art/ART_DIRECTION.md §5.2): assets/models/manifest.json lists each model's id, path
## and sha256, and the files on disk match it exactly, both ways. v0.5.9: the kit pieces and its ground textures too.

const MANIFEST := "res://assets/models/manifest.json"
const Rigs := preload("res://src/presentation/world_view/biome_foes/avatar.gd")
const Export := preload("res://scripts/assets/bake_pose_tables.gd")
const FOLD := {
	WorldReader.KIND_VOID_STALKER: "void_stalker",
	WorldReader.KIND_VOID_SENTRY: "void_sentry",
	WorldReader.KIND_VOID_RAY: "void_ray",
	WorldReader.KIND_VOID_BLOOM: "void_bloom",
	WorldReader.KIND_VOID_WEAVER: "void_weaver",
	WorldReader.KIND_VOID_KNIGHT: "void_knight",
	WorldReader.KIND_FAULT_REGENT: "fault_regent",
}
const DEVICES := [
	"fusion_altar",
	"fractured_wall",
	"void_clasps",
	"abyss_vault",
	"abyss_relic",
	"abyss_rim",
	"abyss_obelisk",
	"abyss_paver",
	"abyss_causeway",
	"rune_beetle",
	"spectral_gauntlet",
	"crossfire_barrel",
	"salvo_casket",
	"treasure_rocket",
	"cinder_die",
]

## v0.9.0 MI2 (owner 2026-10-22: "here are new models and textures"): his v0.9.0 models are listed by the ids the
## art list and the views use, each within its triangle budget (scripts/assets/mi2_prep.py's), and the three elites are
## cut into named parts for code animation (EL poses them).
const V090_BUDGETS := {
	&"arrival_altar": 6000,
	&"approach_stairs": 3000,
	&"arena_wall_segment": 3000,
	&"arena_pillar": 3000,
	&"arena_brazier": 3000,
	&"arena_gate": 6000,
	&"elite_breaker": 5000,
	&"elite_rift_hunter": 5000,
	&"elite_conduit": 5000,
	&"lockdown_seal": 3000,
	&"rune_switch": 3000,
	&"rune_pillar": 3000,
	&"rune_mural": 3000,
	&"cracked_wall": 3000,
	&"cracked_wall_broken": 3000,
	&"healing_fountain": 3000,
	&"shrine_blood": 3000,
	&"shrine_chaos": 3000,
	&"shrine_fortune": 3000,
	&"purple_rune_dais": 3000,
	&"stone_spike": 600,
	&"floor_receiver": 3000,
	&"hub_portal_machine": 8000,
	&"hub_archive": 3000,
	&"hub_wardrobe": 3000,
	&"hub_station": 3000,
	&"hub_trophy_pedestal": 1000,
	&"hub_collectible_pedestal": 1000,
	&"hub_collectible_pedestal_b": 1000,
	# v0.9.0 HB3: the owner's eight hub pieces (art list §4b; scripts/assets/hb3_prep.py).
	&"hub_wall_segment": 3000,
	&"hub_pillar_brazier": 1800,
	&"hub_floor_rune": 450,
	&"hub_sealed_gate": 2600,
	&"hub_sealed_gate_doors": 600,
	&"hub_credits_stone": 1500,
	&"hub_trophy_wall": 1500,
	&"hub_crates": 1500,
	&"hub_crystal_planter": 1500,
}
const ELITE_PARTS := {
	&"elite_breaker": ["arm_l", "arm_r", "back_slab", "body", "head", "leg_l", "leg_r"],
	&"elite_rift_hunter": ["blade_l", "blade_r", "body", "head", "leg_l", "leg_r", "shards"],
	&"elite_conduit": ["body", "head", "ring", "shards", "staff"],
}
## v0.9.0 NB1: the new bosses' parts (static) and skin joints (rigged; test_the_v090_bosses_are_listed_cut_or_rigged).
## No boss is cut into static parts now: each is skinned to a full skeleton.
const NB_PARTS := {}
const REGIONAL := [&"boss_graftheart", &"boss_tollmaster", &"boss_silk_leviathan"]
const NB_RIGGED := {
	&"boss_graftheart": 19,
	&"boss_tollmaster": 10,
	&"boss_silk_leviathan": 12,
	&"boss_tidecaller": 46,
	&"boss_twin_warden_amber": 37,
	&"boss_twin_warden_violet": 37,
	&"boss_clockwork_judge": 29,
	&"boss_lantern_shade": 57,
}
## A rigged boss's main bone (the one its figure hangs from) when it is not "hips".
const NB_MAIN_BONE := {
	&"boss_clockwork_judge": "body",
	&"boss_graftheart": "body",
	&"boss_tollmaster": "body",
	&"boss_silk_leviathan": "body",
}


func _manifest() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	assert_typeof(data, TYPE_DICTIONARY, "the manifest parses")
	return (data as Dictionary).get("models", [])


func test_every_listed_model_exists_with_its_hash() -> void:
	var models := _manifest()
	assert_gt(models.size(), 0)
	for m: Dictionary in models:
		var path := "res://" + String(m["path"])
		assert_true(FileAccess.file_exists(path), path)
		assert_eq(FileAccess.get_sha256(path), m["sha256"], "%s matches its hash" % m["id"])
		assert_true(path.get_file().get_basename() == String(m["id"]), "file named by id")


## Tie the shipped plates back to the four reviewed source meshes, even
## after an artist regenerates the resource hashes in the regular ledger.
func test_approved_fold_cuts_keep_source_pivots_and_budgets() -> void:
	var expected := {
		&"void_stalker":
		[
			"e1a90341a7c897d2c2ae1eb781f9b85ce13841cad1dd49e6e94f9c7f334b21ac",
			"f1daffd44141f25a9f64b5fd9695144da84c18605b51b452fd78692ce4b27912",
			12,
			5404,
		],
		&"void_sentry":
		[
			"13f6c698e9848c3883d905d2f7c2894f1ea468bc1d0c09743bce94106fb00992",
			"88be857c93e1d6b191f25ac23ac30afe031d6df4085dda26a8b46bc5aaf44181",
			3,
			1014,
		],
		&"void_knight":
		[
			"b195a8a7b692b5507b88391f79b8fc1f237a73d421b5e4126cf2b12c820a6c02",
			"a270d8c7e86c8639117f1eaae603cefedf14d086efb04c6eff936de14bc4ac6b",
			12,
			5317,
		],
		&"fusion_altar":
		[
			"b00104c7e205f56f5fae666a5cc176d172a7518bb74e147f5d9f58e189d4413c",
			"fd8fc471b29685a9639bbd1675049559b0318a9d2ba8da9444368e63496fa0c1",
			4,
			5441,
		],
	}
	var models := Rigs.Facets.MESHES.duplicate()
	models[&"fusion_altar"] = Export.Forge.CUTS
	for id: StringName in expected:
		var resource: Resource = models[id]
		var row: Array = expected[id]
		assert_eq(resource.get_meta(&"source_sha256"), row[0], id)
		assert_eq(resource.get_meta(&"cuts_sha256"), row[1], id)
		var parts: Dictionary = resource.get_meta(&"plates")
		assert_eq(parts.size(), row[2], id)
		var triangles := 0
		for group: Array in parts.values():
			assert_true((group[0] as Vector3).is_finite())
			assert_true(group[1] != null or group[2] != null)
			for j in [1, 2]:
				if group[j] == null:
					continue
				var arrays: Array = group[j]
				var count: int = arrays[Mesh.ARRAY_VERTEX].size()
				assert_gt(count, 2)
				assert_eq(arrays[Mesh.ARRAY_COLOR].size(), count)
				assert_eq(arrays[Mesh.ARRAY_NORMAL].size(), count)
				triangles += arrays[Mesh.ARRAY_INDEX].size() / 3
		assert_eq(triangles, row[3], id)


func test_every_model_file_is_listed() -> void:
	var listed := {}
	for m: Dictionary in _manifest():
		listed["res://" + String(m["path"])] = true
	for dir in [
		"res://assets/models/bosses",
		"res://assets/models/kit",
		"res://assets/models/shop",
		"res://assets/models/enemies",  # v0.8.0 MI
		"res://assets/models/devices",
		"res://assets/models/doors",  # v0.8.0 BD
		"res://assets/models/arena",  # v0.9.0 MI2
		"res://assets/models/fx",
		"res://assets/models/hub",
	]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".glb") or f.ends_with(".res"):
				assert_true(listed.has(dir.path_join(f)), "%s is in the manifest" % f)


func test_the_boss_models_are_the_ids_the_avatars_ask_for() -> void:
	var ids := []
	for m: Dictionary in _manifest():
		ids.append(StringName(m["id"]))
	for id: StringName in BossModels.SPECS:
		assert_has(ids, id)


func test_every_kit_texture_is_listed_with_its_hash() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var listed := {}
	for t: Dictionary in data.get("textures", []):
		var path := "res://" + String(t["path"])
		assert_true(FileAccess.file_exists(path), path)
		assert_eq(FileAccess.get_sha256(path), t["sha256"], "%s matches its hash" % t["id"])
		listed[path] = true
	for dir in [
		"res://assets/textures/kit",
		"res://assets/textures/vfx",
		"res://assets/textures/ui",
		"res://assets/textures/hub",  # v0.9.0 HB3
	]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".png"):
				assert_true(listed.has(dir.path_join(f)), "%s is in the manifest" % f)


## v0.8.0 MI: every enemy model the avatars ask for is delivered, and the Loop device's.
func test_the_enemy_and_device_models_are_delivered() -> void:
	var ids := []
	for m: Dictionary in _manifest():
		ids.append(StringName(m["id"]))
	for id: StringName in EnemyModels.SPECS:
		assert_has(ids, id, "%s is delivered" % id)
	assert_has(ids, &"loop_device")


## Authored directly as articulated geometry. Verify the actual runtime mesh and
## the identity used to look up its packed pose table in the Windows export.
func test_built_in_models_have_unique_exported_animation_tables() -> void:
	var keys := []
	for kind: int in FOLD:
		var id: String = FOLD[kind]
		var spec: Array = Rigs.MODELS[kind]
		assert_eq(String(spec[1]), id)
		assert_eq(spec[0], Rigs.Facets)
		assert_true(kind in SoloVat.KINDS and VatCrowd.supports(kind))
		var mesh := VatBake.mesh_for(kind, Color.TRANSPARENT, 0.0, Color.BLACK)
		_check_model(mesh, VatBake.pose_for(kind), id)
		keys.append(id)
	var devices := []
	for rig in Export.DEVICE_RIGS:
		var model := Export.PropRig.prepare(rig.KEY, rig.build)
		_check_model(model.mesh, model.pose, rig.KEY)
		assert_false(rig.KEY in keys)
		keys.append(rig.KEY)
		devices.append(rig.KEY)
	assert_eq(devices.size(), DEVICES.size(), "every articulated prop has a ledger entry")
	for id: String in DEVICES:
		assert_has(devices, id, "%s is delivered" % id)


func _check_model(mesh: ArrayMesh, pose: Dictionary, key: String) -> void:
	assert_eq(mesh.get_surface_count(), 1, key)
	assert_gt(mesh.surface_get_array_len(0), 0, key)
	assert_eq(pose.key, key)
	assert_not_null(pose.texture, key)
	assert_gt(pose.data.size(), 0, key)


func test_the_kit_models_are_the_ids_the_dresser_asks_for() -> void:
	var ids := []
	for m: Dictionary in _manifest():
		ids.append(StringName(m["id"]))
	for id: StringName in KitModels.SPECS:
		assert_has(ids, id, "%s is delivered" % id)


func test_the_v090_models_are_listed_within_their_budgets() -> void:
	var paths := {}
	for m: Dictionary in _manifest():
		paths[StringName(m["id"])] = "res://" + String(m["path"])
	for id: StringName in V090_BUDGETS:
		assert_true(paths.has(id), "%s is listed" % id)
		if not paths.has(id):
			continue
		var root := (load(paths[id]) as PackedScene).instantiate()
		var tris := 0
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_array_index_len(s) / 3
		root.free()
		assert_between(tris, 1, int(V090_BUDGETS[id] * 1.02), "%s: %d triangles" % [id, tris])
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var tex := []
	for t: Dictionary in data.get("textures", []):
		tex.append(StringName(t["id"]))
	for id in [
		&"ground_arena",
		&"ground_snow",
		&"rune_marking",
		&"hub_ground",
		&"hub_ground_path",
		&"hub_ground_centre",
	]:
		assert_has(tex, id, "%s is listed" % id)


func test_the_elites_are_cut_into_named_parts() -> void:
	for id: StringName in ELITE_PARTS:
		var root := (load("res://assets/models/enemies/%s.glb" % id) as PackedScene).instantiate()
		var names := []
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			names.append(String(mi.name))
		root.free()
		names.sort()
		assert_eq(names, ELITE_PARTS[id], "%s's parts" % id)


## v0.9.0 NB1 (owner 2026-10-23: "you will have to animate the bosses like with the other ones"): the four new bosses'
## five files (scripts/assets/nb_prep.py) are listed, each a boss's triangles (the art list's 15-20k, nothing
## simplified) with its three maps at 1024 px; none is cut into static parts any more: the Tidecaller, the Judge and
## the Lantern Shade are each one mesh skinned to a skeleton made for it, like the Twin Wardens.
func test_the_v090_bosses_are_listed_cut_or_rigged() -> void:
	var paths := {}
	for m: Dictionary in _manifest():
		paths[StringName(m["id"])] = "res://" + String(m["path"])
	for id: StringName in NB_PARTS.keys() + NB_RIGGED.keys():
		assert_true(paths.has(id), "%s is listed" % id)
		if not paths.has(id):
			continue
		var root := (load(paths[id]) as PackedScene).instantiate()
		var tris := 0
		var names := []
		var skel: Skeleton3D = null
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			names.append(String(mi.name))
			for s in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_array_index_len(s) / 3
				var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
				assert_not_null(mat, "%s has its material" % id)
				if mat != null and id in REGIONAL:
					# Single 2K atlas, no PBR generation or normal map.
					assert_eq(mat.albedo_texture.get_width(), 2048, "%s colour" % id)
					assert_eq(mat.albedo_texture.get_height(), 2048, "%s colour" % id)
					assert_false(mat.normal_enabled)
				elif mat != null:
					assert_eq(
						mat.albedo_texture.get_width(), 1024, "%s: the colour map at 1024" % id
					)
					assert_true(mat.normal_enabled, "%s keeps its normal map" % id)
		for n: Node in root.find_children("*", "Skeleton3D", true, false):
			skel = n
		assert_between(tris, 15000, 20000, "%s: %d triangles" % [id, tris])
		if NB_PARTS.has(id):
			names.sort()
			assert_eq(names, NB_PARTS[id], "%s's parts" % id)
			assert_null(skel, "%s is static" % id)
		else:
			assert_not_null(skel, "%s keeps its skeleton" % id)
			if skel != null:
				# Every skin joint is a bone.
				assert_gte(skel.get_bone_count(), NB_RIGGED[id], "%s's joints" % id)
				var hips := skel.find_bone(NB_MAIN_BONE.get(id, "hips"))
				assert_gt(hips, -1, "%s: its main bone" % id)
				if hips >= 0:
					assert_gt(
						skel.get_bone_global_rest(hips).origin.y,
						0.1,
						"%s: its rest stands (not every joint at the origin)" % id
					)
		root.free()
