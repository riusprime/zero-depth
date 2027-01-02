extends GutTest

const Regional := preload("res://src/presentation/world_view/regional_boss_view.gd")


func test_foundry_uses_prepared_rig_only_for_the_first_unbatched_drone() -> void:
	var before := ViewPrefs.enemy_vat
	var views: ActorViews = add_child_autofree(ActorViews.new())
	var w := CombatLab.world()
	var reader := WorldReader.new(w)
	ViewPrefs.enemy_vat = true
	ForgePlateViews.prepare_drone(views, reader)
	assert_null(views._forge_drone)
	ViewPrefs.enemy_vat = false
	ForgePlateViews.prepare_drone(views, reader)
	var spare := views._forge_drone
	assert_not_null(spare)
	if spare != null:
		assert_false(spare.visible)
		assert_false(spare.can_process())
		var id := w.add_enemy(ActorStore.Kind.BOMB_DRONE, Vector2(4, 0))
		views.sync(reader)
		assert_same(views.actor_node(id), spare)
		assert_null(views._forge_drone)
		assert_true(spare.visible)
		assert_true(spare.can_process())
		var second := w.add_enemy(ActorStore.Kind.BOMB_DRONE, Vector2(3, 0))
		views.sync(reader)
		assert_ne(views.actor_node(second), spare)
	ViewPrefs.enemy_vat = before


func test_hidden_sets_become_live_in_spawn_order_without_another_allocation() -> void:
	var vat_before := ViewPrefs.enemy_vat
	var shadow_before := ViewPrefs.enemy_shadows
	ViewPrefs.enemy_vat = true
	ViewPrefs.enemy_shadows = "proxy"
	var views: ActorViews = add_child_autofree(ActorViews.new())
	views.set_process(false)
	var warm: ShaderWarmup = add_child_autofree(ShaderWarmup.new())
	var sw := WorldReader.KIND_SWARMER
	var sp := WorldReader.KIND_SPLITLING
	warm._horde(views, sw)
	warm._horde(views, sp)
	warm._variant(views, sw)
	var crowd := views.vat_crowd
	assert_eq(crowd.count(), 0)
	assert_eq(crowd.looks(), 0)
	assert_eq(crowd._next_index, 0)
	assert_eq(crowd._ready_looks.size(), 2)
	var key := VatBake.look_key(
		sp,
		VariantLooks.cast(sp, views.enemy_tint),
		ActorViews.role_glow_energy,
		views.outline_color
	)
	var body: Dictionary = crowd._ready_looks[key]
	var shadow: Dictionary = crowd._ready_shadows[sp]
	var drive: ImageTexture = body.get("dtex")
	assert_false(body.mmi.visible)
	assert_eq(body.mm.visible_instance_count, 0)
	var w := CombatLab.world()
	w.add_enemy(ActorStore.Kind.SPLITLING, Vector2(3.0, 4.0))
	views.sync(WorldReader.new(w))
	assert_same(crowd._looks[key].mmi, body.mmi)
	assert_same(crowd._shadows[sp].mm, shadow.mm)
	assert_eq(body.index, 0)
	assert_eq(shadow.index, 1)
	assert_true(body.mmi.visible)
	assert_eq(crowd._ready_looks.size(), 1)
	assert_eq(crowd.count(), 1)
	crowd._process(1.0 / 60.0)
	assert_eq(crowd.drawn, 1)
	assert_eq(crowd.shadows_drawn, 1)
	if drive != null:
		assert_same(body.dtex, drive)
		assert_eq(drive.get_height(), VatCrowd.START_CAPACITY)
	ViewPrefs.enemy_vat = vat_before
	ViewPrefs.enemy_shadows = shadow_before


func test_multi_target_impacts_are_prepared_within_the_live_limits() -> void:
	assert_eq(PackPrefill.count(HitPack.SLASH), 12)
	assert_eq(PackPrefill.count(HitPack.IMPACT_PLAIN), 6)
	assert_eq(PackPrefill.count(HitPack.HIT_PLAIN), 6)


func test_status_preview_and_first_hit_share_the_live_texture() -> void:
	var warm := ShaderWarmup.new()
	add_child_autofree(warm)
	warm._draw_badge()
	var sample := warm.get_child(0)
	assert_eq(sample.get_child_count(), 2)
	var live := Node3D.new()
	add_child_autofree(live)
	var icons := StatusBadges.new(live, 1.0)
	icons.update({&"burn": 1}, Vector3.RIGHT)
	assert_same((live.get_child(0) as Sprite3D).texture, (sample.get_child(0) as Sprite3D).texture)
	assert_eq(icons.shown(&"burn"), 1)
	assert_ne((sample.get_child(1) as Label3D).text, (live.get_child(1) as Label3D).text)


