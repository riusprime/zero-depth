extends GutTest
## Trace fidelity, elemental colours and presentation cost for the Laser.

const W := preload("res://tests/support/mx4_world.gd")

var _view: LaserView


func before_each() -> void:
	_view = add_child_autofree(LaserView.new())


func _world(items: Array = [], at: Array = [[Vector2(4.0, 0.0), 100000]]) -> World:
	var ids: Array = [&"gun_laser"]
	ids.append_array(items)
	return W.world(&"gun", ids, at)


## v0.11.0 O1 (owner Q7: "instant, drawn fast (~0.15 s), glow fading ~0.5 s"): the shot's lance, as the sim hit it,
## through the enemy to 9 m, drawn out over DRAW_TICKS, its glow fading, gone by LANCE_GLOW_TICKS (held or not).
func test_a_shot_shows_one_lance_through_the_enemy_drawn_fast_and_fading() -> void:
	var w := _world()
	var r := WorldReader.new(w)
	W.run(w, 1, 0, W.S)
	_view.sync(r)
	assert_eq([_view.shown, _view.impacts, _view.look], [1, 0, &"default"], "no wall: no impact")
	var b: Dictionary = r.beams()[0]
	assert_almost_eq(
		(b["to"] as Vector2).x, 9.0 + w.player.radius_m, 0.05, "through the enemy to 9 m"
	)
	assert_lt(_view.drawn_now, 0.5, "it starts drawing at the hero")
	W.run(w, int(LaserWeight.DRAW_TICKS) - 1, 0, W.S)  # the first sync came a tick after the shot
	_view.sync(r)
	assert_almost_eq(_view.drawn_now, 1.0, 0.001, "drawn out in 0.15 s")
	assert_almost_eq(_view.fade_now, 1.0, 0.001, "at full glow")
	W.run(w, 12, 0, W.S)
	_view.sync(r)
	assert_between(_view.fade_now, 0.01, 0.99, "the glow fades")
	W.run(w, WorldReader.LANCE_GLOW_TICKS - 21, 0, W.S)
	_view.sync(r)
	assert_eq(_view.shown, 0, "gone after 0.5 s, though still held")
	assert_false(_view.tubes[0].visible)


func test_twin_shows_two_beams() -> void:
	var w := _world([&"gun_twin"])
	var r := WorldReader.new(w)
	W.run(w, 2, 0, W.S)
	_view.sync(r)
	assert_eq(_view.shown, 2)


func test_each_element_has_its_own_look_texture_and_impact() -> void:
	var cases := {
		&"": &"default",
		&"ember_core": &"fire",
		&"storm_core": &"lightning",
		&"frost_core": &"frost",
		&"venom_core": &"venom",
		&"shared_bleed": &"bleed",
	}
	var seen_core := []
	var seen_tex := []
	for card: StringName in cases:
		var w := _world([] if card == &"" else [card])
		var r := WorldReader.new(w)
		W.run(w, 2, 0, W.S)
		_view.sync(r)
		var look: StringName = cases[card]
		assert_eq(_view.look, look, "%s draws %s" % [card, look])
		assert_false(seen_core.has(BeamLooks.core(look)), "%s: its own core colour" % look)
		seen_core.append(BeamLooks.core(look))
		var img := BeamLooks.strip(look)
		assert_eq([img.get_width(), img.get_height()], [BeamLooks.TEX_W, BeamLooks.TEX_H])
		var sig := []
		for x in [0, 37, 101, 180]:
			for y in [4, 11, 16, 25]:
				sig.append(snappedf(img.get_pixel(x, y).a, 0.01))
		assert_false(seen_tex.has(sig), "%s: its own strip, not a recolour" % look)
		seen_tex.append(sig)
		assert_not_null(
			BeamLooks.texture(look), "the manifest id beam_core_%s or its code fallback" % look
		)
	var spikes := []
	for look: StringName in BeamLooks.LOOKS:
		spikes.append(BeamLooks.impact(look))
	assert_eq(spikes.size(), 6)
	assert_ne(
		BeamLooks.impact(&"lightning"), BeamLooks.impact(&"fire"), "impacts differ by element"
	)


func test_the_code_strip_tiles_along_the_beam() -> void:
	for look: StringName in BeamLooks.LOOKS:
		var img := BeamLooks.strip(look)
		var diff := 0.0
		for y in BeamLooks.TEX_H:
			diff += absf(img.get_pixel(0, y).a - img.get_pixel(BeamLooks.TEX_W - 1, y).a)
		assert_lt(diff / BeamLooks.TEX_H, 0.25, "%s: its ends meet" % look)


