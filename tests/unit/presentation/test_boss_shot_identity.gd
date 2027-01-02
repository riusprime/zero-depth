extends GutTest
## A real phase-three Hive Lens attack under competing Arc Caster traffic.
## The two densities must produce the same flight and damage transcript.

const K := ActorStore.Kind
const KEY := &"prism_orb"

var _density: String


func before_each() -> void:
	_density = ViewPrefs.effects_density


func after_each() -> void:
	ViewPrefs.effects_density = _density


func test_phase_three_spiral_keeps_its_visual_per_id_through_pool_pressure() -> void:
	_compare_densities(&"prism_spiral_fast")


func test_phase_three_long_gaze_keeps_overlapping_petals_through_pool_reuse() -> void:
	_compare_densities(&"gaze_fast")


func _compare_densities(move: StringName) -> void:
	var normal := _barrage("high", move)
	var low := _barrage("low", move)
	assert_eq(normal, low, "same projectile IDs, hit ticks and final simulation state")


func _barrage(density: String, move: StringName) -> Array:
	ViewPrefs.effects_density = density
	var w := BossLab.world()
	w.actors.hp[0] = 100000
	w.actors.max_hp[0] = 100000
	w.actors.set_pos(0, Vector2(6, 0))
	var boss := BossLab.ready_boss(w, &"hive_lens")
	JudgeLab.set_phase(w, w.actors.ids[boss], 2)
	BossLab.start(w, boss, move)
	var atk := BossAi.attack_of(w, boss)
	var reader := WorldReader.new(w)
	var pack := PackFx.new()
	add_child_autofree(pack)
	var fb := FireballViews.new()
	add_child_autofree(fb)
	fb.pack_fx = pack
	var caster := w.add_enemy(K.ARC_CASTER, Vector2(-9, 0))
	var table := w.enemy_table(K.ARC_CASTER)
	var previous := {}
	var identities := {}
	var compact := {}
	var hits := {}
	var seq := 0
	var peak := 0
	var mismatch := ""
	for tick in atk.windup_ticks + atk.active_ticks + 115:
		# Fan outward to keep the middle of the attack visible. Stop partway
		# through so full slots free up while cheap heads are still in flight.
		if tick < 120 and tick % 3 == 0:
			var i := w.actors.index_of(caster)
			w.actors.lock_a[i] = 1760 + tick * 4
			EnemyAi.fire_wave(w, i, table, table.patterns[0], 0)
		w.step(InputFrame.new())
		fb.sync(reader)
		var present := {}
		for j in reader.projectile_count():
			if reader.projectile_look(j) != KEY:
				continue
			var id := reader.projectile_id(j)
			var pos := reader.projectile_pos(j)
			present[id] = pos
			var slot: Dictionary = fb._packed.get(id, {})
			var source: Node3D = slot.get("volley", slot.get("node"))
			if source == null or not source.visible:
				mismatch = "missing head %d on tick %d" % [id, tick]
				break
			if identities.get_or_add(id, source) != source:
				mismatch = "representation changed for %d on tick %d" % [id, tick]
				break
			if fb._now.get(id) != pos or fb._before.get(id) != previous.get(id, pos):
				mismatch = "wrong endpoints for %d on tick %d" % [id, tick]
				break
			if slot.has("volley"):
				compact[id] = true
			elif not source.global_position.is_equal_approx(
				SimPlane.to_3d(pos, FireballViews.HEIGHT)
			):
				mismatch = "packed position drift for %d" % id
				break
		if not mismatch.is_empty():
			break
		peak = maxi(peak, present.size())
		if (
			fb.edge_count(KEY) != present.size()
			or fb.core_count(KEY) != 0
			or fb.trail_count(KEY) != 0
		):
			mismatch = "legacy or missing rows on tick %d" % tick
			break
		for e in w.events_since(seq):
			seq = e.seq
			if e.kind == SimEvent.Kind.HIT and previous.has(e.source_id):
				hits[e.source_id] = [e.tick, e.amount]
				assert_false(fb._packed.has(e.source_id), "the head retires on its contact tick")
		previous = present
	assert_eq(mismatch, "")
	assert_gt(peak, 65)
	assert_gt(compact.size(), 0, "exercise the overflow path")
	assert_gt(hits.size(), 0, "at least one boss shot lands")
	var sample := [density, peak, identities.size(), compact.size(), hits.size()]
	gut.p("%s peak %d, IDs %d, compact %d, hits %d" % sample)
	return [identities.keys(), hits, w.state_hash()]
