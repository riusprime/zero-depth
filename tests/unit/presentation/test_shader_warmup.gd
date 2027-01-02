extends GutTest
## v0.8.0 HR (owner O89: no fps drops "during the fun part of the game"): the floor's effect, attack and enemy shaders
## are drawn once, tiny, behind the loading cover (ShaderWarmup): the view's hidden pool pieces, the first-use
## materials and one enemy of each horde kind, then the warm-up goes. And the MSAA switch touches the game's window
## only (RenderSwitches).


func _view() -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var quad := QuadMesh.new()
	var hidden := MeshInstance3D.new()  # a pool slot waiting for its first use
	hidden.mesh = quad
	var fx := ShaderMaterial.new()  # an effect's own shader
	fx.shader = Shader.new()
	fx.shader.code = "shader_type spatial;"
	hidden.material_override = fx
	hidden.visible = false
	root.add_child(hidden)
	var model := MeshInstance3D.new()  # a hidden model piece on a StandardMaterial3D: no proxy
	model.mesh = quad
	model.material_override = StandardMaterial3D.new()
	model.visible = false
	root.add_child(model)
	var shown := MeshInstance3D.new()  # drawn already: no proxy
	shown.mesh = quad
	root.add_child(shown)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = 8
	mm.visible_instance_count = 0  # an effects pool showing nothing yet
	var pool := MultiMeshInstance3D.new()
	pool.multimesh = mm
	pool.material_override = StandardMaterial3D.new()
	root.add_child(pool)
	var marked := Node3D.new()  # v0.10.5: a WARM_META node: its StandardMaterial3D pieces, shown or not, are drawn
	marked.set_meta(ShaderWarmup.WARM_META, true)
	root.add_child(marked)
	for vis in [true, false]:
		var piece := MeshInstance3D.new()
		piece.mesh = quad
		piece.material_override = StandardMaterial3D.new()
		piece.visible = vis
		marked.add_child(piece)
	var actors := ActorViews.new()
	root.add_child(actors)
	return [root, cam, actors]


