extends GutTest
## Rendering only. Keep the existing collision-backed meshes as the final
## fallback under dense combat, and never lose an altar step mid-cue.

const Ink := preload("res://src/presentation/world_view/runic_warnings.gd")
const Surface := preload("res://src/presentation/world_view/arrival_warnings.gd")
const CENTER := Vector2(17, -8)


## Headless rendering discards per-instance data, so record each submission.
class Probe:
	extends Ink
	var stamps: Array = []

	func _stamp(xf: Transform3D, style: Color, near_sq: float, far_sq: float) -> void:
		stamps.append([xf, style, near_sq, far_sq, _heat])
		super._stamp(xf, style, near_sq, far_sq)


func _disc(at := Vector2.ZERO) -> Dictionary:
	return {"shape": &"disc", "center": at, "radius": 1.26, "progress": 820}


func test_the_65th_disc_gets_the_original_mesh_and_full_material() -> void:
	var view: TelegraphViews = add_child_autofree(TelegraphViews.new())
	var batch := []
	for i in 65:
		batch.append(_disc(Vector2(i, i)))
	view.draw_extra(batch, &"")
	var cues := view.extra_nodes()
	assert_eq(cues.size(), 65)
	assert_eq(cues.back().position, SimPlane.to_3d(Vector2(64, 64), TelegraphViews.Y))
	assert_same(cues.back().get_node("Fill").material_override, view._fill_mat)
	assert_same(cues.back().get_node("Edge").material_override, view._edge_mat)
	if view._inlay != null:
		assert_eq(view._inlay.used, Ink.MAX_MARKS)
		assert_eq(view._inlay.multimesh.visible_instance_count, Ink.MAX_MARKS)
	view.draw_extra([], &"")
	assert_eq(view.extra_nodes().size(), 0)
	if view._inlay != null:
		assert_eq(view._inlay.multimesh.visible_instance_count, 0)


func test_projection_overflow_falls_back_to_the_hard_outline() -> void:
	var view: TelegraphViews = add_child_autofree(TelegraphViews.new())
	view.use_runic_marks()
	for i in 64:
		assert_true(view._projection.project(_disc()))
	var reader := WorldReader.new(BossLab.world())
	view._show(reader, 501, 0, _disc(CENTER))
	assert_eq(view.count(), 1)
	assert_eq(view._projection.used, 64)
	assert_true(view._nodes[501].get_node("Edge").visible)
	view.sync(reader)
	assert_eq(view.count(), 0)
	assert_eq(view._projection.used, 0)


func test_group_overflow_preserves_the_previous_batch_and_the_next_slot() -> void:
	var ink: Ink = add_child_autofree(Ink.new(true))
	for i in 63:
		ink.project(_disc())
	var first := _disc()
	first.locked = true
	var pair := {"shape": &"marks", "items": [first, first], "progress": 650}
	assert_false(ink.project(pair))
	assert_eq(ink.multimesh.visible_instance_count, 63)
	assert_false(ink.project({"shape": &"discs", "centers": [CENTER, CENTER], "radius": 1.2}))
	assert_true(ink.project(_disc()))
	assert_false(ink.project(_disc()))
	assert_eq(ink.used, 64)


func test_each_member_uses_its_own_heat_and_lock() -> void:
	var ink: Probe = add_child_autofree(Probe.new())
	var first := _disc(CENTER)
	first.locked = true
	var second := _disc()
	second.locked = false
	second.progress = 110
	assert_true(ink.project({"shape": &"marks", "items": [first, second], "progress": 820}))
	assert_eq(ink.stamps.size(), 2)
	assert_almost_eq(ink.stamps[0][4], 0.82, 0.0001)
	assert_almost_eq(ink.stamps[1][4], 0.11, 0.0001)
	assert_eq(ink.stamps[0][1].a, 1.0)
	assert_eq(ink.stamps[1][1].a, 0.5)


