extends GutTest
## All 112 ordinary looks use the original fourteen rig tables. Check live
## sockets and actual packed mesh poses, including the small hinged shells.

const Swatch := preload("res://src/presentation/world_view/regional_gear/swatch.gd")
const Outfit := preload("res://src/presentation/world_view/regional_gear/mount.gd")
const REGIONS := {
	&"frozen_shore": &"ice",
	&"red_canyon": &"cinder",
	&"ruins": &"rubble",
	&"night_rocks": &"shade",
	&"starfall": &"orbit",
	&"wispwood": &"briar",
	&"belfry": &"toll",
	&"hanging_market": &"glass",
}

var _palette: StringName


func before_each() -> void:
	_palette = EnemyPalettes.active
	EnemyPalettes.active = EnemyPalettes.SHIPPED
	Outfit.clear_cache()


func after_each() -> void:
	EnemyPalettes.active = _palette
	Outfit.clear_cache()


func test_each_authored_tint_has_its_own_regional_enamel_and_no_void_kit() -> void:
	var repo := ContentRepository.load_all()
	var seen := {}
	for biome: StringName in REGIONS:
		var cast: Color = repo.get_def(&"biomes", biome).look.enemy_tint
		var key := Swatch.region(cast)
		assert_eq(key, REGIONS[biome], String(biome))
		seen[key] = true
		for kind: int in EnemyPalettes.KIND_IDS:
			var id: StringName = EnemyPalettes.KIND_IDS[kind]
			var role: StringName = EnemyPalettes.ROLES[id]
			var target: Color = Swatch.SWATCH[key][Swatch.ROLES[role]]
			var tone := EnemyPalettes.regional(kind, &"body", cast)
			assert_almost_eq(tone.h, target.h, .005, "%s %s" % [key, id])
	assert_eq(seen.size(), 8)
	assert_eq(Swatch.region(repo.get_def(&"biomes", &"void").look.enemy_tint), &"")
	assert_eq(Swatch.region(Color.TRANSPARENT), &"")
	for kind: int in EnemyPalettes.VERSIONS:
		var avatar := VatBake.reference_of(kind, VariantLooks.cast(kind, Color.TRANSPARENT), .0)
		assert_false(avatar.has_meta(Outfit.PROFILE))
		avatar.free()


func test_regional_shell_mesh_and_original_packed_pose_match_on_every_joint() -> void:
	var silhouettes := {}
	var greatest := 0.0
	var max_charger := 0.0
	var poses := 0
	var cap := 0
	for cast: Color in Swatch.BY_TINT:
		var district := Swatch.region(cast)
		for kind: int in EnemyPalettes.KIND_IDS:
			var key := "%s %s" % [district, EnemyPalettes.KIND_IDS[kind]]
			var view := VatBake.reference_of(kind, cast, .31)
			assert_eq(view.get_meta(Outfit.PROFILE, &""), district, key)
			var panels := _inspect(view, key)
			cap = maxi(panels[1], cap)
			var stamp := "%d:%d" % [kind, panels[0]]
			assert_false(
				silhouettes.has(stamp),
				"same geometry as %s on %s" % [silhouettes.get(stamp, ""), key]
			)
			silhouettes[stamp] = key
			var err := 0.0
			if kind == WorldReader.KIND_MENDER:
				var mender := view as HordeAvatar
				for pair in [["crystal", "Crystal"], ["cross", "Flower"]]:
					var anchor := mender.parts[pair[0]].get_parent() as BoneAttachment3D
					assert_eq(anchor.bone_name, StringName(pair[1]))
					assert_eq(anchor.get_parent(), mender._rig.skeleton)
			else:
				err = _error(view, kind, key)
			if kind == WorldReader.KIND_CHARGER:
				max_charger = maxf(err, max_charger)
			else:
				greatest = maxf(err, greatest)
			poses += 1
			view.free()
		assert_eq(Outfit._district, district)
		assert_eq(Outfit._kits.size(), 14)
	assert_eq(poses, 112)
	assert_eq(silhouettes.size(), 112)
	gut.p(
		(
			"Regional meshes %d, max triangles %d, Charger %.6f m, others %.6f m"
			% [poses, cap, max_charger, greatest]
		)
	)


