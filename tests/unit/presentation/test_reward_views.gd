extends GutTest
## v0.3.0 E presentation: altar and chest models (flash-safe glow), the chest's price tag, shard gems flying to the
## player, the HUD counter and prompt, and the 3-card pick panel (rarity frames, keys, pad, mouse, cancel).

var _items: Array[ItemTable] = []


func before_all() -> void:
	_items = ContentCompiler.compile_items(ContentRepository.load_all())


func _world() -> World:
	var w := World.new(9, PlayerTable.starting_values())
	w.set_enemy_tables(CombatLab.tables())
	w.set_item_tables(_items)
	return w


func _open(w: World) -> void:
	var f := InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT)
	w.step(f)


func _glow_materials(n: Node) -> Array:
	var out := []
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var mat := m.material_override as StandardMaterial3D
		if mat != null and mat.emission_enabled:
			out.append(mat)
	return out


func test_altars_and_chests_are_built_and_removed_with_the_sim() -> void:
	var w := _world()
	var altar := w.add_reward(RewardStore.Kind.ALTAR, Vector2(5, 0), 0)
	var chest := w.add_reward(RewardStore.Kind.CHEST, Vector2(1, 1), 40)
	var r := WorldReader.new(w)
	var v := RewardViews.new()
	add_child_autofree(v)
	v.sync(r)
	assert_eq(v.count(), 2)
	assert_gt(_glow_materials(v.node_of(altar)).size(), 0, "the altar's rune glows")
	assert_gt(_glow_materials(v.node_of(chest)).size(), 0, "the chest's lock glows")
	var label := v.price_label(chest)
	assert_not_null(label, "a chest has a price tag")
	assert_null(v.price_label(altar), "an altar has none")
	assert_true(label.visible, "near: the price shows")
	assert_eq(label.text, "40")
	assert_eq(label.modulate, RewardViews.PRICE_POOR, "red while you can't afford it")
	w.shards = 40
	v.sync(r)
	assert_eq(label.modulate, RewardViews.PRICE_OK)
	w.actors.set_pos(0, Vector2(20, 20))
	v.sync(r)
	assert_false(label.visible, "far: hidden")
	w.rewards.remove_at(w.rewards.index_of(altar))
	v.sync(r)
	assert_eq(v.count(), 1, "a consumed reward disappears")


func test_glow_is_flash_safe() -> void:
	# Emission is on from creation and stays on; only energies animate (never toggle emission_enabled).
	var w := _world()
	w.add_reward(RewardStore.Kind.ALTAR, Vector2(1, 0), 0)
	w.add_reward(RewardStore.Kind.CHEST, Vector2(-1, 0), 40)
	var v := RewardViews.new()
	add_child_autofree(v)
	var r := WorldReader.new(w)
	v.sync(r)
	var before := _glow_materials(v).size()
	for k in 30:
		v.sync(r)
		v._process(1.0 / 60.0)
	assert_eq(_glow_materials(v).size(), before)


func test_a_refused_chest_shakes() -> void:
	var w := _world()
	var chest := w.add_reward(RewardStore.Kind.CHEST, Vector2(1, 0), 40)
	var v := RewardViews.new()
	add_child_autofree(v)
	var r := WorldReader.new(w)
	v.sync(r)
	_open(w)
	assert_eq(w.reward_denied_id, chest)
	v.sync(r)
	v._process(0.05)
	var body: Node3D = v.node_of(chest).get_meta(&"body")
	assert_ne(body.position.x, 0.0, "it shakes")


## v0.10.5 O7b (owner P6): a kill's shards lie on the floor as a gem cluster, nothing flies; walking up pulls the
## cluster into the hero (PULL_S) and it vanishes.
func test_kill_shards_lie_on_the_floor_until_the_hero_takes_them() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var s := ShardViews.new()
	add_child_autofree(s)
	s.sync(r)
	w.add_enemy(ActorStore.Kind.WARDEN, Vector2(4, 0))
	var i := w.actors.size() - 1
	w.actors.dead[i] = 1
	w.step(InputFrame.new())
	s.sync(r)
	assert_eq(s.count(), 0, "no gems fly")
	assert_eq(s.drop_count(), 1, "a cluster lies at the body")
	for k in 120:
		s._process(1.0 / 60.0)
	assert_eq(s.drop_count(), 1, "and stays")
	w.actors.set_pos(0, Vector2(4, 0))
	w.step(InputFrame.new())
	s.sync(r)
	assert_eq(s.drop_count(), 0)
	assert_eq(s.pulled_count(), 1, "taken: pulled into the hero")
	for k in 12:
		s._process(1.0 / 60.0)
	assert_eq(s.pulled_count(), 0, "gone within 0.2 s")