func test_stair_projection_rolls_back_if_the_whole_lane_will_not_fit() -> void:
	var ink: Probe = add_child_autofree(Probe.new())
	var altar := AltarStage.new()
	altar.position = SimPlane.to_3d(CENTER)
	altar.uses_model = true
	var surface: Surface = add_child_autofree(Surface.new(altar))
	altar.free()
	ink.set_surface(surface)
	var o := Obb.make(CENTER, Vector2(7.0, 0.35), 256)
	var lane := {"shape": &"lane", "obb": o, "progress": 490}
	for i in 63:
		ink.project(_disc())
	assert_false(ink.project(lane))
	assert_eq(ink.used, 63)
	assert_eq(ink.multimesh.visible_instance_count, 63)
	ink.begin()
	ink.stamps.clear()
	assert_true(ink.project(lane))
	assert_eq(ink.used, surface.steps.size() + 1)
	var last := 0.0
	for k in surface.steps.size():
		var step: Vector2 = surface.steps[k]
		var stroke: Array = ink.stamps[k]
		assert_eq(stroke[2], last)
		assert_eq(stroke[3], step.x * step.x)
		assert_almost_eq(stroke[0].origin.y, Ink.HEIGHT + step.y, 0.001)
		last = step.x * step.x
	assert_eq(ink.stamps.back()[2], last)
	assert_eq(ink.stamps.back()[3], -1.0)
	assert_eq(ink.stamps.back()[0], Ink.footprint(CENTER, o.half, o.angle))


func test_cue_only_attacks_still_count_without_creating_a_ground_stamp() -> void:
	var w := BossLab.world()
	var i := BossLab.ready_boss(w, &"tidecaller", Vector2(4, 0))
	BossLab.start(w, i, &"crossing_wave")
	w.step(InputFrame.new())
	var reader := WorldReader.new(w)
	var view: TelegraphViews = add_child_autofree(TelegraphViews.new())
	var cue := reader.telegraph_cue(i)
	assert_false(cue.is_empty())
	assert_false(cue.has("shape"))
	view.sync(reader)
	assert_eq(view.threats, 1)
	assert_eq(view.count(), 0)


func test_pockets_buried_rows_and_body_cues_keep_their_own_views() -> void:
	var ink: Ink = add_child_autofree(Ink.new(true))
	assert_false(ink.project({"move": WorldReader.MOVE_SHADOW_RETURN, "shape": &"ring"}))
	assert_false(ink.project({"shape": &"lanes", "style": &"molten"}))
	assert_false(ink.project({"progress": 430}))
	assert_eq(ink.used, 0)


func test_a_bolt_highlight_never_uses_the_wider_projectile_lane() -> void:
	var ink: Probe = add_child_autofree(Probe.new(true))
	var box := Obb.make(CENTER, Vector2(6.7, 0.9), 980)
	var tg := {"shape": &"lanes", "obbs": [box], "progress": 420}
	for half in [TelegraphViews.AIM_HALF.x, TelegraphViews.AIM_HALF.y]:
		assert_true(ink.project(tg, WorldReader.KIND_PRISM, &"", half))
		var xf: Transform3D = ink.stamps.back()[0]
		assert_almost_eq(xf.basis.x.length(), box.half.x, 0.0001)
		assert_almost_eq(xf.basis.z.length(), half, 0.0001)
		assert_eq(SimPlane.to_sim(xf.origin), CENTER)


func test_burrow_stones_follow_the_hidden_body_separately_from_the_eruption_target() -> void:
	var w := BossLab.world()
	var i := BossLab.ready_boss(w, &"brood_mother")
	BossLab.ensure_attack(w, &"brood_mother", &"burrow")
	w.actors.set_pos(0, Vector2(7, 0))
	w.actors.invuln[0] = 100000
	BossLab.start(w, i, &"burrow")
	var reader := WorldReader.new(w)
	var view: BossStrikeViews = add_child_autofree(BossStrikeViews.new())
	var wake := view.burrow_wake
	var mesh := wake.multimesh
	var actors: ActorViews = add_child_autofree(ActorViews.new())
	var seen := {}
	var after := false
	var split := false
	var still := ViewPrefs.reduced_motion
	var density := ViewPrefs.effects_density
	for tick in 320:
		w.step(InputFrame.new())
		var hidden := reader.boss_hidden(i)
		if not hidden and not seen.is_empty():
			after = true
		if hidden:
			var tg := reader.telegraph(i)
			if tg.get("shape", &"") == &"disc" and tg.center.distance_to(reader.actor_pos(i)) > 1.0:
				split = true
		if after or tick == 0 or (hidden and seen.size() < 2):
			var state := w.state_hash()
			ViewPrefs.reduced_motion = seen.size() == 1
			ViewPrefs.effects_density = "low" if ViewPrefs.reduced_motion else "high"
			view.sync(reader)
			actors.sync(reader)
			var body := actors.actor_node(reader.actor_id(i))
			assert_true(body.has_meta(&"burrow_rim"))
			assert_eq(bool(body.get_meta(&"submerged", false)), hidden)
			assert_eq(w.state_hash(), state)
			assert_same(wake.multimesh, mesh)
			assert_eq(wake.visible, hidden)
			assert_eq(mesh.visible_instance_count > 0, hidden)
			assert_lte(mesh.visible_instance_count, mesh.instance_count)
			if hidden:
				seen[ViewPrefs.effects_density] = true
		if after:
			break
	ViewPrefs.reduced_motion = still
	ViewPrefs.effects_density = density
	assert_true(split)
	assert_true(after)
	assert_eq(seen.size(), 2)
	assert_eq(mesh.visible_instance_count, 0)