func _inspect(view: AvatarBase, key: String) -> Array:
	var pieces := []
	if view is HordeAvatar and view.kind == WorldReader.KIND_MENDER:
		for node in view.find_children("Fitting_*", "MeshInstance3D", true, false):
			var anchor := node.get_parent().get_parent() as BoneAttachment3D
			pieces.append({"node": node, "joint": anchor.bone_idx})
	else:
		pieces = VatBake.pieces(view, VatBake.joints(view))
	var slots := {}
	var signature := []
	var triangles := 0
	for p: Dictionary in pieces:
		var mi: MeshInstance3D = p["node"]
		if not mi.mesh.has_meta(Outfit.ARRAYS):
			continue
		var arrays: Array = mi.mesh.get_meta(Outfit.ARRAYS)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		triangles += indices.size() / 3
		var joint: int = p["joint"]
		assert_gte(joint, 0, key + " " + mi.name)
		slots[joint] = true
		signature.append(hash(vertices))
		assert_eq(mi.material_override, Outfit._metal)
		var look := VatBake.surface_look(mi, 0)
		assert_true(bool(look[5]), key + " keeps vertex color")
		assert_eq(look[0][3], 1.0, key + " ignores atlas")
	assert_gte(slots.size(), 2, key)
	assert_lt(triangles, 512, key)
	return [hash(signature), triangles]


func _error(live: AvatarBase, kind: int, key: String) -> float:
	var pose := VatBake.pose_for(kind)
	var vat := VatBake.vat_avatar_of(kind)
	var mesh := VatBake.build_mesh(live)
	var e: Dictionary
	if live is HordeAvatar:
		e = VatVerify.pose_error_full(live, vat as HordeAvatar, pose, mesh, 2, 861)
	else:
		e = VatVerify.pose_error(live, vat, pose, mesh, 2, 861)
	assert_eq(e["vertices"], mesh.surface_get_array_len(0), key)
	assert_eq(mesh.get_surface_count(), 1, key)
	var error := float(e["max_m"])
	var tolerance := .008 if kind == WorldReader.KIND_CHARGER else .002
	assert_lt(error, tolerance, key + " matches original pose")
	vat.free()
	return error


func test_cached_surfaces_are_shared_without_linking_two_actors() -> void:
	var cast: Color = Swatch.BY_TINT.keys()[0]
	var kind := WorldReader.KIND_HATCHLING
	var a := VatBake.reference_of(kind, cast, 0.0)
	var b := VatBake.reference_of(kind, cast, 0.0)
	var hood := a.find_child("Fitting_breath", true, false) as MeshInstance3D
	var other := b.find_child("Fitting_breath", true, false) as MeshInstance3D
	assert_not_null(hood)
	assert_not_null(other)
	if hood != null and other != null:
		assert_eq(hood.mesh, other.mesh)
		assert_ne(hood.get_parent(), other.get_parent())
		var count := a.find_children("Fitting_*", "MeshInstance3D", true, false).size()
		Outfit.mount(a, kind)
		assert_eq(a.find_children("Fitting_*", "MeshInstance3D", true, false).size(), count)
	a.free()
	b.free()
	var plain := VatBake.reference_of(kind, Color.TRANSPARENT, .0)
	assert_null(plain.find_child("Fitting_*", true, false))
	plain.free()


func test_painted_masks_use_the_same_unlit_rest_and_separate_eye_on_both_paths() -> void:
	var cast: Color = Swatch.BY_TINT.keys()[5]
	for kind in [WorldReader.KIND_SPLITTER, WorldReader.KIND_SPLITLING]:
		var avatar := VatBake.reference_of(kind, cast, .8)
		var dyed := 0
		var eyes := 0
		for p: Dictionary in VatBake.pieces(avatar, VatBake.joints(avatar)):
			var mi: MeshInstance3D = p.node
			var mat := mi.get_surface_override_material(p.surface) as ShaderMaterial
			if mat == null:
				continue
			var look := VatBake.surface_look(mi, p.surface)
			if mat.has_meta(&"dye_cloth"):
				dyed += 1
				assert_eq(look[0][3], -1.0)
				assert_eq(look[1][0], 0.0)
				assert_eq(look[1][1], 0.0)
				assert_eq(look[1][2], 0.0)
			elif mat.shader.code.contains(EnemyLooks.GLOW):
				eyes += 1
		assert_gt(dyed, 1)
		assert_gt(eyes, 0)
		avatar.free()
