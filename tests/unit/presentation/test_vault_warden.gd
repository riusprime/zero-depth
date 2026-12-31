extends GutTest

const Vault := preload("res://src/presentation/world_view/regional_gear/vault.gd")
const W := WorldReader.KIND_WARDEN
const R := WorldReader.KIND_RUBBLE_WARDEN
const E := WorldReader.KIND_ECHO_WARDEN


func test_vault_shell_and_fittings_share_the_game_rig() -> void:
	var palette := EnemyPalettes.active
	EnemyPalettes.active = EnemyPalettes.SHIPPED
	var repo := ContentRepository.load_all()
	var seen := {}
	var regions := [
		"frozen_shore",
		"red_canyon",
		"ruins",
		"night_rocks",
		"starfall",
		"wispwood",
		"belfry",
		"hanging_market",
		"void",
		"ruins",
		"belfry"
	]
	var pose := VatBake.pose_for(W)
	assert_eq(pose.key, "warden")
	assert_eq(pose.drives, 23)
	for i in regions.size():
		var kind := R if i == 9 else (E if i == 10 else W)
		var cast: Color = repo.get_def(&"biomes", StringName(regions[i])).look.enemy_tint
		var tint := VariantLooks.cast(kind, cast)
		var style := Vault.style(kind, tint)
		assert_true(Vault.COLORS.has(style), regions[i])
		if not Vault.COLORS.has(style):
			continue
		seen[style] = true
		var a := VatBake.reference_of(kind, tint, ActorViews.ROLE_GLOW) as WardenAvatar
		assert_true(a.has_model)
		var tag := &"regional_profile" if kind == W else &"vault_variant"
		assert_eq(a.get_meta(tag, &""), style)
		assert_true(a.fists[0].has_node("Fitting_knuckle_r"))
		assert_true(a.fists[1].has_node("Fitting_knuckle_l"))
		assert_eq(a.rig.has_node("Fitting_rig"), kind != R)
		var shell: StandardMaterial3D = a.body_materials[1]
		assert_eq(shell.albedo_color.to_html(false), Vault.COLORS[style][0])
		assert_almost_eq(shell.emission_energy_multiplier, .05, .0001)
		assert_eq(a._crack_mat.emission.to_html(false), Vault.COLORS[style][1])
		var mesh := VatBake.build_mesh(a)
		var data: PackedFloat32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
		var count := 0
		for offset in range(3, data.size(), 4):
			if data[offset] == -.25:
				count += 1
		assert_gt(count, 100, regions[i])
		var vat := VatBake.vat_avatar_of(W)
		var err := VatVerify.pose_error(a, vat, pose, mesh, 12, 4404)
		assert_lt(float(err.max_m), .003, regions[i])
		vat.free()
		a.free()
	assert_eq(seen.size(), 11)
	EnemyPalettes.active = palette
	VatBake.clear_cache()