func test_the_hum_loops_while_the_beam_fires() -> void:
	var audio: AudioDirector = add_child_autofree(AudioDirector.new())
	var w := _world()
	var r := WorldReader.new(w)
	audio.attach(r, &"")
	W.run(w, 2, 0, W.S)
	audio.sync(r)
	assert_true(audio.holding(&"laser_loop"), "held: the hum")
	assert_true(audio.played_log.has(&"laser_loop"))
	var s := audio.stream_for(&"laser_loop")
	assert_not_null(s, "the placeholder file")
	assert_eq(
		(AudioStreamBank.looped(s) as AudioStreamWAV).loop_mode,
		AudioStreamWAV.LOOP_FORWARD,
		"loops"
	)
	W.run(w, 2, 0, 0)
	audio.sync(r)
	assert_false(audio.holding(&"laser_loop"), "let go: silent")


func test_v095_fc1_the_cards_extra_paths_ghosts_rings_and_mines_are_drawn() -> void:
	var w := _world(
		[&"halo_shot", &"gun_ring"], [[Vector2(4.0, 0.0), 100000], [Vector2(4.5, 1.0), 100000]]
	)
	var r := WorldReader.new(w)
	W.run(w, 3, 0, W.S)
	_view.sync(r)
	assert_eq(_view.shown, 4, "the beam and Halo's three short beams")
	assert_eq(_view.rings_shown, 1, "Ring's circle at the tip")
	var w2 := _world([&"gun_echo", &"gun_mine"], [])
	var r2 := WorldReader.new(w2)
	W.run(w2, 10, 0, W.S)
	_view.sync(r2)
	assert_gt(_view.ghosts_shown, 0, "Echo's strike to come shows as a ghost")
	assert_eq(_view.mines_shown, 1, "a held Mine (a lab) dropped one at the tip")
	var w3 := _world([&"gun_homing"], [[Vector2(3.0, 3.0), 100000]])
	var r3 := WorldReader.new(w3)
	W.run(w3, 3, 0, W.S)
	_view.sync(r3)
	assert_eq(_view.shown, 1, "v0.10.0 FX: a bent beam is one continuous ribbon")
	assert_gt(_view.points_shown, 4, "rounded along its curve")
	W.run(w3, WorldReader.LANCE_GLOW_TICKS, 0, 0)
	_view.sync(r3)
	assert_eq(_view.shown, 0, "the glow over: none")


## v0.10.5 W3-O8 (owner F14: the Laser "doesn't feel as powerful or impactful as other attack forms"): a beam with
## weight. The ribbon is a core with a halo round it (by Effects density), its width pulses slightly, a firing starts
## with a flash (the muzzle and the impact bigger, fading in FLASH_TICKS). v0.11.0 O1d: no hit sparks any more.
func test_w3o8_the_beam_has_a_core_a_glow_a_pulse_and_a_start_flash() -> void:
	var was := ViewPrefs.effects_density
	ViewPrefs.effects_density = "high"
	var w := _world()
	w.add_wall_now(Obb.make(Vector2(6.0, 0.0), Vector2(0.2, 2.0), 0))  # v0.11.0 O1: the lance's impact is a wall's
	var r := WorldReader.new(w)
	W.run(w, 1, 0, W.S)
	_view.sync(r)
	assert_eq(_view.shown, 1)
	assert_almost_eq(_view.flash_now, 1.0, 1e-4, "a firing starts with the flash")
	var mat := _view.tubes[0].material
	var shape: Vector4 = mat.get_shader_parameter(&"shape")
	assert_almost_eq(shape.x, LaserView.beam_half_width(r.beams()[0]), 1e-4)
	assert_almost_eq(shape.w, LaserWeight.glow("high"), 1e-4)
	var big: float = mat.get_shader_parameter(&"flares").x
	var widths: Array[float] = []
	for k in 22:  # v0.11.0 O1: within the lance's half second of glow
		W.run(w, 1, 0, W.S)
		_view.sync(r)
		if _view.flash_now == 0.0:
			widths.append(_view.width_now)
	assert_eq(_view.flash_now, 0.0, "the flash is over")
	assert_lt(float(mat.get_shader_parameter(&"flares").x), big, "the muzzle settles")
	assert_gt(widths.max() - widths.min(), LaserWeight.PULSE, "the width pulses")
	assert_lt(widths.max(), 1.0 + LaserWeight.PULSE + 0.001, "slightly")
	ViewPrefs.effects_density = "low"
	_view.sync(r)
	assert_almost_eq(float(mat.get_shader_parameter(&"shape").w), LaserWeight.glow("low"), 1e-4)
	W.run(w, 170, 0, 0)  # v0.11.0 O1: past the 3 s cooldown
	_view.sync(r)
	W.run(w, 1, 0, W.S)
	_view.sync(r)
	assert_almost_eq(_view.flash_now, 1.0, 1e-4, "a new shot flashes again")
	ViewPrefs.effects_density = was


