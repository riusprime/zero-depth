extends GutTest
## v0.11.0 O10 (owner Q19; SPELLS.md "Readability"): what the spells draw. The HUD: four small squares above the ability
## squares, hidden until a spell is held; a held slot shows its spell, a cooldown sweep from full (just cast) down to 0
## (ready), and a flash the frame it casts. The world: each cast drawn once in its element's colour (never red or
## purple). The pick: a spell card's kind line, level badge and Replace line. Reads only.

const W := preload("res://tests/support/mx4_world.gd")


func _world(items: Array, enemies: Array) -> World:
	var w := W.world(&"gun", items, enemies)
	w.reward_table = ContentCompiler.compile_rewards(W.repo().get_def(&"rewards", &"floor"))
	w.spell_tables = SpellCompiler.compile(W.repo(), w.item_tables)
	w.spell_rules = SpellCompiler.compile_rules(W.repo())
	return w


func test_the_squares_show_the_spell_its_sweep_and_the_flash_on_cast() -> void:
	var w := _world([&"frost_core"], [[Vector2(2, 0), 100000]])
	var reader := WorldReader.new(w)
	var screen: Control = add_child_autofree(Control.new())
	screen.size = Vector2(1920, 1080)
	var sq := SpellSquares.new()
	screen.add_child(sq)
	sq.sync(reader)
	assert_false(sq.visible, "no spell: hidden")
	Offers.apply(w, Offers.spell_code(Spells.FROST_NOVA))
	sq.sync(reader)
	assert_true(sq.visible, "a spell held: shown")
	assert_eq(sq.slot_count(), 4, "four squares")
	assert_eq(sq.spell_id(0), &"spell_frost_nova")
	assert_eq(sq.spell_id(1), &"", "the rest empty")
	assert_eq(sq.sweep(0), 0.0, "ready")
	w.step(W.frame())
	sq.sync(reader)
	assert_true(sq.flashing(0), "it cast: the square flashes")
	assert_almost_eq(sq.sweep(0), 1.0, 0.01, "just cast: the sweep is full")
	for k in 360:
		w.step(W.frame())
	sq.sync(reader)
	assert_almost_eq(sq.sweep(0), 0.5, 0.01, "half way after 6 s")
	await get_tree().process_frame
	await wait_seconds(SpellSquares.FLASH_SECONDS + 0.05)
	assert_false(sq.flashing(0), "the flash is short")
	var r := sq.rect_of(0)
	sq.set_bottom_lift(300.0)
	assert_almost_eq(sq.rect_of(0).end.y, 1080.0 - 300.0, 0.01, "it sits where the stack puts it")
	assert_false(SpellSquares.wedge(r, 0.5).is_empty(), "a sweep wedge to draw")


func test_first_cast_between_draws_flashes_once_and_a_loaded_cast_stays_quiet() -> void:
	var w := _world([&"ember_core"], [[Vector2(3, 0), 100000]])
	var reader := WorldReader.new(w)
	var sq := SpellSquares.new()
	add_child_autofree(sq)
	sq.sync(reader)
	Offers.apply(w, Offers.spell_code(Spells.FIREBALL))
	for k in 8:
		w.step(W.frame())
	sq.sync(reader)
	assert_true(sq.flashing(0))
	assert_gt(sq.sweep(0), 0.95)
	sq._process(SpellSquares.FLASH_SECONDS + 0.01)
	sq.sync(reader)
	assert_false(sq.flashing(0), "the same cast never restarts the flash")
	var opened := SpellSquares.new()
	add_child_autofree(opened)
	opened.sync(reader)
	assert_false(opened.flashing(0))
	assert_eq(opened.sweep(0), sq.sweep(0))


