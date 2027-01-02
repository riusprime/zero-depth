extends GutTest
## World, map, sound and prompt all agree on the exact moment of discovery.


func _view(w: World) -> WorldViewRoot:
	var biome: BiomeDefinition = SharedContent.repo().get_def(&"biomes", &"ruins")
	var v := WorldViewRoot.new()
	v.stage.mood = biome.mood
	add_child_autofree(v)
	v.setup(WorldReader.new(w), biome.palette, 60.0)
	return v


func test_the_cracked_wall_its_room_and_the_markings() -> void:
	var w := CrackLab.world(&"blade")
	assert_not_null(w, "a floor with a cracked wall")
	if w == null:
		return
	w.step(InputFrame.new())
	var v := _view(w)
	var reader := v.reader
	var bv := v.breakables
	assert_not_null(bv, "the view is built")
	assert_true(bv.wall.visible, "the wall stands")
	assert_false(bv.rubble.visible, "no rubble yet")
	assert_eq(bv.stone.multimesh.mesh.get_surface_count(), 1)
	assert_eq(bv.stone.multimesh.visible_instance_count, 1)
	assert_true(bv.stone.is_visible_in_tree())
	assert_eq(bv.fall, 0.0)
	assert_false(bv._throat.visible, "no beacon from a distance")
	assert_true(
		bv.wall.get_parent().has_meta(ShaderWarmup.WARM_META), "the wall and rubble warmed at load"
	)
	for n in v.stage.hidden_nodes:
		assert_true(
			n.has_meta(ShaderWarmup.WARM_META), "the hidden room's %s warmed at load" % n.name
		)
	assert_false(bv.revealed)
	var held := 0
	for n in v.stage.hidden_nodes:
		assert_false(n.visible, "%s out of sight" % n.name)
		held += 1
	assert_gt(held, 0, "its ground and walls are held back")
	var reward := v.rewards.node_of(w.breakables.crack_reward_id)
	assert_false(reward.visible, "its reward unseen")
	var st := MinimapState.new()
	st.update(reader)
	assert_true(st.hidden.has(w.floor_layout.crack_room), "the minimap leaves it out")
	assert_not_null(v.markings, "the rune markings are drawn")
	assert_eq(v.markings.spots.size(), reader.secret_doors().size(), "one by each secret's doorway")
	var door := w.floor_layout.door_centers[w.floor_layout.crack_door]
	var near := false
	for q in v.markings.spots:
		near = near or Kin.length(q - door) < 4.0
	assert_true(near, "one near the cracked wall")
	var cues := AudioEvents.new()
	cues.prime(reader)
	var hint: InteractPromptHud = add_child_autofree(InteractPromptHud.new())
	hint.sync(reader)
	assert_false(reader.crack_in_reach())
	CrackLab.face_wall(w, 3.8)
	bv._process(0.5)
	assert_true(bv._throat.visible, "the seam catches light before the prompt is in reach")
	assert_between(bv.shine, 0.01, 0.99)
	assert_false(reader.crack_in_reach())
	assert_true(st.hidden.has(w.floor_layout.crack_room))
	CrackLab.face_wall(w, 1.1)
	bv._process(0.5)
	assert_true(bv._throat.visible, "the recessed stone catches the light up close")
	assert_true(reader.crack_in_reach())
	hint.sync(reader)
	assert_eq(hint.prompt_text(), tr("CRACK_DASH"))
	assert_eq(hint._prompt._action, &"dash", "the glyph follows dash remapping")
	CrackLab.skill(w)
	v.sync()
	assert_true(bv.wall.visible)
	assert_false(_ids(cues.collect(reader)).has(&"wall_break"))
	CrackLab.dash(w)
	v.sync()
	hint.sync(reader)
	assert_false(reader.crack_in_reach())
	assert_eq(hint.prompt_text(), "")
	bv._process(0.18)
	if not ViewPrefs.reduced_motion:
		assert_between(bv.fall, 0.19, 0.5)
	bv._process(0.8)
	assert_eq(bv.fall, 1.0)
	assert_false(bv._throat.visible)
	assert_true(_ids(cues.collect(reader)).has(&"wall_break"), "it breaks with a crash")
	assert_false(bv.wall.visible, "the wall is gone")
	assert_true(bv.rubble.visible, "rubble in its place")
	assert_true(bv.revealed, "the room comes into sight")
	assert_true(reward.visible, "its reward too")
	st.update(reader)
	assert_false(st.hidden.has(w.floor_layout.crack_room))