func test_w3o8_laser_weight_numbers() -> void:
	assert_eq(LaserWeight.flash(0.0), 1.0)
	assert_eq(LaserWeight.flash(LaserWeight.FLASH_TICKS), 0.0)
	assert_lt(LaserWeight.flash(4.0), LaserWeight.flash(2.0), "fading")


func test_one_surface_contains_the_beam_and_flares_and_stops_at_the_wall() -> void:
	var was := ViewPrefs.effects_density
	ViewPrefs.effects_density = "high"
	_view.pack_fx = add_child_autofree(PackFx.new())
	var w := _world()
	w.add_wall_now(Obb.make(Vector2(6.0, 0.0), Vector2(0.2, 2.0), 0))
	var r := WorldReader.new(w)
	W.run(w, int(LaserWeight.DRAW_TICKS), 0, W.S)
	_view.sync(r)
	assert_eq(_view.shown, 1)
	assert_eq(_view.tubes_shown, 1, "one tube for the lance")
	var t: LaserPackTube = _view.tubes[0]
	assert_true(t.visible)
	assert_eq(t.mesh.get_surface_count(), 1)
	assert_eq(t.get_child_count(), 0)
	var tip: Vector4 = t.material.get_shader_parameter(&"tip")
	var at := SimPlane.to_3d(r.beams()[0]["to"], SimPlane.CORE_HEIGHT)
	assert_almost_eq(Vector3(tip.x, tip.y, tip.z), at, Vector3.ONE * 0.001)
	assert_gt(float(t.material.get_shader_parameter(&"flares").y), 0.5)
	W.run(w, WorldReader.LANCE_GLOW_TICKS, 0, W.S)
	_view.sync(r)
	assert_eq(_view.shown, 0)
	assert_false(t.visible, "the tube goes with the lance")
	ViewPrefs.effects_density = was


## v0.11.0 O1d (owner: "element just changes the color but does not spawn the fire/frost etc particles"): with an
## element
## the lance's look changes (its colour), and the effects layer draws nothing along the ray or at its hit.
func test_o1d_an_element_is_the_colour_only() -> void:
	var layer: VfxLayer = add_child_autofree(VfxLayer.new())
	var w := W.world(&"gun", [&"gun_laser", &"ember_core"], [[Vector2(4.0, 0.0), 100000]])
	w.add_wall_now(Obb.make(Vector2(6.0, 0.0), Vector2(0.2, 2.0), 0))
	var r := WorldReader.new(w)
	W.run(w, 1, 0, W.S)
	_view.sync(r)
	assert_eq(_view.shown, 1, "the lance is drawn")
	assert_eq(_view.look, &"fire", "its look is the element's")
	layer.begin(12.0)
	_view.draw_fx(layer)
	for pool: StringName in [&"spark", &"glow", &"ember", &"flame", &"flake", &"bolt", &"bubble"]:
		assert_eq(layer.used(pool), 0, "%s: nothing along the ray or at the hit" % pool)


func test_a_bent_trace_reuses_the_mesh_until_even_an_interior_point_moves() -> void:
	var t: LaserPackTube = add_child_autofree(LaserPackTube.new())
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 3)])
	t.trace(pts)
	t.lay(0.5, 1, 3, 0.18, 1, 1, 1)
	assert_eq(t.rebuilds, 1)
	var tip: Vector4 = t.material.get_shader_parameter(&"tip")
	var at := SimPlane.to_3d(Vector2(1, 1), SimPlane.CORE_HEIGHT)
	assert_almost_eq(Vector3(tip.x, tip.y, tip.z), at, Vector3.ONE * 0.001)
	assert_eq(t.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), pts.size() * 2 + 8)
	t.trace(pts)
	t.lay(1, 0.2, 20, 0.1, 0.5, 0.5, 0.5)
	assert_eq(t.rebuilds, 1, "extension, width and glow are uniforms")
	pts[1] = Vector2(2, 1)
	t.trace(pts)
	assert_eq(t.rebuilds, 2)
	t.trace(PackedVector2Array([Vector2.ZERO, Vector2.ZERO]))
	t.lay(1, 1, 1, 0.1, 1, 1, 1)
	assert_false(t.visible)