func test_motion_and_density_flags_change_without_a_rebuild() -> void:
	var ink: Ink = add_child_autofree(Ink.new(true))
	var material := ink.material_override as ShaderMaterial
	var density := ViewPrefs.effects_density
	var calm := ViewPrefs.reduced_motion
	for active: bool in [true, false]:
		ViewPrefs.effects_density = "low" if active else "high"
		ViewPrefs.reduced_motion = active
		ink.begin()
		assert_true(ink.project(_disc()))
		assert_eq(material.get_shader_parameter("still"), active)
		assert_eq(material.get_shader_parameter("lean"), active)
	ViewPrefs.effects_density = density
	ViewPrefs.reduced_motion = calm


func test_elite_wake_carries_the_exact_edge_and_progress() -> void:
	var ink: Probe = add_child_autofree(Probe.new(true))
	var box := Obb.make(CENTER, Vector2(6.7, 0.9), 980)
	var lane := {"shape": &"lane", "obb": box, "progress": 820}
	for kind: int in [
		WorldReader.KIND_BREAKER,
		WorldReader.KIND_RIFT_HUNTER,
		WorldReader.KIND_CONDUIT,
		WorldReader.KIND_IRON_DUELIST,
		WorldReader.KIND_RAMPART,
		WorldReader.KIND_STANDARD_BEARER,
		WorldReader.KIND_HARPOONER,
	]:
		var disc := (
			kind
			in [
				WorldReader.KIND_BREAKER,
				WorldReader.KIND_RIFT_HUNTER,
				WorldReader.KIND_STANDARD_BEARER
			]
		)
		var cue := _disc(CENTER) if disc else lane
		assert_true(ink.project(cue, kind))
		assert_true(ink.advances)
		var xf: Transform3D = ink.stamps.back()[0]
		var half := box.half if cue == lane else Vector2.ONE * 1.26
		assert_eq(SimPlane.to_sim(xf.origin), CENTER)
		assert_almost_eq(xf.basis.x.length(), half.x, 0.0001)
		assert_almost_eq(xf.basis.z.length(), half.y, 0.0001)
		assert_almost_eq(ink.stamps.back()[4], 0.82, 0.0001)
		assert_eq(ink.stamps.back()[1].b, 1.0)
	lane.tracked = true
	lane.locked = false
	assert_true(ink.project(lane, WorldReader.KIND_IRON_DUELIST))
	assert_false(ink.advances, "the duelist is still stepping into position")
	lane.locked = true
	assert_true(ink.project(lane, WorldReader.KIND_IRON_DUELIST))
	assert_true(ink.advances, "the committed lunge shows the closing wake")
	assert_true(ink.project(_disc()))
	assert_false(ink.advances)
	assert_eq(ink.stamps.back()[1].b, 0.0)


func test_live_cable_spans_both_posts_without_stretching_its_width() -> void:
	var a := Vector3(3.1, 0.12, -1.2)
	for delta: Vector3 in [Vector3(10, 0, 0), Vector3(-2, 0, 4), Vector3(0, 0, -9)]:
		var frame := RuinsRocksViews.cable_frame(a, a + delta)
		assert_lt((frame * (Vector3.DOWN * 0.5)).distance_to(a), 0.00001)
		assert_lt((frame * (Vector3.UP * 0.5)).distance_to(a + delta), 0.00001)
		assert_almost_eq(frame.basis.x.length(), 1.0, 0.00001)
		assert_almost_eq(frame.basis.z.length(), 1.0, 0.00001)


func test_floor_hazards_touch_the_ground_and_fit_the_old_footprints() -> void:
	for ice: bool in [true, false]:
		var chunk := CanyonShoreViews.mineral_mesh(ice)
		var vertices: PackedVector3Array = chunk.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var floor_y := 0.2 if ice else 0.16
		var radius := 0.225 if ice else 0.5
		var far := 0.0
		for point: Vector3 in vertices:
			far = maxf(far, Vector2(point.x, point.z).length())
		assert_lte(far, radius + 0.0001)
		assert_almost_eq(chunk.get_aabb().position.y, -floor_y, 0.0001)
		assert_almost_eq(chunk.get_aabb().end.y, floor_y, 0.005)