func test_the_warmup_draws_hidden_pieces_first_use_materials_and_each_horde_kind() -> void:
	if not RenderSwitches.SHADER_WARMUP:
		pass_test("switched off")
		return
	var v := _view()
	var w := ShaderWarmup.build(v[0], v[1], v[2])
	assert_not_null(w)
	autofree(w)
	assert_eq(
		w.hidden_proxies,
		4,
		"the hidden effect slot, the empty pool and the marked node's two pieces, not the drawn mesh or the model piece"
	)
	assert_gt(w.lazy_proxies, 5, "the hero pulse, fireball and boss strike shaders at least")
	assert_eq(w.enemies, ShaderWarmup.HORDE_KINDS.size() + 2, "and a Charger and a Hatchling")
	assert_lt(w.global_transform.basis.get_scale().x, 0.01, "well under a pixel")
	for c in w.get_children():
		if c is GeometryInstance3D:
			assert_eq(
				(c as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)


func test_the_warmup_goes_after_a_few_frames_with_its_camera() -> void:
	if not RenderSwitches.SHADER_WARMUP:
		pass_test("switched off")
		return
	var v := _view()
	var w := ShaderWarmup.build(v[0], v[1], v[2])
	for k in ShaderWarmup.FRAMES:
		w._process(1.0 / 60.0)
	assert_false(w.is_queued_for_deletion(), "still drawing")
	w._process(1.0 / 60.0)
	assert_true(w.is_queued_for_deletion(), "gone after its frames")


func test_power_pass_draws_behind_the_cover_and_owns_only_its_samples() -> void:
	var v := _view()
	var root: Node3D = v[0]
	var cam: Camera3D = v[1]
	var original := ShaderWarmup._layer(&"ShaderWarmup", cam)
	autofree(original)
	var q := ViewBuildQueue.new()
	var old := ShaderWarmup.Powers._shown
	ShaderWarmup.Powers._shown = false
	ShaderWarmup.Powers.build()
	original._draw_power_pass(root, q)
	var effects := root.get_parent().get_node("PowerWarmup") as ShaderWarmup
	assert_not_null(effects)
	assert_eq(original.power_proxies, 0)
	assert_eq(original.get_child_count(), 0)
	assert_eq(effects.power_proxies, 10)
	assert_eq(effects.get_child_count(), effects.power_proxies)
	assert_lt(effects.global_transform.basis.get_scale().x, 0.01)
	assert_false(effects.is_processing())
	for part: Node3D in effects.get_children():
		assert_false(part.is_visible_in_tree())
	q.run_all()
	assert_true(effects.is_processing())
	for part: Node3D in effects.get_children():
		assert_true(part.is_visible_in_tree())
	for i in ShaderWarmup.FRAMES:
		effects._process(1.0 / 60.0)
	assert_false(ShaderWarmup.Powers._shown)
	effects._process(1.0 / 60.0)
	assert_true(effects.is_queued_for_deletion())
	assert_true(ShaderWarmup.Powers._shown)
	assert_false(original.is_queued_for_deletion())
	ShaderWarmup.Powers._shown = old


func test_synchronous_tool_keeps_power_samples_under_the_main_warmup() -> void:
	var v := _view()
	var original := ShaderWarmup._layer(&"ShaderWarmup", v[1])
	autofree(original)
	var q := ViewBuildQueue.new()
	ShaderWarmup.Powers.build()
	original._queue_powers(v[0], q)
	assert_eq(original.power_proxies, 10)
	assert_eq(original.get_child_count(), original.power_proxies)
	assert_true(q.done())


func test_the_msaa_switch_leaves_a_tools_own_viewport_alone() -> void:
	var vp := SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_4X
	add_child_autofree(vp)
	RenderSwitches.apply_viewport(vp)
	assert_eq(vp.msaa_3d, Viewport.MSAA_4X, "a tool's SubViewport keeps its MSAA")
	var before := get_tree().root.msaa_3d
	RenderSwitches.apply_viewport(get_tree().root)
	var want := Viewport.MSAA_DISABLED if RenderSwitches.MSAA_OFF else RenderSwitches.OLD_MSAA
	assert_eq(get_tree().root.msaa_3d, want, "the game's window")
	get_tree().root.msaa_3d = before


func test_the_warmup_draws_the_floors_bosses() -> void:
	if not RenderSwitches.SHADER_WARMUP:
		pass_test("switched off")
		return
	var v := _view()
	var kinds := PackedInt32Array(
		[WorldReader.KIND_GATEKEEPER, WorldReader.KIND_TWIN_WARDEN, WorldReader.KIND_SWARMER]
	)
	var w := ShaderWarmup.build(v[0], v[1], v[2], kinds)
	autofree(w)
	assert_eq(
		w.bosses,
		2,
		"each boss kind of the floor, as ActorViews builds it; a non-boss kind is skipped"
	)
	var bodies := w.get_children().filter(func(c: Node) -> bool: return c is BossAvatar)
	assert_eq(bodies.size(), 2)
	assert_true(bodies[0] is GatekeeperAvatar, "the body the fight shows")
	assert_eq(ShaderWarmup.build(v[0], v[1], v[2]).bosses, 0, "no boss kinds given: none")


func test_surface_reads_only_reuse_immutable_imports() -> void:
	var model := EnemyModels.get_model(&"splitter")
	var mesh: Mesh = model.parts.values()[0].mesh
	var source := EnemyModels.surface_arrays(mesh, 0)
	assert_true(is_same(source, EnemyModels.surface_arrays(mesh, 0)))
	assert_true(source == mesh.surface_get_arrays(0))
	var generated := BoxMesh.new()
	var before := EnemyModels.surface_arrays(generated, 0)
	generated.size = Vector3.ONE * 3.0
	assert_false(before == EnemyModels.surface_arrays(generated, 0))
	EnemyModels.clear_cache()
	assert_false(EnemyModels._surfaces.has(mesh))


func test_queued_actor_bakes_preserve_mesh_data_and_hand_off_bosses() -> void:
	if not RenderSwitches.SHADER_WARMUP:
		pass_test("switched off")
		return
	var old_vat := ViewPrefs.enemy_vat
	var old_shadows := ViewPrefs.enemy_shadows
	ViewPrefs.enemy_vat = true
	ViewPrefs.enemy_shadows = "proxy"
	var v := _view()
	var actors := v[2] as ActorViews
	actors.enemy_tint = Color(0.52, 0.39, 0.22, 0.21)
	var glow := ActorViews.role_glow_energy
	var sample := [
		WorldReader.KIND_MINE_LAYER, WorldReader.KIND_ROOTBINDER, WorldReader.KIND_ECHO_WARDEN
	]
	var meshes := {}
	var shadows := {}
	var poses := {}
	var chargers := [WorldReader.KIND_CHARGER, WorldReader.KIND_HATCHLING]
	for kind: int in ShaderWarmup.HORDE_KINDS + chargers + SoloVat.KINDS:
		if VatCrowd.supports(kind):
			poses[kind] = VatBake.pose_for(kind).data
	for kind: int in sample:
		var tint := VariantLooks.cast(kind, actors.enemy_tint)
		var mesh := VatBake.mesh_for(kind, tint, glow, actors.outline_color)
		meshes[kind] = mesh.surface_get_arrays(0)
		if not VatCrowd.VARIANT_KINDS.has(kind):
			shadows[kind] = VatCrowd.shadow_mesh(kind).surface_get_arrays(0)
	VatBake.clear_cache()
	EnemyShadows.clear_cache()
	RigMerge.clear_cache()
	var q := ViewBuildQueue.new()
	q.add("queue_actor_bakes", ShaderWarmup.queue_actor_bakes.bind(q, actors))
	while not q.step(4.0):
		await get_tree().process_frame
	assert_true(q.ms.has("actor_bakes"))
	for kind: int in poses:
		assert_true(VatBake._kind_keys.has(kind), "prebaked pose %s" % kind)
		assert_true(VatBake.pose_for(kind).data == poses[kind], "same pose table %s" % kind)
	for kind: int in sample:
		var tint := VariantLooks.cast(kind, actors.enemy_tint)
		var key := VatBake.look_key(kind, tint, glow, actors.outline_color)
		assert_true(VatBake._meshes.has(key), "warm before first sync, kind %s" % kind)
		var mesh := VatBake.mesh_for(kind, tint, glow, actors.outline_color)
		assert_true(mesh.surface_get_arrays(0) == meshes[kind], "same mesh and material data")
		if shadows.has(kind):
			assert_true(EnemyShadows.has_proxy(kind))
			assert_true(VatCrowd.shadow_mesh(kind).surface_get_arrays(0) == shadows[kind])
	var kinds := PackedInt32Array([WorldReader.KIND_GRAFTHEART, WorldReader.KIND_GATEKEEPER])
	var draws := ViewBuildQueue.new()
	var w := ShaderWarmup.build(v[0], v[1], actors, kinds, draws)
	while not draws.step(4.0):
		await get_tree().process_frame
	autofree(w)
	assert_eq(w.bosses, 2)
	assert_eq(w.hidden_proxies, 4)
	assert_eq(w.enemies, ShaderWarmup.HORDE_KINDS.size() + 2)
	assert_true(w.is_inside_tree())
	ViewPrefs.enemy_vat = old_vat
	ViewPrefs.enemy_shadows = old_shadows


func test_retained_programs_have_distinct_modes_and_no_per_floor_resources() -> void:
	const Programs := preload("res://src/presentation/world_view/floor_programs.gd")
	var seen := {}
	var keys: Array[StringName] = []
	var styles := Programs.HALL_STYLES + Programs.STYLES
	for style: Array in styles:
		for option: Dictionary in style:
			for key: StringName in option:
				if not keys.has(key):
					keys.append(key)
	for style: Array in styles:
		var material := Programs.sample(style)
		for option: Dictionary in style:
			for key: StringName in option:
				assert_eq(material.get(key), option[key], String(key))
		var values := []
		for key: StringName in keys:
			values.append(material.get(key))
		assert_false(seen.has(values), "each program needs at most one sample")
		seen[values] = true
		assert_null(material.next_pass)
		for slot in BaseMaterial3D.TEXTURE_MAX:
			assert_null(material.get_texture(slot), "texture slots must stay empty")
	assert_true(seen.size() > 0)


func test_regional_programs_warm_once_per_queue_in_small_groups() -> void:
	const Region := preload("res://src/presentation/world_view/regional_boss_view.gd")
	var one := ViewBuildQueue.new()
	var both := ViewBuildQueue.new()
	var kinds := PackedInt32Array([WorldReader.KIND_GRAFTHEART])
	BossSignatureViews.queue_materials(one, kinds)
	kinds.append(WorldReader.KIND_GRAFTHEART)
	BossSignatureViews.queue_materials(both, kinds)
	assert_gt(one.size(), 1)
	assert_eq(one.size(), both.size())
	one.run_all()
	both.run_all()
	for code: String in Region.shader_sources():
		assert_true(FxTextures._shaders.has(code))
	assert_true(both.done())


func test_pack_prefill_collects_the_last_requested_scene_before_first_use() -> void:
	var scenes := PackFx._scenes
	var requested := PackFx._requested
	var queued := PackFx._queued
	var mode := PackFx._background_reads
	var path := PackFx.scene_path_of(&"explosion_fire_a")
	PackFx._scenes = {}
	PackFx._requested = {}
	PackFx._queued = {path: true}
	PackFx._background_reads = true
	assert_false(PackFx.scenes_ready(&"explosion_fire_a"))
	var q := ViewBuildQueue.new()
	q.add("effects", PackPrefill.wait_for_reads.bind(q))
	while not q.step(1.0):
		await get_tree().process_frame
	assert_false(PackFx.requests_queued())
	assert_true(PackFx.scenes_ready(&"explosion_fire_a"))
	assert_true(PackFx._scenes.has(path))
	var result := PackFx.scene_at(path)
	assert_not_null(result)
	assert_eq(PackFx.background_workers(), 0)
	PackFx.finish_reads()
	assert_same(PackFx.scene_at(path), result)
	PackFx._scenes = scenes
	PackFx._requested = requested
	PackFx._queued = queued
	PackFx._background_reads = mode