func test_two_elements_share_a_continuous_beam_with_a_separate_halo() -> void:
	var w := _world([&"ember_core", &"frost_core"])
	W.run(w, 6, 0, W.S)
	_view.sync(WorldReader.new(w))
	var mat := _view.tubes[0].material
	# Paired elements retain the saturated primary at the centre.
	assert_eq(mat.get_shader_parameter(&"hot"), ElementLooks.core(&"ember"))
	assert_eq(mat.get_shader_parameter(&"body"), ElementLooks.core(&"ember"))
	assert_eq(mat.get_shader_parameter(&"edge"), ElementLooks.core(&"frost"))


func test_twin_seven_keeps_eight_distinct_beams_on_low_even_when_they_converge() -> void:
	var density := ViewPrefs.effects_density
	for effects in ["high", "low"]:
		ViewPrefs.effects_density = effects
		var w := _world([&"gun_twin", &"gun_homing"])
		w.loop = 5
		w.loot_pacing = RunContentCompiler.compile_loot_pacing(
			W.repo().get_def(&"loot_pacing", &"pacing")
		)
		assert_true(CardLevels.set_level(w, W.item(w, &"gun_twin"), 7))
		var r := WorldReader.new(w)
		W.run(w, int(LaserWeight.DRAW_TICKS), 0, W.S)
		_view.sync(r)
		assert_eq(_view.shown, 8)
		for j in 8:
			assert_true(_view.tubes[j].visible)
			assert_eq(_view.tubes[j].material.get_shader_parameter(&"crowd"), 1.0)
		W.run(w, WorldReader.LANCE_GLOW_TICKS, 0, 0)
		_view.sync(r)
		assert_eq(_view.shown, 0)
		var solo := _world([&"gun_homing"])
		W.run(solo, int(LaserWeight.DRAW_TICKS), 0, W.S)
		_view.sync(WorldReader.new(solo))
		assert_eq(_view.shown, 1)
		assert_eq(_view.tubes[0].material.get_shader_parameter(&"crowd"), 0.0)
	ViewPrefs.effects_density = density


func test_loop_five_held_fire_keeps_every_unmerged_orb_visible_and_counts_combined_lanes() -> void:
	var density := ViewPrefs.effects_density
	ViewPrefs.effects_density = "low"
	var w := W.world(&"gun")
	var repo := W.repo()
	w.wand_table = WandCompiler.from_repo(repo)
	w.slot_table = WandCompiler.slots(repo, w.item_tables)
	w.loot_pacing = RunContentCompiler.compile_loot_pacing(repo.get_def(&"loot_pacing", &"pacing"))
	w.loop = 5
	w.floor_index = 5
	w.run_floor = 25
	for id: StringName in [&"gun_twin", &"gun_rapid_fire", &"gun_homing"]:
		assert_true(BuildSlots.take(w, W.item(w, id)), "takes %s" % id)
	assert_true(CardLevels.set_level(w, W.item(w, &"gun_twin"), 7))
	for n in 31:
		Stats.add_card(w, Stats.Stat.ATTACK_SPEED, Stats.Rarity.EPIC)
	for i in 12:
		w.add_dummy(Kin.dir((2 * i - 11) * 70 & 4095) * 5.0, .45, 999999)
	var r := WorldReader.new(w)
	var pulses := HeroPulseViews.new()
	add_child_autofree(pulses)
	var per := PackedInt32Array()
	var drawn := {}
	var requested := 0
	var casts := 0
	var executed := 0
	var shots := 0
	var peak := 0
	var max_per_tick := 0
	var lanes := ShotCap.shots(Modifiers.bolt(w))
	assert_eq(lanes, 8)
	for t in 360:
		var old := w.shot_cd
		W.run(w, 1, 0, W.S)
		pulses.sync(r)
		var fresh := 0
		for id in r.projectile_ids_column():
			if not drawn.has(id):
				fresh += 1
				drawn[id] = true
		if w.shot_cd > old:
			casts += 1
			requested += lanes
		if fresh > 0:
			executed += 1
		assert_eq(pulses.count(), r.projectile_count())
		per.append(fresh)
		shots += fresh
		if t >= 60:
			shots -= per[t - 60]
		peak = maxi(peak, shots)
		max_per_tick = maxi(max_per_tick, fresh)
	var hits := W.events(w, SimEvent.Kind.DAMAGE).size()
	(
		gut
		. p(
			(
				"L5 low, 6 s. %d requested casts, %d executed. %d lanes, %d combined, %d drawn, %d hits, peak %d/s"
				% [casts, executed, requested, requested - drawn.size(), drawn.size(), hits, peak]
			)
		)
	)
	assert_gt(casts, 0)
	assert_eq(executed, casts)
	assert_gt(requested, drawn.size())
	assert_gt(hits, 0)
	assert_lte(max_per_tick, w.slot_table.shots_per_attack_max)
	assert_lte(peak, w.slot_table.shots_per_second_max)
	ViewPrefs.effects_density = density
