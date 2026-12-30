extends GutTest
## Native simulation hand-off for the eight ordinary equipment families.
## Ground silhouettes, projectile decisions and status targets remain the
## simulation's. Only the auxiliary cast and release layer is inspected here.

const Cue := preload("res://src/presentation/world_view/regional_gear/attack_cues.gd")
const K := ActorStore.Kind
const S := EnemyAi.State

var _calm := false
var _density := ""


func before_each() -> void:
	_calm = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"


func after_each() -> void:
	ViewPrefs.reduced_motion = _calm
	ViewPrefs.effects_density = _density


func _duel(kind: int, b: BiomeDefinition) -> World:
	var w := World.new(11, PlayerTable.starting_values())
	var tables := CombatLab.tables()
	if b != null:
		RegionalAttacks.install(tables, b.id, b.ordinary_motion)
	w.set_enemy_tables(tables)
	var far := kind in [K.NEEDLE, K.LENS_DRONE]
	w.add_enemy(kind, Vector2(-6.0 if far else -1.0, 0))
	w.actors.state[1] = S.MOVE
	w.actors.invuln[1] = 0
	w.actors.invuln[0] = 240
	return w


func _to(w: World, state: int) -> int:
	return CombatLab.until(w, func(g: World) -> bool: return g.actors.state[1] == state, 150)


func test_live_cues_preserve_every_gameplay_warning_and_actual_release() -> void:
	var checked := 0
	for b: BiomeDefinition in SharedContent.repo().all_of(&"biomes"):
		if b.ordinary_motion == &"":
			continue
		for k in RegionalAttacks.SHARED:
			var w := _duel(k, b)
			var r := WorldReader.new(w)
			var key := "%s %s" % [b.id, K.find_key(k)]
			checked += 1
			if k == K.MENDER:
				_beam(w, r, b)
				continue
			var view := TelegraphViews.new()
			add_child(view)
			var cues := view._regional.accents
			view.prepare(false, b.look.enemy_tint)
			assert_eq(cues.district, b.ordinary_motion, key)
			var first := cues.batch.node
			assert_true(first in view.idle_pieces(), key + " warmed")
			assert_eq(_to(w, S.WINDUP), 1, key)
			var duration := w.actors.windup[1]
			if k == K.MINE_LAYER:
				_to(w, S.ACTIVE)
				w.actors.set_pos(0, w.mines.pos(0))
				CombatLab.idle(w, 1)
			else:
				CombatLab.idle(w, duration / 2)
			var before := w.state_hash()
			var tg := r.telegraph_cue(1)
			view.sync(r)
			assert_eq(view.threats, 1, key)
			assert_eq(view.count(), int(tg.get("ground", true)), key + " ground")
			assert_eq(cues.batch.node, first)
			assert_gt(cues.batch.used, 0, key + " raised detail")
			assert_eq(cues.batch.meshes.visible_instance_count, cues.batch.used, key)
			assert_eq(w.state_hash(), before, key)
			assert_eq(tg.get(&"regional_motion"), b.ordinary_motion, key)
			if k != K.MINE_LAYER:
				# Sample the rest of the tell every two ticks, keeping the
				# authoritative release in sight even on a long bell beat.
				var left := duration - duration / 2
				while left > 2:
					CombatLab.idle(w, 2)
					left -= 2
					view.sync(r)
					assert_eq(view.threats, 1, key)
					assert_true(view._regional._impacts.is_empty(), key)
				assert_eq(_to(w, S.ACTIVE), left, key)
				before = w.state_hash()
				view.sync(r)
				view.sync(r)
				assert_eq(view._regional._impacts.size(), 1, key + " releases once")
				assert_eq(w.state_hash(), before, key)
			remove_child(view)
			view.free()
	assert_eq(checked, 112)