func test_each_cast_is_drawn_once_in_its_element_colour() -> void:
	var w := _world(
		[&"frost_core", &"ember_core", &"storm_core"],
		[[Vector2(2, 0), 100000], [Vector2(0, 6), 100000], [Vector2(0.5, 6.5), 100000]]
	)
	for k in [Spells.FROST_NOVA, Spells.FIREBALL, Spells.SKY_STRIKE]:
		Offers.apply(w, Offers.spell_code(k))
	var view: AttackFormView = add_child_autofree(AttackFormView.new())
	var reader := WorldReader.new(w)
	for k in 80:
		w.step(W.frame())
		view.sync(reader)
	var drawn := view.spell_drawn()
	assert_eq(int(drawn.get(WorldReader.SPELL_FX_NOVA, 0)), 1, "one nova")
	assert_eq(int(drawn.get(WorldReader.SPELL_FX_BURST, 0)), 1, "one burst")
	assert_eq(int(drawn.get(WorldReader.SPELL_FX_BOLT, 0)), 3, "three bolts")
	for e in 5:
		var c := SpellLooks.color(e)
		var red := c.r > 0.8 and c.g < 0.35 and c.b < 0.35
		var purple := c.r > 0.45 and c.b > 0.45 and c.g < 0.35
		assert_false(purple, "element %d: never purple" % e)
		if e != WorldReader.SPELL_ELEMENT_BLEED:
			assert_false(red, "element %d: never red" % e)


func test_trial_interaction_signs_read_the_live_world_even_with_pack_effects() -> void:
	var w := _world([], [[Vector2(2, 0), 10000], [Vector2(5, 0), 10000]])
	for k in [Spells.FIREBALL, Spells.FROST_NOVA, Spells.BALL_LIGHTNING, Spells.METEOR]:
		Spells.take(w, k)
	w.trial_spells = TrialSpells.new(15.0)
	w.trial_spells.begin_wave(w, TrialSpells.CARDS)
	w.spell_cd.fill(0)
	var reader := WorldReader.new(w)
	var view: SpellFx = add_child_autofree(SpellFx.new())
	view.vfx_on = true
	W.run(w, 1)
	var snapshot := reader.spell_zones()
	view.sync(reader)
	assert_eq(snapshot["trial"]["touch"].size(), 1)
	W.run(w, 9, W.D)
	var before := w.state_hash()
	view.sync(reader)
	var shapes: SpellShapes = view.get_node("SpellShapes")
	assert_gt(shapes.count(), 12, "the image, thread, tether and embers are visible")
	assert_eq(view.get_children(), [shapes, view.crests], "shared batches only")
	for batch in shapes.get_children():
		assert_true(batch is MultiMeshInstance3D)
	assert_eq(reader.spell_zones()["trial"]["touch"].size(), 0)
	assert_eq(snapshot["trial"]["touch"].size(), 1, "the old snapshot remains independent")
	assert_eq(w.state_hash(), before, "the view leaves the simulation alone")
	w.trial_spells.begin_wave(w, [])
	view.sync(reader)
	assert_eq(shapes.count(), 0, "the next wave has no stale signs")


## All fifteen elemental spells render a cast or a lasting shape and have their own icons,
## four at a time at Lv 5 (the slots) with a pack in reach and a dash now and then.
func test_every_spell_has_a_look_and_an_icon() -> void:
	var cards := [&"frost_core", &"ember_core", &"storm_core", &"venom_core", &"shared_bleed"]
	var seen := {}
	for g: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [8, 9, 10, 11], [12, 13, 14]]:
		var enemies := []
		for k in 8:
			enemies.append([Vector2(1.5 + (k % 4) * 0.9, -1.5 + (k / 4) * 2.5), 100000])
		var w := _world(cards, enemies)
		w.pair_table = WandCompiler.pairs(W.repo())
		w.loop = 2
		for k: int in g:
			for n in 5:
				Offers.apply(w, Offers.spell_code(k))
		for i in range(1, 9):
			Engines.add_bleed(w, i, 2, 1)  # TEST HELPER: bleeding, so Leech has a target
		var view: AttackFormView = add_child_autofree(AttackFormView.new())
		var reader := WorldReader.new(w)
		for t in 240:
			var d := InputFrame.DASH if t == 60 else 0
			w.step(W.frame(d, d, 0, Vector2i(0, 127) if t == 60 else Vector2i.ZERO))
			view.sync(reader)
		for k: Variant in view.spell_seen():
			seen[int(k)] = true
	for k in 15:
		var id: StringName = SpellDefinition.SPELLS[k]
		assert_true(seen.has(k), "%s: drawn in the world" % id)
		assert_true(SpellLooks.has_icon(id), "%s: an icon" % id)


