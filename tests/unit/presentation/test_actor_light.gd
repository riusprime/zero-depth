extends GutTest
## Dynamic actors must follow the floor they belong to. A second viewport,
## an equip preview or a hit may not change another figure's materials.
const Light := preload("res://src/presentation/world_view/actor_light.gd")
const Heroes := preload("res://src/presentation/world_view/heroes/rigs.gd")

var _repo: ContentRepository
var _layers := 0
var _calm := false
var _density := ""


func before_all() -> void:
	_repo = ContentRepository.load_all()


func after_all() -> void:
	_repo = null


func before_each() -> void:
	_layers = ArtLayers.active
	_calm = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"


func after_each() -> void:
	ArtLayers.active = _layers
	ViewPrefs.reduced_motion = _calm
	ViewPrefs.effects_density = _density
	ElementLooks.set_energy(&"")


func _look(robe: StringName) -> Dictionary:
	return Wardrobe.look(_repo, _repo.get_def(&"robe", robe), &"astral")


func _hero(rig: GDScript = Heroes.Keeper, biome := &"ruins") -> PlayerAvatar:
	var a: PlayerAvatar = rig.new()
	a.sets_energy = false
	a.setup()
	add_child_autofree(a)
	a.set_look(_look(&"cream"))
	a.light_from_stage(biome)
	return a


func _hood(a: PlayerAvatar) -> Material:
	return (a.hood.get_child(0) as MeshInstance3D).material_override


func test_floor_masks_are_set_per_material_and_share_the_paving_texture() -> void:
	var a := _hero()
	var b := _hero(Heroes.Keeper, &"night_rocks")
	var sun := _hood(a) as ShaderMaterial
	var moon := _hood(b) as ShaderMaterial
	assert_ne(sun, moon)
	assert_same(sun.shader, moon.shader)
	assert_eq(sun.get_shader_parameter("zd_region"), -3)
	assert_eq(moon.get_shader_parameter("zd_region"), -2)
	assert_same(sun.get_shader_parameter("zd_fields"), moon.get_shader_parameter("zd_fields"))
	for scene: StringName in [
		&"red_canyon", &"starfall", &"frozen_shore", &"wispwood", &"belfry", &"hanging_market"
	]:
		var m := ShaderMaterial.new()
		m.shader = sun.shader
		Light.apply(m, scene)
		var region: int = {
			&"red_canyon": -4,
			&"starfall": -5,
			&"frozen_shore": -1,
			&"wispwood": 1,
			&"belfry": 2,
			&"hanging_market": 3,
		}[scene]
		assert_eq(m.get_shader_parameter("zd_region"), region, scene)
	assert_eq(sun.get_shader_parameter("zd_region"), -3)


func test_plain_viewports_and_actor_switch_keep_the_standard_materials() -> void:
	var preview := _hero(Heroes.Keeper, &"")
	assert_null(preview.field)
	assert_same(_hood(preview), preview._hood_mat)
	ArtLayers.active = 0
	var a := _hero()
	assert_null(a.field)
	assert_same(a.cloak.material_override, a._cloak_mat)


func test_repeated_fittings_restore_the_lens_and_original_flash_list() -> void:
	var a := _hero()
	var count := a.body_materials.size()
	var plain := a.visor.mesh
	var glass := a.visor.material_override
	for _i in 3:
		a.set_look(_look(&"divine"))
		var lens := a.visor.mesh
		assert_ne(lens, plain)
		assert_same(glass, a.visor.material_override)
		assert_true(a.visor.visible)
		assert_eq(a.body_materials.size(), count + 2)
		assert_true(a.epic.cape.material_override is ShaderMaterial)
		a.set_look(_look(&"divine"))
		assert_same(a.visor.mesh, lens)
		a.set_look(_look(&"fallen"))
		assert_false(a.visor.visible)
		assert_eq(a.body_materials.size(), count + 2)
		a.set_look(_look(&"night"))
		assert_true(a.visor.visible)
		assert_same(a.visor.mesh, plain)
		assert_eq(a.body_materials.size(), count)
		assert_true(a.cloak.material_override is ShaderMaterial)


func test_every_rig_can_change_dye_after_entering_the_light() -> void:
	for rig: GDScript in Heroes.LINEUP:
		var a := _hero(rig)
		for robe: RobeDefinition in _repo.all_of(&"robe"):
			if robe.epic:
				continue
			a.set_look(_look(robe.id))
			a.advance(1.0 / 60.0)
			var scalp := _hood(a) as ShaderMaterial
			assert_eq(scalp.get_shader_parameter("dye"), a._hood_mat.albedo_color)
			assert_eq(a.cloak_color, robe.cloak)
			assert_eq(a.under_color, robe.underside)
			assert_eq(scalp.get_shader_parameter("zd_region"), -3)
			assert_same(a.cloak.material_override, a.field._cloth[1])


func test_hit_and_heat_survive_a_cape_swap_without_contaminating_the_lens() -> void:
	var actors := ActorViews.new()
	add_child_autofree(actors)
	actors.biome_style = &"wispwood"
	actors.hero_look = _look(&"cream")
	var node := actors._make_actor(WorldReader.KIND_PLAYER, true, 0.46)
	actors.add_child(node)
	var a := node.get_meta(&"avatar") as PlayerAvatar
	var visor := a.visor_color()
	a.set_heat_glow(0.65)
	actors._set_flash(node, true)
	a.set_look(_look(&"divine"))
	for m: ShaderMaterial in a.field._cloth:
		var hit: Vector4 = m.get_shader_parameter("hit")
		assert_eq(hit.w, 1.0)
		assert_gt(hit.x, 1.0)
		assert_eq(m.get_shader_parameter("zd_region"), 1)
	assert_same(node.get_meta(&"mats"), a.body_materials)
	assert_true(a.body_materials.has(a.epic.fabric_mat))
	actors._set_flash(node, false)
	for m: ShaderMaterial in a.field._cloth:
		assert_eq(m.get_shader_parameter("hit"), Vector4.ZERO)
		var heat: Vector3 = m.get_shader_parameter("heat")
		assert_gt(heat.length(), 0.0)
	a.set_heat_glow(0.0)
	assert_eq(a.field._cloth[0].get_shader_parameter("heat"), Vector3.ZERO)
	assert_eq(a.visor_color(), visor)