func _beam(w: World, r: WorldReader, b: BiomeDefinition) -> void:
	w.add_enemy(K.WARDEN, Vector2(-3.2, 1.2))
	w.actors.hp[2] = 1
	w.actors.max_hp[2] = 150
	w.actors.frozen_t[2] = 240
	var target := CombatLab.until(w, func(_g: World) -> bool: return r.actor_heal_target(1) > 0, 60)
	assert_gte(target, 0)
	var beams := HordeVisuals.new()
	add_child(beams)
	var before := w.state_hash()
	beams.sync(r)
	assert_eq(beams.beam_count(), 1)
	assert_eq(beams._pulse.district, b.ordinary_motion)
	assert_gt(beams._pulse.batch.used, 0)
	assert_eq(w.state_hash(), before)
	remove_child(beams)
	beams.free()


func test_no_residual_release_when_a_shade_cancels_or_the_floor_lacks_motions() -> void:
	var b := SharedContent.repo().get_def(&"biomes", &"night_rocks") as BiomeDefinition
	var w := _duel(K.CHARGER, b)
	var reader := WorldReader.new(w)
	var view: TelegraphViews = add_child_autofree(TelegraphViews.new())
	_to(w, S.WINDUP)
	CombatLab.idle(w, w.actors.windup[1] - 1)
	view.sync(reader)
	assert_gt(view._regional.accents.batch.used, 0)
	w.actors.set_pos(0, w.actors.pos(1) - Kin.dir(w.actors.lock_a[1]))
	CombatLab.idle(w, 1)
	assert_eq(w.actors.state[1], S.RECOVER)
	view.sync(reader)
	assert_true(view._regional._impacts.is_empty())
	assert_eq(view._regional.accents.batch.used, 0)
	var lab := _duel(K.CHARGER, null)
	_to(lab, S.WINDUP)
	view.sync(WorldReader.new(lab))
	assert_eq(view.threats, 1)
	assert_eq(view._regional.accents.batch.used, 0)


func test_crowd_drops_only_enamel_detail_and_reuses_the_same_batch() -> void:
	var b := SharedContent.repo().get_def(&"biomes", &"belfry") as BiomeDefinition
	var w := _duel(K.WARDEN, b)
	for j in 34:
		w.add_enemy(K.WARDEN, Vector2.from_angle(j * TAU / 34) * 1.1)
		w.actors.state[j + 2] = S.MOVE
		w.actors.invuln[j + 2] = 0
	CombatLab.idle(w, 2)
	var view: TelegraphViews = add_child_autofree(TelegraphViews.new())
	var reader := WorldReader.new(w)
	view.sync(reader)
	var pool := view._regional.accents.batch
	var first := pool.node
	assert_gt(view.threats, 13)
	assert_eq(view.count(), view.threats)
	assert_lte(pool.used, mini(view.threats, Cue.LIMIT))
	var before := w.state_hash()
	ViewPrefs.reduced_motion = true
	ViewPrefs.effects_density = "low"
	view.sync(reader)
	assert_eq(pool.node, first)
	assert_eq(view.count(), view.threats)
	assert_eq(w.state_hash(), before)


func test_long_skip_resets_pending_contacts_without_inventing_a_hit() -> void:
	var b := SharedContent.repo().get_def(&"biomes", &"belfry") as BiomeDefinition
	var w := _duel(K.CHARGER, b)
	var reader := WorldReader.new(w)
	var view: TelegraphViews = add_child_autofree(TelegraphViews.new())
	_to(w, S.WINDUP)
	view.sync(reader)
	assert_eq(view._regional._pending.size(), 1)
	assert_gt(_to(w, S.ACTIVE), view._regional.TAIL)
	view.sync(reader)
	assert_true(view._regional._pending.is_empty())
	assert_true(view._regional._impacts.is_empty())
	# A running Charger still signals with its body. A stale release
	# must never paint a ground lane the native attack did not request.
	assert_eq(view.threats, 1)
	assert_false(reader.telegraph_cue(1).get("ground", true))
	assert_eq(view.count(), 0)
	assert_gt(view._regional.accents.batch.used, 0)