func test_instant_shards_still_fly_to_the_player() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	var s := ShardViews.new()
	add_child_autofree(s)
	s.sync(r)
	var me := w.actors.ids[0]
	var e := w.emit_event(SimEvent.Kind.SHARDS, me, me, me, Vector2(4, 0))
	e.amount = 6
	s.sync(r)
	assert_eq(s.count(), 6, "a gem per shard")
	for k in 120:
		s._process(1.0 / 60.0)
	assert_eq(s.count(), 0, "they reached the player and vanished")


func test_hud_counter_and_prompt() -> void:
	var w := _world()
	var hud := Hud.new()
	add_child_autofree(hud)
	var r := WorldReader.new(w)
	hud.sync(r)
	assert_eq(hud.shard_text(), "0")
	assert_eq(hud.prompt_text(), "")
	w.add_reward(RewardStore.Kind.CHEST, Vector2(1, 0), 40)
	w.shards = 12
	hud.sync(r)
	assert_eq(hud.shard_text(), "12")
	assert_eq(hud.prompt_text(), tr("REWARD_OPEN_CHEST") % 40)
	assert_true(hud.prompt_poor())
	w.shards = 45
	hud.sync(r)
	assert_eq(hud.prompt_text(), tr("REWARD_OPEN_CHEST") % 40)
	assert_false(hud.prompt_poor())
	_open(w)
	hud.sync(r)
	assert_eq(hud.prompt_text(), "", "no prompt while choosing")
	assert_true(hud.pick_panel().is_open())


func test_the_pick_panel_shows_the_offer_with_rarity_frames() -> void:
	var w := _world()
	var common := []
	var rare := -1
	for k in w.item_tables.size():
		# A stale offer is replaced on approach. Give the panel three live cards.
		if not ItemPool.usable(w, k) or not CardLevels.can_take(w, k):
			continue
		if w.item_tables[k].rarity == ItemTable.RARE:
			rare = k
		elif w.item_tables[k].rarity == ItemTable.COMMON and common.size() < 2:
			common.append(k)
	assert_gt(rare, -1, "the data has a rare item")
	assert_eq(common.size(), 2)
	if rare < 0 or common.size() != 2:
		return
	# v0.8.0 N7 (owner O61): only an altar offers a choice now (a chest deals one card: test_reward_cards.gd).
	w.add_reward(RewardStore.Kind.ALTAR, Vector2(1, 0), 0)
	# Force the offer so a rare item is in it (the draw itself is tested in the sim).
	w.rewards.set_offer(0, PackedInt32Array([common[0], rare, common[1]]))
	_open(w)
	var r := WorldReader.new(w)
	assert_eq(r.choice_items(), PackedInt32Array([common[0], rare, common[1]]))
	var p := PickPanel.new()
	add_child_autofree(p)
	p.sync(r)
	assert_true(p.is_open())
	assert_eq(p.card_count(), 3)
	assert_eq(p.title_text(), tr("PICK_TITLE_ALTAR"))
	assert_eq(p.slot(0).rarity_color(), PickSlot.COMMON)
	assert_eq(p.slot(1).rarity_color(), PickSlot.RARE, "a rare item has the rare (blue) mark")
	for k in 3:  # v0.8.0 MU: a stone tablet in the card family's colour; rarity is the gem and the glow
		var box := p.slot(k).panel_box()
		assert_true(box is StoneBox, "card %d: a carved stone tablet" % k)
		assert_ne(
			box.inlay, PickSlot.RARE, "card %d: rarity is the gem and glow, not the groove" % k
		)
		var id := r.item_id(r.choice_items()[k])
		assert_eq(
			p.slot(k).colour_id(),
			CardFrames.frame_of(CardFrames.family(id, p.slot(k).face_type())),
			"card %d colour" % k,
		)
	assert_eq(p.slot(1).card.gem.color, PickSlot.RARE, "the rare card's gem")
	assert_gt(p.slot(1).card.glow_alpha(), p.slot(2).card.glow_alpha(), "the rare card glows more")
	assert_eq(p.slot(1).card.title_text(), tr(r.item_name_key(rare)))
	assert_true(p.slot(0).focused, "the first card has the focus")