func test_containers_and_barrels() -> void:
	var w := CrackLab.world(&"blade", false)
	if w == null:
		return
	var b := w.breakables
	var at := w.floor_layout.start_pos + Vector2(0.0, 3.0)
	b.add(at, Breakables.Kind.CRATE, 0, 0, 0)
	b.add(at + Vector2(6.0, 0.0), Breakables.Kind.EXPLOSIVE, 0, 0, 0)
	var crate := b.pos.size() - 2
	var barrel := b.pos.size() - 1
	var v := _view(w)
	var reader := v.reader
	var bv := v.breakables
	assert_eq(bv.props.size(), b.pos.size(), "every prop drawn")
	assert_true(bv.props[crate].visible)
	var cues := AudioEvents.new()
	cues.prime(reader)
	Breakables.hit(w, crate)
	v.sync()
	assert_false(bv.props[crate].visible, "the crate breaks")
	assert_gt(bv.fx_count(), 0, "into chips")
	assert_true(_ids(cues.collect(reader)).has(&"container_break"), "with a crack")
	Breakables.hit(w, barrel)
	w.step(InputFrame.new())
	v.sync()
	assert_true(_ids(cues.collect(reader)).has(&"barrel_fuse"), "the fuse hisses")
	var blinks := 0
	var was := bv.fuse_glow[barrel]
	var thud := false
	var heard: Array = []
	for k in 70:
		w.step(InputFrame.new())
		v.sync()
		heard.append_array(_ids(cues.collect(reader)))
		if bv.fuse_glow[barrel] > was:
			blinks += 1
		was = bv.fuse_glow[barrel]
		thud = thud or bv.blasted
	assert_gt(blinks, 5, "the fuse light blinks while it burns")
	assert_true(heard.has(&"barrel_blast"), "the blast is heard")
	assert_true(thud, "and felt")
	assert_false(bv.props[barrel].visible, "the barrel is gone")


func test_device_models_follow_the_actual_container_style_and_keep_first_sync() -> void:
	var w := World.new(5, PlayerTable.starting_values(), Vector2.DOWN)
	w.breakables = Breakables.new()
	for kind: int in Breakables.Kind.values():
		w.breakables.add(Vector2(kind, 0), kind, 0, 0, 0)
	w.breakables.add(Vector2(4, 0), Breakables.Kind.CRATE, 0, 0, 0)
	w.breakables.broken[0] = 1
	w.breakables.fuse_tick[3] = 0
	var reader := WorldReader.new(w)
	var stage := StageView.new()
	add_child_autofree(stage)
	var saved_models := ShopModels._cache
	var saved_parts := ShopModels._parts
	ShopModels._cache = {}
	ShopModels._parts = {}
	for biome: StringName in InteractionLooks.REGIONS:
		stage.prop_style = biome
		assert_true(FloorDevices.model_ids(reader, stage).is_empty())
		_check_container_setup(reader, stage)
	var skipped_models := ShopModels._cache.is_empty() and ShopModels._parts.is_empty()
	stage.prop_style = &"ruins"
	var ids := FloorDevices.model_ids(reader, stage)
	ViewWarmup.warm_devices(ids)
	var loaded := ShopModels._cache.keys()
	var split := ShopModels._parts.keys()
	_check_container_setup(reader, stage)
	ShopModels._cache = saved_models
	ShopModels._parts = saved_parts
	assert_true(skipped_models, "regional fittings never read container models")
	assert_eq(Array(ids), BreakablesView.MODELS, "each kind once, in first-use order")
	assert_eq(loaded, BreakablesView.MODELS)
	assert_eq(split, [&"explosive_barrel"])


func _check_container_setup(reader: WorldReader, stage: StageView) -> void:
	var view := BreakablesView.new()
	add_child_autofree(view)
	view.setup(reader, stage, Color())
	assert_eq(view.props.size(), 5)
	for i in view.props.size():
		assert_eq(String(view.props[i].name), "Breakable%d" % i)
		assert_eq(view.props[i].visible, i != 0)
	assert_false(view.blasted)
	assert_eq(view.fuse_glow[3], 1.0)


func test_device_models_skip_baked_masonry_and_include_the_kit_fortune_body() -> void:
	var w := World.new(5, PlayerTable.starting_values(), Vector2.DOWN)
	var reader := WorldReader.new(w)
	var stage := StageView.new()
	add_child_autofree(stage)
	assert_true(FloorDevices.model_ids(reader, stage).is_empty())
	w.breakables = Breakables.new()
	w.breakables.crack_max = 1
	w.shrine = ShrineState.new()
	w.shrine.entry = 0
	w.shrine.kind = ShrineTable.Kind.BLOOD
	w.shrine.fountain_entry = 1
	stage.prop_style = &"belfry"
	var regional := [&"shrine_blood"]
	assert_eq(Array(FloorDevices.model_ids(reader, stage)), regional)
	stage.prop_style = &"ruins"
	w.shrine.kind = ShrineTable.Kind.CHAOS
	var plain := [&"shrine_chaos", &"healing_fountain"]
	assert_eq(Array(FloorDevices.model_ids(reader, stage)), plain)
	w.shrine = null
	w.breakables = null
	w.gamble_id = 1
	assert_true(FloorDevices.model_ids(reader, stage).is_empty())
	stage.mood = BiomeMood.new()
	assert_eq(Array(FloorDevices.model_ids(reader, stage)), [&"shrine_fortune"])


func _ids(reqs: Array) -> Array:
	var out: Array = []
	for q: Array in reqs:
		out.append(q[0])
	return out
