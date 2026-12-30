extends GutTest
## The audit must reject invisible attacks even when the underlying combat
## is deterministic. Use the same encounter and inputs as the renderer.
const Battle := preload("res://scripts/checks/late_build_battle.gd")
const Meter := preload("res://scripts/checks/late_build_meter.gd")


func test_missing_every_render_frame_is_detected_before_the_first_strike_finishes() -> void:
	for form: String in ["rail", "roost"]:
		var reference := {}
		for detailed: bool in [false, true]:
			var fight := Battle.new()
			var staged := fight.setup(SharedContent.repo(), form)
			assert_true(staged, fight.error)
			if not staged:
				return
			var meter := Meter.new()
			meter.setup(fight, null)
			# Deliberately omit every view sync, but run real enemy windups,
			# attack transitions, player input and the applied-damage ledger.
			for i in 90:
				fight.step()
				meter.tick(fight.clock % 60 == 0, detailed)
			assert_gt(meter.shots.direct_contacts, 0)
			assert_eq(meter.checks.damage_mismatch, 0)
			assert_eq(meter.checks.syncs, 0)
			var sample := {
				"state": fight.w.state_hash(), "shots": meter.shots, "hashes": meter.hashes
			}
			if not detailed:
				assert_true(meter.errors.is_empty())
				reference = sample
				continue
			assert_eq(sample, reference, "observing windups must not change the fight")
			assert_gt(meter.checks.began_windup, 0)
			assert_gt(meter.checks.unseen_strikes, 0)
			assert_false(meter.errors.is_empty())
			for issue in meter.errors:
				assert_true(issue.begins_with("unseen_strikes at tick "), issue)


func test_live_effect_eviction_is_distinct_from_normal_expiry() -> void:
	var meter := Meter.new()
	var state := PowerState.new()
	for i in PowerState.FX_LIMIT:
		state.emit(&"passing_sentence", &"share", Vector2.ZERO, Vector2.RIGHT, 10, 0.4)
	meter._power_marks(state)
	assert_eq(meter.checks.fx_full_ticks, 1)
	assert_eq(meter.checks.fx_early_removals, 0)
	state.clock += 1
	state.emit(&"bellringer", &"wave", Vector2.ZERO, Vector2.ZERO, 12, 2.45)
	meter._power_marks(state)
	assert_eq(meter.checks.fx_full_ticks, 2)
	assert_eq(meter.checks.fx_early_removals, 1)
	state.clock = 10
	state.advance_fx()
	meter._power_marks(state)
	assert_eq(state.fx.size(), 1)
	assert_eq(meter.checks.fx_early_removals, 1, "the older links reached their natural expiry")
	state.clock = 13
	state.advance_fx()
	meter._power_marks(state)
	assert_true(state.fx.is_empty())
	assert_eq(meter.checks.fx_early_removals, 1)


func test_a_live_seeker_must_reach_a_visible_javelin_or_fallback_needle() -> void:
	var fight := Battle.new()
	var staged := fight.setup(SharedContent.repo(), "roost")
	assert_true(staged, fight.error)
	if not staged:
		return
	var darts := SeekersView.new()
	add_child_autofree(darts)
	for i in 45:
		fight.step()
		darts.sync(fight.reader)
		if darts.darts > 0:
			break
	assert_gt(darts.darts, 0)
	if darts.darts == 0:
		return
	var meter := Meter.new()
	var id := darts._dart_ids[0]
	assert_true(meter._visible_dart(darts, id))
	assert_eq(meter.checks.dart_needles, 1)
	darts._needles[0].hide()
	assert_false(meter._visible_dart(darts, id))
	var javelin := MeshInstance3D.new()
	javelin.mesh = BoxMesh.new()
	darts.add_child(javelin)
	darts.hold._nodes[id] = javelin
	assert_true(meter._visible_dart(darts, id))
	assert_eq(meter.checks.dart_javelins, 1)
	javelin.hide()
	assert_false(meter._visible_dart(darts, id))
	assert_false(meter._visible_dart(darts, -1))


func test_an_invisible_hostile_fireball_edge_fails_even_when_the_shot_id_is_present() -> void:
	var w := Mx4World.world(&"gun")
	w.projectiles.add(9, 2, 1, Vector2(1, 0), Vector2.LEFT, 0.13, 30)
	w.projectiles.set_look(0, &"arc_plasma")
	var fire := FireballViews.new()
	add_child_autofree(fire)
	fire.sync(WorldReader.new(w))
	assert_eq(fire.count(), 1)
	var meter := Meter.new()
	meter.battle = Battle.new()
	meter.after_draw(fire)
	assert_eq(meter.checks.hostile_edge_samples, 1)
	assert_true(meter.errors.is_empty())
	var rim: MultiMeshInstance3D = fire._sets[&"arc_plasma"].edge
	rim.hide()
	assert_eq(fire.count(), 1)
	meter.after_draw(fire)
	assert_eq(meter.checks.hostile_edge_missing, 1)
	assert_eq(meter.errors.size(), 1)