func test_fast_hands_spell_cards_show_effective_recovery_in_both_languages() -> void:
	var locale := TranslationServer.get_locale()
	var w := _world([&"ember_core"], [])
	var reader := WorldReader.new(w)
	Stats.add_card(w, Stats.Stat.FAST_HANDS, Stats.Rarity.EPIC)
	for language in ["en", "es"]:
		TranslationServer.set_locale(language)
		var face := PickPanel.card_face(self, reader, Offers.spell_code(Spells.FIREBALL))
		assert_string_contains(face["sentence"], "9.6 s" if language == "en" else "9,6 s")
	TranslationServer.set_locale(locale)


func test_base_hit_change_is_visible_when_a_spell_adds_an_extra_projectile() -> void:
	var w := _world([&"ember_core"], [])
	var reader := WorldReader.new(w)
	var code := Offers.spell_code(Spells.FIREBALL)
	Offers.apply(w, code)
	Offers.apply(w, code)
	var face := PickPanel.card_face(self, reader, code)
	assert_string_contains(face["form_line"], "20 → 14")
	assert_string_contains(face["form_line"], tr("SPELL_FIREBALL_LV3"))


func test_the_pick_card_names_the_spell_its_level_and_what_it_replaces() -> void:
	var w := _world([&"ember_core"], [])
	var reader := WorldReader.new(w)
	var code := Offers.spell_code(Spells.FIREBALL)
	var face := PickPanel.card_face(self, reader, code)
	assert_eq(int(face["type"]), WorldReader.CARD_SPELL)
	assert_eq(face["title"], tr("SPELL_FIREBALL"))
	assert_eq(face["tier_text"], tr("UI_CARD_SPELL_LEVEL") % 1)
	assert_eq(face["color"], SpellLooks.color(WorldReader.SPELL_ELEMENT_FIRE))
	Offers.apply(w, code)
	face = PickPanel.card_face(self, reader, code)
	assert_eq(face["tier_text"], tr("UI_CARD_SPELL_LEVEL") % 2, "held: taking it again gives Lv 2")
	assert_eq(face["form_line"], tr("SPELL_FIREBALL_LV2"), "the level's line")
	assert_eq(int(face["held_level"]), 1)
	w.spell_rules.slots = 1  # TEST HELPER: one slot, so a second spell meets it full
	Offers.apply(w, W.item(w, &"frost_core"))
	face = PickPanel.card_face(self, reader, Offers.spell_code(Spells.FROST_NOVA))
	assert_eq(
		face["replaces_text"], tr("UI_SLOT_REPLACES") % tr("SPELL_FIREBALL"), "Replaces Fireball"
	)


func test_fiery_impacts_keep_the_debris_without_billboard_rings_on_reuse() -> void:
	var fx: PackFx = add_child_autofree(PackFx.new())
	for id: StringName in [&"explosion_fire_a", &"se_blast", &"tw_burst"]:
		var first := fx.spawn(id, Vector3.ZERO, 1.0, {}, -1.0, 1.0, SpellFx.BLAST_HIDE)
		assert_not_null(first)
		assert_false(first.get_node("Rings").visible)
		assert_false(first.get_node("Smoke").visible)
		assert_true(first.get_node("Sparks").visible)
		fx.release(first)
		var second := fx.spawn(id, Vector3.ZERO)
		assert_same(second, first)
		assert_false(second.get_node("Rings").visible)
		assert_true(second.get_node("Smoke").visible)