func test_cape_follows_cast_dash_turn_and_collapse_with_reduced_motion_too() -> void:
	for calm: bool in [true, false]:
		ViewPrefs.reduced_motion = calm
		ViewPrefs.effects_density = "low" if calm else "high"
		for style: StringName in [&"divine", &"fallen"]:
			var a := _hero()
			a.set_look(_look(style))
			a._gun = true
			a._face_aim = true
			for i in 12:
				a.advance(1.0 / 60.0)
			assert_gt(a.epic.reach, 0.9)
			assert_true(a.get_node("Shoulder0").visible)
			if calm:
				assert_null(a.epic.light)
				assert_null(a.epic.trail)
			var floor_y := 10.0
			var bounded := true
			var distance := 0.0
			for i in 72:
				a._dashing = i < 16
				a._dead = i > 24
				a._vel = Vector2.RIGHT.rotated(i * 0.43) * 9.0 if i < 24 else Vector2.ZERO
				a.advance(1.0 / 60.0)
				distance = maxf(distance, a.epic.hem_offset())
				for p in a.epic.hem():
					bounded = bounded and p.is_finite()
					floor_y = minf(floor_y, p.y)
			assert_true(bounded)
			assert_gt(floor_y, 0.0)
			assert_lt(distance, 0.26)
			assert_false(a.get_node("Shoulder0").visible)


func test_boss_projection_leaves_the_existing_tell_and_flash_intact() -> void:
	var mat := BossBodyGlow.overlay(Color.CYAN)
	mat.set_shader_parameter("fill", 0.3)
	mat.set_shader_parameter("rim", 0.8)
	Light.apply(mat, &"red_canyon")
	assert_eq(mat.get_shader_parameter("zd_region"), -4)
	assert_almost_eq(mat.get_shader_parameter("fill"), 0.3, 0.001)
	assert_almost_eq(mat.get_shader_parameter("rim"), 0.8, 0.001)


func test_trial_silhouette_reaches_the_visible_cape_and_survives_swaps() -> void:
	var actors := ActorViews.new()
	add_child_autofree(actors)
	actors.biome_style = &"ruins"
	actors.hero_look = _look(&"fallen")
	actors.shared_parts.footlight = true
	var node := actors._make_actor(WorldReader.KIND_PLAYER, true, 0.46)
	actors.add_child(node)
	var a := node.get_meta(&"avatar") as PlayerAvatar
	var trace := a.cloak.material_overlay
	assert_not_null(trace)
	assert_same(a.epic.cape.material_overlay, trace)
	assert_same(a.epic.trim.material_overlay, trace)
	a.set_look(_look(&"divine"))
	assert_same(a.epic.cape.material_overlay, trace)
	assert_same(a.epic.trim.material_overlay, trace)
	a.set_look(_look(&"cream"))
	assert_same(a.cloak.material_overlay, trace)
	assert_true(a.cloak.visible)
	assert_null(a.visor.material_overlay)


func test_merged_elites_share_the_mesh_and_keep_their_own_floor_and_hit() -> void:
	var day := ActorViews.new()
	var night := ActorViews.new()
	add_child_autofree(day)
	add_child_autofree(night)
	day.biome_style = &"ruins"
	night.biome_style = &"night_rocks"
	for kind: int in EliteAvatar.HEIGHTS:
		# Compare the prewarmed skeleton with two fresh instances.
		day.elites.prepare_kind(kind, day.enemy_tint, ActorViews.role_glow_energy)
		var first := day._make_actor(kind, false, 0.62)
		var second := day._make_actor(kind, false, 0.62)
		var third := night._make_actor(kind, false, 0.62)
		day.add_child(first)
		day.add_child(second)
		night.add_child(third)
		var a := first.get_meta(&"enemy_avatar") as EliteAvatar
		var b := second.get_meta(&"enemy_avatar") as EliteAvatar
		var c := third.get_meta(&"enemy_avatar") as EliteAvatar
		assert_not_null(a.merged_rig)
		assert_not_null(c.merged_rig)
		var piece := a.hit_pieces()[0] as MeshInstance3D
		var other := c.hit_pieces()[0] as MeshInstance3D
		assert_same(piece.mesh, other.mesh)
		var warm := a.body_looks()[0]
		var cool := c.body_looks()[0]
		assert_same(warm, b.body_looks()[0])
		assert_not_same(warm, cool)
		assert_same(warm.shader, cool.shader)
		assert_eq(warm.get_shader_parameter("zd_region"), -3)
		assert_eq(cool.get_shader_parameter("zd_region"), -2)
		assert_same(piece.get_surface_override_material(0), warm)
		assert_same(other.get_surface_override_material(0), cool)
		day._set_flash(first, true)
		assert_eq(a.hit_look().w, 1.0)
		assert_eq(b.hit_look().w, 0.0)
		assert_eq(c.hit_look().w, 0.0)
		EnemyLooks.light_armor(a, day.biome_style, day._lit_plates)
		assert_same(warm, a.body_looks()[0])
	# Prewarming reparents a skeleton. Let the engine finish its deferred
	# PhysicalBoneSimulator3D cleanup before GUT checks the node count.
	await wait_process_frames(2)