func test_the_pick_panel_sends_picks_and_cancels() -> void:
	var w := _world()
	w.add_reward(RewardStore.Kind.ALTAR, Vector2(1, 0), 0)
	_open(w)
	var r := WorldReader.new(w)
	var got := []
	var p := PickPanel.new()
	add_child_autofree(p)
	p.picked.connect(func(v: int) -> void: got.append(v))
	p.sync(r)
	p._input(_key(KEY_RIGHT))
	p._input(_key(KEY_RIGHT))
	p._input(_key(KEY_RIGHT))
	assert_eq(p.focus_index(), 2, "right stops at the last card")
	p._input(_key(KEY_1))
	assert_eq(p.focus_index(), 0, "1 focuses the 1st card")
	p._input(_key(KEY_SPACE))
	assert_eq(got, [], "Space (dash) never confirms")
	p._input(_pad(JOY_BUTTON_DPAD_RIGHT))
	p._input(_pad(JOY_BUTTON_A))
	assert_eq(got, [2], "pad: d-pad right, A takes the 2nd card")
	p._input(_pad(JOY_BUTTON_A))
	assert_eq(got, [2], "one pick per opening")
	var q := PickPanel.new()
	add_child_autofree(q)
	q.picked.connect(func(v: int) -> void: got.append(v))
	q.sync(r)
	q._input(_pad(JOY_BUTTON_B))
	assert_eq(got, [2, InputFrame.PICK_CANCEL], "pad B cancels")
	var m := PickPanel.new()
	add_child_autofree(m)
	m.picked.connect(func(v: int) -> void: got.append(v))
	m.sync(r)
	m._on_clicked(2)
	assert_eq(got, [2, InputFrame.PICK_CANCEL, 3], "a click takes that card")


func test_the_latch_delivers_a_pick_once() -> void:
	var l := InputLatch.new()
	l.note_pick(2)
	assert_eq(l.close_frame(Vector2.ZERO, Vector2.ZERO, 0.0).pick, 2)
	assert_eq(l.close_frame(Vector2.ZERO, Vector2.ZERO, 0.0).pick, InputFrame.PICK_NONE)


func _key(k: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = true
	return ev


func _pad(b: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	ev.pressed = true
	return ev


func test_drops_of_one_size_and_shape_share_their_meshes_and_build_once() -> void:
	var a := ShardViews.drop_meshes(3, 5)
	var built := ShardViews.shapes_built()
	var b := ShardViews.drop_meshes(3, 5 + ShardViews.DROP_SHAPES)
	var c := ShardViews.drop_meshes(3, 6)
	assert_eq(ShardViews.shapes_built(), built, "a shape is built once a session")
	assert_same(a[0], b[0], "one size and shape: the same crystal mesh")
	assert_same(a[1], b[1], "and the same outline mesh")
	assert_ne(a[0], c[0], "another shape: its own mesh")
	var made := ShardMesh.baked(
		ShardMesh.cluster(
			ShardViews.gem_material(), 3, ShardViews.DROP_HEIGHT, ShardViews.DROP_SPREAD, 1 + 5
		)
	)
	autofree(made)
	for n in made.get_children():
		var mi := n as MeshInstance3D
		var is_crystal := mi.material_override == ShardViews.gem_material()
		assert_eq(
			_verts(a[0] if is_crystal else a[1]),
			_verts(mi.mesh),
			"the shape is a three-gem cluster"
		)
	for seq in 200:
		ShardViews.drop_meshes(2 + seq % 3, seq)
	assert_lte(
		ShardViews.shapes_built(),
		3 * ShardViews.DROP_SHAPES,
		"a horde's drops stay inside the shape set"
	)


func test_a_baked_cluster_keeps_its_triangles_in_one_draw_per_material() -> void:
	var mat := ShardViews.gem_material()
	var built := ShardMesh.cluster(mat, 4, ShardViews.DROP_HEIGHT, ShardViews.DROP_SPREAD, 21)
	var tris := {}  # material -> vertices
	var casters := 0
	for n in built.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		tris[mi.material_override] = int(tris.get(mi.material_override, 0)) + _verts(mi.mesh)
		casters += int(mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(casters, 4, "built: each crystal casts, each outline does not")
	var baked := ShardMesh.baked(
		ShardMesh.cluster(mat, 4, ShardViews.DROP_HEIGHT, ShardViews.DROP_SPREAD, 21)
	)
	autofree(baked)
	autofree(built)
	var parts := baked.find_children("*", "MeshInstance3D", true, false)
	assert_eq(parts.size(), 2, "one crystal mesh and one outline mesh")
	var baked_casters := 0
	for n in parts:
		var mi := n as MeshInstance3D
		assert_eq(_verts(mi.mesh), tris[mi.material_override], "every triangle kept")
		baked_casters += int(mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(baked_casters, 1, "the crystals still cast, the outline still does not")
	assert_eq(baked.get_meta(&"shards"), 4)


static func _verts(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		n += (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n