func test_retiring_old_casts_never_replays_a_live_impact() -> void:
	var fx: SpellFx = add_child_autofree(SpellFx.new())
	var record := {
		"kind": PackedInt32Array([WorldReader.SPELL_FX_STRIKE]),
		"from": PackedVector2Array([Vector2.ZERO]),
		"to": PackedVector2Array([Vector2.ZERO]),
		"size": PackedFloat32Array([2.0]),
	}
	var played := 0
	for tick in 520:
		record.tick = PackedInt32Array([tick])
		fx._take(record)
		if fx._live.size() > 12:
			fx._live.pop_front()
		for cast: Array in fx._live:
			if SpellFx._first_impact(cast):
				played += 1
	assert_eq(played, 520, "one impact per cast, including the first 512")


func test_sustained_thorns_keep_both_walls_when_casts_retire() -> void:
	var fx: SpellFx = add_child_autofree(SpellFx.new())
	var wall := WorldReader.SPELL_ZONE_THORN_WALL
	var z := {
		"kind": [wall, wall],
		"pos": [Vector2.ZERO, Vector2.RIGHT * 9.0],
		"r": [4.0, 4.0],
		"left": [600, 650],
	}
	for pulse in 540:
		var tick := pulse * 30
		var cast := [
			WorldReader.SPELL_FX_THORNS, z.pos[pulse % 2], Vector2.ZERO, tick, 4.0, -1, pulse
		]
		fx.crests.sync([cast], z, tick)
		var band := fx.crests.get_node("Thorns") as MultiMeshInstance3D
		assert_eq(band.multimesh.visible_instance_count, 2)
		fx.crests.sync([], z, tick + 29)
		assert_eq(band.multimesh.visible_instance_count, 2)


## The particle layer owns the nova and fireball. The bolt and the arc draw once as facets.
func test_vx_the_first_spells_use_their_own_renderers() -> void:
	var w := _world(
		[&"frost_core", &"ember_core", &"storm_core"],
		[[Vector2(2, 0), 100000], [Vector2(0, 6), 100000], [Vector2(0.5, 6.5), 100000]]
	)
	for k in [Spells.FROST_NOVA, Spells.FIREBALL, Spells.SKY_STRIKE]:
		Offers.apply(w, Offers.spell_code(k))
	var fx: SpellFx = add_child_autofree(SpellFx.new())
	fx.vfx_on = true
	var layer: VfxLayer = add_child_autofree(VfxLayer.new())
	layer.pack_fx = add_child_autofree(PackFx.new())
	var reader := WorldReader.new(w)
	var families := {}
	var strips := 0
	var forks := 0
	var jumps := 0
	for k in 80:
		w.step(W.frame())
		fx.sync(reader)
		layer.begin(float(w.tick))
		fx.draw_fx(layer)
		layer.finish()
		var strike := fx.crests.get_node_or_null("Strike") as MultiMeshInstance3D
		var arc := fx.crests.get_node_or_null("Jump") as MultiMeshInstance3D
		if strike != null:
			forks = maxi(forks, strike.multimesh.visible_instance_count)
		if arc != null:
			jumps = maxi(jumps, arc.multimesh.visible_instance_count)
		for f: StringName in [&"area", &"explosion", &"bolt", &"projectile"]:
			if layer.pack_fx.live_count(f) > 0:
				families[f] = true
		for n: Node in fx.get_children():
			if (
				n is MeshInstance3D
				and (n as MeshInstance3D).visible
				and n.get_class() == "MeshInstance3D"
			):
				if (
					(n as MeshInstance3D).mesh is BoxMesh
					or (n as MeshInstance3D).mesh is SphereMesh
				):
					strips += 1
	assert_eq(int(fx.drawn.get(WorldReader.SPELL_FX_NOVA, 0)), 1, "one nova")
	assert_eq(int(fx.drawn.get(WorldReader.SPELL_FX_BURST, 0)), 1, "one burst")
	assert_eq(strips, 0, "no strip, ball or bolt box drawn")
	assert_eq(forks, 3, "one fork per main strike")
	assert_gt(jumps, 0, "there is a follow-on arc between struck enemies")
	assert_false(families.has(&"bolt"), "the old bolt layer would double the glow")
	for f: StringName in [&"area", &"explosion", &"projectile"]:
		assert_true(families.has(f), "a pack %s effect was drawn" % f)