func test_opening_shield_reuses_the_hidden_shell_and_resets_its_fade() -> void:
	var w := BossLab.world()
	var i := BossLab.ready_boss(w, &"gatekeeper", Vector2.ZERO)
	var id := w.actors.ids[i]
	w.actors.set_pos(0, Vector2(9, 0))
	w.actors.hp[0] = 1 << 20
	var reader := WorldReader.new(w)
	var shields := BossShieldView.new()
	add_child_autofree(shields)
	var kind := WorldReader.KIND_GATEKEEPER
	shields.prepare(PackedInt32Array([kind, kind]))
	var first: Node3D = shields._spares[kind].shell
	assert_false(first.visible)
	assert_eq(shields.count(), 0)
	BossLab.start(w, i, &"rock_rings")
	w.step(InputFrame.new())
	shields.sync(reader)
	assert_true(first.visible)
	assert_same(first, shields._shells[id].shell)
	shields._process(0.2)
	assert_eq(float(shields._shells[id].shown), 1.0)
	CombatLab.until(
		w,
		func(x: World) -> bool:
			return x.actors.state[x.actors.index_of(id)] == EnemyAi.State.RECOVER
	)
	shields.sync(reader)
	assert_false(first.visible)
	var next := shields._take(kind)
	assert_same(first, next.shell)
	assert_eq(float(next.shown), 0.0)


func test_extra_eggs_grow_the_pool_and_share_code_without_sharing_glow() -> void:
	var view := BossSignatureViews.new()
	add_child_autofree(view)
	var kinds := PackedInt32Array([WorldReader.KIND_BROOD_MOTHER])
	view.prepare(kinds)
	view.prepare(kinds)
	assert_eq(view._idle.size(), view.PREPARED_EGGS)
	for item in view._idle:
		assert_false(item.node.visible)
	var eggs: Array[Dictionary] = []
	for i in view.PREPARED_EGGS + 2:
		eggs.append(view._take_egg(i))
	assert_true(view._idle.is_empty())
	var first: ShaderMaterial = eggs[0].mat
	first.set_shader_parameter("glow", 0.55)
	for i in range(1, eggs.size()):
		var mat: ShaderMaterial = eggs[i].mat
		assert_same(mat.shader, first.shader)
		assert_ne(mat, first)
		assert_ne(mat.get_shader_parameter("glow"), 0.55)
		assert_eq(int(eggs[i].seed), i)
		assert_true(eggs[i].node.visible)


func test_regional_targets_stay_hidden_until_the_live_state_arrives() -> void:
	var view := Regional.new()
	add_child_autofree(view)
	for id: StringName in [Regional.BELL, Regional.TREE, Regional.MANTA]:
		view.prepare(id)
		var target: Node3D = view._sites[0].base
		view.prepare(id)
		assert_same(view._sites[0].base, target)
		assert_false(view.visible)
		assert_eq(view._sites.size(), 2)
		for site in view._sites:
			assert_false(site.base.visible)
	await get_tree().process_frame  # Flush the previous region's queued targets.


func test_guardian_draws_use_prepared_models_without_advancing_dormant_trails() -> void:
	var shots := preload("res://src/presentation/world_view/guardian_bolts.gd").new()
	var kinds := PackedInt32Array([WorldReader.KIND_SWARMER, WorldReader.KIND_SILK_LEVIATHAN])
	shots.prepare(kinds)
	shots.prepare(kinds)
	shots.advance(135)
	assert_true(shots._wake.is_empty())
	var first := shots.warm_looks()
	assert_eq(first.size(), 3)
	assert_true(shots._sparks.is_empty())
	var n := shots.make(kinds[1])
	add_child_autofree(n)
	assert_same(n.get_node("Bolt").mesh, first[0][0])
	assert_same(n.get_node("Trail").material_override, first[1][1])
	assert_same(first[2][1].shader, FxTextures.shader(shots.BURST))
	assert_true(shots.recycle(n))
	assert_same(shots.make(kinds[1]), n)
	assert_true(n.visible)
	assert_null(shots.make(kinds[0]))


func test_warmed_ordinary_boss_is_parked_and_taken_once() -> void:
	var view := WorldViewRoot.new()
	add_child_autofree(view)  # Attach the utility nodes on ready, as they do during a load.
	var biome: BiomeDefinition = SharedContent.repo().get_def(&"biomes", &"ruins")
	var q := ViewBuildQueue.new()
	view.queue_pools(q, WorldReader.new(BossLab.world()), biome.palette, false)
	q.run_all()
	var source := Node3D.new()
	autofree(source)
	var bodies: Array[BossAvatar] = []
	var kind := WorldReader.KIND_GATEKEEPER
	var kinds := PackedInt32Array([WorldReader.KIND_SWARMER, kind])
	ShaderWarmup.prepare_bosses(kinds, bodies)
	assert_eq(bodies.size(), 1)
	var body := bodies[0]
	source.add_child(body)
	assert_true(view.encounter_bosses.is_empty())
	view._keep_champions(bodies, kinds)
	assert_same(body.get_parent(), view.actors)
	assert_false(view.actors.get_children().has(body))
	assert_true(view.actors.get_children(true).has(body))
	assert_false(body.visible)
	assert_eq(body.process_mode, Node.PROCESS_MODE_DISABLED)
	var live := view.actors.bosses.take(kind)
	autofree(live)
	assert_same(live, body)
	assert_true(live.visible)
	assert_true(live.is_processing())
	assert_false(view.actors.get_children(true).has(live))
	assert_true(view.actors.bosses._stock.is_empty())