func test_elite_lock_replaces_the_fill_but_keeps_the_opaque_edge_and_pulse() -> void:
	var view: TelegraphViews = add_child_autofree(TelegraphViews.new())
	view.prepare()
	var old := ViewPrefs.reduced_motion
	var inlay := view._inlay
	if inlay == null:
		inlay = Ink.new(true)
		view._inlay = inlay
	var box := Obb.make(CENTER, Vector2(6.7, 0.9), 980)
	var lane := {"shape": &"lane", "obb": box, "progress": 820}
	for kind: int in [WorldReader.KIND_RIFT_HUNTER, WorldReader.KIND_CONDUIT]:
		var cue := lane if kind == WorldReader.KIND_CONDUIT else _disc(CENTER)
		cue.tracked = true
		cue.locked = false
		inlay.begin()
		view._etched = inlay.project(cue, kind)
		assert_true(view._etched)
		assert_false(inlay.advances)
		assert_null(view._mats(cue)[0])
		assert_same(view._mats(cue)[1], view._dull_mat)
		cue.locked = true
		inlay.begin()
		view._etched = inlay.project(cue, kind)
		assert_true(view._etched)
		assert_true(inlay.advances)
		assert_null(view._mats(cue)[0])
		assert_same(view._mats(cue)[1], view._flash_edge_mat)
		view._etched = false
		assert_same(view._mats(cue)[0], view._flash_fill_mat)
		ViewPrefs.reduced_motion = true
		view._process(0.125)
		var mat := inlay.material_override as ShaderMaterial
		assert_almost_eq(mat.get_shader_parameter("lock_glow"), 1.0, 0.0001)
	ViewPrefs.reduced_motion = old


func test_plain_enemy_charges_keep_their_own_materials_and_bespoke_cues_stay_separate() -> void:
	var ink: Ink = add_child_autofree(Ink.new(true))
	for kind: int in [
		WorldReader.KIND_WARDEN,
		WorldReader.KIND_ECHO_WARDEN,
		WorldReader.KIND_GLACIER_TURTLE,
		WorldReader.KIND_KILN_BEETLE,
		WorldReader.KIND_RUBBLE_WARDEN,
		WorldReader.KIND_STONE_THROWER,
		WorldReader.KIND_ROCK_LURKER
	]:
		assert_true(ink.project(_disc(), kind))
		assert_true(ink.advances)
		assert_eq(ink._family, Ink.BY_KIND[kind])
	assert_true(ink.project(_disc(), WorldReader.KIND_GATEKEEPER, &"gk_slam"))
	assert_false(ink.advances)
	for style: StringName in [&"star", &"mine", &"rune"]:
		var custom := _disc()
		custom.style = style
		assert_true(ink.project(custom, WorldReader.KIND_STAR_WARPER))
		assert_false(ink.advances)


func test_hive_lens_draws_three_live_beams_over_the_floor_then_restores_order() -> void:
	var match_data := LensLab.fight(Vector2(6, 0))
	var w: World = match_data[0]
	var r := WorldReader.new(w)
	LensLab.hush(w, match_data[1])
	LensLab.no_lattice(w, match_data[1])
	var view: BossStrikeViews = add_child_autofree(BossStrikeViews.new())
	var mat: Material = view.get_node("Strike_beam").material_override
	var floor_mat: Material = view.get_node("Strike_ground").material_override
	var base_priority := mat.render_priority
	var on_ticks := 0
	BossLab.start(w, w.actors.index_of(match_data[1]), &"focus_beam_3")
	for tick in 360:
		w.step(InputFrame.new())
		view.sync(r)
		if view.drawn(&"beam") > 0:
			on_ticks += 1
			assert_eq(view.drawn(&"beam"), 6, "a core and a glow per lane")
			assert_gte(view.drawn(&"ground"), 3)
			assert_gt(mat.render_priority, maxi(2, floor_mat.render_priority))
			assert_lt(mat.render_priority, ActorParts.BAR_PRIORITY - 1)
	assert_gt(on_ticks, 10)
	assert_eq(view.drawn(&"beam"), 0)
	assert_eq(mat.render_priority, base_priority)


func test_bell_inlay_belongs_to_the_rewind_view_until_freed() -> void:
	var view := JudgeRewindViews.new()
	var ink := view._squares._inlay
	if ink != null:
		assert_true(view.idle_pieces().has(ink))
		view._squares.draw_extra([_disc()], &"cj_verdict")
		assert_false(view.idle_pieces().has(ink))
		view._squares.draw_extra([], &"cj_verdict")
		assert_true(view.idle_pieces().has(ink))
	view.free()
	assert_false(is_instance_valid(ink))
