extends GutTest
## A burst can outnumber every label in the pool during one rendered frame.
## Compare against the same events dispatched in smaller uninterrupted batches.


class SparkCapture:
	extends HitFeel
	var kinds := []

	func _spark(id: StringName, p: Vector2, c: Color, _scale: float, _n: int, _size: float) -> void:
		kinds.append([id, p, c])


func _numbers(use_atlas: bool) -> DamageNumbers:
	var n := DamageNumbers.new()
	add_child_autofree(n)
	if use_atlas:
		n.prepare()
	n.set_process(false)
	return n


func _event(w: World, i: int) -> void:
	var pid := w.actors.ids[0]
	var target := 80 + (i % 7)
	var p := Vector2(i % 5, i % 3)
	if i % 11 == 0:
		w.emit_event(SimEvent.Kind.STRESS_BREAK, pid, pid, target, p)
	var e := w.emit_event(SimEvent.Kind.DAMAGE, pid, pid, target, p)
	e.amount = i + 1
	match i % 12:
		0:
			e.tags = SimEvent.TAG_DOT
		1:
			e.tags = SimEvent.TAG_DOT
			e.effect_id = SimEvent.EFFECT_EXSANGUINATE
		2:
			e.tags = SimEvent.TAG_CRIT
		3:
			e.tags = SimEvent.TAG_CRIT | SimEvent.TAG_DOUBLE_CRIT
		4:
			e.tags = SimEvent.TAG_WEAK_TO
		5:
			e.amount = 0
		6:
			e.owner_id = 9900
		7:
			e.target_id = pid
		8:
			e.tags = SimEvent.TAG_RESISTED


func _visible(n: DamageNumbers) -> Array:
	var result := [
		n._rng.state, n._next, n._side, n._last_seq, n._weak, n._crit, n._left, n._from, n._throw
	]
	for l in n._labels:
		result.append(
			[
				l.text,
				l.position,
				l.scale,
				l.visible,
				l.modulate,
				l.outline_modulate,
				l.font_size,
				l.outline_size
			]
		)
		if not l is Label3D:
			result.append([l.width, l.fill, l.groups, l.starts])
	return result


func test_only_labels_overwritten_in_the_same_frame_skip_layout() -> void:
	for atlas in [true, false]:
		var w := CombatLab.world()
		var reader := WorldReader.new(w)
		var burst := _numbers(atlas)
		var ref := _numbers(atlas)
		for count in [6, 125, 235, 2, 67, 1]:
			for i in count:
				_event(w, i)
				if i % 16 == 15:
					ref.sync(reader)
			ref.sync(reader)
			burst.sync(reader)
			assert_eq_deep(_visible(burst), _visible(ref))
			ref._process(0.01)
			burst._process(0.01)
			assert_eq_deep(_visible(burst), _visible(ref))
			w.tick += 1


func _impact(w: World, i: int, kind: int) -> SimEvent:
	var pid := w.actors.ids[0]
	var e := w.emit_event(SimEvent.Kind.DAMAGE, pid, pid, w.actors.ids[i], w.actors.pos(i))
	e.amount = 2
	e.tags = kind
	return e


func test_cached_pulses_match_crit_bolt_tint_melee_expiry_and_eviction() -> void:
	var w := CombatLab.world()
	w.add_enemy(ActorStore.Kind.CHARGER, Vector2(3.0, 0))
	w.add_enemy(ActorStore.Kind.CHARGER, Vector2(3.1, 0))
	var reader := WorldReader.new(w)
	var fast := ImpactFx.new()
	var ref := ImpactFx.new()
	var pulses := {}
	var tags := [
		0,
		0,
		SimEvent.TAG_CRIT,
		0,
		SimEvent.TAG_DOUBLE_CRIT,
		SimEvent.TAG_PROJECTILE,
		SimEvent.TAG_MELEE,
		0
	]
	for step in 3:
		if step == 1:
			w.tick += ImpactFx.MERGE_TICKS + 1
		if step == 2:
			for n in ImpactFx.MAX_LIVE + 1:
				var p := Vector3(30 + n, 0, 0)
				ref.add(p, Vector3.RIGHT, p, Color.WHITE, w.tick, 1.0, 0)
				fast.add(p, Vector3.RIGHT, p, Color.WHITE, w.tick, 1.0, 0)
			assert_gt(ref.dropped, 0)
		for t in tags:
			for i in [1, 2]:
				var e := _impact(w, i, t)
				if t == SimEvent.TAG_CRIT:
					ref._hit_tints[e.target_id] = [w.tick, Color.RED]
					fast._hit_tints[e.target_id] = [w.tick, Color.RED]
				assert_eq(fast.on_hit(reader, e, pulses), ref.on_hit(reader, e))
				assert_eq(fast.death_tint(e, Color.BLUE), ref.death_tint(e, Color.BLUE))
				assert_eq(
					[fast.added, fast.merged, fast.dropped], [ref.added, ref.merged, ref.dropped]
				)
		assert_eq_deep(fast._live, ref._live)


func test_identical_repeat_glints_group_but_guards_telegraphs_and_different_contacts_do_not(
) -> void:
	var w := CombatLab.world()
	var pos := Vector2(3, 0)
	var a := w.add_enemy(ActorStore.Kind.CHARGER, pos)
	var b := w.add_enemy(ActorStore.Kind.WARDEN, pos)
	var reader := WorldReader.new(w)
	var views := ActorViews.new()
	add_child_autofree(views)
	views.set_process(false)
	var rig := IsoRig.new()
	add_child_autofree(rig)
	var feel := SparkCapture.new(views, rig)
	add_child_autofree(feel)
	feel.set_process(false)
	feel.pack_fx = PackFx.new()
	add_child_autofree(feel.pack_fx)
	views.sync(reader)
	feel.sync(reader)
	var pid := w.actors.ids[0]
	var hit := SimEvent.Kind.HIT
	for i in 20:
		w.emit_event(hit, pid, pid, a, pos).tags = SimEvent.TAG_ARMOURED
		w.emit_event(hit, pid, pid, a, pos).tags = SimEvent.TAG_WEAK_SPOT
	# All four higher-priority interactions retain both sparks.
	for tag in [
		SimEvent.TAG_GUARDED, SimEvent.TAG_BLOCKED, SimEvent.TAG_EXPOSED, SimEvent.TAG_DEFLECTED
	]:
		for i in 2:
			w.emit_event(hit, pid, pid, a, pos).tags = tag | SimEvent.TAG_ARMOURED
	w.emit_event(hit, pid, pid, b, pos).tags = SimEvent.TAG_ARMOURED
	w.emit_event(hit, pid, pid, a, pos + Vector2(0.001, 0)).tags = SimEvent.TAG_ARMOURED
	for i in 2:
		w.emit_event(hit, b, b, pid, pos).tags = SimEvent.TAG_ARMOURED
	w.tick += 1
	w.emit_event(hit, pid, pid, a, pos).tags = SimEvent.TAG_ARMOURED
	feel.sync(reader)
	assert_eq(feel.merged_sparks, 38)
	assert_eq(feel.kinds.size(), 15)
	assert_eq(feel.kinds[0][0], HitPack.GUARD)
	assert_eq(feel.kinds[1][0], HitPack.WEAK)
	assert_eq(feel.kinds[8][0], HitPack.DEFLECT)
